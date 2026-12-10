from fastapi.testclient import TestClient

from app.main import SECURITY_HEADERS, app


def client() -> TestClient:
    return TestClient(app)


def test_health_and_security_headers():
    with client() as c:
        r = c.get("/healthz")
        assert r.status_code == 200
        assert r.json() == {"status": "ok"}
        for header, value in SECURITY_HEADERS.items():
            assert r.headers[header] == value
        assert "server" not in r.headers


def test_create_and_get_item():
    with client() as c:
        r = c.post("/items", json={"name": "bolt-m8", "quantity": 10})
        assert r.status_code == 201
        item = r.json()
        r2 = c.get(f"/items/{item['id']}")
        assert r2.status_code == 200
        assert r2.json()["name"] == "bolt-m8"


def test_input_validation_rejects_injection_payload():
    with client() as c:
        r = c.post("/items", json={"name": "<script>alert(1)</script>", "quantity": 1})
        assert r.status_code == 422


def test_invalid_and_missing_ids():
    with client() as c:
        assert c.get("/items/not-a-uuid").status_code == 400
        assert c.get("/items/00000000-0000-0000-0000-000000000000").status_code == 404


def test_root_and_readiness():
    with client() as c:
        assert c.get("/").json()["service"] == "secureflow"
        assert c.get("/readyz").json() == {"status": "ready"}
