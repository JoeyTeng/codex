#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="${REPO_ROOT:-}"
if [[ -z "$REPO_ROOT" ]]; then
  if command -v git >/dev/null 2>&1; then
    if REPO_ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null)"; then
      :
    else
      REPO_ROOT="$SCRIPT_DIR"
    fi
  else
    REPO_ROOT="$SCRIPT_DIR"
  fi
fi
if [[ ! -d "$REPO_ROOT" ]]; then
  echo "REPO_ROOT not found: $REPO_ROOT" >&2
  exit 1
fi
REPO_ROOT="$(cd "$REPO_ROOT" && pwd -P)"

CODEX_HOME_HOST="${CODEX_HOME_HOST:-$HOME/.codex}"
SSH_SRC="${SSH_SRC:-$HOME/.ssh}"
GITCONFIG_SRC="${GITCONFIG_SRC:-$HOME/.gitconfig}"
USE_HOST_USER="${USE_HOST_USER:-true}"
USE_TMPFS_HOME="${USE_TMPFS_HOME:-true}"
CODEX_FLAGS_HOST="${CODEX_FLAGS:-}"
CONTAINER_HOME="${CONTAINER_HOME:-}"
CONTAINER_HOME_SET="false"
if [[ -n "$CONTAINER_HOME" ]]; then
  CONTAINER_HOME_SET="true"
fi

MODE="bash"
NO_AUTH="false"
NO_SSH="false"

sanitize_image_segment() {
  local raw="$1"
  local out=""

  out="$(printf "%s" "$raw" | tr '[:upper:]' '[:lower:]')"
  out="$(printf "%s" "$out" | sed -E 's|[^a-z0-9._-]|-|g; s|^[._-]+||; s|[._-]+$||; s|[._-]{2,}|-|g')"
  if [[ -z "$out" ]]; then
    out="x"
  fi

  printf "%s" "$out"
}

PATH_HASH="$(cksum <<< "$REPO_ROOT" | awk '{print $1}')"
DIR_NAME="$(basename "$REPO_ROOT")"
IMAGE_DIR="$(sanitize_image_segment "$DIR_NAME")"
IMAGE="${IMAGE:-devshell/${IMAGE_DIR}-${PATH_HASH}:dev}"

usage() {
  echo "Usage: $(basename "$0") [codex|bash] [--no-auth] [--no-ssh] [--host-user|--no-host-user] [--tmpfs-home|--no-tmpfs-home]"
  echo "Default IMAGE: $IMAGE"
  echo "Env: IMAGE, REPO_ROOT, CODEX_HOME_HOST, SSH_SRC, GITCONFIG_SRC, CONTAINER_HOME, USE_HOST_USER, USE_TMPFS_HOME, CODEX_FLAGS"
}

for arg in "$@"; do
  case "$arg" in
    codex|bash) MODE="$arg" ;;
    --no-auth) NO_AUTH="true" ;;
    --no-ssh) NO_SSH="true" ;;
    --host-user) USE_HOST_USER="true" ;;
    --no-host-user) USE_HOST_USER="false" ;;
    --tmpfs-home) USE_TMPFS_HOME="true" ;;
    --no-tmpfs-home) USE_TMPFS_HOME="false" ;;
    -h|--help) usage; exit 0 ;;
    *) usage; exit 1 ;;
  esac
done

if [[ "$CONTAINER_HOME_SET" != "true" ]]; then
  if [[ "$USE_HOST_USER" == "true" ]]; then
    CONTAINER_HOME="/home/host"
  else
    CONTAINER_HOME="/home/node"
  fi
fi

if [[ "$MODE" == "codex" ]]; then
  printf '\033[31mWARNING: starting Codex with Full Access (no approvals, network allowed). Use with caution.\033[0m\n'
fi

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Docker image '$IMAGE' not found."
  echo "Building with: docker build -f tools/dev-shell-kit/Dockerfile.dev -t \"$IMAGE\" \"$REPO_ROOT\""
  docker build -f tools/dev-shell-kit/Dockerfile.dev -t "$IMAGE" "$REPO_ROOT"
fi

RUN_ARGS=(
  --rm -it
  -v "$REPO_ROOT":"$REPO_ROOT"
  -w "$REPO_ROOT"
  -e "CODEX_MODE=$MODE"
  -e "HOME=$CONTAINER_HOME"
  -e "CODEX_FLAGS=$CODEX_FLAGS_HOST"
)

CMD='set -euo pipefail; '

if [[ "$USE_HOST_USER" == "true" ]]; then
  HOST_UID="$(id -u)"
  HOST_GID="$(id -g)"
  PASSWD_FILE="$CONTAINER_HOME/.passwd"
  GROUP_FILE="$CONTAINER_HOME/.group"

  RUN_ARGS+=(--user "${HOST_UID}:${HOST_GID}")
  if [[ "$USE_TMPFS_HOME" == "true" ]]; then
    RUN_ARGS+=(--tmpfs "$CONTAINER_HOME:exec,mode=700,uid=${HOST_UID},gid=${HOST_GID}")
  fi

  CMD+="mkdir -p \"$CONTAINER_HOME\"; "
  CMD+="export HOME=\"$CONTAINER_HOME\"; "
  CMD+="export NPM_CONFIG_PREFIX=\"$CONTAINER_HOME/.npm-global\"; "
  CMD+="export PATH=\"$CONTAINER_HOME/.npm-global/bin:\\$PATH\"; "
  CMD+="export NSS_WRAPPER_PASSWD=\"$PASSWD_FILE\"; "
  CMD+="export NSS_WRAPPER_GROUP=\"$GROUP_FILE\"; "
  CMD+="printf 'dev:x:${HOST_UID}:${HOST_GID}:dev:${CONTAINER_HOME}:/bin/bash\\n' > \"$PASSWD_FILE\"; "
  CMD+="printf 'dev:x:${HOST_GID}:\\n' > \"$GROUP_FILE\"; "
  CMD+="export LD_PRELOAD=libnss_wrapper.so; "
fi

if [[ -f "$GITCONFIG_SRC" ]]; then
  RUN_ARGS+=(-v "$GITCONFIG_SRC":"$CONTAINER_HOME"/.gitconfig:ro)
else
  echo "Git config not found at: $GITCONFIG_SRC"
  echo "Set GITCONFIG_SRC to mount it."
fi

if [[ "$NO_SSH" != "true" ]]; then
  if [[ ! -d "$SSH_SRC" ]]; then
    echo "SSH directory not found at: $SSH_SRC"
    echo "Set SSH_SRC or use --no-ssh."
    exit 1
  fi
  RUN_ARGS+=(-v "$SSH_SRC":/tmp/ssh:ro)
  CMD+="mkdir -p \"$CONTAINER_HOME\"/.ssh; cp -R /tmp/ssh/. \"$CONTAINER_HOME\"/.ssh/; chmod -R go-rwx \"$CONTAINER_HOME\"/.ssh; "
fi

if [[ "$NO_AUTH" != "true" ]]; then
  mkdir -p "$CODEX_HOME_HOST"
  RUN_ARGS+=(-v "$CODEX_HOME_HOST":"$CONTAINER_HOME"/.codex)
  CMD+="mkdir -p \"$CONTAINER_HOME\"/.codex; chmod -R go-rwx \"$CONTAINER_HOME\"/.codex || true; "
  if [[ ! -f "$CODEX_HOME_HOST/auth.json" ]]; then
    echo "Codex auth not found at: $CODEX_HOME_HOST/auth.json"
    echo "You can run 'codex auth login' inside the container to create it."
  fi
fi

CMD+='if [[ "$CODEX_MODE" == "codex" ]]; then if ! command -v codex >/dev/null 2>&1; then echo "codex not found in container. Install with: npm install -g @openai/codex"; exit 1; fi; CODEX_FLAGS="${CODEX_FLAGS:---ask-for-approval never --sandbox danger-full-access}"; exec codex $CODEX_FLAGS; else exec bash; fi'

docker run "${RUN_ARGS[@]}" "$IMAGE" /bin/bash -lc "$CMD"
