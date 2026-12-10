# syntax=docker/dockerfile:1.7
# ---------- build stage ----------
FROM python:3.12-slim AS build
ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
WORKDIR /build
COPY app/requirements.txt .
RUN python -m venv /venv \
 && /venv/bin/pip install --upgrade pip \
 && /venv/bin/pip install --upgrade "setuptools>=78.1.1" \
 && /venv/bin/pip install -r requirements.txt

# ---------- runtime stage ----------
FROM python:3.12-slim AS runtime
LABEL org.opencontainers.image.source="https://github.com/Ds411225/secureflow-devsecops" \
      org.opencontainers.image.description="SecureFlow API - DevSecOps reference pipeline" \
      org.opencontainers.image.licenses="MIT"
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/* \
 && pip install --no-cache-dir --upgrade "setuptools>=78.1.1" \
 && find /usr/local /root -name '*.pyc' -delete \
 && groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app
ENV PATH="/venv/bin:$PATH" PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 DISABLE_DOCS=1
COPY --from=build /venv /venv
WORKDIR /srv
COPY --chown=app:app app ./app
USER 10001:10001
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD ["python", "-c", "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8080/healthz').status==200 else 1)"]
ENTRYPOINT ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080", "--no-server-header", "--proxy-headers"]
