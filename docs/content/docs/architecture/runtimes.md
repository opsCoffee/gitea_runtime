---
title: 三大运行时矩阵与下游拓扑
description: 现役 3 个非 root runtime-* 镜像的基础镜像、默认用户、核心工具与下游消费者映射。
weight: 10
---

## 运行时规格总览

| Runtime | 基础镜像 | 构建方式 | 默认用户 | 工作目录 | 核心工具链 |
| --- | --- | --- | --- | --- | --- |
| `base` | `node:22.23.5-trixie-slim` | 三阶段（`golang:1.26-trixie` + `node:22.23.5-trixie-slim`） | `appuser` (1001) | `/app` | `node`, `npm`, `markdownlint-cli2@0.24.2`, `nuclei@v3.11.1`, `generate-checksum`, `apkg-build`, `git`, `openssh-client`, `rsync`, `curl`, `jq`, `zip`, `unzip`, `shellcheck`, `python3` |
| `maven` | `bellsoft/liberica-openjdk-debian:17` | 单阶段 | `appuser` (1001) | `/workspace` | Liberica JDK 17, `mvn 3.9.16`, `node 22.x`, `npm 11.4.2`, `unzip` |
| `latex` | `node:22.23.5-trixie-slim` | 多阶段（`debian:13-slim`） | `appuser` (1001) | `/app` | `TinyTeX 2026.04`, `xelatex`, `tlmgr`, `fonts-noto-cjk`, `xecjk`, `ctex` |
{.wide}

## 下游消费者映射

| 镜像标签 | 下游消费者仓库 | 工具依赖说明 |
| --- | --- | --- |
| `gitea-runtime-base:latest` | `kenyon/MyDict`、`kenyon/Posts`、`kenyon/MyTemplates`、`AsustorAppCentral/adm-apps` | 统一承接原 `base`（`awk`/`git`/`rsync`/`openssh-client`）、`template`（`nuclei`/`generate-checksum`）、`asustor`（`curl`/`jq`/`zip`/`unzip`/`shellcheck`/`python3`/`apkg-build`）及 `markdown`（`markdownlint-cli2`）全部能力 |
| `gitea-runtime-maven:latest` | `0xMonkey` 组织 6 个活跃仓库（`.profile-private`、`BurpFastJsonScan`、`BurpShiroPassiveScan`、`DetSql`、`kmain`、`onescan`） | 依赖 JDK 17、`mvn`、`git`、`bash`、`unzip`（PR #5，用于 Fat JAR Manifest 校验） |
| `gitea-runtime-latex:latest` | `kenyon/MyResume` | 依赖 `xelatex` 与中文字体/宏包 |
{.wide}

> [!NOTE]
> 2026-12-09 完成运行时 6 → 3 收敛：原 `runtime-markdown`、`runtime-template` 与 `runtime-asustor` 已统一并入非 root 的 `runtime-base`（`appuser:1001`）；更早的 `runtime-claudecode` 已于 2026-11-07 从源码删除。Registry 中的遗留旧镜像均可由现役 3 个 `gitea-runtime-{base,maven,latex}` 完整替代。
