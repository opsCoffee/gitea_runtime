---
title: Dockerfile 风格规范
description: 统一 Dockerfile 结构顺序、10 项 OCI 标签、环境变量顺序、RUN 风格与允许保留的 runtime 差异。
weight: 20
---

本规范由原 `docs/DOCKERFILE_STYLE.md` 迁移并同步当前仓库落地实践。目标不是机械抹平所有差异，而是在保证可读性、可审计性与安全门禁一致的前提下，允许各 runtime 保留必要的领域差异。

## 1. 文件结构顺序

所有 `runtime-*/Dockerfile` 推荐按以下 12 段顺序组织：

1. 文件头说明注释
2. 顶层构建参数（仅放 `FROM` 所需 `ARG`）
3. `FROM`（多阶段时显式声明 `AS builder` / `AS tex-builder`）
4. Stage 内重新声明该阶段使用的 `ARG`
5. 10 项 OCI 标准 `LABEL`
6. `ENV` 环境变量
7. 依赖安装与缓存清理
8. 文件复制（`COPY` / `COPY --from=...`）
9. 用户与目录初始化
10. `WORKDIR`
11. `USER`（`runtime-asustor` 特例除外）
12. `HEALTHCHECK` 与 `CMD`

## 2. 构建参数（`ARG`）作用域规则

- 仅用于 `FROM` 的参数放在首个 `FROM` 之前。
- 需要在具体 stage 内（如 `LABEL`、`RUN`）使用的参数，**必须在该 stage 内重新声明**，不得依赖跨 stage 的隐含行为。

## 3. 10 项 OCI 标准标签契约

所有运行时镜像均须声明以下 10 项标准 OCI 标签，不再使用已废弃的 `MAINTAINER`：

```dockerfile
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime <Name>" \
      org.opencontainers.image.description="<description>" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-<name>/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"
```

> [!WARNING]
> `source`、`url` 与 `documentation` 必须使用真实仓库名 `gitea_runtime`（下划线）及 `master` 分支路径，避免出现 404 链接。

## 4. 环境变量顺序

公共环境变量统一按以下顺序声明：

1. `DEBIAN_FRONTEND=noninteractive`
2. `LANG=en_US.UTF-8`
3. `LANGUAGE=en_US.UTF-8`
4. `LC_ALL=C.UTF-8`
5. `TZ=Asia/Shanghai`
6. 运行时特有变量（如 `PYTHONUNBUFFERED=1`、`PATH`）

## 5. `RUN` 风格与缓存清理

- 所有基于 Debian Slim 的阶段，安装依赖前统一执行 `apt-get update && apt-get upgrade -y`，使用 `--no-install-recommends`，并在同一 `RUN` 末尾执行 `apt-get clean && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*`。
- 多步骤或含校验逻辑的 `RUN` 块统一使用 `set -e` 或 `set -eux` 分段写法，不为了压缩行数牺牲可读性。
- 严禁出现 `verify_dockerfile_safety.sh` 禁止的 7 类不安全写法。

## 6. 允许保留的 Runtime 差异

以下差异属于运行时领域特性，不应强行统一：

- 基础镜像类型与版本锁定方式（如 `runtime-maven` 使用 Liberica OpenJDK Debian 17）
- 单阶段 vs 多阶段构建
- 默认用户名与组名（如 `base` 使用 `nextjs:nodejs`，`asustor` 保留 `root`，其余使用 `appuser`）
- 默认工作目录（`maven` 使用 `/workspace`，其余使用 `/app`）、`CMD` 与 `HEALTHCHECK` 具体探针命令
