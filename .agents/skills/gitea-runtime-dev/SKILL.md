---
name: gitea-runtime-dev
description: "kenyon/gitea_runtime 仓库开发与维护标准作业程序（SOP）。在新增或修改 runtime-* 运行时镜像、调整 scripts/runtimectl.sh 工具链、更新 .github/workflows/build.yml、核对 OCI 标签与安全校验红线、或评估下游消费者跨仓影响时使用。"
---

# gitea-runtime-dev

本技能沉淀 `kenyon/gitea_runtime` 仓库（版本 `2.0.0`）的完整研发、校验与跨仓协作 SOP，确保所有运行时镜像改动符合安全门禁、多架构兼容与版本契约。

## 1. 新增或修改 Runtime 检查清单

在修改现有 `runtime-<name>` 或新增运行时之前，按以下顺序逐项确认：

1. **基础镜像选型**：严禁使用任何 Alpine 镜像；Node.js 系运行时统一使用 `node:22.23.5-trixie-slim`，Java 系使用 `bellsoft/liberica-openjdk-debian:17`。
2. **用户权限策略**：全部 3 个运行时（`base` / `maven` / `latex`）一律创建并使用统一非 root 用户 `appuser`（UID/GID `1001`），不再保留任何 `root` 运行时特例。
3. **版本锁定与校验**：
   - 全局 `npm install -g` 必须显式固定版本号（如 `markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION}`）；
   - Go 工具安装必须显式固定版本标签（如 `@${NUCLEI_VERSION}`）；
   - 远程下载二进制或安装脚本必须先落盘并执行 `sha256sum -c` / `sha512sum -c` 校验。
4. **同步配置清单**（新增或调整 runtime 时）：
   - `scripts/lib/config.sh` 中的 `SUPPORTED_RUNTIMES`（当前为 `base maven latex`）；
   - `docker-bake.hcl` 中的 `group "default"` 与对应 `target`；
   - `.github/workflows/build.yml` 中的 `build`、`test`、`push-release` 三个矩阵（`verify-config` 的 Hadolint 已启用 `recursive: true` 自动扫描）；
   - `scripts/commands/test.sh` 中对应 runtime 的功能校验分支；
   - `tests/structure/runtime-<name>.yaml`（由 CI `build` 阶段的 `container-structure-test` 自动校验）与 `tests/smoke/runtimectl_smoke.sh`；
   - 对应 `runtime-<name>/README.md`（严格 8 段 H2 模板，0 Emoji）、根 `README.md` 与 `docs/content/docs/architecture/runtimes.md`。
5. **严禁通过 Gitea CI 构建镜像**：所有镜像构建与推送必须走 `.github/workflows/build.yml` 的 GitHub Actions 流水线。

## 2. Dockerfile 标准模板与 10 项 OCI 标签契约

### 标准节顺序

1. 文件头说明注释
2. 顶层 `ARG`（供 `FROM` 使用）
3. `FROM`（多阶段时显式命名 `AS go-builder` / `AS node-builder` / `AS tex-builder`）
4. Stage 内重新声明该阶段需要的 `ARG`（严禁依赖跨 stage 隐式作用域）
5. 10 项标准 OCI `LABEL`
6. 公共环境变量（固定顺序：`DEBIAN_FRONTEND`、`LANG`、`LANGUAGE`、`LC_ALL`、`TZ`、运行时特有变量）
7. 依赖安装（`apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends ... && apt-get clean && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*`）
8. 文件复制与非 root 用户创建（统一 `appuser:1001`）
9. `WORKDIR` -> `USER` -> `HEALTHCHECK` -> `CMD`

### 10 项必选 OCI 标签契约

所有运行时镜像均须声明以下完整 10 项标签（注意仓库真实名为下划线 `gitea_runtime`，文档链接指向 `master` 分支）：

```dockerfile
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime <Name>" \
      org.opencontainers.image.description="<concise description>" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-<name>/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"
```

## 3. 安全校验规则（`verify_dockerfile_safety.sh`）

以下 7 类写法会被 CI 静态门禁直接阻断（校验器自带正例自检，不可绕过）：

1. `curl ... | sh` / `bash` / `/bin/sh` / `/bin/bash` / `ash` 管道执行远程脚本；
2. `wget ... | sh` / `bash` 管道执行远程脚本；
3. 构建阶段引用 `$GITHUB_WORKSPACE`；
4. `FROM` 使用任何 `alpine` 基础镜像；
5. `runtime-latex` 硬编码 `TinyTeX/bin/x86_64-linux` 路径（必须通过 `TinyTeX/bin/default` 软链）；
6. `runtime-latex` 中 `ARG TINYTEX_INSTALLER_SHA256=` 为空；
7. 全局 `npm install -g` 使用 `npm@latest` 或未指定版本的 `markdownlint-cli2`。

## 4. `justfile` 与 `runtimectl.sh` 统一命令用法

```bash
# 1. 本地门禁与冒烟回归（推荐统一入口）
just lint
just test

# 2. 构建镜像（支持逗号分隔多 runtime 与 dry-run）
./scripts/runtimectl.sh build --only base --platforms linux/amd64 --tag dev
./scripts/runtimectl.sh build --only base,maven --dry-run

# 3. 容器功能与结构契约测试
./scripts/runtimectl.sh test --only base --tag dev
./scripts/runtimectl.sh test --only maven --image-name git.httpx.online/kenyon/gitea-runtime-maven --tag dev
container-structure-test test --image git.httpx.online/kenyon/gitea-runtime-base:dev --config tests/structure/runtime-base.yaml

# 4. 声明式并发构建与 OINK 文档站构建
just bake --print
just docs-build
```

## 5. 本地静态门禁与回归验证步骤

每次提交前按顺序执行：

```bash
# 第一层：静态安全、Hadolint、ShellCheck、YAML 与 actionlint 门禁
just lint

# 第二层：CLI 冒烟与 apkg-build 端到端单元测试
just test

# 第三层：Dockerfile 改动时的真机构建、结构契约与功能测试
./scripts/runtimectl.sh build --only <runtime> --platforms linux/amd64 --tag test-local
container-structure-test test --image git.httpx.online/kenyon/gitea-runtime-<runtime>:test-local --config tests/structure/runtime-<runtime>.yaml
./scripts/runtimectl.sh test --only <runtime> --tag test-local

# 第四层：若改动了 docs/，运行 OINK 生产构建门禁（验证完毕后清理生成目录）
just docs-build
```

## 6. 跨仓影响评估清单

修改任一运行时工具链、默认用户、工作目录或基础镜像版本前，必须核对对应下游消费者：

- `runtime-base` -> `kenyon/MyDict`、`kenyon/Posts`、`kenyon/MyTemplates`、`AsustorAppCentral/adm-apps`（统一非 root `appuser:1001`；关注 `node`、`npm`、`markdownlint-cli2` 及其 `.mjs` 软链、`apkg-build`、`awk`、`git`、`openssh-client`、`rsync`、`curl`、`jq`、`zip`、`unzip`、`shellcheck`、`python3`；`nuclei` 与 `tplctl` 改由下游 CI 按需下载）
- `runtime-maven` -> `0xMonkey` 组织 6 仓（`.profile-private`、`BurpFastJsonScan`、`BurpShiroPassiveScan`、`DetSql`、`kmain`、`onescan`；关注 JDK 17、`mvn`、`unzip`、`/home/appuser/.m2` 写权限）
- `runtime-latex` -> `kenyon/MyResume`（关注 `xelatex`、`fonts-noto-cjk`、`xecjk`、`ctex`）

**发布顺序硬规则**：若下游 PR 依赖本仓新增工具，必须先合并本仓 PR、等待 GitHub Actions 将新 `:latest` 与 `:vYYYYMMDD` 镜像推送至 `git.httpx.online/kenyon` 后，再合入下游 PR。

## 7. CI/CD 与注册表推送排错清单（真实踩坑沉淀）

遇到 GitHub Actions 镜像构建、扫描或推送至 `git.httpx.online` 异常时，优先按以下已验证规律排查：

| 现象 / 报错 | 真实根因 | 标准解法 |
| --- | --- | --- |
| Gitea Push Mirror 推送 GitHub 报 `HTTP 403 Permission denied` | GitHub Fine-grained PAT 缺少 `Contents` 或 `Workflows` 写权限（`Actions` 权限不可修改 `.github/workflows/`） | 在 PAT 的 Repository permissions 中开启 `Contents: Read and write` 与 `Workflows: Read and write` |
| `hadolint-action` 报 `withBinaryFile: does not exist` | `inputs.dockerfile` 仅接受单个文件路径，空格拼接多路径会被当成单个文件名 | 移除 `dockerfile:` 列表，改为 `recursive: true` |
| `push-release` 构建 `linux/arm64` 报 `exec format error` | `ubuntu-latest`（amd64）缺少 QEMU binfmt 模拟器 | 在 `docker/setup-buildx-action@v4` 之前增加 `docker/setup-qemu-action@v4`，并开启 `strategy.fail-fast: false` |
| `container-structure-test` 校验工具失败（如 `generate-checksum -version` 返回 `1`） | 上游 CLI 不支持 `-version`（`generate-checksum` 参数 `< 2` 即以退出码 `1` 输出 `Usage:`） | 实查上游源码确认真实退出码，改为 `args: []`、`expectedError: ["Usage:"]`、`exitCode: 1` 并配合 `isExecutableBy: "any"` |
| `tlmgr install` 报 `exit code 1` 或 `latex` 镜像膨胀至 > 500 MB | TeX Live 中 `graphicx.sty` 属于 `graphics` 包；`collection-xetex` 会额外拉取 48+ 无关多语种/日文引擎 | 使用 `graphics` 及精准宏包集 `xetex`、`fontspec`、`iftex`、`booktabs`、`tools`（含 `tabularx`）替代 `collection-xetex` |
| Trivy `format: 'sarif'` 莫名 `exit code 1` 且日志无 CVE 详情 | 未设置 `limit-severities-for-sarif: true` 时 `trivy-action` 会 `unset TRIVY_SEVERITY` 扫描全级别；且 `npm`/`nuclei` 传递依赖更新节奏不受控 | 采用双轨门禁：`vuln-type: 'os'` + `exit-code: '1'` 硬守 OS 底线；`vuln-type: 'os,library'` + `format: 'sarif'` + `limit-severities-for-sarif: true` + `exit-code: '0'` 审计并用 `jq` 输出日志摘要 |
| 推送至 `git.httpx.online` 报 `413 Payload Too Large` | Cloudflare 代理限制单次 HTTP `PUT` ≤ 100 MB；`COPY` + `RUN chown -R` 会复制双倍大层 | 统一改用 `COPY --chown=appuser:nodejs`，并在构建阶段按体积确定性分桶且附带构建期 `gzip -1 ≤ 80 MB` 门禁（`runtime-latex`：Noto CJK 4 桶 + TinyTeX 6 桶；`runtime-maven`：JDK 2 层），保证每层压缩体积远低于 100 MB |
