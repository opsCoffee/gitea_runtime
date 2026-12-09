---
name: gitea-runtime-dev
description: "kenyon/gitea_runtime 仓库开发与维护标准作业程序（SOP）。在新增或修改 runtime-* 运行时镜像、调整 scripts/runtimectl.sh 工具链、更新 .github/workflows/build.yml、核对 OCI 标签与安全校验红线、或评估下游消费者跨仓影响时使用。"
---

# gitea-runtime-dev

本技能沉淀 `kenyon/gitea_runtime` 仓库的完整研发、校验与跨仓协作 SOP，确保所有运行时镜像改动符合安全门禁、多架构兼容与版本契约。

## 1. 新增或修改 Runtime 检查清单

在修改现有 `runtime-<name>` 或新增运行时之前，按以下顺序逐项确认：

1. **基础镜像选型**：严禁使用任何 Alpine 镜像；Node.js 系运行时统一使用 `node:22.23.0-trixie-slim`，Java 系使用 `bellsoft/liberica-openjdk-debian:17`。
2. **用户权限策略**：全部 3 个运行时（`base` / `maven` / `latex`）一律创建并使用统一非 root 用户 `appuser`（UID/GID `1001`），不再保留任何 `root` 运行时特例。
3. **版本锁定与校验**：
   - 全局 `npm install -g` 必须显式固定版本号（如 `markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION}`）；
   - Go 工具安装必须显式固定版本标签（如 `@${NUCLEI_VERSION}`）；
   - 远程下载二进制或安装脚本必须先落盘并执行 `sha256sum -c` / `sha512sum -c` 校验。
4. **同步配置清单**（新增或调整 runtime 时）：
   - `scripts/lib/config.sh` 中的 `SUPPORTED_RUNTIMES`（当前为 `base maven latex`）；
   - `docker-bake.hcl` 中的 `group "default"` 与对应 `target`；
   - `.github/workflows/build.yml` 中的 `verify-config` Hadolint 列表及 `build`、`test`、`push-release` 三个矩阵；
   - `scripts/commands/test.sh` 与 `scripts/commands/performance.sh` 中对应 runtime 的分支；
   - `tests/structure/runtime-<name>.yaml` 与 `tests/smoke/runtimectl_smoke.sh`；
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

## 4. `runtimectl.sh` 统一命令用法

```bash
# 1. 构建镜像（支持逗号分隔多 runtime 与 dry-run）
./scripts/runtimectl.sh build --only base --platforms linux/amd64 --tag dev
./scripts/runtimectl.sh build --only base,maven --dry-run

# 2. 功能与冒烟测试
./scripts/runtimectl.sh test --only base --tag dev
./scripts/runtimectl.sh test --only maven --image-name git.httpx.online/kenyon/gitea-runtime-maven --tag dev

# 3. 安全扫描 / 性能分析 / 优化建议 / 全链路流水线
./scripts/runtimectl.sh security --only base --dry-run
./scripts/runtimectl.sh performance --only base --analyze-only --report-dir /tmp/perf
./scripts/runtimectl.sh optimize --only base --report-file /tmp/opt.md
./scripts/runtimectl.sh pipeline --only base,maven --quick

# 4. 仓库 SemVer 版本管理（与镜像 CalVer vYYYYMMDD 解耦）
./scripts/runtimectl.sh version current
```

## 5. 本地静态门禁与回归验证步骤

每次提交前按顺序执行：

```bash
# 第一层：静态安全、Hadolint 与配置一致门禁
./scripts/ci/verify_dockerfile_safety.sh
./scripts/ci/verify_workflow_config.sh
hadolint --config .hadolint.yaml --failure-threshold error runtime-*/Dockerfile

# 第二层：Shell 语法、ShellCheck 与 CLI / apkg-build 冒烟回归
bash -n scripts/runtimectl.sh scripts/commands/*.sh scripts/lib/*.sh scripts/ci/*.sh tests/smoke/*.sh runtime-base/apkg-build
shellcheck -x scripts/runtimectl.sh scripts/commands/*.sh scripts/lib/*.sh scripts/ci/*.sh tests/smoke/*.sh runtime-base/apkg-build
bash ./tests/smoke/runtimectl_smoke.sh
bash ./tests/smoke/apkg_build_test.sh

# 第三层：Dockerfile 改动时的真机构建与功能测试
./scripts/runtimectl.sh build --only <runtime> --platforms linux/amd64 --tag test-local
./scripts/runtimectl.sh test --only <runtime> --tag test-local

# 第四层：若改动了 docs/，运行 OINK 生产构建门禁
GOWORK=off HUGO_MODULE_WORKSPACE=off hugo --cleanDestinationDir --gc --minify --environment production --printPathWarnings -s docs
```

## 6. 跨仓影响评估清单

修改任一运行时工具链、默认用户、工作目录或基础镜像版本前，必须核对对应下游消费者：

- `runtime-base` -> `kenyon/MyDict`、`kenyon/Posts`、`kenyon/MyTemplates`、`AsustorAppCentral/adm-apps`（统一非 root `appuser:1001`；关注 `node`、`npm`、`markdownlint-cli2` 及其 `.mjs` 软链、`nuclei`、`generate-checksum`、`apkg-build`、`awk`、`git`、`openssh-client`、`rsync`、`curl`、`jq`、`zip`、`unzip`、`shellcheck`、`python3`）
- `runtime-maven` -> `0xMonkey` 组织 6 仓（`.profile-private`、`BurpFastJsonScan`、`BurpShiroPassiveScan`、`DetSql`、`kmain`、`onescan`；关注 JDK 17、`mvn`、`unzip`、`/home/appuser/.m2` 写权限）
- `runtime-latex` -> `kenyon/MyResume`（关注 `xelatex`、`fonts-noto-cjk`、`xecjk`、`ctex`）

**发布顺序硬规则**：若下游 PR 依赖本仓新增工具，必须先合并本仓 PR、等待 GitHub Actions 将新 `:latest` 与 `:vYYYYMMDD` 镜像推送至 `git.httpx.online/kenyon` 后，再合入下游 PR。
