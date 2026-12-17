import os
import time
from contextlib import asynccontextmanager
from dotenv import load_dotenv
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from routers import classify, verify, gvp_recommend, cctv, anpr, chatbot, quiz
from gemini_client import get_api_key, get_primary_model

load_dotenv()

_start_time = time.time()


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan -- startup/shutdown hooks."""
    print("\n[START] SGMS FastAPI AI Service starting...")
    print(f"   ANPR enabled: {os.getenv('ANPR_ENABLED', 'false')}")
    yield
    print("\n[STOP] SGMS FastAPI AI Service shutting down...")


app = FastAPI(
    title="SGMS AI Service",
    description="Smart Garbage Management System — AI/CV Microservice",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS — Node backend and local dev only
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        os.getenv("NODE_BACKEND_URL", "http://127.0.0.1:5000"),
        "http://127.0.0.1:5000",
        "http://localhost:5000",
        "http://localhost:3000",
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Routers
app.include_router(classify.router, prefix="/ai", tags=["Classification"])
app.include_router(verify.router, prefix="/ai", tags=["Verification"])
app.include_router(gvp_recommend.router, prefix="/ai", tags=["GVP Recommendation"])
app.include_router(cctv.router, prefix="/ai", tags=["CCTV"])
app.include_router(anpr.router, prefix="/ai", tags=["ANPR"])
app.include_router(chatbot.router, prefix="/ai", tags=["Chatbot"])
app.include_router(quiz.router, prefix="/ai", tags=["Quiz"])


@app.get("/health", tags=["Health"])
async def health_check():
    """Service health check — returns status, version, uptime."""
    return {
        "success": True,
        "status": "ok",
        "service": "sgms-ai-service",
        "version": "1.0.0",
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "uptime": int(time.time() - _start_time),
        "anpr_enabled": os.getenv("ANPR_ENABLED", "false").lower() == "true",
        "gemini_configured": bool(get_api_key()),
        "gemini_model": get_primary_model(),
        "models_loaded": bool(get_api_key()),
    }


if __name__ == "__main__":
    import uvicorn
    port = int(os.getenv("PORT", 8000))
    uvicorn.run("main:app", host="0.0.0.0", port=port, reload=True)
