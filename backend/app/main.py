from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.router import api_router
from app.core.config import settings


app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description=(
        "API de gestion des repas.\n\n"
        "**Authentification** : `POST /api/v1/auth/login`, copier "
        "l'`access_token` de la réponse, puis le coller dans **Authorize** "
        "(sans le mot « Bearer »)."
    ),
)

# Front-ends de développement : l'app Web Admin (React) et un futur build
# web de l'app Flutter. À restreindre au domaine réel en production.
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:5173",
        "http://127.0.0.1:5173",
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(api_router)


@app.get("/health", tags=["Health"])
def health() -> dict[str, str]:
    return {"status": "ok", "env": settings.app_env}
