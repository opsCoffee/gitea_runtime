# LaTeX 文档处理运行时

## 定位

用于 LaTeX 文档编译与中文排版，适合需要 `xelatex`、TinyTeX 和 Node.js 的任务。

## 镜像信息

| 项目 | 值 |
| --- | --- |
| 基础镜像 | `node:22.23.5-trixie-slim` |
| 默认用户 | `appuser` |
| 工作目录 | `/app` |
| 默认命令 | `bash -c "xelatex --version && echo 'TinyTeX is ready!'"` |
| 关键工具 | `xelatex`, `tlmgr`, `node`, `npm` |

## 构建

```bash
docker buildx build -t gitea-runtime-latex:latest ./runtime-latex
./scripts/runtimectl.sh build --only latex
```

Dockerfile 内置 `TINYTEX_INSTALLER_SHA256` 默认校验值；如需覆盖安装脚本校验和，可显式传入：

```bash
docker buildx build \
  --build-arg TINYTEX_INSTALLER_SHA256=<sha256> \
  -t gitea-runtime-latex:latest \
  ./runtime-latex
```

## 最小验证

```bash
./scripts/runtimectl.sh test --only latex
```

## 常用用法

```bash
docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-latex:latest xelatex document.tex

docker run --rm -v "$(pwd):/workspace" -w /workspace \
  gitea-runtime-latex:latest node script.js
```

## 在 Gitea Actions 中使用

```yaml
jobs:
  latex-build:
    runs-on: ubuntu-latest
    container:
      image: git.httpx.online/kenyon/gitea-runtime-latex:latest
    steps:
      - uses: actions/checkout@v4
      - run: xelatex document.tex
```

## 预装工具与环境

- 环境变量：`DEBIAN_FRONTEND`、`LANG`、`LANGUAGE`、`LC_ALL`、`TZ`、`PATH`（含 `/usr/local/TinyTeX/bin/default`）
- 运行工具：`xelatex`、`tlmgr`、`node`、`npm`、`perl`、`curl`、`bash`
- 字体与中文支持：`fonts-liberation`、`fonts-noto-cjk`、`xecjk`、`ctex`、`xetex`、`fontspec`、`booktabs`、`tools`

## 安全与维护

- 以非 root 用户 `appuser` 运行
- TinyTeX 安装链路采用“下载到文件 -> SHA256 校验 -> 显式执行”，并通过 `TinyTeX/bin/default` 软链兼容多架构
- Dockerfile 风格维护遵循 [Dockerfile 风格规范](../docs/content/docs/design/dockerfile-style.md)
