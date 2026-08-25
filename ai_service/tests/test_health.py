"""
Phase 1 — FastAPI health and router stub tests using pytest.
"""
import pytest
from fastapi.testclient import TestClient
import sys
import os

# Add parent dir to path so 'main' module is importable
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from main import app

client = TestClient(app)


def test_health_returns_ok():
    response = client.get("/health")
    assert response.status_code == 200
    data = response.json()
    assert data["success"] is True
    assert data["status"] == "ok"
    assert data["service"] == "sgms-ai-service"


def test_health_has_anpr_flag():
    response = client.get("/health")
    assert "anpr_enabled" in response.json()


def test_classify_stub_returns_200():
    response = client.post("/ai/classify", json={"description": "overflowing bin"})
    assert response.status_code == 200
    assert response.json()["success"] is True








def test_anpr_returns_403_when_disabled():
    # Default: ANPR_ENABLED=false
    os.environ["ANPR_ENABLED"] = "false"
    response = client.post("/ai/anpr", json={"image_url": "http://example.com/plate.jpg"})
    assert response.status_code == 403


def test_cctv_stub_returns_200():
    response = client.post("/ai/cctv-detect", json={"demo_mode": True})
    assert response.status_code == 200
