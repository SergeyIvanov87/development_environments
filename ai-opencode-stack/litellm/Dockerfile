# syntax=docker/dockerfile:1.7
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    VIRTUAL_ENV=/opt/litellm-venv \
    PATH="/opt/litellm-venv/bin:$PATH"

# Install minimal OS dependencies for Python venv, TLS, and healthchecks
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    python3 \
    python3-pip \
    python3-venv \
    && rm -rf /var/lib/apt/lists/*

# Create an isolated virtual environment and install LiteLLM Proxy
RUN python3 -m venv "${VIRTUAL_ENV}" \
    && pip install --upgrade pip \
    && pip install "litellm[proxy]" "a2a-sdk"

# Create a non-root user matching host UID/GID to avoid root-owned files on the host
ARG USER_ID=1000
ARG GROUP_ID=1000
RUN if ! getent group "${GROUP_ID}" >/dev/null 2>&1; then \
        groupadd -g "${GROUP_ID}" litellm; \
    fi \
    && EXISTING_USER="$(getent passwd "${USER_ID}" | cut -d: -f1 || true)" \
    && if [ -z "${EXISTING_USER}" ]; then \
        TARGET_GROUP="$(getent group "${GROUP_ID}" | cut -d: -f1)" \
        && useradd -m -u "${USER_ID}" -g "${TARGET_GROUP}" -s /bin/bash litellm \
        && TARGET_USER="litellm"; \
    else \
        TARGET_USER="${EXISTING_USER}"; \
    fi \
    && mkdir -p /app/config \
    && chown -R ${USER_ID}:${GROUP_ID} /app "${VIRTUAL_ENV}"
USER ${USER_ID}:${GROUP_ID}
WORKDIR /app

EXPOSE 4000

# Expects a mounted config file at /app/config/config.yaml
CMD ["litellm", "--config", "/app/config/config.yaml", "--host", "0.0.0.0", "--port", "4000"]
