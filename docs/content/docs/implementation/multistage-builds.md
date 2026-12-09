---
title: 多阶段构建与镜像精简实践
description: 解析 markdown、template、latex 的多阶段隔离，以及 maven/base/asustor 的单阶段精简细节。
weight: 20
---

## 多阶段构建运行时

### `runtime-markdown`

- **Builder 阶段**：在 `node:22.23.0-trixie-slim` 中执行 `npm install -g "markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION}"` 并清理 `/root/.npm`。
- **Runtime 阶段**：仅复制 `/usr/local/lib/node_modules` 与 `/usr/local/bin/markdownlint-cli2`，并显式建立 `/usr/local/bin/markdownlint-cli2.mjs` 软链指向 `markdownlint-cli2.mjs`（避免只拷贝单个 bin 导致 ESM 入口找不到）。

### `runtime-template`

- **Builder 阶段**：使用 `golang:1.26-trixie` 编译固定版本 `nuclei@${NUCLEI_VERSION}` 与 `generate-checksum@${NUCLEI_VERSION}`，清理 Go 编译/模块缓存。
- **Runtime 阶段**：基于 `node:22.23.0-trixie-slim`，仅从 Builder 复制两个编译好的静态二进制至 `/usr/local/bin/`，彻底剥离 Go 工具链体积，并预创建 `/home/appuser/.config/nuclei`。

### `runtime-latex`

- **Builder 阶段（`tex-builder`）**：基于 `debian:13-slim` 完成 TinyTeX 下载校验、`tlmgr` 配置与中英文宏包安装，清理 `texmf-dist/doc`、`source` 与 `tlpkg/backups`。
- **Runtime 阶段**：基于 `node:22.23.0-trixie-slim`，仅复制精简后的 `/usr/local/TinyTeX` 与 XeTeX 所需的字体/动态链接库（`libfontconfig1`、`libfreetype6`、`fonts-noto-cjk`）。

## 单阶段运行时关键细节

- **`runtime-maven`**：基于 `bellsoft/liberica-openjdk-debian:17`，在单一 `RUN` 中完成 NodeSource GPG keyring 配置、Apache Maven `3.9.16` 下载与 SHA512 校验、`nodejs` + `npm@11.4.2` 安装与缓存清理，并预建可写的 `/home/appuser/.m2/repository`。
- **`runtime-asustor`**：复用官方 `node:22.23.0-trixie-slim` 内置 Node/npm（避免 Debian apt 拆包膨胀），安装 `curl`、`jq`、`zip`、`unzip`、`shellcheck`、`python3`、`git` 并内置 `/usr/local/bin/apkg-build`。
- **`runtime-base`**：作为通用 Node.js 与文件同步基线，精简预装 `dos2unix`、`curl`、`vim`、`bash`、`git`、`openssh-client`、`rsync`。
