---
title: 安全扫描与供应链证明门禁
description: Trivy SARIF 漏洞阻断门禁、container-structure-test 契约校验与多架构 SBOM/SLSA Provenance 供应链证明。
weight: 30
---

## 1. Trivy 安全扫描门禁

在 GitHub Actions 的 `test` 阶段，每个已通过功能测试的运行时镜像都会经过 `aquasecurity/trivy-action@v0.35.0` 扫描：

- **阻断级别**：`severity: 'CRITICAL,HIGH'` + `exit-code: '1'`；
- **降噪策略**：`ignore-unfixed: true`（仅阻断已有上游补丁可修复的高危/严重漏洞）；
- **报告归档**：导出 SARIF 文件并经 `github/codeql-action/upload-sarif@v4` 上传至 Code Scanning。

本地如需复现相同漏洞基线，可直接调用 Trivy CLI 扫描本地标签镜像：

```bash
trivy image --severity CRITICAL,HIGH --ignore-unfixed --exit-code 1 \
  git.httpx.online/kenyon/gitea-runtime-base:test-local
```

## 2. 供应链证明（SBOM & SLSA Provenance）

在 `push-release` 阶段，多架构发布的 `base` 与 `maven` 运行时通过 `docker/build-push-action@v6` 强制附加供应链元数据：

- `sbom: true`：自动生成并随镜像索引推送 SPDX SBOM；
- `provenance: mode=max`：附加完整构建参数与来源上下文的 SLSA Provenance 证明；
- `latex` 单架构复用路径通过 `scripts/ci/push_release_image.sh` 校验 OCI `org.opencontainers.image.version` 与当日 UTC CalVer `vYYYYMMDD` 严格一致后推送。

## 3. 镜像体积与结构治理

原本地 `runtimectl.sh security`、`performance` 与 `optimize` 子命令已于 `2.0.0` 归档清理，改为由以下标准化工具承接：

- **静态最佳实践**：Hadolint（`.hadolint.yaml`）+ `verify_dockerfile_safety.sh`；
- **结构与契约断言**：`tests/structure/runtime-{base,maven,latex}.yaml`（`container-structure-test`）；
- **镜像层与体积巡检**：本地按需使用 `docker history` / `docker image inspect` 核查层体积变化。
