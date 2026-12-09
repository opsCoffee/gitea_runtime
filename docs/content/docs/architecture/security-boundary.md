---
title: 安全边界与纵深防护
description: 从基础镜像选型、构建期校验、运行时权限到持续漏洞扫描的四层安全边界。
weight: 30
---

本项目采用四层纵深防护模型，确保交付给 Gitea Actions Runner 的每个运行时镜像具备可审计的供应链与最小权限面。

## 1. 静态门禁层（提交前与 CI 首阶段）

`scripts/ci/verify_dockerfile_safety.sh` 在镜像构建之前扫描所有 `runtime-*/Dockerfile`，对以下高危模式零容忍阻断：

- `curl | sh` / `wget | bash` 等远程脚本管道执行；
- 使用存在 `musl` 兼容与安全风险的 Alpine 基础镜像；
- 构建阶段依赖 `$GITHUB_WORKSPACE`；
- `runtime-latex` 硬编码 `TinyTeX/bin/x86_64-linux` 路径或缺失 `TINYTEX_INSTALLER_SHA256` 默认值；
- 全局 `npm install -g` 未锁定版本号。

## 2. 构建期供应链隔离

- **基础镜像统一**：全部迁移至 Debian 13 (`trixie-slim`) 与 BellSoft Liberica OpenJDK Debian 17，每次构建均执行 `apt-get update && apt-get upgrade -y` 吸收最新安全补丁，并清理 `/var/lib/apt/lists/* /tmp/* /var/tmp/*`。
- **外部制品校验**：
  - `runtime-base` 在 `golang:1.26-trixie` 构建阶段以固定版本标签编译 `nuclei` 与 `generate-checksum`，在 `node:22.23.0-trixie-slim` 构建阶段安装固定版本 `markdownlint-cli2@0.24.0`，仅将编译产物与运行依赖复制至最终阶段；
  - `runtime-maven` 下载 Apache Maven 发行包后强制执行 `sha512sum -c`，Node.js 通过显式 NodeSource GPG keyring 仓库安装并锁定 `npm@11.4.2`；
  - `runtime-latex` 下载 TinyTeX 安装脚本至本地临时文件，经 `sha256sum -c` 校验后再执行。
- **构建上下文最小化**：根 `.dockerignore` 排除 `.git`、`.agent`、`.agents`、`docs`、`scripts`、`tests`，避免敏感文件或文档进入镜像层。

## 3. 运行时最小权限与健康检查

- **全量非 root 运行**：全部 3 个现役运行时（`base`、`maven`、`latex`）均统一以非 root 用户 `appuser`（UID/GID `1001`）运行，彻底消除历史 `nextjs` 命名漂移与 `runtime-asustor` 的 `root` 特例。
- **用户态零 root 打包**：迁入 `runtime-base` 的 `/usr/local/bin/apkg-build` 内部通过 `tar --numeric-owner --owner=0 --group=0` 实现用户态零 root 确定性打包。
- **内置 `HEALTHCHECK`**：全部 3 个镜像均声明 30 秒周期的健康检查，直接验证各自核心可执行文件可用性。

## 4. 持续扫描与定时重建

- **Trivy 强阻断**：`.github/workflows/build.yml` 在 `test` 阶段使用 `aquasecurity/trivy-action@v0.35.0` 扫描每个镜像，配置 `severity: 'CRITICAL,HIGH'`、`ignore-unfixed: true`、`exit-code: '1'`，存在已修复高危/严重漏洞直接阻断发布，并上传 SARIF 报告。
- **每周定时重建**：`schedule: cron: '0 2 * * 1'` 每周一自动拉取最新上游安全基线重建并重新扫描。
