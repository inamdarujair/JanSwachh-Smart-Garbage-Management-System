"""
POST /ai/gvp-recommend
Phase 6 — DBSCAN clustering on complaint coordinates → suggested GVP locations.
"""
from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()


class GVPRecommendRequest(BaseModel):
    complaints: List[dict]  # [{lat, lng, count}]
    radius_meters: Optional[float] = 500.0
    min_complaints: Optional[int] = 3


class GVPRecommendResponse(BaseModel):
    success: bool
    recommendations: List[dict]
    note: str


@router.post("/gvp-recommend", response_model=GVPRecommendResponse)
async def recommend_gvps(payload: GVPRecommendRequest):
    """
    Phase 6 stub — returns empty recommendations.
    Will be replaced with DBSCAN spatial clustering in Phase 6.
    """
    return GVPRecommendResponse(
        success=True,
        recommendations=[],
        note="STUB — GVP recommendation not implemented yet (Phase 6)",
    )
