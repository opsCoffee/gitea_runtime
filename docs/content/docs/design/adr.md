---
title: 核心架构决策（ADR 账本）
description: 记录项目已落地的 5 项核心架构决策、取舍背景与约束后果。
weight: 10
---

## ADR-001：严禁通过 Gitea CI 构建 Actions Runner 镜像

- **状态**：已采纳（长期生效）
- **背景**：本仓库产出的镜像直接服务于自建 Gitea Actions Runner。若由自建 Gitea Runner 自身执行多架构 Buildx 构建与大镜像（如 LaTeX）打包，不仅存在循环依赖风险，还会挤占宿主机算力与磁盘 I/O。
- **决策**：所有运行时镜像的构建、测试、Trivy 扫描与推送统一由 `.github/workflows/build.yml` 交由 GitHub Actions 执行，最终推送至 `git.httpx.online/kenyon`。
- **后果**：仓库内不设 `.gitea/workflows/` 镜像构建流水线；改动镜像后通过 GitHub Actions 完成发布。

## ADR-002：全面禁用 Alpine，统一采用 Debian Trixie Slim

- **状态**：已采纳（2026-11-07 提交 `b4e907c`）
- **背景**：早期 `runtime-markdown`、`runtime-asustor`、`runtime-template`、`runtime-base` 均基于 Alpine。但在实际运行中，`musl` C 库导致部分预编译二进制、DNS 解析及工具链出现兼容性隐患，且安全更新与 Debian 生态不一致。
- **决策**：全面淘汰 Alpine，Node.js 系运行时统一迁移至 `node:22.23.0-trixie-slim`（`runtime-latex` 构建阶段基于 `debian:13-slim`），Java 系使用 `bellsoft/liberica-openjdk-debian:17`，并在 `verify_dockerfile_safety.sh` 中对 `FROM ... alpine` 实施硬阻断。
- **后果**：单镜像体积略高于 Alpine，但换取了 glibc 稳定性、一致的 `apt-get upgrade -y` 安全补丁链路与零 musl 兼容性排障成本。

## ADR-003：`runtime-asustor` 保留 `root` 并内置零 Python 原生 Bash `apkg-build`

- **状态**：已采纳（PR #2、PR #8、PR #11）
- **背景**：Gitea Actions Runner 挂载工作区运行 ASUSTOR 打包脚本时，切换非 root 用户易触发工作区写权限中断；同时历史上依赖 Python 打包脚本存在依赖重、CRLF 换行污染和 BOM 导致 ADM 解析失败的问题。
- **决策**：
  1. `runtime-asustor` 保留默认 `root` 运行（全仓唯一特例）；
  2. 在镜像内预置零 Python、零 root 依赖的原生 Bash 工具 `/usr/local/bin/apkg-build`（强制 LF 换行、拒绝 UTF-8 BOM、白名单 staging、`tar --numeric-owner --owner=0 --group=0` 及 ZIP+tar 自检）；
  3. 补齐 `curl`（PR #11）、`jq`、`zip`、`unzip`、`shellcheck` 满足 `AsustorAppCentral/adm-apps` 的完整 CI 需求。
- **后果**：既兼容既有 Runner 工作区权限，又可在任意普通用户容器环境中安全完成 APKG 2.0 打包。

## ADR-004：多架构兼容与供应链安全强门禁

- **状态**：已采纳（PR #4、PR #9、提交 `b4e907c`）
- **背景**：早期 Dockerfile 存在硬编码 `TinyTeX/bin/x86_64-linux` 导致 arm64 失败、`curl | sh` 管道执行远程脚本、全局 `npm install -g` 未锁版本、OCI 仓库标签误写为 `gitea-runtime` 等隐患。
- **决策**：
  1. `runtime-latex` 通过 `TinyTeX/bin/default` 软链解耦架构路径，且 `TINYTEX_INSTALLER_SHA256` 强制设置默认校验值；
  2. 禁用 `curl|sh` / `wget|sh`，Maven 使用 SHA512 校验，NodeSource 使用显式 GPG keyring，npm/Go 工具全部固定版本号；
  3. 10 项 OCI 标签统一指向真实仓库名 `kenyon/gitea_runtime` 与 `master` 分支文档链接，所有规则由 `verify_dockerfile_safety.sh`（含正例自检）强制阻断。

## ADR-005：镜像 CalVer `vYYYYMMDD` + `latest` 与仓库 SemVer `VERSION` 解耦

- **状态**：已采纳（PR #7、PR #10）
- **背景**：容器镜像因底层 OS 安全补丁每周滚动重建，若与仓库工具链的 SemVer 强绑定，会导致版本号语义混乱；同时下游十余个仓库若硬编码日期标签，每次基础镜像更新都需要逐仓改 workflow。
- **决策**：
  - **提供方（镜像）**：CI 发布统一生成 UTC CalVer `vYYYYMMDD` 作为不可变标签与 OCI `org.opencontainers.image.version`（含 `latex` 单架构复用路径），并同步推送 `:latest`；
  - **消费者（下游）**：所有业务仓库统一引用 `:latest`，`vYYYYMMDD` 仅用于回滚与审计；
  - **仓库自身**：根目录 `VERSION`（当前 `1.0.0`）与 `scripts/runtimectl.sh version` 继续以 SemVer 管理工具链与仓库演进。
