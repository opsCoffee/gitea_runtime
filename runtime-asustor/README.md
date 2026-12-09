# ASUSTOR 应用运行时

## 定位

用于 ASUSTOR APKG 2.0 打包与轻量 NAS 相关脚本运行，内置原生 Bash APKG 打包工具链（`apkg-build`、`jq`、`zip`、`unzip`、`shellcheck`），并预装 `curl` 及 Python、Node.js 兼容运行时。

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

## 常用用法

镜像内置 `/usr/local/bin/apkg-build`，零 Python、零 root 依赖，支持白名单 staging（自动规范 `CONTROL/*.sh`、`config.json`、`app_version` 为 LF 换行并禁止 UTF-8 BOM），通过 `tar --numeric-owner --owner=0 --group=0` 与 `zip -q -X` 生成 `.apk` 并完成 `unzip -t` 与 tar 完整性自检：

```bash
# 默认以当前目录作为源码目录与输出目录
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-asustor:latest apkg-build

# 指定源码目录与输出目录
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-asustor:latest apkg-build --source ./app --output ./dist

# 校验控制脚本与执行辅助脚本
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

- 环境变量：`DEBIAN_FRONTEND`、`LANG`、`LANGUAGE`、`LC_ALL`、`TZ`、`PYTHONUNBUFFERED`
- APKG 工具链：`apkg-build`、`bash`、`jq`、`zip`、`unzip`、`shellcheck`
- 兼容运行时：`python3`、`node`、`npm`
- 辅助工具：`curl`、`git`、`tzdata`、`ca-certificates`

## 安全与维护

- 默认用户保留 `root` 以避免 Gitea Actions Runner 工作区权限中断，同时 `apkg-build` 在用户态即可无 root 完成 APKG 2.0 打包与自检
- 镜像保持单阶段、轻量化结构
- Dockerfile 风格维护遵循 [Dockerfile 风格规范](../docs/content/docs/design/dockerfile-style.md)
