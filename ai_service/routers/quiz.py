from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
import os
import asyncio
import json
import google.generativeai as genai

router = APIRouter()

class QuizResponse(BaseModel):
    success: bool
    questions: list
    error: str = None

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

def _generate_quiz_content(system_prompt: str):
    last_error = None
    for model_name in MODEL_CANDIDATES:
        try:
            model = genai.GenerativeModel(model_name)
            response = model.generate_content(system_prompt)
            if response and response.text:
                return response.text
        except Exception as e:
            last_error = e
    raise Exception(f"All Gemini models failed. Last error: {str(last_error)}")

@router.get("/quiz", response_model=QuizResponse)
async def generate_quiz():
    if not GEMINI_API_KEY:
        raise HTTPException(status_code=500, detail="GEMINI_API_KEY is missing in ai_service/.env")
    
    try:
        system_prompt = '''
        Generate 5 multiple-choice questions about smart city garbage management, environment preservation, and waste segregation.
        Return ONLY a valid JSON array. Each element should have this exact structure:
        {
          "question": "The question text",
          "options": ["A", "B", "C", "D"],
          "correct_index": 0,
          "explanation": "Short explanation of why this is correct."
        }
        Do not wrap in markdown or add extra text. Return raw JSON array only.
        '''
        
        reply_text = await asyncio.to_thread(_generate_quiz_content, system_prompt)
        reply_text = reply_text.strip()
        
        if reply_text.startswith("```json"):
            reply_text = reply_text[7:]
        if reply_text.startswith("```"):
            reply_text = reply_text[3:]
        if reply_text.endswith("```"):
            reply_text = reply_text[:-3]
            
        questions_data = json.loads(reply_text.strip())
        
        return QuizResponse(
            success=True,
            questions=questions_data
        )
    except Exception as e:
        print(f"Error generating quiz: {str(e)}")
        raise HTTPException(status_code=500, detail=f"Failed to generate quiz: {str(e)}")
