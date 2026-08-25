"""
POST /ai/cctv-detect
Phase 9 (DEMO mode) — YOLOv8 on uploaded video frames for illegal-dumping detection.
"""
from fastapi import APIRouter
from pydantic import BaseModel
from typing import Optional

router = APIRouter()


class CCTVDetectRequest(BaseModel):
    image_url: Optional[str] = None
    camera_id: Optional[str] = "DEMO"
    demo_mode: bool = True


class CCTVDetectResponse(BaseModel):
    success: bool
    dumping_detected: bool
    confidence: float
    snapshot_url: Optional[str]
    note: str


@router.post("/cctv-detect", response_model=CCTVDetectResponse)
async def cctv_detect(payload: CCTVDetectRequest):
    """
    Phase 9 stub — returns no detection.
    DEMO mode only — will use YOLOv8 in Phase 9.
    """
    return CCTVDetectResponse(
        success=True,
        dumping_detected=False,
        confidence=0.0,
        snapshot_url=None,
        note="STUB — CCTV detection not implemented yet (Phase 9, DEMO mode)",
    )
