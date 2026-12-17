"""
AI-Powered Quiz Router:
- GET /ai/quiz
- POST /ai/quiz/generate
- POST /ai/quiz/evaluate
"""
from typing import Any, List, Literal, Optional

from fastapi import APIRouter, HTTPException, Query
from pydantic import BaseModel, Field

from gemini_client import GeminiServiceError, extract_json_payload, generate_content

router = APIRouter()

DifficultyLevel = Literal["easy", "medium", "hard"]

QUIZ_SYSTEM_INSTRUCTION = (
    "You are an environmental education and smart waste management quiz generator for JANSwachh. "
    "Generate accurate, clear, unambiguous multiple-choice questions. "
    "Every question must have exactly 4 distinct answer options, one integer correct_index (0-3), "
    "and a concise educational explanation. Return ONLY valid JSON."
)


class QuizQuestion(BaseModel):
    id: int
    question: str
    options: List[str]
    correct_index: int
    explanation: str
    difficulty: str


class QuizGenerateRequest(BaseModel):
    difficulty: DifficultyLevel = "medium"
    topic: Optional[str] = None
    count: int = Field(default=5, ge=3, le=10)


class QuizResponse(BaseModel):
    success: bool
    difficulty: str
    topic: str
    questions: List[QuizQuestion]
    model_used: str


class QuizEvaluateRequest(BaseModel):
    questions: List[QuizQuestion]
    answers: List[int]


class QuizQuestionResult(BaseModel):
    id: int
    question: str
    options: List[str]
    selected_index: int
    correct_index: int
    is_correct: bool
    explanation: str


class QuizEvaluateResponse(BaseModel):
    success: bool
    total_questions: int
    correct_answers: int
    score_percentage: float
    results: List[QuizQuestionResult]


def _validate_questions(raw_data: Any, difficulty: str, expected_count: int) -> List[QuizQuestion]:
    if isinstance(raw_data, dict) and isinstance(raw_data.get("questions"), list):
        items = raw_data["questions"]
    elif isinstance(raw_data, list):
        items = raw_data
    else:
        raise GeminiServiceError("Quiz generator returned invalid JSON structure.", status_code=502)

    validated: List[QuizQuestion] = []
    for idx, item in enumerate(items):
        if not isinstance(item, dict):
            continue
        q_text = str(item.get("question") or "").strip()
        options = item.get("options")
        explanation = str(item.get("explanation") or "").strip()
        correct_idx = item.get("correct_index")

        if not q_text or not isinstance(options, list) or len(options) != 4:
            continue
        clean_options = [str(opt).strip() for opt in options]
        if any(not o for o in clean_options):
            continue

        try:
            c_idx = int(correct_idx)
        except (TypeError, ValueError):
            continue
        if not (0 <= c_idx <= 3):
            continue

        if not explanation:
            explanation = f"The correct answer is '{clean_options[c_idx]}'."

        validated.append(
            QuizQuestion(
                id=len(validated) + 1,
                question=q_text,
                options=clean_options,
                correct_index=c_idx,
                explanation=explanation,
                difficulty=difficulty,
            )
        )
        if len(validated) >= expected_count:
            break

    if len(validated) < min(3, expected_count):
        raise GeminiServiceError("AI did not return enough valid quiz questions.", status_code=502)
    return validated


async def _generate_quiz_impl(difficulty: str, topic: Optional[str], count: int) -> QuizResponse:
    clean_topic = (topic or "").strip() or "waste segregation, recycling, urban cleanliness, and smart garbage management"
    prompt = f"""
Generate {count} multiple-choice questions at "{difficulty}" difficulty on: {clean_topic}.

Return ONLY a JSON array where each element has this exact schema:
{{
  "question": "Clear question text",
  "options": ["Option A", "Option B", "Option C", "Option D"],
  "correct_index": 0,
  "explanation": "Concise 1-sentence explanation"
}}

Rules:
- Exactly 4 options per question.
- correct_index must be 0, 1, 2, or 3.
- Difficulty guide: easy = basic everyday segregation/cleanliness; medium = municipal recycling/composting/hazardous disposal; hard = waste-to-energy, e-waste rules, leachate/GVP mitigation.
- Output raw JSON only.
"""
    try:
        raw_text, used_model = await generate_content(
            prompt,
            system_instruction=QUIZ_SYSTEM_INSTRUCTION,
            temperature=0.6,
            max_output_tokens=1600,
            response_mime_type="application/json",
        )
        parsed = extract_json_payload(raw_text)
        questions = _validate_questions(parsed, difficulty, count)
    except GeminiServiceError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.message) from exc

    return QuizResponse(
        success=True,
        difficulty=difficulty,
        topic=clean_topic,
        questions=questions,
        model_used=used_model,
    )


@router.get("/quiz", response_model=QuizResponse)
async def generate_quiz_get(
    difficulty: DifficultyLevel = Query(default="medium"),
    topic: Optional[str] = Query(default=None),
    count: int = Query(default=5, ge=3, le=10),
):
    return await _generate_quiz_impl(difficulty, topic, count)


@router.post("/quiz/generate", response_model=QuizResponse)
async def generate_quiz_post(payload: QuizGenerateRequest):
    return await _generate_quiz_impl(payload.difficulty, payload.topic, payload.count)


@router.post("/quiz/evaluate", response_model=QuizEvaluateResponse)
async def evaluate_quiz(payload: QuizEvaluateRequest):
    if not payload.questions:
        raise HTTPException(status_code=400, detail="Questions list cannot be empty.")
    if len(payload.answers) != len(payload.questions):
        raise HTTPException(
            status_code=400,
            detail="Number of submitted answers must match number of questions.",
        )

    results: List[QuizQuestionResult] = []
    correct_count = 0

    for q, selected in zip(payload.questions, payload.answers):
        if not (-1 <= selected <= 3):
            raise HTTPException(status_code=400, detail="Answer index must be between 0 and 3 (or -1 for unanswered).")
        is_correct = selected == q.correct_index
        if is_correct:
            correct_count += 1
        results.append(
            QuizQuestionResult(
                id=q.id,
                question=q.question,
                options=q.options,
                selected_index=selected,
                correct_index=q.correct_index,
                is_correct=is_correct,
                explanation=q.explanation,
            )
        )

    total = len(payload.questions)
    percentage = round((correct_count / total) * 100, 1) if total > 0 else 0.0

    return QuizEvaluateResponse(
        success=True,
        total_questions=total,
        correct_answers=correct_count,
        score_percentage=percentage,
        results=results,
    )
