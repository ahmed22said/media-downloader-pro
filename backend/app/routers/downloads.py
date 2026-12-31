from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..deps import get_current_user, get_db
from ..models import DownloadHistory, DownloadTask, MediaMetadata, User
from ..platforms import detect_platform, looks_like_direct_media
from ..schemas import (
    HistoryCreate, HistoryResponse, TaskCreate, TaskResponse, TaskUpdate,
)
from ..ssrf import SSRFError, parse_and_check_basic

router = APIRouter(tags=["downloads"])


def _own_task(db: Session, user: User, task_id: str) -> DownloadTask:
    task = db.get(DownloadTask, task_id)
    if task is None or task.user_id != user.id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Task not found")
    return task


@router.post("/download-tasks", response_model=TaskResponse, status_code=status.HTTP_201_CREATED)
def create_task(body: TaskCreate, request: Request, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    url = body.url.strip()
    try:
        parse_and_check_basic(url)  # no fetch here; probe happens in /analyze
    except SSRFError as exc:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, str(exc))
    platform = detect_platform(url)
    if platform is not None:
        # Honest refusal: no extraction from platforms; official export only.
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            f"{platform['name']} downloads are not extracted by this service. {platform['guidance']}",
        )
    if not looks_like_direct_media(url):
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            "Only direct media URLs can be queued. Run POST /analyze first to check a URL.",
        )
    task = DownloadTask(user_id=user.id, source_url=url, platform="direct", status="queued", title=body.title)
    db.add(task)
    db.flush()
    db.add(MediaMetadata(task_id=task.id, source_url=url, platform="direct"))
    db.commit()
    db.refresh(task)
    request.app.state.queue.enqueue(task.id)
    return task


@router.get("/download-tasks", response_model=list[TaskResponse])
def list_tasks(user: User = Depends(get_current_user), db: Session = Depends(get_db),
               limit: int = Query(50, ge=1, le=200), offset: int = Query(0, ge=0)):
    return db.scalars(
        select(DownloadTask).where(DownloadTask.user_id == user.id)
        .order_by(DownloadTask.created_at.desc()).limit(limit).offset(offset)
    ).all()


@router.get("/download-tasks/{task_id}", response_model=TaskResponse)
def get_task(task_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return _own_task(db, user, task_id)


@router.patch("/download-tasks/{task_id}", response_model=TaskResponse)
def update_task(task_id: str, body: TaskUpdate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    task = _own_task(db, user, task_id)
    for field, value in body.model_dump(exclude_unset=True).items():
        if value is not None:
            setattr(task, field, value)
    if task.status in ("completed", "failed", "canceled"):
        db.add(DownloadHistory(
            user_id=user.id, task_id=task.id, source_url=task.source_url,
            platform=task.platform, title=task.title,
            file_size_bytes=task.content_length, status=task.status,
        ))
    db.commit()
    db.refresh(task)
    return task


@router.delete("/download-tasks/{task_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_task(task_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    db.delete(_own_task(db, user, task_id))
    db.commit()


@router.get("/download-history", response_model=list[HistoryResponse])
def list_history(user: User = Depends(get_current_user), db: Session = Depends(get_db),
                 limit: int = Query(50, ge=1, le=200), offset: int = Query(0, ge=0)):
    return db.scalars(
        select(DownloadHistory).where(DownloadHistory.user_id == user.id)
        .order_by(DownloadHistory.created_at.desc()).limit(limit).offset(offset)
    ).all()


@router.post("/download-history", response_model=HistoryResponse, status_code=status.HTTP_201_CREATED)
def create_history(body: HistoryCreate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    row = DownloadHistory(user_id=user.id, **body.model_dump())
    db.add(row)
    db.commit()
    db.refresh(row)
    return row


@router.delete("/download-history/{history_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_history(history_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    row = db.get(DownloadHistory, history_id)
    if row is None or row.user_id != user.id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "History entry not found")
    db.delete(row)
    db.commit()
