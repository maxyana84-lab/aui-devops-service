"""AUI DevOps demo service: a small REST API used for the CI/CD assignment.

Endpoints:
  GET    /              - service info (version, pod name)
  GET    /health        - liveness probe
  GET    /ready         - readiness probe
  GET    /metrics       - Prometheus metrics
  GET    /items         - list items
  POST   /items         - create item
  GET    /items/{id}    - get item
  DELETE /items/{id}    - delete item
  GET    /files         - list files injected into the pod (Jenkins pipeline C)
  GET    /files/{name}  - read an injected file
"""

import os
import socket
import threading
import time
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pydantic import BaseModel, Field

APP_VERSION = os.getenv("APP_VERSION", "dev")
INJECTED_DIR = Path(os.getenv("INJECTED_DIR", "/app/injected"))

app = FastAPI(title="AUI DevOps Service", version=APP_VERSION)

REQUESTS = Counter(
    "http_requests_total", "Total HTTP requests", ["method", "path", "status"]
)
LATENCY = Histogram(
    "http_request_duration_seconds", "HTTP request latency", ["method", "path"]
)


class ItemIn(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    description: str = Field(default="", max_length=500)


class Item(ItemIn):
    id: int


_items: dict[int, Item] = {}
_next_id = 1
_lock = threading.Lock()


@app.middleware("http")
async def metrics_middleware(request: Request, call_next):
    start = time.perf_counter()
    response = await call_next(request)
    route = request.scope.get("route")
    path = route.path if route else "unmatched"
    LATENCY.labels(request.method, path).observe(time.perf_counter() - start)
    REQUESTS.labels(request.method, path, str(response.status_code)).inc()
    return response


@app.get("/")
def root():
    return {"service": "aui-devops-service", "version": APP_VERSION, "pod": socket.gethostname()}


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/ready")
def ready():
    return {"status": "ready"}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/items")
def list_items() -> list[Item]:
    return list(_items.values())


@app.post("/items", status_code=201)
def create_item(item: ItemIn) -> Item:
    global _next_id
    with _lock:
        new = Item(id=_next_id, **item.model_dump())
        _items[new.id] = new
        _next_id += 1
    return new


@app.get("/items/{item_id}")
def get_item(item_id: int) -> Item:
    if item_id not in _items:
        raise HTTPException(status_code=404, detail="Item not found")
    return _items[item_id]


@app.delete("/items/{item_id}", status_code=204)
def delete_item(item_id: int):
    if _items.pop(item_id, None) is None:
        raise HTTPException(status_code=404, detail="Item not found")
    return Response(status_code=204)


@app.get("/files")
def list_files():
    if not INJECTED_DIR.is_dir():
        return {"dir": str(INJECTED_DIR), "files": []}
    files = sorted(p.name for p in INJECTED_DIR.iterdir() if p.is_file() and not p.name.startswith("."))
    return {"dir": str(INJECTED_DIR), "files": files}


@app.get("/files/{name}")
def read_file(name: str):
    # Only plain file names: no path traversal outside INJECTED_DIR.
    if "/" in name or name.startswith("."):
        raise HTTPException(status_code=400, detail="Invalid file name")
    path = INJECTED_DIR / name
    if not path.is_file():
        raise HTTPException(status_code=404, detail="File not found")
    return {"name": name, "content": path.read_text(errors="replace")[:100_000]}
