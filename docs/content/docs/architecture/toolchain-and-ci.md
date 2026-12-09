---
title: 分层工具链与 CI/CD 发布架构
description: scripts/ 分层职责划分与 GitHub Actions 构建、测试、发布四阶段流水线。
weight: 20
---

## 分层脚本架构

项目将本地操作与 CI 适配严格收口在 `scripts/` 下，禁止在仓库根目录散落多入口脚本：

```filetree {title="scripts/"}
- scripts/
  - runtimectl.sh               # 唯一 CLI 入口，路由 7 个子命令
  - commands/                   # 单命令单文件实现
    - build.sh                  # Docker Buildx 构建封装
    - test.sh                   # 容器功能与工具链验证
    - security.sh               # Trivy / Grype / Docker Scout 扫描
    - performance.sh            # 镜像体积、层数与启动性能分析
    - optimize.sh               # Dockerfile 静态优化建议报告
    - pipeline.sh               # 串联本地多阶段流水线
    - version.sh                # 仓库 VERSION / CHANGELOG SemVer 管理
  - lib/                        # 可复用共享库
    - config.sh                 # 共享常量（Registry、默认平台、SUPPORTED_RUNTIMES）
    - common.sh                 # 日志、参数校验、命令打印
    - runtime.sh                # runtime 名称解析与镜像命名
    - report.sh                 # Markdown 报告组装
  - ci/                         # GitHub Actions 专用适配层
    - verify_workflow_config.sh # 校验 workflow 与 config.sh 一致性
    - verify_dockerfile_safety.sh # 7 项 Dockerfile 安全红线静态阻断
    - image_env.sh              # 计算并导出 CI 镜像环境变量
    - save_image_artifact.sh    # 导出单平台 tar 制品供 test job 使用
    - load_image_artifact.sh    # 加载 tar 制品到本地 Docker daemon
    - push_release_image.sh     # 推送 CalVer vYYYYMMDD + latest 镜像
```

## GitHub Actions 四阶段流水线

所有镜像构建与发布由 `.github/workflows/build.yml` 在 GitHub Actions 上执行，触发条件包括 `master`/`main` 推送、`v*` 标签、PR 变更（限定 `runtime-*/**`、`scripts/**`、`tests/**` 与 workflow 路径）以及每周一 UTC 02:00 定时重建。

```mermaid
flowchart LR
    A["1. verify-config\n配置一致性 + 安全红线 + CLI 冒烟"] --> B["2. build 矩阵\n单平台 amd64 构建 + 注入 CalVer + 导出 tar"]
    B --> C["3. test 矩阵\n加载 tar + runtimectl test + Trivy SARIF"]
    C --> D["4. push-release (仅主分支 push)\n多架构 buildx push / latex 复用 tar 推送"]
```

### 发布路径差异

- **常规 5 个运行时（`markdown`、`asustor`、`template`、`base`、`maven`）**：`push-release` 阶段通过 `scripts/ci/push_release_image.sh` 执行 `docker buildx build --platform linux/amd64,linux/arm64 --push`，同时写入 `GITEA_VERSION=vYYYYMMDD` 与 `BUILD_DATE`，推送 `:vYYYYMMDD` 与 `:latest`。
- **`latex` 运行时**：因 TinyTeX 编译与镜像体积较大，CI 发布阶段直接下载并复用 `build` 阶段已验证的 `linux/amd64` 制品 tar，核对 OCI `org.opencontainers.image.version` 与 `vYYYYMMDD` 一致后推送 `:vYYYYMMDD` 与 `:latest`。
