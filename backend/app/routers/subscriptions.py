"""Google Play subscription verification.

Real path: when GOOGLE_PLAY_SERVICE_ACCOUNT_JSON (path to service-account
key with Android Publisher access) and GOOGLE_PLAY_PACKAGE_NAME are set,
calls the Google Play Developer API:
  GET https://androidpublisher.googleapis.com/androidpublisher/v3/
      applications/{package}/purchases/subscriptionsv2/tokens/{token}
using an OAuth2 access token minted from the service account (google-auth).

When not configured: returns 501 with a clear message. It NEVER returns a
fake "active" subscription.
"""
import datetime as dt
import json

import httpx
from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..deps import get_current_user, get_db
from ..models import Subscription, SubscriptionTransaction, User
from ..schemas import SubscriptionResponse, SubscriptionVerifyRequest

router = APIRouter(prefix="/subscriptions", tags=["subscriptions"])

_PLAY_SCOPE = "https://www.googleapis.com/auth/androidpublisher"


def _verify_with_google(settings, purchase_token: str) -> dict:
    from google.auth.transport.requests import Request as GoogleRequest
    from google.oauth2 import service_account

    credentials = service_account.Credentials.from_service_account_file(
        settings.google_play_service_account_json, scopes=[_PLAY_SCOPE]
    )
    credentials.refresh(GoogleRequest())
    url = (
        "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/"
        f"{settings.google_play_package_name}/purchases/subscriptionsv2/tokens/{purchase_token}"
    )
    resp = httpx.get(url, headers={"Authorization": f"Bearer {credentials.token}"}, timeout=10)
    if resp.status_code == 404:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Purchase token not found by Google Play")
    if resp.status_code != 200:
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, f"Google Play API error ({resp.status_code})")
    return resp.json()


@router.post("/verify", response_model=SubscriptionResponse)
def verify(body: SubscriptionVerifyRequest, request: Request,
           user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    settings = request.app.state.settings
    if not settings.google_play_service_account_json or not settings.google_play_package_name:
        raise HTTPException(
            status.HTTP_501_NOT_IMPLEMENTED,
            "Subscription verification is not configured on this server. "
            "Set GOOGLE_PLAY_SERVICE_ACCOUNT_JSON and GOOGLE_PLAY_PACKAGE_NAME "
            "(see backend README). No subscription was granted.",
        )
    data = _verify_with_google(settings, body.purchase_token)

    # subscriptionsv2 response mapping (see Play Developer API docs).
    state = data.get("subscriptionState", "")
    status_value = {
        "SUBSCRIPTION_STATE_ACTIVE": "active",
        "SUBSCRIPTION_STATE_CANCELED": "canceled",
        "SUBSCRIPTION_STATE_EXPIRED": "expired",
        "SUBSCRIPTION_STATE_IN_GRACE_PERIOD": "active",
        "SUBSCRIPTION_STATE_ON_HOLD": "on_hold",
        "SUBSCRIPTION_STATE_PAUSED": "paused",
    }.get(state, "unknown")

    expiry = None
    auto_renewing = None
    line_items = data.get("lineItems") or []
    if line_items:
        raw_expiry = line_items[0].get("expiryTime")
        if raw_expiry:
            expiry = dt.datetime.fromisoformat(raw_expiry.replace("Z", "+00:00"))
        auto_renewing = (line_items[0].get("autoRenewingPlan") or {}).get("autoRenewEnabled")

    sub = db.scalar(select(Subscription).where(
        Subscription.user_id == user.id,
        Subscription.purchase_token == body.purchase_token,
    ))
    if sub is None:
        sub = Subscription(user_id=user.id, product_id=body.product_id, purchase_token=body.purchase_token)
        db.add(sub)
        db.flush()
    sub.product_id = body.product_id
    sub.status = status_value
    sub.expiry_time = expiry
    sub.auto_renewing = auto_renewing
    db.add(SubscriptionTransaction(
        user_id=user.id, subscription_id=sub.id, product_id=body.product_id,
        order_id=data.get("latestOrderId"), raw_response=json.dumps(data)[:10000],
    ))
    db.commit()
    db.refresh(sub)
    return sub


@router.get("/me", response_model=list[SubscriptionResponse])
def my_subscriptions(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.scalars(
        select(Subscription).where(Subscription.user_id == user.id)
        .order_by(Subscription.created_at.desc())
    ).all()
