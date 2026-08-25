import os
import io
import asyncio
import httpx
from PIL import Image
import google.generativeai as genai
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional, Any
import json
import re

router = APIRouter()

class VerifyRequest(BaseModel):
    before_url: str
    after_url: str
    complaint_id: Optional[str] = None

class VerifyResponse(BaseModel):
    success: bool
    cleaned: bool
    confidence_diff: float
    garbage_before: int = 0
    garbage_after: int = 0
    note: str

# Candidate Gemini models in order of priority
MODEL_CANDIDATES = [
    'gemini-flash-latest',
    'gemini-3.6-flash',
    'gemini-3.5-flash',
    'gemini-2.5-flash',
    'gemini-pro-latest',
]

GEMINI_API_KEY = os.getenv("GEMINI_API_KEY")
if GEMINI_API_KEY:
    genai.configure(api_key=GEMINI_API_KEY)

async def fetch_image(url: str) -> Image.Image:
    # Normalize localhost / emulator IPs
    normalized_url = url.replace("10.0.2.2", "127.0.0.1").replace("localhost", "127.0.0.1")

    # 1. Local filesystem check for /uploads/
    if "/uploads/" in normalized_url:
        filename = normalized_url.split("/uploads/")[-1]
        local_path = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "backend", "uploads", filename))
        if os.path.exists(local_path):
            try:
                img = Image.open(local_path)
                return img.convert("RGB")
            except Exception as e:
                print(f"[AI VERIFY] Failed to open local image at {local_path}: {e}")

    # 2. Local file path direct check
    if os.path.exists(normalized_url):
        try:
            img = Image.open(normalized_url)
            return img.convert("RGB")
        except Exception as e:
            print(f"[AI VERIFY] Failed to open direct path {normalized_url}: {e}")

    # 3. HTTP / HTTPS fetch
    if normalized_url.startswith("http://") or normalized_url.startswith("https://"):
        async with httpx.AsyncClient(timeout=20.0, follow_redirects=True) as client:
            try:
                response = await client.get(normalized_url)
                if response.status_code != 200:
                    raise Exception(f"HTTP GET returned status code {response.status_code}")
                content_type = response.headers.get("content-type", "")
                if "image" not in content_type and not normalized_url.endswith(('.jpg', '.jpeg', '.png', '.webp')):
                    print(f"[AI VERIFY] Warning: Content-Type '{content_type}' may not be image")
                
                img = Image.open(io.BytesIO(response.content))
                return img.convert("RGB")
            except Exception as e:
                print(f"[AI VERIFY] HTTP fetch error for {normalized_url}: {e}")
                raise HTTPException(status_code=400, detail=f"Failed to fetch image from {normalized_url}: {str(e)}")
    
    raise HTTPException(status_code=400, detail=f"Invalid image URL or file path: {url}")

def _generate_with_fallback(prompt: str, img_before: Image.Image, img_after: Image.Image):
    """Executes Gemini generate_content using candidate models in sequence."""
    last_error = None
    for model_name in MODEL_CANDIDATES:
        try:
            print(f"[AI VERIFY] Trying Gemini model: {model_name}")
            model = genai.GenerativeModel(model_name)
            response = model.generate_content([prompt, img_before, img_after])
            if response and response.text:
                print(f"[AI VERIFY] Successfully called model: {model_name}")
                return response.text, model_name
        except Exception as e:
            print(f"[AI VERIFY] Model {model_name} failed: {e}")
            last_error = e

    raise Exception(f"All Gemini models failed. Last error: {str(last_error)}")

@router.post("/verify", response_model=VerifyResponse)
async def verify_cleaning(payload: VerifyRequest):
    if not GEMINI_API_KEY:
        print("[AI VERIFY] Error: GEMINI_API_KEY is missing in ai_service/.env")
        raise HTTPException(status_code=500, detail="GEMINI_API_KEY is missing in ai_service/.env")

    print(f"[AI VERIFY] Request started for complaint: {payload.complaint_id or 'N/A'}")
    print(f"[AI VERIFY] Before image source: {payload.before_url}")
    print(f"[AI VERIFY] After image source: {payload.after_url}")

    try:
        img_before = await fetch_image(payload.before_url)
        img_after = await fetch_image(payload.after_url)

        prompt = """
You are a garbage-cleaning verification system.
Compare the BEFORE and AFTER images of the same garbage location.

Determine whether the garbage was substantially cleaned.

Return ONLY valid JSON with this exact schema:
{
  "cleaned": true,
  "confidence": 0.95,
  "garbage_before": 5,
  "garbage_after": 0,
  "remarks": "Garbage has been substantially reduced."
}

Rules:
- cleaned=true ONLY when substantial cleaning is visible.
- If images are blurry, unrelated, inaccessible, or insufficient, set cleaned=false.
- confidence must be a float between 0.0 and 1.0.
- Return raw JSON only, no markdown wrapping.
"""

        # Run model generation in thread pool to prevent blocking FastAPI event loop
        raw_text, used_model = await asyncio.to_thread(_generate_with_fallback, prompt, img_before, img_after)
        print(f"[AI VERIFY] AI model: {used_model}")
        print(f"[AI VERIFY] Gemini raw response: {raw_text}")

        # Clean JSON text
        clean_json_str = raw_text.strip()
        if "```json" in clean_json_str:
            clean_json_str = clean_json_str.split("```json")[1].split("```")[0].strip()
        elif "```" in clean_json_str:
            clean_json_str = clean_json_str.split("```")[1].split("```")[0].strip()

        # Extract JSON object substring if extra text is present
        json_match = re.search(r'\{.*\}', clean_json_str, re.DOTALL)
        if json_match:
            clean_json_str = json_match.group(0)

        result_data = json.loads(clean_json_str)

        cleaned = bool(result_data.get('cleaned', False))
        
        # Handle confidence parsing safely
        try:
            confidence = float(result_data.get('confidence', 0.85))
        except (ValueError, TypeError):
            confidence = 0.85

        # Handle garbage count parsing safely (can be int or string like "high")
        def _parse_count(val: Any, default: int) -> int:
            if isinstance(val, int):
                return val
            if isinstance(val, str):
                if val.isdigit():
                    return int(val)
                v_lower = val.lower()
                if 'high' in v_lower or 'many' in v_lower:
                    return 5
                if 'medium' in v_lower:
                    return 3
                if 'low' in v_lower or 'few' in v_lower:
                    return 1
                if 'zero' in v_lower or 'none' in v_lower or 'clean' in v_lower:
                    return 0
            return default

        g_before = _parse_count(result_data.get('garbage_before'), 5 if cleaned else 1)
        g_after = _parse_count(result_data.get('garbage_after'), 0 if cleaned else 5)
        remarks = str(result_data.get('remarks', 'Verified with AI.'))

        print(f"[AI VERIFY] Parsed result: cleaned={cleaned}, confidence={confidence}, remarks={remarks}")

        return VerifyResponse(
            success=True,
            cleaned=cleaned,
            confidence_diff=confidence,
            garbage_before=g_before,
            garbage_after=g_after,
            note=remarks,
        )
    except HTTPException:
        raise
    except Exception as e:
        print(f"[AI VERIFY] Error in AI verification: {str(e)}")
        raise HTTPException(status_code=500, detail=f"AI Verification failed: {str(e)}")
