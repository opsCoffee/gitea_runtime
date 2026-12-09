---
title: 02 架构（Architecture）
linkTitle: 02 架构
description: 三大运行时矩阵、分层脚本架构、GitHub Actions 构建发布链路与安全边界。
weight: 20
---

本节说明 `kenyon/gitea_runtime`（当前版本 `2.0.0`）的整体系统拓扑：从开发者提交到 GitHub Actions 多阶段流水线，再到私有 Registry 分发及下游业务仓库消费。

```mermaid
graph TB
    subgraph "开发与门禁"
        A["开发者 / PR"] --> B["verify-config 静态门禁 (配置/安全/Hadolint/ShellCheck/单测)"]
    end

    subgraph "GitHub Actions 流水线"
        B --> C["build 矩阵 (单平台构建 + container-structure-test)"]
        C --> D["test 矩阵 (功能测试 + Trivy SARIF)"]
        D --> E["push-release (多架构构建并推送 + SBOM/Provenance)"]
    end

    subgraph "私有镜像仓库 git.httpx.online/kenyon"
        E --> F["gitea-runtime-base"]
        E --> G["gitea-runtime-maven"]
        E --> H["gitea-runtime-latex"]
    end

    subgraph "下游 Gitea Runner 消费"
        F --> I["kenyon/MyDict & kenyon/Posts"]
        F --> J["kenyon/MyTemplates"]
        F --> K["AsustorAppCentral/adm-apps"]
        G --> L["0xMonkey 组织 6 仓"]
        H --> M["kenyon/MyResume"]
    end
```
