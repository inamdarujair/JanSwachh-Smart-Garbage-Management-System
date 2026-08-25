from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional
import os
import asyncio
import google.generativeai as genai

router = APIRouter()

class ChatbotRequest(BaseModel):
    message: str
    language: Optional[str] = "en"
    session_id: Optional[str] = None

class ChatbotResponse(BaseModel):
    success: bool
    reply: str
    detected_language: str
    note: str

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

def _generate_chatbot_response(prompt: str):
    last_error = None
    for model_name in MODEL_CANDIDATES:
        try:
            model = genai.GenerativeModel(model_name)
            response = model.generate_content(prompt)
            if response and response.text:
                return response.text
        except Exception as e:
            last_error = e
    raise Exception(f"All Gemini models failed. Last error: {str(last_error)}")

@router.post("/chatbot", response_model=ChatbotResponse)
async def chatbot_message(payload: ChatbotRequest):
    if not GEMINI_API_KEY:
        raise HTTPException(status_code=500, detail="GEMINI_API_KEY is missing in ai_service/.env")
    
    try:
        system_prompt = '''
        You are the Smart Garbage Management System (SGMS) AI Assistant. 
        Your goal is to help citizens report garbage, check complaint status, and learn about smart city initiatives.
        Keep your responses concise, helpful, and friendly.
        '''
        
        full_prompt = f"{system_prompt}\n\nUser: {payload.message}\nAI:"
        
        reply_text = await asyncio.to_thread(_generate_chatbot_response, full_prompt)
        
        return ChatbotResponse(
            success=True,
            reply=reply_text.strip(),
            detected_language=payload.language or "en",
            note="Verified with AI."
        )
    except Exception as e:
        print(f"Error in AI Chatbot: {str(e)}")
        raise HTTPException(status_code=500, detail=f"AI Chatbot failed: {str(e)}")
