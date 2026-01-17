# 便携开发容器工具

该工具用于在任意项目中快速启动一致的开发容器，目标是“复制即可用”。它默认遵循以下行为：

- 容器内路径与宿主路径一致
- 默认使用宿主 UID/GID，避免写入权限问题
- HOME 默认在 `/home/host`，避免 codex 的临时目录警告
- `codex` 默认以 Full Access 模式启动（无批准、允许网络），脚本会提示红色警告
- 支持挂载 SSH、Git 配置与 codex 认证

## 快速使用

1. 将 `tools/dev-shell-kit` 目录复制到目标项目中（建议放在 `tools/` 下）。
2. 构建镜像（可选）：

```bash
tools/dev-shell-kit/dev-shell.sh --help
docker build -f tools/dev-shell-kit/Dockerfile.dev -t "your/image:dev" .
```

3. 进入开发容器（默认会自动构建镜像）：

```bash
tools/dev-shell-kit/dev-shell.sh bash
```

## 常用配置

- 指定镜像名：

```bash
IMAGE="your/image:dev" tools/dev-shell-kit/dev-shell.sh bash
```

- 指定仓库路径（当目录不在 Git 仓库内时）：

```bash
REPO_ROOT="/absolute/path/to/repo" tools/dev-shell-kit/dev-shell.sh bash
```

- 关闭宿主 UID/GID 模式：

```bash
USE_HOST_USER=false tools/dev-shell-kit/dev-shell.sh bash
```

- 关闭 tmpfs HOME（某些环境不支持 uid/gid 选项时）：

```bash
USE_TMPFS_HOME=false tools/dev-shell-kit/dev-shell.sh bash
```

- 覆盖默认 codex 启动参数：

```bash
CODEX_FLAGS="--ask-for-approval on-request --sandbox workspace-write" tools/dev-shell-kit/dev-shell.sh codex
```

## 环境变量

- `IMAGE`：容器镜像名（默认 `devshell/<dir>-<cksum>:dev`，cksum 基于 `REPO_ROOT`）
- `REPO_ROOT`：宿主仓库绝对路径
- `CODEX_HOME_HOST`：宿主 codex 配置目录（默认 `~/.codex`）
- `SSH_SRC`：宿主 SSH 目录（默认 `~/.ssh`）
- `GITCONFIG_SRC`：宿主 Git 配置文件（默认 `~/.gitconfig`）
- `CONTAINER_HOME`：容器内 HOME 路径（默认 `/home/host` 或 `/home/node`）
- `USE_HOST_USER`：是否使用宿主 UID/GID（默认 `true`）
- `USE_TMPFS_HOME`：是否使用 tmpfs HOME（默认 `true`）
- `CODEX_FLAGS`：codex 启动参数（默认 `--ask-for-approval never --sandbox danger-full-access`）

## 备注

- 若 `codex --version` 仍提示临时目录警告，请确认 `CONTAINER_HOME` 未设置为 `/tmp`。
- 若发现权限问题，请先检查 `REPO_ROOT` 是否为宿主可写路径。
