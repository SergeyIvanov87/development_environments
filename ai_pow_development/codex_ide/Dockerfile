# syntax=docker/dockerfile:1
ARG BASE_IMAGE=is140608/sys_devel_env:latest

FROM archlinux@sha256:41533ff3bb032b592d715e3b9cb77853bb2135778af096eb618cec6e80eac08c AS build

ENV WORKDIR=/

WORKDIR $WORKDIR

COPY ai_pow_development/codex_ide/pinned-deb.patch /tmp/

RUN <<EOF
set -eu
pacman -Syu --noconfirm git base-devel fakeroot sudo
sed -i '/^OPTIONS=/ s/ debug\b/ !debug/' /etc/makepkg.conf
# Check exact tokens in the active options, ignoring comments.
bash -ec 'source /etc/makepkg.conf; [[ " ${OPTIONS[*]} " == *" !debug "* && " ${OPTIONS[*]} " != *" debug "* ]]'
useradd builduser -m
passwd -d builduser
printf 'builduser ALL=(ALL) ALL\n' | tee -a /etc/sudoers
sudo -u builduser bash -c 'cd ~ && git clone https://aur.archlinux.org/codex-desktop-linux.git codex-desktop-linux-pkgbuild && cd codex-desktop-linux-pkgbuild && patch --batch --forward PKGBUILD < /tmp/pinned-deb.patch && makepkg -sc --noconfirm'
pacman -Scc --noconfirm
rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/*
EOF

FROM ${BASE_IMAGE} AS base

ENV WORKDIR=/

COPY ai_pow_development/codex_ide/sources/*.sh /

RUN --mount=type=bind,from=build,source=/home/builduser/codex-desktop-linux-pkgbuild,target=/mnt/build <<EOF
set -eu
pacman -Syu --noconfirm --needed openai-codex github-cli
pacman -U --noconfirm /mnt/build/*.pkg.tar.zst
pacman -Scc --noconfirm
rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/* /root/.cache/* /tmp/*
EOF

# In rootless docker mode the default `root` is the user of a host machine who launches the docker image
# There is no need to create an additional user as it contributes nothing into the isolation here.
# Moreover the user inside the container should have full access to mounted volumes related to the host machine
# For root/mapped docker the behavior may be different
#RUN <<EOF
#useradd -m -G sys,log,network,rfkill,systemd-journal,video,storage,audio,wheel,adm -s /bin/bash user
#printf 'user ALL=(ALL) NOPASSWD: ALL\n' | tee -a /etc/sudoers
#####Temporary
#cp -r /sshkeys ${WORKDIR}/sshkeys
#chown user:user ${WORKDIR}/sshkeys
#cp /*.sh ${WORKDIR}
#chown user:user ${WORKDIR}/*.sh
#chmod +x ${WORKDIR}/*.sh
#mkdir -p ${WORKDIR}/.config/mozilla/firefox
#cp -r /root/.config/geany ${WORKDIR}/.config/
#chown -R user:user ${WORKDIR}/.config
#EOF


WORKDIR $WORKDIR
EXPOSE 1455
VOLUME ["/data", "/sshkeys", "/root/.config/mozilla/firefox", "/root/.codex"]

ARG GIT_COMMIT=unknown
ARG CREATED_TS=unknown
LABEL org.opencontainers.image.title="AI powered by Codex System-level development utilities(C++,Python)" \
      org.opencontainers.image.source=https://github.com/SergeyIvanov87/development_environments.git \
      org.opencontainers.image.description="Contains C++/Python standard libraries, Codex IDE, lightweight IDE 'Geany', bare-minimum multimedia as Firefox-browser" \
      org.opencontainers.image.created=${CREATED_TS} \
      org.opencontainers.image.version=unknown \
      org.opencontainers.image.revision=${GIT_COMMIT} \
      org.opencontainers.image.documentation=https://github.com/SergeyIvanov87/development_environments/blob/main/ai_pow_development/codex_ide/README.md

ENTRYPOINT ["/init.sh", "/", "/data" ]
