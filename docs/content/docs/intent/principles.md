---
title: 工程红线与工作原则
description: 本仓库不可突破的安全、构建与跨仓协作底线。
weight: 20
---

## 核心工程红线

> [!WARNING]
> 以下红线由 CI 与人工审查双重把关，任何 PR 均不得绕过。

1. **严禁通过 Gitea CI 构建 Actions Runner 镜像**：统一由 `.github/workflows/build.yml` 交由 GitHub Actions 完成构建、测试、Trivy 扫描与推送至 `git.httpx.online/kenyon`，避免自举死锁与宿主机负载失控。
2. **全面禁用 Alpine 基础镜像**：因 `musl` 兼容性与历史安全隐患全面淘汰 Alpine，统一采用 Debian Trixie Slim（`node:22.23.0-trixie-slim` / `debian:13-slim`）与 `bellsoft/liberica-openjdk-debian:17`。
3. **禁止远程脚本管道直连执行**：严禁 `curl | sh`、`wget | bash` 等写法，所有外部二进制或安装脚本必须先落盘并执行 SHA256/SHA512 校验。
4. **固定工具版本**：全局 `npm install -g` 与 `go install` 必须显式锁定版本号，避免构建漂移。
5. **非 root 优先，特例显式记录**：除 `runtime-asustor` 为避免 Gitea Actions Runner 工作区权限中断而保留 `root` 外，其余 5 个运行时一律使用非 root 用户（UID/GID `1001`）。

## 跨仓协作原则

- **先发镜像、再合下游**：当下游仓库需要新增容器内工具（如 `unzip`、`rsync`、`curl`）时，必须先合并本仓 PR 并等待 GitHub Actions 完成 `:latest` 与 `:vYYYYMMDD` 推送，再合入下游仓库 PR。
- **统一消费 `:latest`**：本仓提供 CalVer 不可变标签与 `:latest` 双标签，所有下游消费者统一引用 `:latest`，避免每次安全更新触发全实例逐仓改配置。
- **系统化收敛**：优先维护统一脚本入口 `scripts/runtimectl.sh` 与六维文档真相源，不恢复旧多入口脚本或重复文档。
