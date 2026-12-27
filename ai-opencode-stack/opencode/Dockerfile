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
RUN bash -o pipefail -c 'curl -fsSL https://opencode.ai/install | bash' \
    && install -m 0755 /root/.opencode/bin/opencode /usr/local/bin/opencode

# Create a non-root user matching host UID/GID to avoid root-owned files on the host
ARG USER_ID=1000
ARG GROUP_ID=1000
RUN if ! getent group "${GROUP_ID}" >/dev/null 2>&1; then \
        groupadd -g "${GROUP_ID}" devuser; \
    fi \
    && EXISTING_USER="$(getent passwd "${USER_ID}" | cut -d: -f1 || true)" \
    && if [ -z "${EXISTING_USER}" ]; then \
        TARGET_GROUP="$(getent group "${GROUP_ID}" | cut -d: -f1)" \
        && useradd -m -u "${USER_ID}" -g "${TARGET_GROUP}" -s /bin/bash devuser; \
    elif [ "${EXISTING_USER}" != devuser ]; then \
        usermod -l devuser -d /home/devuser -m -g "${GROUP_ID}" "${EXISTING_USER}"; \
    else \
        usermod -d /home/devuser -g "${GROUP_ID}" devuser; \
    fi \
    && mkdir -p /home/devuser/.config/opencode \
                /home/devuser/.local/share/opencode \
                /data/exchange \
                /workspace \
    && chown -R "${USER_ID}:${GROUP_ID}" /home/devuser /data/exchange /workspace

ENV HOME=/home/devuser
USER ${USER_ID}:${GROUP_ID}
WORKDIR /workspace

CMD ["opencode"]
