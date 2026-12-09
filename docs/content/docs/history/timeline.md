---
title: 项目演进时间轴（2024–2026）
description: 基于真实 git log 整理的关键里程碑、PR #1–#17、6→3 收敛与 2.0.0 工具链演进记录。
weight: 10
---

## 2024：起步与基础运行时探索

- **2024-03-06**（`9b0671f`）：仓库首次提交，建立初始镜像构建流程。
- **2024-06-11**（`183fcfc`）：新增 `asustor` 运行时与早期构建脚本。
- **2024-06-18**（`df84538` / PR #1）：引入 `latex_runtime`，开始支持中文 LaTeX 编译。

## 2025：结构规范化与多架构 CI 落地

- **2025-07-23**（`35bccd1`）：统一目录命名（`markdown_format_runtime` -> `runtime-markdown`、`asustor_runtime` -> `runtime-asustor`、`template_runtime` -> `runtime-template`、`latex_runtime` -> `runtime-latex`）与镜像命名格式 `gitea-runtime-<type>`。
- **2025-08-15 ~ 2025-08-17**（`e4a9557` ~ `b46eaaa`）：大幅简化 TinyTeX 安装链路解决宏包安装失败问题；确立“本地构建导出 tar 工件 -> 加载测试 -> 发布”与多平台构建架构，并对 LaTeX 镜像采取独立发布策略。
- **2025-09-23**（`9970fe3`）：新增 `runtime-maven`（Liberica JDK 17 + Maven + Node.js）。
- **2025-12-24**（`947a53b`）：曾尝试引入 `runtime-claudecode`（后于 2026-11 正式下线）。

## 2026：模块化收口、去 Alpine、供应链加固与 2.0.0 收敛

- **2026-03-28**（`ee2c0b8`、`9ae9987`）：完成脚本模块化重构，统一收口为 `scripts/runtimectl.sh` + `commands/` + `lib/` + `ci/`；统一 Dockerfile 标签与 8 段 H2 README 模板。
- **2026-03-29**（`1ac6f7d`）：GitHub Actions 新增同分支并发取消（`concurrency`）。
- **2026-06-22**（`d5da13a`、`b817676`、`09a3add`）：全量依赖升级；修复 Debian 13 废除 `gnupg2` 虚拟包问题（改用 `gnupg`）；适配 TeX Live 2026 将 `xetex`/`fontspec` 迁至 `collection-xetex`。
- **2026-11-07**（`b4e907c`）：**全面去 Alpine**，统一迁移至 Debian 13 (`trixie-slim`)，正式移除 `runtime-claudecode`，加固 TinyTeX 与 Maven 校验链路。
- **2026-12-09**（PR #2 ~ PR #11）：集中完成供应链与下游契约对齐：
  - **PR #2 & PR #8**：新增零 Python、零 root 原生 Bash `apkg-build`，修复 `-prune` 目录清理、`app_version` LF 规范化与健康检查输出。
  - **PR #3**：清理 `.agent` 过程目录，更新 `.gitignore` 与 `AGENTS.md`。
  - **PR #4 & PR #9**：全量修正 10 项 OCI 标签中的仓库名（`gitea_runtime`）与 `master` 文档链接，增强 `verify_dockerfile_safety.sh` 并排除 `.git` 扫描。
  - **PR #5**：`runtime-maven` 预装 `unzip`，支撑下游 `0xMonkey` Fat JAR Manifest 校验。
  - **PR #6**：`runtime-base` 预装 `rsync`，支撑下游 `kenyon/Posts` 部署同步。
  - **PR #7 & PR #10**：统一全量镜像（含 `latex` 单架构路径）发布版本标识为 UTC CalVer `vYYYYMMDD` + `:latest`。
  - **PR #11**：补齐 `curl` 依赖并补充健康检查与测试校验。
- **2026-12-09**（PR #14 ~ PR #17 & `2.0.0` 里程碑）：
  - **PR #14**：沉淀 `AGENTS.md`、仓库级技能 `.agents/skills/gitea-runtime-dev/SKILL.md` 并搭建自包含 Hugo + OINK 六维文档站。
  - **PR #15**：新增声明式 `docker-bake.hcl`、Hadolint 门禁、`justfile` 与多架构 SBOM/SLSA Provenance 供应链证明。
  - **PR #16**：加固 `apkg-build` 可重现打包并新增端到端单测 `tests/smoke/apkg_build_test.sh` 与 `container-structure-test` 契约文件。
  - **PR #17（运行时 6 → 3 收敛）**：将 `runtime-markdown`、`runtime-template`、`runtime-asustor` 统一并入三阶段构建的非 root `runtime-base`（`appuser:1001`），迁移 `apkg-build` 至 `runtime-base/apkg-build`，全仓收敛为 `base` / `maven` / `latex` 三大运行时。
  - **`2.0.0` 门禁与工具链收口**：CI 补齐 `shellcheck -x`、`apkg_build_test.sh` 与 `container-structure-test` 自动校验；对齐 `justfile` 目标；精简 `runtimectl.sh` 为 `build` / `test` 核心模型（归档清理冗余本地分析子命令与 `lib/report.sh`）；同步 `VERSION`（`2.0.0`）、`CHANGELOG.md` 与 OINK 文档站。
- **2026-12-09**（PR #18 ~ PR #27：脚本减负、CI 实战排障与注册表推送调优）：
  - **PR #18 & PR #19**：删除 6 个冗余子命令/报告脚本与根目录无效 `.dockerignore`（净减约 1,940 行），补齐 CI 门禁（`shellcheck`、`apkg_build_test.sh`、`container-structure-test`）并将 `VERSION` 升至 `2.0.0`。
  - **PR #20 & PR #21**：补充 `docker/setup-qemu-action@v4`、修正 `generate-checksum` 结构测试断言、放开 `schedule`/`v*` 发布触发，并将 `hadolint-action` 切至 `recursive: true`。
  - **PR #22**：修正 `runtime-latex/Dockerfile` 中 TeX Live 包名 `graphicx` -> `graphics`。
  - **PR #23 ~ PR #25**：升级 `node:22.23.5-trixie-slim`、`npm@12.2.3`、`nuclei@v3.11.1`、`markdownlint-cli2@0.24.2`；启用 `limit-severities-for-sarif: true` 并落地 Trivy「OS 硬阻断 + 全量 Library SARIF 审计与 `jq` 摘要」双轨门禁。
  - **PR #26 & PR #27**：针对 Cloudflare 100 MB 单层上传限制（`413 Payload Too Large`），用 `COPY --chown` 与分层拆分重构 `runtime-latex`（精简 `collection-xetex` 为 `xetex`+`fontspec`+`booktabs`+`tools`，TinyTeX 4 层 + Noto CJK 2 层）与 `runtime-maven`（JDK 2 层），并为 `push-release` 开启 `fail-fast: false`。
