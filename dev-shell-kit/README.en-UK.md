# Portable Dev Container Kit

This kit provides a copy-and-use development container setup for any project. The defaults are:

- The container path matches the host path
- Host UID/GID is used by default to avoid permission issues
- HOME defaults to `/home/host` to avoid codex temporary directory warnings
- `codex` defaults to Full Access (no approvals, network allowed) and prints a red warning
- SSH, Git config, and codex auth can be mounted

## Quick start

1. Copy `tools/dev-shell-kit` into your target project (recommended under `tools/`).
2. Build the image (optional):

```bash
tools/dev-shell-kit/dev-shell.sh --help
docker build -f tools/dev-shell-kit/Dockerfile.dev -t "your/image:dev" .
```

3. Enter the container (auto-builds if missing):

```bash
tools/dev-shell-kit/dev-shell.sh bash
```

## Common configuration

- Set a custom image name:

```bash
IMAGE="your/image:dev" tools/dev-shell-kit/dev-shell.sh bash
```

- Set the repo path when the directory is not inside a Git repo:

```bash
REPO_ROOT="/absolute/path/to/repo" tools/dev-shell-kit/dev-shell.sh bash
```

- Disable host UID/GID mode:

```bash
USE_HOST_USER=false tools/dev-shell-kit/dev-shell.sh bash
```

- Disable tmpfs HOME (if your Docker setup does not support uid/gid options):

```bash
USE_TMPFS_HOME=false tools/dev-shell-kit/dev-shell.sh bash
```

- Override default codex flags:

```bash
CODEX_FLAGS="--ask-for-approval on-request --sandbox workspace-write" tools/dev-shell-kit/dev-shell.sh codex
```

## Environment variables

- `IMAGE`: Docker image name (default `devshell/<dir>-<cksum>:dev`, checksum derived from `REPO_ROOT`)
- `REPO_ROOT`: absolute host repo path
- `CODEX_HOME_HOST`: host codex config dir (default `~/.codex`)
- `SSH_SRC`: host SSH dir (default `~/.ssh`)
- `GITCONFIG_SRC`: host Git config file (default `~/.gitconfig`)
- `CONTAINER_HOME`: container HOME path (default `/home/host` or `/home/node`)
- `USE_HOST_USER`: whether to use host UID/GID (default `true`)
- `USE_TMPFS_HOME`: whether to use tmpfs HOME (default `true`)
- `CODEX_FLAGS`: codex flags (default `--ask-for-approval never --sandbox danger-full-access`)

## Notes

- If `codex --version` still shows a temporary directory warning, check that `CONTAINER_HOME` is not set to `/tmp`.
- If you see permission issues, verify that `REPO_ROOT` points to a writable host path.
