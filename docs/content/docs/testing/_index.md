---
title: 05 测试（Testing）
linkTitle: 05 测试
description: 静态安全与配置门禁、冒烟与单测回归、container-structure-test 结构契约、容器功能验证与 Trivy 供应链扫描体系。
weight: 50
---

本项目建立了从静态规则阻断（Hadolint / ShellCheck / 安全红线 / YAML 与 actionlint）、脚本冒烟与 `apkg-build` 单测回归、`container-structure-test` 结构契约、容器功能验证到 Trivy 漏洞扫描与 SBOM/Provenance 证明的多层测试门禁，所有静态与冒烟校验均可通过 `just lint` 与 `just test` 在无 Docker 环境下秒级完成。
