# 进度记录

## 2026-11-07

### 任务：完整移除 runtime-claudecode 运行时环境 ✅ 已完成

- **时间戳**: 2026-11-07
- **背景**: 响应用户指令，彻底移除 `runtime-claudecode` 运行时及其在工程各脚本、工作流、测试、文档中的全部关联配置。

### 执行清单
- [x] 删除 `runtime-claudecode` 目录及相关文件
- [x] 从 `scripts/lib/config.sh`、`scripts/commands/test.sh`、`scripts/commands/performance.sh` 移除 `claudecode`
- [x] 从 `.github/workflows/build.yml` 和 `scripts/ci/verify_workflow_config.sh`、`scripts/ci/verify_dockerfile_safety.sh` 移除 `claudecode`
- [x] 从 `README.md`、`docs/README.md`、`ARCHITECTURE.md`、`AGENTS.md` 移除 `runtime-claudecode` 文档索引与架构说明
- [x] 运行全套本地验证（smoke/shellcheck/verify_workflow_config/verify_dockerfile_safety）全部通过

---

### 任务：全仓审查问题系统性修复与 Alpine 基础镜像替换 ✅ 已完成

- **时间戳**: 2026-11-07
- **背景**: 基于 `/check` 审查结论与近期 Alpine (`musl`) 安全风险，将全部 5 个 Alpine 运行时统一替换为 Debian 13 (`trixie-slim`)，并系统性解决 Dockerfile 多架构/供应链风险、CI 软失败、`runtimectl` 脚本缺陷及文档漂立。

### 第一部分：基础镜像替换与 Dockerfile 加固
- [x] `runtime-asustor`: `alpine:3.24` → `node:22.23.0-trixie-slim`（保留 `root` 用户，复用官方 Node/npm 避免 Debian `apt` 200+ 依赖拆包膨胀）
- [x] `runtime-markdown`: `node:lts-alpine3.24` → `node:22.23.0-trixie-slim`，锁定 `markdownlint-cli2@0.24.0`
- [x] `runtime-base`: `node:22.23.0-alpine` → `node:22.23.0-trixie-slim`，修正 `image.documentation` 标签指向 `runtime-base/README.md`
- [x] `runtime-claudecode`: `node:22.23.0-alpine` → `node:22.23.0-trixie-slim`，内置 `prepare-commit-msg.sh` 替代已 404 的 `kenyon-wong/.claude.git` 外部克隆，锁定 `@modelcontextprotocol/server-sequential-thinking@2025.12.18`
- [x] `runtime-template`: `golang:1.26-alpine` + `node:22.23.0-alpine` → `golang:1.26-trixie` + `node:22.23.0-trixie-slim`
- [x] `runtime-latex`: 通过 `/usr/local/TinyTeX/bin/default` 软链消除 `x86_64-linux` 硬编码路径，兼容 `arm64`，并补齐默认 `TINYTEX_INSTALLER_SHA256`
- [x] `runtime-maven`: 锁定 `npm@11.4.2` 替代浮动 `npm@latest`，补充 `apt-get upgrade -y`

### 第二部分：CI 与 `runtimectl` 脚本修复
- [x] `.github/workflows/build.yml`: Trivy 扫描启用 `exit-code: '1'` + `ignore-unfixed: true`，移除 `continue-on-error: true`；`push-release` 仅在 `latex` 时下载 tar 制品
- [x] `scripts/commands/pipeline.sh`: 修复子步骤失败返回 `0` 吞掉错误的 bug；移除默认无差别执行的 `docker builder/image prune -f`，改为显式 `--prune` 触发
- [x] `scripts/commands/optimize.sh`: 移除在工作树复制生成未修改 `Dockerfile.optimized` 的污染行为
- [x] `scripts/commands/version.sh`: 使用 `awk` 定位历史版本段落，修复 `tail -n +10` 重复残留 `[未发布]` 标题的 bug
- [x] `scripts/commands/performance.sh`: 移除 Docker v26+ 废弃的 `{{.VirtualSize}}`，用跨平台毫秒函数替代 `date +%s%3N`，并为 `numfmt` 提供 `awk` 回退

### 第三部分：验证结果
- [x] 回归测试先红后绿验证（`verify_dockerfile_safety.sh`、`verify_workflow_config.sh`、`runtimectl_smoke.sh`）
- [x] `bash -n` 与 `shellcheck -x` 全部通过（0 警告）
- [x] 本地 Docker 真机构建与测试通过：`base`、`asustor`、`markdown`、`claudecode`（`build` + `test` + `performance` + `optimize`）

---

## 2026-06-22

### 任务：全量依赖版本更新 ✅ 已完成
- **15 文件，34 insertions / 34 deletions**
- 全部 7 个 runtime 的 Dockerfile 和 README 已同步
