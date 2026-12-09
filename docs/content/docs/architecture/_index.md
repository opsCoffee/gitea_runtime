---
title: 02 架构（Architecture）
linkTitle: 02 架构
description: 六大运行时矩阵、分层脚本架构、GitHub Actions 构建发布链路与安全边界。
weight: 20
---

本节说明 `kenyon/gitea_runtime` 的整体系统拓扑：从开发者提交到 GitHub Actions 多阶段流水线，再到私有 Registry 分发及下游业务仓库消费。

```mermaid
graph TB
    subgraph "开发与门禁"
        A["开发者 / PR"] --> B["verify-config 静态门禁"]
    end

    subgraph "GitHub Actions 流水线"
        B --> C["build 矩阵 (单平台临时构建)"]
        C --> D["test 矩阵 (功能测试 + Trivy SARIF)"]
        D --> E["push-release (多架构构建并推送)"]
    end

    subgraph "私有镜像仓库 git.httpx.online/kenyon"
        E --> F["gitea-runtime-markdown"]
        E --> G["gitea-runtime-asustor"]
        E --> H["gitea-runtime-template"]
        E --> I["gitea-runtime-latex"]
        E --> J["gitea-runtime-base"]
        E --> K["gitea-runtime-maven"]
    end

    subgraph "下游 Gitea Runner 消费"
        G --> L["AsustorAppCentral/adm-apps"]
        H --> M["kenyon/MyTemplates"]
        I --> N["kenyon/MyResume"]
        J --> O["kenyon/MyDict & kenyon/Posts"]
        K --> P["0xMonkey 组织 6 仓"]
    end
```
