---
title: 六大运行时矩阵与下游拓扑
description: 现役 6 个 runtime-* 镜像的基础镜像、默认用户、核心工具与下游消费者映射。
weight: 10
---

## 运行时规格总览

| Runtime | 基础镜像 | 构建方式 | 默认用户 | 工作目录 | 核心工具链 |
| --- | --- | --- | --- | --- | --- |
| `markdown` | `node:22.23.0-trixie-slim` | 多阶段 | `appuser` (1001) | `/app` | `markdownlint-cli2@0.24.0`, `node`, `python3`, `dos2unix`, `perl` |
| `asustor` | `node:22.23.0-trixie-slim` | 单阶段 | `root` | `/app` | `apkg-build`, `curl`, `jq`, `zip`, `unzip`, `shellcheck`, `python3`, `node` |
| `template` | `node:22.23.0-trixie-slim` | 多阶段（`golang:1.26-trixie`） | `appuser` (1001) | `/app` | `nuclei@v3.9.0`, `generate-checksum`, `node`, `python3`, `tree` |
| `latex` | `node:22.23.0-trixie-slim` | 多阶段（`debian:13-slim`） | `appuser` (1001) | `/app` | `TinyTeX 2026.04`, `xelatex`, `tlmgr`, `fonts-noto-cjk`, `xecjk`, `ctex` |
| `base` | `node:22.23.0-trixie-slim` | 单阶段 | `nextjs` (1001) | `/app` | `node`, `npm`, `git`, `openssh-client`, `rsync`, `dos2unix`, `vim` |
| `maven` | `bellsoft/liberica-openjdk-debian:17` | 单阶段 | `appuser` (1001) | `/workspace` | Liberica JDK 17, `mvn 3.9.16`, `node 22.x`, `npm 11.4.2`, `unzip` |
{.wide}

## 下游消费者映射

| 镜像标签 | 下游消费者仓库 | 工具依赖说明 |
| --- | --- | --- |
| `gitea-runtime-asustor:latest` | `AsustorAppCentral/adm-apps`（已由原多仓合并为单仓，脚本 `scripts/build-apkg.sh`） | 依赖 `bash`、`curl`（PR #11）、`jq`、`zip`、`unzip`、`shellcheck`、`python3` 与内置 `apkg-build` |
| `gitea-runtime-maven:latest` | `0xMonkey` 组织 6 个活跃仓库（`.profile-private`、`BurpFastJsonScan`、`BurpShiroPassiveScan`、`DetSql`、`kmain`、`onescan`） | 依赖 JDK 17、`mvn`、`git`、`bash`、`unzip`（PR #5，用于 Fat JAR Manifest 校验） |
| `gitea-runtime-base:latest` | `kenyon/MyDict`、`kenyon/Posts` | `MyDict` 依赖 `awk`/`git`；`Posts` 依赖 `rsync`（PR #6）/`openssh-client`/`git` |
| `gitea-runtime-latex:latest` | `kenyon/MyResume` | 依赖 `xelatex` 与中文字体/宏包 |
| `gitea-runtime-template:latest` | `kenyon/MyTemplates`（5 个工作流） | 依赖 `nuclei`、`generate-checksum`、`git` |
| `gitea-runtime-markdown:latest` | 当前全实例 0 消费者 | 保留观察，持续通过 CI 门禁 |
{.wide}

> [!NOTE]
> `runtime-claudecode` 已于 2026-11-07 从源码删除；Registry 中遗留的 `alpine_runtime`、`asustor_runtime`、`template_runtime`、`tinytex-node`、`gitea-runtime-claudecode` 均可由上述现役镜像完整替代。
