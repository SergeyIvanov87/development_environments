# syntax=docker/dockerfile:1
# Build AUR packages separately, as in the shared system image.
FROM archlinux@sha256:7ce4d7b3fadf988721f261c0905557907eaa30f6edc3ada279b0515cdfe567bc AS build
RUN <<'EOF'
set -eu
pacman -Syu --noconfirm --needed git base-devel fakeroot sudo go
useradd builduser -m
passwd -d builduser
printf 'builduser ALL=(ALL) ALL\n' >> /etc/sudoers
sudo -u builduser bash -c 'cd ~ && git clone https://aur.archlinux.org/yay.git yay-pkgbuild && cd yay-pkgbuild && makepkg -s --noconfirm'
sudo -u builduser bash -c 'cd ~ && git clone https://aur.archlinux.org/act-git.git act-git-pkgbuild && cd act-git-pkgbuild && makepkg -s --noconfirm'
EOF

FROM archlinux@sha256:ff410a88e200b133e577f5730b7bfa324e26a333075ee056bf45e911c6ac5671

ENV WORKDIR=/ \
    CODE_OSS_USER_DATA_DIR="/root/.config/Code - OSS" \
    CODE_OSS_EXTENSIONS_DIR=/opt/code-oss/extensions \
    CLAUDE_CONFIG_DIR=/root/.claude \
    CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1

WORKDIR /

# Install both sets of runtime tools in one transaction. Mount AUR artifacts
# from the build stage so their archives do not remain in an image layer.
RUN --mount=type=bind,from=build,source=/home/builduser,target=/aur-packages <<'EOF'
set -eu
pacman -Syu --noconfirm --needed nano mc kitty diffutils gcc gdb python python-pip python-black python-pylint python-pytest patch git tmuxp openssh strace firefox less sudo xdg-utils xdg-desktop-portal net-tools dbus base-devel fakeroot code clang lldb cmake ninja github-cli opencode
pacman -U --noconfirm /aur-packages/yay-pkgbuild/*.pkg.tar.zst /aur-packages/act-git-pkgbuild/*.pkg.tar.zst
pacman -Scc --noconfirm
rm -rf /var/lib/pacman/sync/* /root/.cache/* /tmp/* /var/tmp/*
EOF

# Preserve the shared system utilities and Firefox defaults used by this image.
COPY system_development/sources/*.sh /
RUN <<'EOF'
set -eu
mkdir -p /root/.config/mozilla/firefox
xdg-settings set default-web-browser firefox.desktop || true
xdg-mime default firefox.desktop x-scheme-handler/http
xdg-mime default firefox.desktop x-scheme-handler/https
printf '%s\n' 'export HISTFILESIZE=' 'export HISTSIZE=' "export HISTTIMEFORMAT='%F %T '" >> /root/.bashrc
EOF

COPY ai_pow_development/code_oss_ide/sources/ /opt/code-oss/

RUN <<'EOF'
set -eu
install -m 0755 /opt/code-oss/code.sh /usr/local/bin/code
chmod 0755 /opt/code-oss/*.sh
/opt/code-oss/configure.sh
EOF

# Install once at build time, rather than downloading at every startup.
# Arch's Code OSS package uses Open VSX, not Microsoft's Marketplace.
RUN <<'EOF'
set -eu
/opt/code-oss/install_extensions.sh
rm -rf /root/.cache/* /tmp/* "${CODE_OSS_USER_DATA_DIR}/logs"
EOF

ARG GIT_COMMIT=unknown
ARG CREATED_TS=unknown
LABEL org.opencontainers.image.title="Code OSS C++/Python development environment" \
      org.opencontainers.image.source="https://github.com/SergeyIvanov87/development_environments" \
      org.opencontainers.image.description="Code OSS with clangd, CodeLLDB, Pyright, Ruff, Continue, OpenCode, Codex and Claude Code" \
      org.opencontainers.image.created=${CREATED_TS} \
      org.opencontainers.image.revision=${GIT_COMMIT} \
      org.opencontainers.image.documentation="https://github.com/SergeyIvanov87/development_environments/blob/main/ai_pow_development/code_oss_ide/README.md"

# As in the other desktop images, root is intended for use with rootless Docker.
# Keep bundled extensions in the image so new releases do not reuse stale copies.
VOLUME ["/data", "/sshkeys", "/root/.config/Code - OSS", "/root/.continue", "/root/.codex", "/root/.claude", "/root/.config/opencode", "/root/.local/share/opencode", "/root/.local/state/opencode", "/root/.config/mozilla/firefox"]

ENTRYPOINT ["/opt/code-oss/init.sh"]
CMD ["/data"]
