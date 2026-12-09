---
title: 多阶段构建与镜像精简实践
description: 解析 base 与 latex 的多阶段隔离，以及 maven 的单阶段精简细节。
weight: 20
---

## 多阶段构建运行时

### `runtime-base`（三阶段统一构建）

合并原 `runtime-base`、`runtime-markdown`、`runtime-template`、`runtime-asustor` 后，`runtime-base` 采用清晰的三阶段构建：

- **Stage 1（`go-builder`）**：使用 `golang:1.26-trixie` 编译固定版本 `nuclei@${NUCLEI_VERSION}` 与 `generate-checksum@${NUCLEI_VERSION}`，随后清理 Go 编译与模块缓存。
- **Stage 2（`node-builder`）**：在 `node:22.23.0-trixie-slim` 中执行 `npm install -g "markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION}"` 并清理 `/root/.npm`。
- **Stage 3（`runtime`）**：基于 `node:22.23.0-trixie-slim`，预装 `bash`、`curl`、`git`、`openssh-client`、`rsync`、`python3`（含 `/usr/bin/python` 软链）、`jq`、`zip`、`unzip`、`shellcheck`、`dos2unix`、`perl`、`tzdata`、`ca-certificates`；从两个构建阶段分别复制编译好的静态二进制与 `node_modules` / `markdownlint-cli2`（并建立 `markdownlint-cli2.mjs` 软链），从上下文复制 `apkg-build` 至 `/usr/local/bin/apkg-build`；最后创建统一非 root 用户 `appuser`（UID/GID `1001`）并授权 `/app` 与 `/home/appuser/.config/nuclei`。

### `runtime-latex`

- **Builder 阶段（`tex-builder`）**：基于 `debian:13-slim` 完成 TinyTeX 下载校验、`tlmgr` 配置与中英文宏包安装，清理 `texmf-dist/doc`、`source` 与 `tlpkg/backups`。
- **Runtime 阶段**：基于 `node:22.23.0-trixie-slim`，仅复制精简后的 `/usr/local/TinyTeX` 与 XeTeX 所需的字体/动态链接库（`libfontconfig1`、`libfreetype6`、`fonts-noto-cjk`）。

## 单阶段运行时关键细节

- **`runtime-maven`**：基于 `bellsoft/liberica-openjdk-debian:17`，在单一 `RUN` 中完成 NodeSource GPG keyring 配置、Apache Maven `3.9.16` 下载与 SHA512 校验、`nodejs` + `npm@11.4.2` 安装与缓存清理，并预建可写的 `/home/appuser/.m2/repository`。
