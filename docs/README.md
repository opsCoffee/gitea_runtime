# Gitea Runtime 文档站

本目录是 `kenyon/gitea_runtime` 的自包含 Hugo + OINK（`github.com/pgsty/oink`）六维文档子项目，依赖完全收口于 `docs/go.mod`，不污染主仓库。

## 环境要求

- **Hugo Extended**：`v0.170.0` 或更高版本（需 Extended 版）
- **Go**：`1.19+`（仅用于 Hugo 拉取 OINK 模块）
- **Git**：用于 `enableGitInfo` 提取文档最后更新时间

### 安装 Hugo Extended

- **macOS**：`brew install hugo go`
- **Ubuntu / Debian**：从 [Hugo Releases](https://github.com/gohugoio/hugo/releases) 下载 `hugo_extended_<version>_linux-amd64.tar.gz` 并解压至 `~/.local/bin/hugo`
- **Windows**：`winget install Hugo.Hugo.Extended`

## 本地预览

在仓库根目录执行：

```bash
GOWORK=off HUGO_MODULE_WORKSPACE=off hugo serve -s docs
```

启动后访问 `http://localhost:1313/`，修改 `docs/content/` 或 `docs/data/` 会自动热重载。

## 生产构建与校验

在仓库根目录执行完整生产门禁：

```bash
export GOWORK=off HUGO_MODULE_WORKSPACE=off
unset HUGO_MODULE_REPLACEMENTS

# 1. 验证 OINK 模块依赖
hugo mod graph -s docs | grep github.com/pgsty/oink

# 2. 生产级静态构建（必须 0 error / 0 warning）
hugo --cleanDestinationDir --gc --minify --environment production --printPathWarnings -s docs

# 3. 校验无未解析属性行泄漏与 llms.txt 产出
grep -rnE '\{\.(steps|cards|timeline|wide|update)\}' docs/public/ --include='*.html' || true
ls -la docs/public/llms.txt
```

## 排错与主题升级

- **模块拉取超时或 403**：在 `docs/` 目录下执行 `GOPROXY=direct hugo mod tidy` 重新拉取 `github.com/pgsty/oink`。
- **OINK 升级**：在 `docs/` 目录下执行 `hugo mod get github.com/pgsty/oink@vX.Y.Z && hugo mod tidy`，再重新运行生产构建门禁。
- **构建产物隔离**：`docs/public/`、`docs/resources/`、`docs/.hugo_build.lock`、`docs/.hugo_cache/` 均已写入根 `.gitignore`，严禁提交入库。
