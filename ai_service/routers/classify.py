"""
POST /ai/classify
Phase 6 — YOLOv8 + DistilBERT complaint image/text classification.
Returns category label and priority score.
"""
from fastapi import APIRouter
from pydantic import BaseModel, HttpUrl
from typing import Optional

router = APIRouter()


class ClassifyRequest(BaseModel):
    image_url: Optional[str] = None
    description: Optional[str] = None
    category_hint: Optional[str] = None


class ClassifyResponse(BaseModel):
    success: bool
    category: str
    priority_score: float
    tags: list[str]
    confidence: float
    note: str


@router.post("/classify", response_model=ClassifyResponse)
async def classify_complaint(payload: ClassifyRequest):
    """
    Phase 6 stub — returns mock classification.
    Will be replaced with YOLOv8 + DistilBERT in Phase 6.
    """
    return ClassifyResponse(
        success=True,
        category="garbage_overflow",
        priority_score=0.5,
        tags=["stub", "phase-6"],
        confidence=0.0,
        note="STUB — AI classification not implemented yet (Phase 6)",
    )
