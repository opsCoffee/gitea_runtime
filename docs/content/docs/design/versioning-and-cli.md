---
title: 版本契约与 CLI 接口契约
description: 镜像 CalVer 与仓库 SemVer 双轨解耦契约，以及精简后的 scripts/runtimectl.sh 与 justfile 接口约定。
weight: 30
---

## 双轨版本契约

| 维度 | 载体 | 格式 | 适用范围 |
| --- | --- | --- | --- |
| 镜像不可变版本 | Docker Tag & `org.opencontainers.image.version` | UTC CalVer `vYYYYMMDD` | 镜像发布、审计追溯与应急回滚 |
| 镜像滚动版本 | Docker Tag | `latest` | 所有下游 Gitea Actions 业务仓库统一引用 |
| 流水线临时制品 | Docker Tag（不推送） | 7 位短 Commit SHA | `build` -> `test` 跨 Job 传递、结构测试与 Trivy 扫描 |
| 仓库工具链版本 | `VERSION` & `CHANGELOG.md` | SemVer（当前 `2.0.0`） | 仓库架构、CI 门禁与工具链版本演进 |

## `scripts/runtimectl.sh` CLI 契约

在 `2.0.0` 减负演进中，统一入口脚本 `scripts/runtimectl.sh` 收敛为 `build`、`test` 两个核心子命令（原 `security`、`performance`、`optimize`、`pipeline`、`version` 与 `lib/report.sh` 已归档清理，由 CI 门禁与 `justfile` 统一承接）：

| 子命令 | 职责 | 常用选项 |
| --- | --- | --- |
| `build` | 基于 Docker Buildx 构建镜像 | `--only <r1,r2>`、`--platforms <p>`、`--tag <t>`、`--push`、`--no-cache`、`--dry-run` |
| `test` | 容器内最小功能与工具链校验 | `--only <r1,r2>`、`--image-name <repo>`（仅单 runtime）、`--tag <t>`、`--dry-run` |
{.wide}

### 关键约束

- `--only` 接收逗号分隔的 runtime 名称，并自动去重与校验是否在 `SUPPORTED_RUNTIMES`（`base` / `maven` / `latex`）白名单内。
- `test --image-name` 明确禁止与多 runtime 组合使用，防止误将同一镜像名覆盖到不同运行时的测试用例。

## `justfile` 本地开发契约

| 目标 | 职责 | 底层命令 |
| --- | --- | --- |
| `just lint` | 全量静态检查 | `bash -n`、`shellcheck -x`、`hadolint`、YAML 校验、可选 `actionlint`、`verify_dockerfile_safety.sh`、`verify_workflow_config.sh` |
| `just test` / `just smoke` | 冒烟与端到端单测 | `tests/smoke/runtimectl_smoke.sh`、`tests/smoke/apkg_build_test.sh` |
| `just bake *args` | 声明式并发构建 | `docker buildx bake` |
| `just docs-serve` | 文档站本地预览 | `GOWORK=off HUGO_MODULE_WORKSPACE=off hugo serve -s docs` |
| `just docs-build` | 文档站生产构建 | `GOWORK=off HUGO_MODULE_WORKSPACE=off hugo -s docs --gc --minify --cleanDestinationDir --environment production --printPathWarnings` |
{.wide}
