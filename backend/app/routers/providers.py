import json

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..deps import get_db
from ..models import PlatformProvider
from ..platforms import PLATFORMS
from ..schemas import ProviderResponse

router = APIRouter(tags=["providers"])


@router.get("/platform-providers", response_model=list[ProviderResponse])
def list_providers(db: Session = Depends(get_db)):
    rows = db.scalars(select(PlatformProvider).where(PlatformProvider.is_enabled.is_(True))).all()
    if rows:
        return [
            ProviderResponse(key=r.key, name=r.name, domains=json.loads(r.domains_json or "[]"),
                             capability=r.capability, guidance=r.guidance)
            for r in rows
        ]
    return [ProviderResponse(**p) for p in PLATFORMS]  # fallback before seeding
