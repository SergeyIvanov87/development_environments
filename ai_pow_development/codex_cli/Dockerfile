ARG BASE_IMAGE=is140608/sys_devel_env:latest
FROM ${BASE_IMAGE}

RUN pacman -Syu --noconfirm openai-codex github-cli && \
    pacman -Scc --noconfirm && \
    rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/* /root/.cache/* /tmp/*

WORKDIR /data
EXPOSE 1455
VOLUME ["/data", "/sshkeys", "/root/.config/mozilla/firefox", "/root/.codex"]

ARG GIT_COMMIT=unknown
ARG CREATED_TS=unknown
LABEL org.opencontainers.image.title="Codex CLI development environment" \
      org.opencontainers.image.source="https://github.com/SergeyIvanov87/development_environments.git" \
      org.opencontainers.image.description="System development environment with Codex CLI" \
      org.opencontainers.image.created=${CREATED_TS} \
      org.opencontainers.image.revision=${GIT_COMMIT} \
      org.opencontainers.image.documentation="https://github.com/SergeyIvanov87/development_environments/blob/main/ai_pow_development/codex_cli/README.md"

ENTRYPOINT ["codex"]
