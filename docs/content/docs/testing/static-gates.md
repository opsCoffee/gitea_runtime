---
title: 静态安全与配置一致门禁
description: verify_dockerfile_safety.sh、verify_workflow_config.sh、hadolint、shellcheck、YAML 与 actionlint 静态检查详解。
weight: 10
---

## 1. Dockerfile 安全红线校验（`verify_dockerfile_safety.sh`）

脚本位于 `scripts/ci/verify_dockerfile_safety.sh`，默认扫描全部 `runtime-*/Dockerfile`（并排除 `.git` 目录），支持 `--target <dir>` 与 `VERIFY_TARGET_PATH` 覆盖检查范围。

每条规则在执行前均会先运行 `self_test_pattern_detector` 正例自检，防止正则表达式写坏导致静默漏检：

| 序号 | 阻断规则 | 作用范围 |
| --- | --- | --- |
| 1 | `curl ... \| sh/bash/ash` 管道执行远程脚本 | 全部 `runtime-*` |
| 2 | `wget ... \| sh/bash/ash` 管道执行远程脚本 | 全部 `runtime-*` |
| 3 | 构建阶段引用 `$GITHUB_WORKSPACE` | 全部 `runtime-*` |
| 4 | `FROM` 使用任意 `alpine` 基础镜像 | 全部 `runtime-*` |
| 5 | 硬编码 `TinyTeX/bin/x86_64-linux` 路径 | `runtime-latex` |
| 6 | `ARG TINYTEX_INSTALLER_SHA256=` 为空 | `runtime-latex` |
| 7 | 全局 `npm install -g` 使用 `npm@latest` 或未锁定版本 | 全部 `runtime-*` |

## 2. Workflow 与共享配置一致性校验（`verify_workflow_config.sh`）

脚本读取 `scripts/lib/config.sh` 与 `.github/workflows/build.yml`，确保两者不会发生配置漂移：

- 校验 `REGISTRY`、`REGISTRY_NAMESPACE` 与 `FORCE_JAVASCRIPT_ACTIONS_TO_NODE24: true`；
- 校验 `build`、`test`、`push-release` 三个矩阵均包含完整的 `base, maven, latex`；
- 校验 workflow 中强制调用了配置校验、CLI 冒烟测试、统一 `runtimectl.sh build/test`、`push_release_image.sh` 以及 Trivy 阻断参数（`exit-code: '1'`、`ignore-unfixed: true`）。

## 3. ShellCheck、Hadolint、YAML 与 `actionlint` 校验

CI 的 `verify-config` 阶段与本地 `just lint` 统一执行全量静态检查（动态枚举 `scripts/` 与 `tests/smoke/` 下的 `.sh` 脚本及 `runtime-base/apkg-build`）：

```bash
# 推荐：一键运行全量静态门禁
just lint

# 或分步执行
find scripts tests/smoke -type f -name '*.sh' -print0 | xargs -0 -n1 bash -n
find scripts tests/smoke -type f -name '*.sh' -print0 | xargs -0 shellcheck -x
shellcheck -x runtime-base/apkg-build
hadolint --config .hadolint.yaml --failure-threshold error runtime-*/Dockerfile
actionlint .github/workflows/build.yml
```
