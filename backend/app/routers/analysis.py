from fastapi import APIRouter, Depends, HTTPException, Request, status

from ..analysis import analyze_url
from ..deps import get_current_user
from ..models import User
from ..schemas import AnalyzeRequest, AnalyzeResponse
from ..ssrf import SSRFError

router = APIRouter(tags=["analysis"])


@router.post("/analyze", response_model=AnalyzeResponse)
def analyze(body: AnalyzeRequest, request: Request, user: User = Depends(get_current_user)):
    settings = request.app.state.settings
    try:
        return analyze_url(body.url, settings.analysis_timeout_seconds, settings.analysis_max_content_length_bytes)
    except SSRFError as exc:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, str(exc))
