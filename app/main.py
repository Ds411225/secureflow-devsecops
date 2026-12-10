"""SecureFlow demo API.

A deliberately small FastAPI service used as the workload that flows through
the DevSecOps pipeline (SAST, SCA, secrets, IaC, image scan, SBOM, signing,
policy-as-code and DAST).
"""

from __future__ import annotations

import os
import uuid
from contextlib import asynccontextmanager
from typing import Dict

from fastapi import FastAPI, HTTPException, Request
from pydantic import BaseModel, Field

APP_VERSION = os.getenv("APP_VERSION", "0.1.0")

SECURITY_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
    "Content-Security-Policy": "default-src 'none'; frame-ancestors 'none'",
    "Permissions-Policy": "geolocation=(), microphone=(), camera=()",
    "Cross-Origin-Resource-Policy": "same-origin",
    "Cache-Control": "no-store",
}


class ItemIn(BaseModel):
    name: str = Field(min_length=1, max_length=80, pattern=r"^[\w\s\-\.]+$")
    quantity: int = Field(ge=0, le=10_000)


class Item(ItemIn):
    id: str


_store: Dict[str, Item] = {}


@asynccontextmanager
async def lifespan(_: FastAPI):
    _store.clear()
    yield
    _store.clear()


app = FastAPI(
    title="SecureFlow API",
    version=APP_VERSION,
    lifespan=lifespan,
    docs_url=None if os.getenv("DISABLE_DOCS") == "1" else "/docs",
    redoc_url=None,
)


@app.middleware("http")
async def add_security_headers(request: Request, call_next):
    response = await call_next(request)
    for header, value in SECURITY_HEADERS.items():
        response.headers.setdefault(header, value)
    if "server" in response.headers:
        del response.headers["server"]
    return response


@app.get("/")
def root() -> dict:
    return {"service": "secureflow", "version": APP_VERSION}


@app.get("/healthz")
def healthz() -> dict:
    return {"status": "ok"}


@app.get("/readyz")
def readyz() -> dict:
    return {"status": "ready"}


@app.post("/items", status_code=201, response_model=Item)
def create_item(payload: ItemIn) -> Item:
    item = Item(id=str(uuid.uuid4()), **payload.model_dump())
    _store[item.id] = item
    return item


@app.get("/items/{item_id}", response_model=Item)
def get_item(item_id: str) -> Item:
    try:
        uuid.UUID(item_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="invalid id") from exc
    item = _store.get(item_id)
    if item is None:
        raise HTTPException(status_code=404, detail="not found")
    return item
