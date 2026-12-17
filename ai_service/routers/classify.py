"""
POST /ai/classify and POST /ai/analyze-garbage
Gemini Vision garbage image analysis & classification.
"""
from typing import List, Optional

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

from gemini_client import (
    GeminiServiceError,
    decode_base64_image,
    extract_json_payload,
    fetch_image,
    generate_content,
)

router = APIRouter()

VALID_CATEGORIES = ("General Waste", "Recyclables", "Hazardous", "Organic", "Other")
VALID_SEVERITIES = ("Low", "Medium", "High", "Unclear")

GARBAGE_ANALYSIS_SYSTEM_INSTRUCTION = (
    "You are an AI civic sanitation analyst for JANSwachh. "
    "Analyze uploaded photographs to identify visible garbage/waste, map it to an appropriate category, "
    "assess cleanliness and severity, and suggest practical disposal or municipal cleaning actions. "
    "If the image is too blurry, dark, obstructed, or does not clearly show waste, set unclear=true and "
    "do NOT invent fake classifications. Return ONLY valid JSON."
)


class ClassifyRequest(BaseModel):
    image_url: Optional[str] = None
    image_base64: Optional[str] = None
    description: Optional[str] = None
    category_hint: Optional[str] = None


class ClassifyResponse(BaseModel):
    success: bool
    waste_identified: bool
    garbage_type: str
    category: str
    cleanliness_assessment: str
    severity: str
    suggested_action: str
    confidence: float
    unclear: bool
    priority_score: float
    tags: List[str]
    model_used: str
    note: str


async def _analyze_garbage_impl(payload: ClassifyRequest) -> ClassifyResponse:
    desc_note = (payload.description or "").strip()
    hint_note = (payload.category_hint or "").strip()

    if not payload.image_base64 and not payload.image_url and not desc_note:
        raise HTTPException(
            status_code=400,
            detail="Please provide an image (image_url or image_base64) or a waste description.",
        )

    img = None
    if payload.image_base64:
        img = decode_base64_image(payload.image_base64)
    elif payload.image_url:
        img = await fetch_image(payload.image_url)

    contents: list = []

    prompt = f"""
Analyze this image for municipal waste management.
Optional citizen note: {desc_note or 'None'}
Optional category hint: {hint_note or 'None'}

Return ONLY a JSON object with this exact schema:
{{
  "waste_identified": true,
  "unclear": false,
  "garbage_type": "Short specific waste description (e.g., Overflowing mixed household plastic and food waste)",
  "category": "General Waste",
  "cleanliness_assessment": "1-2 sentence assessment of the site cleanliness",
  "severity": "Medium",
  "suggested_action": "Practical disposal or municipal cleaning recommendation",
  "confidence": 0.88,
  "tags": ["plastic", "overflow", "street-litter"]
}}

Rules:
- category MUST be one of: "General Waste", "Recyclables", "Hazardous", "Organic", "Other".
- severity MUST be one of: "Low", "Medium", "High", "Unclear".
- If image is blurry, dark, ambiguous, or shows no clear waste, set unclear=true, waste_identified=false, severity="Unclear", category="Other", confidence<=0.45, and explain clearly without guessing.
- confidence must be a float between 0.0 and 1.0.
"""

    try:
        contents = [prompt, img] if img is not None else [prompt]
        raw_text, used_model = await generate_content(
            contents,
            system_instruction=GARBAGE_ANALYSIS_SYSTEM_INSTRUCTION,
            temperature=0.15,
            max_output_tokens=600,
            response_mime_type="application/json",
        )
        data = extract_json_payload(raw_text)
        if not isinstance(data, dict):
            raise GeminiServiceError("Garbage analysis returned invalid format.", status_code=502)
    except GeminiServiceError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.message) from exc

    unclear = bool(data.get("unclear", False))
    waste_identified = bool(data.get("waste_identified", not unclear))

    try:
        confidence = round(max(0.0, min(1.0, float(data.get("confidence", 0.5)))), 3)
    except (TypeError, ValueError):
        confidence = 0.5

    raw_cat = str(data.get("category") or "Other").strip()
    category = raw_cat if raw_cat in VALID_CATEGORIES else "Other"

    raw_sev = str(data.get("severity") or ("Unclear" if unclear else "Medium")).strip()
    severity = raw_sev if raw_sev in VALID_SEVERITIES else ("Unclear" if unclear else "Medium")

    if unclear:
        severity = "Unclear"
        confidence = min(confidence, 0.45)

    priority_map = {"High": 0.9, "Medium": 0.6, "Low": 0.3, "Unclear": 0.2}
    priority_score = priority_map.get(severity, 0.5)

    garbage_type = str(
        data.get("garbage_type")
        or ("Unclear image — unable to reliably identify waste" if unclear else "Mixed Municipal Waste")
    ).strip()
    cleanliness_assessment = str(
        data.get("cleanliness_assessment")
        or ("Image is too unclear for an accurate cleanliness assessment." if unclear else "Area requires sanitation attention.")
    ).strip()
    suggested_action = str(
        data.get("suggested_action")
        or ("Please retake a clearer, well-lit photo showing the waste site." if unclear else "Dispatch sanitation crew for collection and segregation.")
    ).strip()

    raw_tags = data.get("tags")
    tags = [str(t).strip() for t in raw_tags[:5] if str(t).strip()] if isinstance(raw_tags, list) else []

    return ClassifyResponse(
        success=True,
        waste_identified=waste_identified,
        garbage_type=garbage_type,
        category=category,
        cleanliness_assessment=cleanliness_assessment,
        severity=severity,
        suggested_action=suggested_action,
        confidence=confidence,
        unclear=unclear,
        priority_score=priority_score,
        tags=tags,
        model_used=used_model,
        note=cleanliness_assessment,
    )


@router.post("/classify", response_model=ClassifyResponse)
async def classify_complaint(payload: ClassifyRequest):
    return await _analyze_garbage_impl(payload)


@router.post("/analyze-garbage", response_model=ClassifyResponse)
async def analyze_garbage(payload: ClassifyRequest):
    return await _analyze_garbage_impl(payload)
