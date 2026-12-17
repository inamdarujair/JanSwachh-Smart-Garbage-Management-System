from routers.classify import router as classify_router
from routers.verify import router as verify_router
from routers.gvp_recommend import router as gvp_recommend_router
from routers.cctv import router as cctv_router
from routers.anpr import router as anpr_router
from routers.chatbot import router as chatbot_router
from routers.quiz import router as quiz_router

__all__ = [
    "classify_router",
    "verify_router",
    "gvp_recommend_router",
    "cctv_router",
    "anpr_router",
    "chatbot_router",
    "quiz_router",
]
