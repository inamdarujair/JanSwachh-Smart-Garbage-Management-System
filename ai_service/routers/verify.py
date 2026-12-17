"""
POST /ai/verify — Gemini Vision Before/After Garbage Cleaning Verification.
"""
import re
from typing import Any, Optional

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

from gemini_client import (
    GeminiServiceError,
    extract_json_payload,
    fetch_image,
    generate_content,
)

router = APIRouter()


class VerifyRequest(BaseModel):
    before_url: str
    after_url: str
    complaint_id: Optional[str] = None


class VerifyResponse(BaseModel):
    success: bool
    # New structured verification fields
    cleaning_successful: bool
    estimated_reduction_percentage: Optional[int] = None
    confidence: float
    status: str  # "verified" | "needs_review" | "rejected" | "uncertain"
    images_comparable: bool
    needs_manual_review: bool
    before_analysis: str
    after_analysis: str
    explanation: str
    model_used: str
    # Backward-compatible legacy fields
    cleaned: bool
    confidence_diff: float
    garbage_before: int = 0
    garbage_after: int = 0
    note: str


VERIFY_SYSTEM_INSTRUCTION = (
    "You are an objective civic sanitation AI inspector for JANSwachh. "
    "Compare a BEFORE cleaning photo and an AFTER cleaning photo of a waste site. "
    "Account for differences in camera angle, distance, zoom, and lighting. "
    "Do NOT rely on pixel-to-pixel comparison and do NOT claim exact physical weights or dimensions. "
    "If the two photos show completely different locations, are severely blurry/dark, or cannot be reliably compared, "
    "set images_comparable to false, status to 'uncertain', cleaning_successful to false, and estimated_reduction_percentage to null. "
    "Return ONLY valid JSON."
)


def _clamp_int(val: Any, low: int, high: int, default: Optional[int]) -> Optional[int]:
    if val is None:
        return default
    try:
        num = int(round(float(val)))
        return max(low, min(high, num))
    except (TypeError, ValueError):
        return default


def _clamp_float(val: Any, low: float, high: float, default: float) -> float:
    try:
        num = float(val)
        return round(max(low, min(high, num)), 3)
    except (TypeError, ValueError):
        return default


@router.post("/verify", response_model=VerifyResponse)
async def verify_cleaning(payload: VerifyRequest):
    img_before = await fetch_image(payload.before_url)
    img_after = await fetch_image(payload.after_url)

    prompt = """
Analyze the BEFORE image (first) and AFTER image (second) of a waste-cleaning task.

Return ONLY a JSON object with this exact schema:
{
  "images_comparable": true,
  "cleaning_successful": true,
  "estimated_reduction_percentage": 85,
  "confidence": 0.90,
  "status": "verified",
  "before_analysis": "Short description of visible garbage before cleaning",
  "after_analysis": "Short description of visible garbage/site after cleaning",
  "explanation": "Concise 1-2 sentence explanation of the comparison",
  "garbage_before": 4,
  "garbage_after": 1
}

Rules:
- garbage_before and garbage_after are relative visual clutter scales from 0 (none) to 5 (heavy pile).
- estimated_reduction_percentage must be an integer 0-100 when images_comparable is true, or null when images_comparable is false.
- Account for different camera angles, distances, and lighting.
- If images are not comparable (different sites, too blurry, obstructed), set images_comparable=false, cleaning_successful=false, status="uncertain", estimated_reduction_percentage=null, confidence<=0.4.
- status must be one of: "verified", "needs_review", "rejected", "uncertain".
"""

    try:
        raw_text, used_model = await generate_content(
            [prompt, img_before, img_after],
            system_instruction=VERIFY_SYSTEM_INSTRUCTION,
            temperature=0.1,
            max_output_tokens=700,
            response_mime_type="application/json",
        )
        data = extract_json_payload(raw_text)
        if not isinstance(data, dict):
            raise GeminiServiceError("AI verification returned an unexpected format.", status_code=502)
    except GeminiServiceError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.message) from exc

    images_comparable = bool(data.get("images_comparable", True))
    confidence = _clamp_float(data.get("confidence"), 0.0, 1.0, 0.5)
    cleaning_successful = bool(data.get("cleaning_successful", False)) if images_comparable else False

    reduction: Optional[int]
    if not images_comparable:
        reduction = None
    else:
        reduction = _clamp_int(data.get("estimated_reduction_percentage"), 0, 100, None)
        if reduction is None and data.get("garbage_before") is not None and data.get("garbage_after") is not None:
            gb = _clamp_int(data.get("garbage_before"), 0, 5, 0) or 0
            ga = _clamp_int(data.get("garbage_after"), 0, 5, 0) or 0
            if gb > 0:
                reduction = max(0, min(100, round(((gb - ga) / gb) * 100)))

    raw_status = str(data.get("status", "")).strip().lower()
    if not images_comparable or raw_status == "uncertain":
        status = "uncertain"
        cleaning_successful = False
    elif confidence < 0.65 or raw_status == "needs_review":
        status = "needs_review"
    elif cleaning_successful:
        status = "verified"
    else:
        status = "rejected"

    needs_manual_review = (not images_comparable) or status in ("uncertain", "needs_review") or confidence < 0.65
    cleaned = bool(cleaning_successful and status == "verified")

    before_analysis = str(data.get("before_analysis") or "Before-cleaning state evaluated.").strip()
    after_analysis = str(data.get("after_analysis") or "After-cleaning state evaluated.").strip()
    explanation = str(data.get("explanation") or "Comparison completed by Gemini AI.").strip()

    g_before = _clamp_int(data.get("garbage_before"), 0, 5, 4 if cleaned else 2) or 0
    g_after = _clamp_int(data.get("garbage_after"), 0, 5, 0 if cleaned else 3) or 0

    return VerifyResponse(
        success=True,
        cleaning_successful=cleaning_successful,
        estimated_reduction_percentage=reduction,
        confidence=confidence,
        status=status,
        images_comparable=images_comparable,
        needs_manual_review=needs_manual_review,
        before_analysis=before_analysis,
        after_analysis=after_analysis,
        explanation=explanation,
        model_used=used_model,
        cleaned=cleaned,
        confidence_diff=confidence,
        garbage_before=g_before,
        garbage_after=g_after,
        note=explanation,
    )
