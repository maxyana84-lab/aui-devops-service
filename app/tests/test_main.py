from fastapi.testclient import TestClient

from app import main

client = TestClient(main.app)


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_root_has_version_and_pod():
    body = client.get("/").json()
    assert "version" in body and "pod" in body


def test_items_crud():
    created = client.post("/items", json={"name": "apple"})
    assert created.status_code == 201
    item_id = created.json()["id"]
    assert client.get(f"/items/{item_id}").json()["name"] == "apple"
    assert client.delete(f"/items/{item_id}").status_code == 204
    assert client.get(f"/items/{item_id}").status_code == 404


def test_validation():
    assert client.post("/items", json={"name": ""}).status_code == 422


def test_metrics():
    client.get("/health")
    r = client.get("/metrics")
    assert r.status_code == 200
    assert "http_requests_total" in r.text


def test_injected_files(tmp_path, monkeypatch):
    (tmp_path / "hello.txt").write_text("hi from jenkins")
    monkeypatch.setattr(main, "INJECTED_DIR", tmp_path)
    assert client.get("/files").json()["files"] == ["hello.txt"]
    assert client.get("/files/hello.txt").json()["content"] == "hi from jenkins"
    assert client.get("/files/.hidden").status_code == 400
    assert client.get("/files/missing.txt").status_code == 404
