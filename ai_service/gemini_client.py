"""
Centralized Google Gemini GenAI SDK client and image-loading utilities.
Uses the official `google-genai` SDK with environment-driven model config,
timeouts, rate-limit handling, and safe JSON extraction.
"""
import asyncio
import base64
import io
import json
import os
import re
from typing import Any, List, Optional, Tuple

import httpx
from dotenv import load_dotenv
from fastapi import HTTPException
from google import genai
from google.genai import errors as genai_errors
from google.genai import types
from PIL import Image

load_dotenv()

DEFAULT_PRIMARY_MODEL = "gemini-3.5-flash-lite"
DEFAULT_FALLBACK_MODELS = ["gemini-3.5-flash", "gemini-3.6-flash"]
MAX_IMAGE_BYTES = 15 * 1024 * 1024  # 15 MB


class GeminiServiceError(Exception):
    """Structured error raised by Gemini client without leaking credentials."""

    def __init__(self, message: str, status_code: int = 502):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def get_api_key() -> str:
    return (os.getenv("GEMINI_API_KEY") or "").strip()


def get_primary_model() -> str:
    return (os.getenv("GEMINI_MODEL") or DEFAULT_PRIMARY_MODEL).strip()


def get_model_candidates() -> List[str]:
    primary = get_primary_model()
    raw_fallbacks = os.getenv("GEMINI_FALLBACK_MODELS", "")
    if raw_fallbacks.strip():
        fallbacks = [m.strip() for m in raw_fallbacks.split(",") if m.strip()]
    else:
        fallbacks = list(DEFAULT_FALLBACK_MODELS)

    candidates: List[str] = []
    for m in [primary, *fallbacks]:
        if m and m not in candidates:
            candidates.append(m)
    return candidates


def get_timeout_seconds() -> float:
    try:
        return max(5.0, float(os.getenv("GEMINI_TIMEOUT_SECONDS", "30")))
    except ValueError:
        return 30.0


def _create_client() -> genai.Client:
    api_key = get_api_key()
    if not api_key:
        raise GeminiServiceError("GEMINI_API_KEY is not configured in ai_service/.env", status_code=503)

    timeout_ms = int(get_timeout_seconds() * 1000)
    return genai.Client(
        api_key=api_key,
        http_options=types.HttpOptions(timeout=timeout_ms),
    )


def _classify_api_error(exc: Exception) -> Tuple[int, str]:
    """Map SDK exceptions to safe HTTP status codes and sanitized messages."""
    if isinstance(exc, genai_errors.APIError):
        code = getattr(exc, "code", None) or 502
        msg = str(exc)
        if code == 429 or "RESOURCE_EXHAUSTED" in msg or "429" in msg:
            return 429, "Gemini AI free-tier rate limit reached. Please wait a moment and try again."
        if code in (401, 403):
            return 503, "Gemini API authentication failed. Please verify the configured API key."
        if code == 404:
            return 502, "Configured Gemini model is unavailable."
        if code == 503 or "UNAVAILABLE" in msg:
            return 503, "Gemini AI service is temporarily busy. Please try again shortly."
        return 502, "Gemini AI returned an unexpected error."

    err_str = str(exc).lower()
    if "timeout" in err_str or "timed out" in err_str:
        return 504, "Gemini AI request timed out. Please try again."
    if "429" in err_str or "quota" in err_str or "rate" in err_str:
        return 429, "Gemini AI rate limit exceeded. Please try again shortly."
    return 502, "Unable to reach Gemini AI service."


def generate_content_sync(
    contents: Any,
    *,
    system_instruction: Optional[str] = None,
    temperature: float = 0.2,
    max_output_tokens: int = 1024,
    response_mime_type: Optional[str] = None,
) -> Tuple[str, str]:
    """
    Synchronously invoke Gemini with model fallback and single retry on transient 429/503.
    Returns (response_text, used_model_name).
    """
    client = _create_client()
    candidates = get_model_candidates()

    config_kwargs: dict[str, Any] = {
        "temperature": temperature,
        "max_output_tokens": max_output_tokens,
    }
    if system_instruction:
        config_kwargs["system_instruction"] = system_instruction
    if response_mime_type:
        config_kwargs["response_mime_type"] = response_mime_type

    config = types.GenerateContentConfig(**config_kwargs)

    last_status = 502
    last_message = "Gemini AI request failed."

    for model_name in candidates:
        for attempt in range(2):
            try:
                response = client.models.generate_content(
                    model=model_name,
                    contents=contents,
                    config=config,
                )
                text = (getattr(response, "text", None) or "").strip()
                if text:
                    return text, model_name
                last_status = 502
                last_message = f"Model {model_name} returned an empty response."
                break
            except Exception as exc:
                status, safe_msg = _classify_api_error(exc)
                last_status = status
                last_message = safe_msg
                # Brief backoff once on transient rate limit / busy before trying fallback
                if status in (429, 503) and attempt == 0:
                    import time
                    time.sleep(1.5)
                    continue
                break

    raise GeminiServiceError(last_message, status_code=last_status)


async def generate_content(
    contents: Any,
    *,
    system_instruction: Optional[str] = None,
    temperature: float = 0.2,
    max_output_tokens: int = 1024,
    response_mime_type: Optional[str] = None,
) -> Tuple[str, str]:
    """Async wrapper running Gemini calls off the FastAPI event loop."""
    return await asyncio.to_thread(
        generate_content_sync,
        contents,
        system_instruction=system_instruction,
        temperature=temperature,
        max_output_tokens=max_output_tokens,
        response_mime_type=response_mime_type,
    )


def extract_json_payload(raw_text: str) -> Any:
    """Safely extract a JSON object or array from model output."""
    cleaned = raw_text.strip()
    if cleaned.startswith("```json"):
        cleaned = cleaned[7:]
    elif cleaned.startswith("```"):
        cleaned = cleaned[3:]
    if cleaned.endswith("```"):
        cleaned = cleaned[:-3]
    cleaned = cleaned.strip()

    try:
        return json.loads(cleaned)
    except json.JSONDecodeError:
        pass

    match = re.search(r"(\{.*\}|\[.*\])", cleaned, re.DOTALL)
    if match:
        try:
            return json.loads(match.group(1))
        except json.JSONDecodeError as exc:
            raise GeminiServiceError(f"AI returned malformed JSON: {exc}", status_code=502) from exc

    raise GeminiServiceError("AI response did not contain valid JSON.", status_code=502)


def _open_validated_image(raw_bytes: bytes, source_label: str) -> Image.Image:
    if not raw_bytes:
        raise HTTPException(status_code=400, detail=f"Empty image data from {source_label}")
    if len(raw_bytes) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=400, detail="Image exceeds maximum allowed size (15 MB)")
    try:
        img = Image.open(io.BytesIO(raw_bytes))
        return img.convert("RGB")
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"Invalid or unsupported image format from {source_label}") from exc


def decode_base64_image(image_base64: str) -> Image.Image:
    data_str = image_base64.strip()
    if "," in data_str and data_str.startswith("data:"):
        data_str = data_str.split(",", 1)[1]
    try:
        raw = base64.b64decode(data_str, validate=True)
    except Exception as exc:
        raise HTTPException(status_code=400, detail="Invalid base64 image payload") from exc
    return _open_validated_image(raw, "uploaded base64 image")


async def fetch_image(url: str) -> Image.Image:
    """Load an image from local backend /uploads/, local path, or HTTP(S) URL."""
    if not url or not url.strip():
        raise HTTPException(status_code=400, detail="Image URL is required")

    normalized_url = url.replace("10.0.2.2", "127.0.0.1").replace("localhost", "127.0.0.1").strip()

    # 1. Local backend /uploads/ shortcut
    if "/uploads/" in normalized_url:
        filename = normalized_url.split("/uploads/")[-1].split("?")[0]
        local_path = os.path.abspath(
            os.path.join(os.path.dirname(__file__), "..", "backend", "uploads", filename)
        )
        if os.path.exists(local_path) and os.path.isfile(local_path):
            with open(local_path, "rb") as f:
                return _open_validated_image(f.read(), filename)

    # 2. Direct local filesystem path (only if it exists)
    if os.path.exists(normalized_url) and os.path.isfile(normalized_url):
        with open(normalized_url, "rb") as f:
            return _open_validated_image(f.read(), os.path.basename(normalized_url))

    # 3. Remote HTTP / HTTPS fetch
    if normalized_url.startswith("http://") or normalized_url.startswith("https://"):
        async with httpx.AsyncClient(timeout=20.0, follow_redirects=True) as client:
            try:
                response = await client.get(normalized_url)
            except Exception as exc:
                raise HTTPException(status_code=400, detail=f"Failed to fetch image URL: {exc}") from exc

            if response.status_code != 200:
                raise HTTPException(
                    status_code=400,
                    detail=f"Failed to fetch image (HTTP {response.status_code})",
                )
            return _open_validated_image(response.content, "image URL")

    raise HTTPException(status_code=400, detail="Invalid image URL or file path")
