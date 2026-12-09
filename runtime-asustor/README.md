# ASUSTOR 应用运行时

## 定位

用于 ASUSTOR APKG 2.0 打包与轻量 NAS 相关脚本运行，内置原生 Bash APKG 打包工具链（`apkg-build`、`jq`、`zip`、`unzip`、`shellcheck`），并保留 Python 与 Node.js 兼容过渡。

## 镜像信息

| 项目 | 值 |
| --- | --- |
| 基础镜像 | `node:22.23.0-trixie-slim` |
| 默认用户 | `root` |
| 工作目录 | `/app` |
| 默认命令 | `sh` |
| 关键工具 | `apkg-build`, `bash`, `curl`, `jq`, `zip`, `unzip`, `shellcheck`, `python3`, `nodejs`, `npm`, `git` |

## 构建

```bash
docker buildx build -t gitea-runtime-asustor:latest ./runtime-asustor
./scripts/runtimectl.sh build --only asustor
```

## 最小验证

```bash
./scripts/runtimectl.sh test --only asustor
```

## 原生 Bash APKG 打包用法

镜像内置 `/usr/local/bin/apkg-build`，零 Python、零 root 依赖，可在任意普通用户或 CI 容器中直接执行 APKG 2.0 打包与完整性自检：

```bash
# 默认以当前目录作为源码目录与输出目录
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-asustor:latest apkg-build

# 指定源码目录与输出目录
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-asustor:latest apkg-build --source ./app --output ./dist
```

`apkg-build` 执行流程：

1. 校验 `CONTROL/config.json`（禁止 UTF-8 BOM、校验合法 JSON、必填字段 `general.{package,name,version,architecture}` 与包名字符集 `^[a-z0-9][a-z0-9._-]*$`）。
2. 采用白名单 staging 复制 `CONTROL/`（所有 `*.sh` 自动规范化为 LF 并设为 `0755`）、`app_version`、`LICENSE`、`README.md` 与 `usr/`（仅当存在时），严禁打包 `.git/`、`.gitea/`、`AGENTS.md`、`Dockerfile`。
3. 写入 `apkg-version`（`2.0`），使用 `tar --numeric-owner --owner=0 --group=0 -czf` 与 `zip -q -X` 生成 `.apk`，并执行 `unzip -t` 与 `control.tar.gz`/`data.tar.gz` 完整性校验。

## 常用用法

```bash
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-asustor:latest apkg-build --source . --output ./dist

docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-asustor:latest shellcheck CONTROL/*.sh

docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-asustor:latest python3 script.py
```

## 在 Gitea Actions 中使用

```yaml
jobs:
  asustor-package:
    runs-on: ubuntu-latest
    container:
      image: git.httpx.online/kenyon/gitea-runtime-asustor:latest
    steps:
      - uses: actions/checkout@v4
      - run: shellcheck CONTROL/*.sh
      - run: apkg-build --source . --output ./dist
```

## 预装工具与环境

- 环境变量：`LANG`、`LANGUAGE`、`LC_ALL`、`TZ`、`PYTHONUNBUFFERED`
- APKG 工具链：`apkg-build`、`bash`、`jq`、`zip`、`unzip`、`shellcheck`
- 兼容运行时：`python3`、`nodejs`、`npm`
- 辅助工具：`curl`、`git`、`tzdata`、`ca-certificates`

## 安全与维护

- **打包不再强依赖 root**：`apkg-build` 通过 `tar --numeric-owner --owner=0 --group=0` 在用户态生成标准属主信息，无需 root 权限即可完成 APKG 2.0 打包；镜像默认用户仍保持 `root` 以兼容既有 NAS 运维脚本，但在 CI 环境中可使用非 root 用户安全执行打包任务。
- 镜像保持单阶段、轻量化结构
- Dockerfile 风格维护遵循 [docs/DOCKERFILE_STYLE.md](../docs/DOCKERFILE_STYLE.md)
