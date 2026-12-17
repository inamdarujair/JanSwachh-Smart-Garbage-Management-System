"""
Comprehensive pytest suite for JANSwachh Python AI Service:
- Invalid input handling (400)
- Rate-limit / network failure handling (429 / 503)
- Real Google Gemini API calls for Chatbot, Quiz, Garbage Analysis, and Before/After Verification
"""
import base64
import io
import os
import sys
from unittest.mock import patch

import pytest
from fastapi.testclient import TestClient
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from gemini_client import GeminiServiceError
from main import app

client = TestClient(app)


def _make_sample_image_b64(cluttered: bool = True) -> str:
    img = Image.new("RGB", (320, 240), color=(190, 190, 185))
    draw = ImageDraw.Draw(img)
    # Draw street/curb background
    draw.rectangle([0, 140, 320, 240], fill=(120, 120, 120))
    if cluttered:
        # Draw scattered garbage bags/bottles/litter
        draw.ellipse([50, 150, 120, 210], fill=(30, 30, 30))
        draw.ellipse([110, 160, 175, 220], fill=(40, 70, 35))
        draw.rectangle([185, 165, 235, 205], fill=(210, 50, 40))
        draw.rectangle([80, 190, 140, 225], fill=(230, 230, 220))
    buf = io.BytesIO()
    img.save(buf, format="JPEG")
    return base64.b64encode(buf.getvalue()).decode("ascii")


def test_invalid_inputs_return_400():
    # Empty chatbot message
    res_chat = client.post("/ai/chatbot", json={"message": "   "})
    assert res_chat.status_code == 400

    # Missing image and description for classify
    res_cls = client.post("/ai/classify", json={})
    assert res_cls.status_code == 400

    # Invalid verify URL
    res_ver = client.post("/ai/verify", json={"before_url": "not-a-valid-path", "after_url": "also-bad"})
    assert res_ver.status_code == 400

    # Mismatched quiz answers count
    res_eval = client.post(
        "/ai/quiz/evaluate",
        json={
            "questions": [
                {
                    "id": 1,
                    "question": "Q1",
                    "options": ["A", "B", "C", "D"],
                    "correct_index": 0,
                    "explanation": "Exp",
                    "difficulty": "easy",
                }
            ],
            "answers": [0, 1],
        },
    )
    assert res_eval.status_code == 400


def test_rate_limit_and_network_error_handling():
    with patch("routers.chatbot.generate_content", side_effect=GeminiServiceError("Rate limit hit", status_code=429)):
        res = client.post("/ai/chatbot", json={"message": "How do I segregate waste?"})
        assert res.status_code == 429

    with patch("routers.quiz.generate_content", side_effect=GeminiServiceError("Service unavailable", status_code=503)):
        res = client.get("/ai/quiz?difficulty=easy&count=3")
        assert res.status_code == 503


@pytest.mark.skipif(not os.getenv("GEMINI_API_KEY"), reason="GEMINI_API_KEY not configured")
def test_live_chatbot_with_history():
    res = client.post(
        "/ai/chatbot",
        json={
            "message": "What bin should plastic bottles go into?",
            "history": [
                {"role": "user", "content": "Hi, I live in Thane."},
                {"role": "assistant", "content": "Hello! How can I help you with JANSwachh?"},
            ],
        },
    )
    assert res.status_code == 200
    data = res.json()
    assert data["success"] is True
    assert len(data["reply"]) > 15
    assert data["model_used"]


@pytest.mark.skipif(not os.getenv("GEMINI_API_KEY"), reason="GEMINI_API_KEY not configured")
def test_live_quiz_generate_and_evaluate():
    res = client.get("/ai/quiz?difficulty=easy&count=3")
    assert res.status_code == 200
    data = res.json()
    assert data["success"] is True
    assert data["difficulty"] == "easy"
    assert len(data["questions"]) == 3
    for q in data["questions"]:
        assert len(q["options"]) == 4
        assert 0 <= q["correct_index"] <= 3
        assert q["explanation"]

    # Evaluate submitted answers
    answers = [q["correct_index"] for q in data["questions"]]
    eval_res = client.post("/ai/quiz/evaluate", json={"questions": data["questions"], "answers": answers})
    assert eval_res.status_code == 200
    eval_data = eval_res.json()
    assert eval_data["correct_answers"] == 3
    assert eval_data["score_percentage"] == 100.0


@pytest.mark.skipif(not os.getenv("GEMINI_API_KEY"), reason="GEMINI_API_KEY not configured")
def test_live_garbage_analysis_and_unclear():
    b64_garbage = _make_sample_image_b64(cluttered=True)
    res = client.post(
        "/ai/analyze-garbage",
        json={"image_base64": b64_garbage, "description": "Trash bags dumped near sidewalk"},
    )
    assert res.status_code == 200
    data = res.json()
    assert data["success"] is True
    assert data["category"] in ("General Waste", "Recyclables", "Hazardous", "Organic", "Other")
    assert data["severity"] in ("Low", "Medium", "High", "Unclear")
    assert 0.0 <= data["confidence"] <= 1.0
    assert data["suggested_action"]

    # Unclear solid gray image
    blank = Image.new("RGB", (64, 64), color=(128, 128, 128))
    buf = io.BytesIO()
    blank.save(buf, format="JPEG")
    blank_b64 = base64.b64encode(buf.getvalue()).decode("ascii")
    res_unclear = client.post("/ai/analyze-garbage", json={"image_base64": blank_b64})
    assert res_unclear.status_code == 200
    assert res_unclear.json()["success"] is True


@pytest.mark.skipif(not os.getenv("GEMINI_API_KEY"), reason="GEMINI_API_KEY not configured")
def test_live_before_after_verification(tmp_path):
    before_path = tmp_path / "before.jpg"
    after_path = tmp_path / "after.jpg"

    before_bytes = base64.b64decode(_make_sample_image_b64(cluttered=True))
    after_bytes = base64.b64decode(_make_sample_image_b64(cluttered=False))
    before_path.write_bytes(before_bytes)
    after_path.write_bytes(after_bytes)

    res = client.post(
        "/ai/verify",
        json={
            "before_url": str(before_path),
            "after_url": str(after_path),
            "complaint_id": "test-complaint-1",
        },
    )
    assert res.status_code == 200
    data = res.json()
    assert data["success"] is True
    assert data["status"] in ("verified", "needs_review", "rejected", "uncertain")
    assert data["before_analysis"]
    assert data["after_analysis"]
    assert data["explanation"]
    assert 0.0 <= data["confidence"] <= 1.0
