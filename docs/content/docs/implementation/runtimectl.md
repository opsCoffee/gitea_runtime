---
title: runtimectl.sh 分层脚本体系
description: 精简入口路由、共享库解耦、CI 适配层与 justfile 编排的设计实现。
weight: 10
---

在 2026-03-28 的模块化重构（提交 `ee2c0b8`）之前，仓库根目录曾分散着多份独立的构建与测试脚本，重复维护 Registry 地址、runtime 列表和参数解析。重构并在 `2.0.0` 进一步减负后，形成了精简清晰的三层结构（原冗余子命令 `security`、`performance`、`optimize`、`pipeline`、`version` 与 `lib/report.sh` 已归档清理，安全扫描与多阶段编排由 CI 与 `justfile` 统一承接）：

## 1. 入口层（`scripts/runtimectl.sh`）

- 校验核心子命令白名单（`build|test`）；
- 通过 `exec bash "$SCRIPT_DIR/commands/${command_name}.sh" "$@"` 将控制权与参数透传给对应子命令，保证退出码与信号处理透明。

## 2. 共享库层（`scripts/lib/`）

- `config.sh`：唯一真相源常量，定义 `DEFAULT_REGISTRY="git.httpx.online/kenyon"`、`DEFAULT_PLATFORMS="linux/amd64,linux/arm64"`、`SUPPORTED_RUNTIMES=(base maven latex)`。
- `common.sh`：提供彩色日志、错误退出 `error_exit`、必选参数校验 `require_value` 与命令打印工具。
- `runtime.sh`：提供 `validate_runtime_name`、`parse_runtime_list`（支持逗号分隔与去重）、`resolve_target_runtimes`、`runtime_context_dir` 与 `runtime_image_repo`，并内置 `GITEA_RUNTIME_RUNTIME_SH_LOADED` 防重复加载守卫。

## 3. CI 适配层（`scripts/ci/`）

将 GitHub Actions 所需的环境变量计算、tar 制品导出/导入与发布推送全部脚本化：

- `verify_workflow_config.sh` / `verify_dockerfile_safety.sh`：静态校验 workflow 与 `config.sh` 的 SSOT 一致性，以及 7 项 Dockerfile 安全红线。
- `image_env.sh`：将 `IMAGE_REPO`、`IMAGE_REF`、`IMAGE_TAR`、`SARIF_FILE` 写入 `$GITHUB_ENV`。
- `save_image_artifact.sh` / `load_image_artifact.sh`：跨 `build` 与 `test` Job 传递本地单平台镜像 tar，避免未通过测试的镜像提前推送到 Registry。
- `push_release_image.sh`：在 `latex` 单架构发布路径复用已验证 tar 并核对 OCI `version` 标签，统一输出 `:vYYYYMMDD` 与 `:latest`；`base` 与 `maven` 则在 `push-release` 阶段执行多架构 `linux/amd64,linux/arm64` 构建推送并附加 SBOM 与 SLSA provenance。
