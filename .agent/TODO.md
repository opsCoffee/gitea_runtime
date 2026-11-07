# TODO

## 当前任务：无活跃任务

## 已完成（2026-11-07）

### 🧹 完整移除 runtime-claudecode 运行时环境
- [x] 删除 `runtime-claudecode` 目录及相关文件
- [x] 从 `scripts/lib/config.sh`、`scripts/commands/test.sh`、`scripts/commands/performance.sh` 移除 `claudecode`
- [x] 从 `.github/workflows/build.yml` 和 `scripts/ci/verify_workflow_config.sh`、`scripts/ci/verify_dockerfile_safety.sh` 移除 `claudecode`
- [x] 从 `README.md`、`docs/README.md`、`ARCHITECTURE.md`、`AGENTS.md` 移除 `runtime-claudecode` 文档索引与架构说明
- [x] 运行全套本地验证（smoke/shellcheck/verify_workflow_config/verify_dockerfile_safety）全部通过

### 🔴 P0 — 基础镜像替换（Alpine → Debian 13 Trixie Slim）与架构/供应链修复
- [x] 将 5 个 Alpine 运行时（`asustor`、`markdown`、`base`、`claudecode`、`template`）全面迁移至 Debian 13 (`node:22.23.0-trixie-slim` / `golang:1.26-trixie`)，并统一执行 `apt-get update && apt-get upgrade -y`
- [x] 修复 `runtime-latex/Dockerfile` 中硬编码 `x86_64-linux` 路径，通过架构无关软链 `/usr/local/TinyTeX/bin/default` 兼容 `linux/amd64` 与 `linux/arm64`，并默认启用 `TINYTEX_INSTALLER_SHA256` 校验
- [x] 修复 `runtime-claudecode/Dockerfile` 依赖已失效外部 Git 仓库（`kenyon-wong/.claude.git` 404）问题，内置受控 `prepare-commit-msg.sh` 模板并固定 `@modelcontextprotocol/server-sequential-thinking@2025.12.18` 版本
- [x] 锁定 `runtime-markdown` 的 `markdownlint-cli2@0.24.0` 版本及 `runtime-maven` 的 `npm@11.4.2` 版本

### 🟡 P1 — CI 工作流与 `runtimectl` 脚本缺陷修复
- [x] 修复 `.github/workflows/build.yml` 中 Trivy 安全扫描 `continue-on-error: true` 软失败问题，改为 `exit-code: '1'` + `ignore-unfixed: true`，并在 `push-release` 仅按需下载 `latex` 制品
- [x] 修复 `scripts/commands/pipeline.sh` 吞掉子步骤失败状态及 `cleanup()` 无条件执行 `docker image/builder prune -f` 清空宿主全局缓存问题（新增 `--prune` 显式开关）
- [x] 修复 `scripts/commands/optimize.sh` 在工作树生成无实质修改的 `Dockerfile.optimized` 污染问题
- [x] 修复 `scripts/commands/version.sh` 中 `generate_changelog` 硬编码 `tail -n +10` 导致 `CHANGELOG.md` 重复残留头部问题
- [x] 修复 `scripts/commands/performance.sh` 中 Docker v26+ 已废弃的 `{{.VirtualSize}}`、macOS 不兼容的 `date +%s%3N` 及缺少 `numfmt` 时的 `awk` 回退

### 🟢 P2 — 回归测试、文档同步与真机验证
- [x] 增强 `scripts/ci/verify_dockerfile_safety.sh`、`scripts/ci/verify_workflow_config.sh` 与 `tests/smoke/runtimectl_smoke.sh` 回归守卫（完成先红后绿验证）
- [x] 同步更新 `README.md`、7 个 `runtime-*/README.md`、`ARCHITECTURE.md`、`OPTIMIZATION.md`、`docs/DOCKERFILE_STYLE.md` 及各 `runtime-*/.dockerignore`
- [x] 完成 `base`、`asustor`、`markdown`、`claudecode` 本地 Docker 真机构建、`test`、`performance` 与 `optimize` 验证

## 已完成（2026-06-22）
- [x] 全量依赖版本更新（Node.js 22.23.0、Maven 3.9.16、Nuclei v3.1.8→v3.9.0、Go 1.22→1.26、claude-code 2.0.26→2.1.185、TinyTeX 2024.01→2026.04）
