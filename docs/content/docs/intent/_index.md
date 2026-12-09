---
title: 01 意图（Intent）
linkTitle: 01 意图
description: 项目愿景、核心痛点、工程红线与快速上手路径。
weight: 10
---

`kenyon/gitea_runtime` 面向自建 Gitea 实例的 Actions Runner，提供一组职责清晰、预装工具链、可复现且经过安全扫描的容器运行时镜像。

## 为什么存在

在自建 Gitea Actions 环境中，如果每个业务仓库都在 workflow 启动时临时安装 `apt`、`npm`、`go`、TinyTeX 或 Maven 依赖，会带来三类长期痛点：

- **冷启动慢且易抖动**：LaTeX 宏包、Nuclei 编译或 APT 源波动会直接拖慢或打断业务流水线。
- **供应链与基线漂移**：各仓库各自拼装 `curl | sh` 或未锁定版本的全局工具，难以统一审计和修复 CVE。
- **脚本与规范碎片化**：早期仓库曾存在多个独立入口脚本与多套 Dockerfile 风格，维护成本高。

本项目的核心目标是将运行时构建、测试、安全扫描与发布收口为单一仓库与统一工具链，使下游业务仓库只需引用 `git.httpx.online/kenyon/gitea-runtime-<name>:latest` 即可开箱即用。
