# 变更日志

本文档记录了项目的所有重要变更。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)，
版本控制遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [未发布]

### 新增
### 变更
### 修复
### 移除

## [2.0.0] - 2026-12-09

### 新增
- 声明式 `docker-bake.hcl` 并发构建编排与仓库根目录 `justfile` 统一开发入口（`bake`、`lint`、`test`、`docs-serve`、`docs-build`）
- 面向三大运行时的 `container-structure-test` 结构契约测试（`tests/structure/runtime-{base,maven,latex}.yaml`）并接入 CI `build` 阶段自动门禁
- 零 Python、零 root 原生 Bash `apkg-build` 可重现打包工具（迁至 `runtime-base/apkg-build`）及端到端单元测试 `tests/smoke/apkg_build_test.sh`
- 自包含 Hugo + OINK 六维文档站（`docs/`）与仓库级开发规范（`AGENTS.md`、`.agents/skills/gitea-runtime-dev/SKILL.md`）
- CI `verify-config` 阶段补齐 Hadolint、`shellcheck -x` 动态脚本静态检查与 `apkg_build_test.sh` 单测门禁，多架构发布路径启用 SBOM 与 SLSA Provenance 供应链证明

### 变更
- **运行时 6 → 3 架构收敛**：将原 `runtime-markdown`、`runtime-template`、`runtime-asustor` 统一合并至三阶段构建的 `runtime-base`，与 `runtime-maven`、`runtime-latex` 组成现役三大运行时
- **全量非 root 安全基线**：全仓 3 个运行时统一使用 `appuser`（UID/GID `1001`），彻底消除 `nextjs` 命名漂移与原 `runtime-asustor` 的 `root` 特例
- 全面去 Alpine 并统一基于 Debian Trixie Slim（`node:22.23.0-trixie-slim` / `debian:13-slim`）与 `bellsoft/liberica-openjdk-debian:17`
- 确立镜像 UTC CalVer（`vYYYYMMDD` + `:latest`）与仓库工具链 SemVer（`VERSION`）双轨解耦版本契约
- 精简 `scripts/runtimectl.sh` CLI 模型为 `build` / `test` 核心子命令，并收敛根 `.dockerignore` 与各运行时 `.dockerignore` 构建上下文

### 修复
- 全量修正 10 项 OCI 标签仓库地址（`kenyon/gitea_runtime`）与 `master` 分支文档链接
- 加固 `apkg-build` 可重现性：强制 LF 换行、拒绝 UTF-8 BOM、`-prune` 清理 `.git`、`tar --numeric-owner --owner=0 --group=0` 与 ZIP+tar 完整性自检
- 修复 `runtime-latex` 的 TinyTeX 多架构路径解耦（`TinyTeX/bin/default`）与 TeX Live 2026 `collection-xetex` 适配

### 移除
- 移除已合并或下线的独立运行时目录：`runtime-markdown`、`runtime-template`、`runtime-asustor`、`runtime-claudecode`
- 清理冗余的本地分析子命令（`security`、`performance`、`optimize`、`pipeline`、`version`）与 `scripts/lib/report.sh`，由 CI 门禁与 `justfile` 统一承接

## [1.0.0] - 2025-01-15

### 新增
- 版本管理系统和语义化版本控制
- 完整的自动化工具链（构建、测试、安全扫描、性能监控）
- 四个专门的运行时环境：
  - runtime-markdown: Markdown 格式化运行时
  - runtime-asustor: ASUSTOR 应用运行时  
  - runtime-template: 安全模板处理运行时
  - runtime-latex: LaTeX 文档处理运行时
- 多阶段构建优化镜像大小
- 安全最佳实践（非root用户、健康检查）
- 多工具安全扫描集成（Trivy、Grype、Docker Scout）
- 性能监控和基准测试
- 自动化优化分析和建议
- 完整的文档和使用示例

### 变更
- 统一项目结构和命名规范
- 优化 Dockerfile 风格和安全配置
- 改进构建脚本支持更多功能

### 修复
- 无

### 移除
- 无