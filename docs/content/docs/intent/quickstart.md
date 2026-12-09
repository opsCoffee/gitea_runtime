---
title: 快速上手
description: 在本地运行静态门禁、构建与测试运行时镜像，以及在 Gitea Actions 中引用镜像。
weight: 10
---

## 前置依赖

- Docker 20.10+ 与 Docker Buildx（构建与功能测试需要）
- Bash 4+、Git、`shellcheck`、`hadolint`（静态门禁与脚本检查需要）
- 可选：`numfmt` / `bc`（用于 `runtimectl.sh performance`）

## 本地跑通一条验证链路

1. ### 运行静态安全与配置门禁

   无需启动 Docker 即可完成仓库配置一致性、Dockerfile 安全红线与 CLI / `apkg-build` 冒烟回归：

   ```bash
   ./scripts/ci/verify_workflow_config.sh
   ./scripts/ci/verify_dockerfile_safety.sh
   bash ./tests/smoke/runtimectl_smoke.sh
   bash ./tests/smoke/apkg_build_test.sh
   ```

2. ### 预览或真实构建目标运行时

   使用统一入口 `scripts/runtimectl.sh`，先通过 `--dry-run` 预览命令，再针对单个运行时执行单平台真实构建：

   ```bash
   ./scripts/runtimectl.sh build --only base,maven --dry-run
   ./scripts/runtimectl.sh build --only base --platforms linux/amd64 --tag dev
   ```

3. ### 执行镜像功能测试

   构建完成后对目标标签执行容器内功能验证：

   ```bash
   ./scripts/runtimectl.sh test --only base --tag dev
   ```

4. ### 在下游 Gitea Actions 中使用

   所有下游业务仓库统一引用 `:latest` 滚动标签（日期标签 `vYYYYMMDD` 仅用于回滚与审计）：

   ```yaml
   jobs:
     build:
       runs-on: ubuntu-latest
       container:
         image: git.httpx.online/kenyon/gitea-runtime-maven:latest
       steps:
         - uses: actions/checkout@v4
         - run: mvn clean package
   ```
{.steps}

> [!NOTE]
> `runtime-latex` 的构建与测试耗时显著长于普通镜像，CI 中为其配置了 120 分钟构建超时，请勿以普通镜像耗时判断其卡死。
