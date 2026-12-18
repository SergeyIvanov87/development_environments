# syntax=docker/dockerfile:1.7
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TERM=xterm-256color

# Install core utilities needed by the agent and shell workflows
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    wget \
    git \
    ripgrep \
    fd-find \
    jq \
    openssh-client \
    procps \
    sudo \
    && rm -rf /var/lib/apt/lists/*

# Install OpenCode (verify the current official installer/release method before building)
RUN curl -fsSL https://opencode.ai/install | bash \
    && ln -sf /root/.opencode/bin/opencode /usr/local/bin/opencode || true

# Create a non-root user matching host UID/GID to avoid root-owned files on the host
ARG USER_ID=1000
ARG GROUP_ID=1000
RUN if ! getent group "${GROUP_ID}" >/dev/null 2>&1; then \
        groupadd -g "${GROUP_ID}" devuser; \
    fi \
    && EXISTING_USER="$(getent passwd "${USER_ID}" | cut -d: -f1 || true)" \
    && if [ -z "${EXISTING_USER}" ]; then \
        TARGET_GROUP="$(getent group "${GROUP_ID}" | cut -d: -f1)" \
        && useradd -m -u "${USER_ID}" -g "${TARGET_GROUP}" -s /bin/bash devuser \
        && TARGET_USER="devuser"; \
    else \
        TARGET_USER="${EXISTING_USER}"; \
    fi \
    && mkdir -p "/home/${TARGET_USER}/.config/opencode" \
                "/home/${TARGET_USER}/.local/share/opencode" \
                /data/exchange \
                /workspace \
    && chown -R "${USER_ID}:${GROUP_ID}" "/home/${TARGET_USER}" /data/exchange /workspace

USER ${USER_ID}:${GROUP_ID}
WORKDIR /workspace

CMD ["opencode"]
