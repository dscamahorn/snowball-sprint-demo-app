# The dev container image. VS Code builds it for "Reopen in Container", and
# the devcontainer command builds the same file on the Air.
#
# Starts from Microsoft's Python image (git, a proper shell, sudo, and the
# non-root "vscode" user). Node is copied in below, from the official
# Node image.
FROM mcr.microsoft.com/devcontainers/python:3.14

# uv, the house Python tool, plus the two security scanners the Security
# rules run before a milestone branch is pushed: Semgrep reads the code for
# known bad shapes, pip-audit checks Python packages against the database of
# known holes. (npm audit comes with npm.) They live in the image so every
# project has them on day one and the versions are the same everywhere. uv
# installs each scanner as an isolated tool under /opt/uv and links the
# commands into /usr/local/bin; the three variables on the RUN line tell it
# where, and are set for that one line only so the project's own `uv sync`
# is unaffected.
# The versions are pinned on purpose: bump them at a two-week review.
COPY --from=ghcr.io/astral-sh/uv:0.13.5 /uv /uvx /bin/
# --python 3.14 pins the Python each scanner runs on, like its version: left
# out, uv takes the newest Python, and Semgrep 1.188.0 crashed on 3.15
# (December 17, 2026, the stack-security skill).
RUN UV_TOOL_DIR=/opt/uv/tools UV_TOOL_BIN_DIR=/usr/local/bin \
    UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    uv tool install --python 3.14 semgrep==1.189.0 \
    && UV_TOOL_DIR=/opt/uv/tools UV_TOOL_BIN_DIR=/usr/local/bin \
    UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    uv tool install --python 3.14 pip-audit==2.10.1 \
    && UV_PYTHON_INSTALL_DIR=/opt/uv/python uv python install 3.14 \
    && chmod -R a+rX /opt/uv
# The "uv python install" line makes sure /opt/uv/python holds a Python on
# every image. The timelapse install in postCreateCommand looks there. uv
# only downloads a Python for the scanners when the image's own is too old,
# so on an image whose system Python is new enough (Node 22-bookworm) the
# folder was never made and the timelapse install failed (found October 12,
# 2026).

# The third scanner: osv-scanner (Google) checks every lock file in the repo
# (uv.lock, package-lock.json, and others) against the same advisories
# Dependabot uses, on the branch itself and with no GitHub sign-in. It reads
# lock entries for other platforms too, which pip-audit skips (the
# stack-security skill, step 5). It is one program file from Google's GitHub
# release; the checksum check stops the build if the download is not the file
# Google published. Pinned like the others: bump the version and both
# checksums (from the release's osv-scanner_SHA256SUMS) at a two-week review.
ARG OSV_SCANNER_VERSION=2.7.1
ARG OSV_SCANNER_SHA256_AMD64=fb7dab19a8bd9bbe5c3189f09d4b7ee1820c9553a23bac202648a56efd2f6ee8
ARG OSV_SCANNER_SHA256_ARM64=983d22fbad9724514e3fcc6acc83b5fa64c5ffa6b0d9f510028f22c1b223ff81
RUN architecture="$(dpkg --print-architecture)" \
    && if [ "$architecture" = "arm64" ]; then expected_sha256="$OSV_SCANNER_SHA256_ARM64"; else expected_sha256="$OSV_SCANNER_SHA256_AMD64"; fi \
    && curl -fsSL -o /usr/local/bin/osv-scanner \
    "https://github.com/google/osv-scanner/releases/download/v${OSV_SCANNER_VERSION}/osv-scanner_linux_${architecture}" \
    && echo "${expected_sha256}  /usr/local/bin/osv-scanner" | sha256sum -c - \
    && chmod 755 /usr/local/bin/osv-scanner

# agy, the Antigravity CLI (Google), so Antigravity can run inside the
# container the way Claude Code does: with the container's tools and no
# GitHub key. bin/dev on the Air opens it in its "agy" window. It comes as a
# tarball holding one program, "antigravity", installed here as agy. Google
# names the folders and files differently from dpkg ("linux-arm" and
# "cli_linux_arm64" for arm64, "linux-x64" and "cli_linux_x64" for amd64), so
# the RUN line picks both names first. The checksum check stops the build if
# the download is not the file Google published. Pinned like the others, and
# its own updater is turned off with the ENV line, so the version only moves
# when this file does: bump the version, the build number, and both checksums
# (the build number and checksums are in the Homebrew cask antigravity-cli)
# at a two-week review. Its sign-in and settings live in ~/.gemini, which
# devcontainer.json mounts from the Mac, so they survive a rebuild.
ARG AGY_VERSION=1.5.32
ARG AGY_BUILD=6473668667244544
ARG AGY_SHA256_AMD64=e27ebe5049e0dd31d5d7340ac02375e15cacc892e879050343ad2446ffb35a5b
ARG AGY_SHA256_ARM64=81645d3773b58e47a172b714110cc86ac98ff3533d60bd6169b736234817fa32
ENV AGY_CLI_DISABLE_AUTO_UPDATE=true
RUN architecture="$(dpkg --print-architecture)" \
    && if [ "$architecture" = "arm64" ]; then folder="linux-arm"; file="cli_linux_arm64"; expected_sha256="$AGY_SHA256_ARM64"; else folder="linux-x64"; file="cli_linux_x64"; expected_sha256="$AGY_SHA256_AMD64"; fi \
    && curl -fsSL -o /tmp/agy.tar.gz \
    "https://storage.googleapis.com/antigravity-public/antigravity-cli/${AGY_VERSION}-${AGY_BUILD}/${folder}/${file}.tar.gz" \
    && echo "${expected_sha256}  /tmp/agy.tar.gz" | sha256sum -c - \
    && mkdir /tmp/agy \
    && tar -xzf /tmp/agy.tar.gz -C /tmp/agy \
    && install -m 755 /tmp/agy/antigravity /usr/local/bin/agy \
    && rm -rf /tmp/agy /tmp/agy.tar.gz

# Node, copied from the official Node image, because this Python image
# has none. Node goes in here, at build time, so the npm 12 lines below
# can run and nothing npm-related is left for postCreateCommand. (The node
# feature was tried first, on October 12, 2026: it brings Node only after
# this file is built, so npm 12 had to wait for postCreateCommand, where it
# raced VS Code's own shells re-making nvm's "current" link and failed now
# and then.) The two COPY lines bring the node program and its global
# packages, npm among them; the RUN line makes the npm and npx commands,
# which in the Node image are links to npm's own scripts.
COPY --from=node:22-bookworm-slim /usr/local/bin/node /usr/local/bin/node
COPY --from=node:22-bookworm-slim /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# npm 12, pinned. The Node copied in above ships npm 10. From npm 12, a
# package's install scripts do not run unless the project lists the
# package in an "allowScripts" allowlist in package.json (built with "npm
# approve-scripts"), git and remote-URL dependencies are off, and the
# "min-release-age" cooldown in the project's .npmrc is honored. Those
# three closed the install-time path every 2026 npm supply-chain wave
# used. Bump the version at a two-week review.
RUN npm install -g npm@12.2.1

# System packages. ffmpeg is here for every project because the timelapse
# skill (installed into the container by postCreateCommand, see
# devcontainer.json) builds its video with it. Add the project's own system
# tools to the same line, one per row.
# --no-install-recommends keeps the image smaller by skipping optional
# extras; removing the apt lists afterward does the same.
RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg \
    openssh-server \
    && rm -rf /var/lib/apt/lists/*

# SSH logins for the Claude desktop app and devshell. sshd never runs as a
# service and no port is opened: the Mac starts it per connection through
# `docker exec -i -u root <container> /usr/sbin/sshd -i` (the "Host *-dev"
# ProxyCommand in the Mac's ~/.ssh/config). The settings: key logins only,
# and only the normal user. The git name and signing settings from
# containerEnv already reach an SSH login through /etc/environment, which the
# container fills at start. The desktop app never forwards the SSH agent, so
# a commit there cannot be signed: SetEnv turns signing off for SSH logins
# (GIT_CONFIG_VALUE_3 is commit.gpgsign in devcontainer.json), devshell turns
# it back on because it forwards the agent, and the VS Code terminal keeps
# signing. /run/sshd is a folder sshd insists on, and ssh-keygen -A makes the
# server's own host keys, which the package does not make during an image
# build. The stack-devcontainer skill has the details.
RUN mkdir -p /run/sshd \
    && ssh-keygen -A \
    && printf '%s\n' \
    'PasswordAuthentication no' \
    'KbdInteractiveAuthentication no' \
    'PermitRootLogin no' \
    'AllowUsers vscode' \
    'SetEnv GIT_CONFIG_VALUE_3=false' \
    > /etc/ssh/sshd_config.d/devcontainer.conf

# Web projects only: the browser for the project's verification skill (the
# stack-verify skill explains the skill; Playwright is the library that drives
# the browser) and for the timelapse skill, which looks for it under this
# same path. Chromium is installed here, at build time, into a shared path
# every user can read, so no download happens inside a running session (the
# Bash sandbox allows only a short list of domains). This project does not
# use Playwright yet; when it does, pin the same Playwright version in the
# project and uncomment these lines. They work in this Python image as
# they are, because the Node block above puts npx in place first. Bump
# the version at a two-week review.
# ENV PLAYWRIGHT_BROWSERS_PATH=/opt/playwright
# RUN npx --yes playwright@1.64.1 install --with-deps chromium \
#     && chmod -R a+rX /opt/playwright

# Docker creates the folders a bind mount needs as root. Claude Code must be
# able to write in ~/.claude and in ~/.claude/projects (its session files;
# the project's own transcript folder is mounted inside projects/, and a
# session started in a subfolder of the repo writes a sibling folder there),
# so both are created here, owned by the normal user, before the mounts
# land inside them.
# The global rules and app preferences arrive as the shared/ folder mount
# (see devcontainer.json). Claude Code looks for them at ~/.claude/CLAUDE.md
# and ~/.claude/settings.json, so those two are a one-line import and a
# symlink pointing into shared/.
RUN mkdir -p /home/vscode/.claude/projects \
    && printf '@~/.claude/shared/CLAUDE.md\n' > /home/vscode/.claude/CLAUDE.md \
    && ln -s shared/settings.json /home/vscode/.claude/settings.json \
    && chown -R vscode:vscode /home/vscode/.claude

# Git inside a container that the devcontainer CLI starts (the Air's dev
# script) refuses the checkout with "detected dubious ownership": Colima's
# file share shows the top folder of the checkout as root's while
# everything inside it belongs to the normal user, and git checks the top
# folder. VS Code's container on the Pro does not show this, and the
# setting is harmless there. "*" trusts every folder, which is fine inside
# a container that only ever holds this one checkout. System level, so it
# applies to whichever user runs git. Found October 12, 2026.
RUN git config --system --add safe.directory '*'

# Claude Code, installed with Anthropic's own installer as the normal user,
# so it lives in that user's home folder (~/.local/bin/claude) and can
# update itself. The Claude Code devcontainer feature, used until October
# 12, 2026, ran "npm install -g" as root, which left a package the normal
# user could not replace: every update inside a container failed with
# EACCES until the next rebuild. Installing it here also means npm 12 runs
# with no exceptions to its "install scripts off" rule. It comes last
# because ~/.claude must already exist and belong to the user. USER
# switches who runs the next lines; it goes back to root afterward so
# anything added below this block runs as before.
USER vscode
RUN curl -fsSL https://claude.ai/install.sh | bash
USER root
