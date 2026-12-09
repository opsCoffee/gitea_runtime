---
title: 分层工具链与 CI/CD 发布架构
description: justfile 开发入口、scripts/ 精简分层职责与 GitHub Actions 构建、结构测试、安全扫描与发布四阶段流水线。
weight: 20
---

## 分层脚本架构与 `justfile` 编排

项目将本地镜像构建与测试收口在精简后的 `scripts/` 下，并通过根目录 `justfile` 编排静态检查、冒烟测试、Buildx Bake 与文档构建，禁止在仓库根目录散落多入口 shell 脚本：

```filetree {title="scripts/"}
- scripts/
  - runtimectl.sh                 # 唯一 CLI 入口，路由 build / test 核心子命令
  - commands/                     # 单命令单文件实现
    - build.sh                    # Docker Buildx 构建封装
    - test.sh                     # 容器功能与工具链验证
  - lib/                          # 可复用共享库
    - config.sh                   # 共享常量（Registry、默认平台、SUPPORTED_RUNTIMES）
    - common.sh                   # 日志、参数校验、命令打印
    - runtime.sh                  # runtime 名称解析与镜像命名
  - ci/                           # GitHub Actions 专用适配层
    - verify_workflow_config.sh   # 校验 workflow 与 config.sh 一致性
    - verify_dockerfile_safety.sh # 7 项 Dockerfile 安全红线静态阻断
    - image_env.sh                # 计算并导出 CI 镜像环境变量
    - save_image_artifact.sh      # 导出单平台 tar 制品供 test job 使用
    - load_image_artifact.sh      # 加载 tar 制品到本地 Docker daemon
    - push_release_image.sh       # 推送 CalVer vYYYYMMDD + latest 镜像
```

根目录 `justfile` 提供标准化开发目标：

- `just lint`：串联 `bash -n`、`shellcheck -x`（动态枚举 `scripts/` 与 `tests/smoke/` 全部 `.sh` 及 `runtime-base/apkg-build`）、`hadolint`、YAML 语法校验、可选 `actionlint`、`verify_dockerfile_safety.sh` 与 `verify_workflow_config.sh`。
- `just test`（别名 `just smoke`）：运行 `tests/smoke/runtimectl_smoke.sh` 与 `tests/smoke/apkg_build_test.sh`。
- `just bake *args`：调用 `docker buildx bake` 并发构建镜像。
- `just docs-serve` / `just docs-build`：预览与生产构建自包含 Hugo + OINK 文档站。

## GitHub Actions 四阶段流水线

所有镜像构建与发布由 `.github/workflows/build.yml` 在 GitHub Actions 上执行，触发条件包括 `master`/`main` 推送、`v*` 标签、PR 变更（限定 `runtime-*/**`、`scripts/**`、`tests/**`、`docker-bake.hcl`、`.hadolint.yaml` 与 workflow 路径）以及每周一 UTC 02:00 定时重建。

```mermaid
flowchart LR
    A["1. verify-config\n配置/安全/Hadolint/ShellCheck + 冒烟与 apkg 单测"] --> B["2. build 矩阵\n单平台 amd64 构建 + container-structure-test + 导出 tar"]
    B --> C["3. test 矩阵\n加载 tar + runtimectl test + Trivy 双轨扫描"]
    C --> D["4. push-release (主分支/v*标签/定时)\nQEMU + 多架构 buildx push (SBOM/Provenance) / latex 复用 tar 推送"]
```

### 发布路径差异

- **多架构运行时（`base`、`maven`）**：`push-release` 阶段先执行 `docker/setup-qemu-action@v4` 注册 `arm64` 模拟器并开启 `fail-fast: false`，再通过 `docker/build-push-action@v6` 执行 `linux/amd64,linux/arm64` 多架构构建、附加 SBOM 与 SLSA provenance，写入 `GITEA_VERSION=vYYYYMMDD` 与 `BUILD_DATE`，推送 `:vYYYYMMDD` 与 `:latest`（支持主分支 push、`v*` 标签与每周定时触发）。
- **`latex` 运行时**：因 TinyTeX 编译与镜像体积较大，CI 发布阶段直接下载并复用 `build` 阶段已验证的 `linux/amd64` 制品 tar，经 `scripts/ci/push_release_image.sh` 核对 OCI `org.opencontainers.image.version` 与 `vYYYYMMDD` 一致后推送 `:vYYYYMMDD` 与 `:latest`。

## 并发控制与制品存储回收策略

为避免调试阶段频繁提交造成 GitHub Actions runner 排队消耗与并发推送竞争，并尽量压缩临时镜像 tar 制品对 GitHub 存储配额的占用，流水线采用以下策略：

- **同分支抢占取消（防资源竞争）**：workflow 顶层设置 `concurrency.group: ${{ github.workflow }}-${{ github.ref }}` 与 `cancel-in-progress: true`，同一分支（含 `master`）有新提交时立即取消前序在途运行，避免连续合入反复空转消耗配额，同时天然消除并发推送 `:latest` 的竞态。
- **路径过滤（零无效触发）**：`push` 与 `pull_request` 严格限定仅在 `.github/workflows/build.yml`、`.hadolint.yaml`、`docker-bake.hcl`、`scripts/**`、`tests/**`、`runtime-*/**` 变更时触发，纯文档与规范更新不会启动镜像构建；保留 `workflow_dispatch` 支持按需手动触发。
- **最短保留期 + 即时清理双保险**：`build` 阶段上传的 `*-image` 临时 tar 制品设置 GitHub Actions 允许的最短过期时间 `retention-days: 1` 作为兜底；同时在流水线末段运行 `cleanup-artifacts` job（`if: always()`，仅在该 job 授予 `actions: write` 最小权限），无论构建/测试/发布成功或失败，均通过 GitHub API 立即删除本次运行产出的临时 `*-image` 制品。
