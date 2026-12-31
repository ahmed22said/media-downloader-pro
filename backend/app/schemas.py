import datetime as dt
import re

from pydantic import BaseModel, Field, field_validator

_EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


class RegisterRequest(BaseModel):
    email: str = Field(max_length=320)
    password: str = Field(min_length=8, max_length=128)
    display_name: str | None = Field(default=None, max_length=120)

    @field_validator("email")
    @classmethod
    def _email(cls, v: str) -> str:
        v = v.strip().lower()
        if not _EMAIL_RE.match(v):
            raise ValueError("Invalid email address")
        return v


class LoginRequest(BaseModel):
    email: str = Field(max_length=320)
    password: str = Field(min_length=1, max_length=128)

    @field_validator("email")
    @classmethod
    def _email(cls, v: str) -> str:
        return v.strip().lower()


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in_minutes: int


class UserResponse(BaseModel):
    id: str
    email: str
    display_name: str | None
    created_at: dt.datetime

    model_config = {"from_attributes": True}


class SettingsResponse(BaseModel):
    language: str
    theme: str
    download_quality: str
    wifi_only: bool
    notifications_enabled: bool

    model_config = {"from_attributes": True}


class SettingsUpdate(BaseModel):
    language: str | None = Field(default=None, pattern="^(ar|en)$")
    theme: str | None = Field(default=None, pattern="^(system|light|dark)$")
    download_quality: str | None = Field(default=None, max_length=20)
    wifi_only: bool | None = None
    notifications_enabled: bool | None = None


class AnalyzeRequest(BaseModel):
    url: str = Field(min_length=1, max_length=4096)


class AnalyzeResponse(BaseModel):
    url: str
    platform: str  # platform key, "direct", or "unknown"
    platform_name: str | None = None
    capability: str  # direct_download_available | official_export_only | unknown | blocked
    downloadable: bool
    guidance: str
    content_type: str | None = None
    content_length: int | None = None
    final_url: str | None = None


class TaskCreate(BaseModel):
    url: str = Field(min_length=1, max_length=4096)
    title: str | None = Field(default=None, max_length=500)


class TaskUpdate(BaseModel):
    status: str | None = Field(default=None, pattern="^(queued|ready|downloading|completed|failed|canceled)$")
    title: str | None = Field(default=None, max_length=500)
    error_message: str | None = Field(default=None, max_length=2000)


class TaskResponse(BaseModel):
    id: str
    source_url: str
    platform: str
    status: str
    title: str | None
    content_type: str | None
    content_length: int | None
    error_message: str | None
    created_at: dt.datetime
    updated_at: dt.datetime

    model_config = {"from_attributes": True}


class HistoryCreate(BaseModel):
    source_url: str = Field(min_length=1, max_length=4096)
    platform: str = Field(default="direct", max_length=50)
    title: str | None = Field(default=None, max_length=500)
    file_size_bytes: int | None = Field(default=None, ge=0)
    status: str = Field(default="completed", pattern="^(completed|failed|canceled)$")


class HistoryResponse(BaseModel):
    id: str
    task_id: str | None
    source_url: str
    platform: str
    title: str | None
    file_size_bytes: int | None
    status: str
    created_at: dt.datetime

    model_config = {"from_attributes": True}


class ProviderResponse(BaseModel):
    key: str
    name: str
    domains: list[str]
    capability: str
    guidance: str


class SubscriptionVerifyRequest(BaseModel):
    product_id: str = Field(min_length=1, max_length=200)
    purchase_token: str = Field(min_length=1, max_length=4096)


class SubscriptionResponse(BaseModel):
    id: str
    product_id: str
    status: str
    expiry_time: dt.datetime | None
    auto_renewing: bool | None

    model_config = {"from_attributes": True}
