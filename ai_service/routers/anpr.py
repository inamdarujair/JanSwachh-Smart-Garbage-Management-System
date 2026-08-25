"""
POST /ai/anpr
Phase 9 — PaddleOCR license plate recognition.
LEGALLY GATED: ANPR_ENABLED must be explicitly set to true by admin.
Off by default; UI shows legal notice.
"""
import os
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional

router = APIRouter()


class ANPRRequest(BaseModel):
    image_url: str
    camera_id: Optional[str] = "DEMO"


class ANPRResponse(BaseModel):
    success: bool
    plate_text: Optional[str]
    confidence: float
    note: str


@router.post("/anpr", response_model=ANPRResponse)
async def anpr_detect(payload: ANPRRequest):
    """
    Phase 9 stub — ANPR is gated behind ANPR_ENABLED env flag.
    Returns 403 if feature is disabled (default).
    Will use PaddleOCR in Phase 9.
    """
    anpr_enabled = os.getenv("ANPR_ENABLED", "false").lower() == "true"
    if not anpr_enabled:
        raise HTTPException(
            status_code=403,
            detail=(
                "ANPR is disabled by default. "
                "This feature requires local traffic-authority authorization. "
                "Set ANPR_ENABLED=true only in an authorized environment."
            ),
        )

    return ANPRResponse(
        success=True,
        plate_text=None,
        confidence=0.0,
        note="STUB — ANPR not implemented yet (Phase 9)",
    )
