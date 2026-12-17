#!/bin/bash
# Prepares SSH logins into this container, so the Claude desktop app can run
# a session in here (its "SSH" environment). Runs on every container start
# (postStartCommand in devcontainer.json), as the normal user.
#
# How the login works: the Mac's ~/.ssh/config has a Host entry whose
# ProxyCommand runs `docker exec -i <container> /usr/sbin/sshd -i`, so the
# SSH server starts inside this container only for the length of one
# connection, over docker exec. Nothing listens on a network port. The
# server's settings are in the Dockerfile.
set -e

SSH_FOLDER="$HOME/.ssh"
TRUSTED_KEYS_FILE="$HOME/.claude/shared/allowed_signers"
AUTHORIZED_KEYS_FILE="$SSH_FOLDER/authorized_keys"

mkdir -p "$SSH_FOLDER"
chmod 700 "$SSH_FOLDER"

# Who may log in: the same keys git already trusts as Doug for signed
# commits (allowed_signers, from the read-only shared mount). Each line
# there is "email key-type key comment"; dropping the email leaves a valid
# authorized_keys line. Lines starting with # are comments and are skipped.
# sshd refuses an authorized_keys file others can write, hence the chmod.
grep -v '^#' "$TRUSTED_KEYS_FILE" | cut -d ' ' -f 2- > "$AUTHORIZED_KEYS_FILE"
chmod 600 "$AUTHORIZED_KEYS_FILE"

# A safety net for the GitHub CLI. A session signs gh in for the push-time
# Dependabot check and out again at the end of it (the stack-security
# skill, step 5); if that session was interrupted, the sign-in would stay
# until a rebuild. Signing out here limits it to the next container start.
# "|| true" because gh says "not logged in" (an error) when there is
# nothing to sign out, and that must not stop the script.
if command -v gh > /dev/null; then
  gh auth logout --hostname github.com > /dev/null 2>&1 || true
fi

# Point Google Antigravity at Doug's rules and skills. An Antigravity window
# connected to this container over SSH reads plugins from the container's
# own ~/.gemini, not the Mac's, so without this link it sees only the
# project's AGENTS.md. The plugin folder itself is the read-only
# antigravity/ mount from the Mac (devcontainer.json). ~/.gemini is not
# kept across rebuilds, which is why the link is made on every start.
PLUGIN_SOURCE="$HOME/.claude/antigravity"
PLUGINS_FOLDER="$HOME/.gemini/config/plugins"
PLUGIN_LINK="$PLUGINS_FOLDER/claude-config"

if [ ! -d "$PLUGIN_SOURCE" ]; then
  # An older devcontainer.json without the antigravity/ mount. Nothing to link.
  echo "No $PLUGIN_SOURCE mount, so Antigravity gets no claude-config plugin here."
elif [ -d "$PLUGIN_LINK" ] && [ ! -L "$PLUGIN_LINK" ]; then
  # A real folder is in the way (a plugin built by hand). Never delete it
  # from a start script; say what to do instead.
  echo "$PLUGIN_LINK is a folder, not a link, so it was left alone. Remove it and restart the container to use the shared plugin."
else
  mkdir -p "$PLUGINS_FOLDER"
  # -s symbolic, -f replace an old link, -n treat an old link to a folder
  # as the link itself rather than going inside it.
  ln -sfn "$PLUGIN_SOURCE" "$PLUGIN_LINK"
fi
