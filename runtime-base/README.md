# 统一通用基础运行时

## 定位

作为 Gitea Actions 的统一通用非 root 基础运行时，整合了通用 Node.js 与文件同步、Markdown 格式化检查、Nuclei 安全模板验证以及 ASUSTOR APKG 2.0 打包能力（已合并原 `runtime-markdown`、`runtime-template` 与 `runtime-asustor`），同时作为 `kenyon/MyDict`、`kenyon/Posts`、`kenyon/MyTemplates` 与 `AsustorAppCentral/adm-apps` 的共享基线镜像。

## 镜像信息

| 项目 | 值 |
| --- | --- |
| 基础镜像 | `node:22.23.5-trixie-slim`（三阶段构建，含 `golang:1.26-trixie` 编译阶段） |
| 默认用户 | `appuser`（UID/GID `1001`） |
| 工作目录 | `/app` |
| 默认命令 | `bash` |
| 关键工具 | `node`, `npm`, `markdownlint-cli2`, `nuclei`, `generate-checksum`, `apkg-build`, `git`, `openssh-client`, `rsync`, `curl`, `jq`, `zip`, `unzip`, `shellcheck`, `python3` |

## 构建

```bash
docker buildx build -t gitea-runtime-base:latest ./runtime-base
./scripts/runtimectl.sh build --only base
```

## 最小验证

```bash
./scripts/runtimectl.sh test --only base
bash ./tests/smoke/apkg_build_test.sh
```

## 常用用法

```bash
# 运行 Node.js 或同步脚本
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-base:latest node index.js

# 校验 Markdown 文档
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-base:latest markdownlint-cli2 "**/*.md"

# 校验 Nuclei 安全模板
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-base:latest nuclei -validate -t templates

# 打包 ASUSTOR APKG 2.0 应用
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-base:latest apkg-build --source /workspace --output /workspace/dist
```

作为基础镜像使用：

```dockerfile
FROM git.httpx.online/kenyon/gitea-runtime-base:latest
WORKDIR /app
COPY . .
CMD ["bash"]
```

## 在 Gitea Actions 中使用

```yaml
jobs:
  ci-task:
    runs-on: ubuntu-latest
    container:
      image: git.httpx.online/kenyon/gitea-runtime-base:latest
    steps:
      - uses: actions/checkout@v4
      - run: |
          node --version
          markdownlint-cli2 --version
          nuclei -version
          apkg-build --help
```

## 预装工具与环境

- 环境变量：`DEBIAN_FRONTEND`、`LANG`、`LANGUAGE`、`LC_ALL`、`TZ`、`PYTHONUNBUFFERED`
- 运行与校验工具：`node`、`npm`、`markdownlint-cli2@0.24.2`（含 `markdownlint-cli2.mjs` 软链）、`nuclei@v3.11.1`、`generate-checksum@v3.11.1`、`apkg-build`（`/usr/local/bin/apkg-build`）
- 辅助工具：`bash`、`curl`、`git`、`openssh-client`、`rsync`、`python3`（含 `/usr/bin/python` 软链）、`jq`、`zip`、`unzip`、`shellcheck`、`dos2unix`、`perl`、`tzdata`、`ca-certificates`

## 安全与维护

- 全量以非 root 用户 `appuser`（`1001:1001`）运行，并预建可写的 `/app` 与 `/home/appuser/.config/nuclei`
- `apkg-build` 通过 `tar --numeric-owner --owner=0 --group=0` 实现用户态零 root 确定性打包
- 内置 `HEALTHCHECK` 同步校验 `node`、`markdownlint-cli2`、`nuclei` 与 `apkg-build`
- Dockerfile 风格维护遵循 [Dockerfile 风格规范](../docs/content/docs/design/dockerfile-style.md)
