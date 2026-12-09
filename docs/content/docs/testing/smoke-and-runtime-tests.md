---
title: 冒烟回归、结构契约与镜像功能测试
description: tests/smoke/runtimectl_smoke.sh、apkg_build_test.sh 端到端单测、container-structure-test 契约与 runtimectl.sh test 容器功能验证。
weight: 20
---

## 1. CLI 冒烟与 `apkg-build` 端到端单测

在 CI 首阶段（`verify-config`）与本地 `just test` 中会自动运行两套无 Docker 依赖的自动化测试：

```bash
just test
# 等价于：
bash ./tests/smoke/runtimectl_smoke.sh
bash ./tests/smoke/apkg_build_test.sh
```

- **`runtimectl_smoke.sh`**：覆盖精简后 `runtimectl.sh` 的顶层 `--help`、`build` / `test` 子命令的 `--dry-run` 正向路径，以及未知子命令、非法平台名（`--platforms invalid`）、多 runtime 与 `--image-name` 混用等负向拦截。
- **`apkg_build_test.sh`**：对 `runtime-base/apkg-build` 执行端到端单元测试，覆盖 CRLF 规范化、UTF-8 BOM 拒绝、`.git` 排除、白名单 staging、`tar --numeric-owner --owner=0 --group=0` 与 APKG 2.0 ZIP/tar 完整性自检。

## 2. 镜像结构契约测试（`container-structure-test`）

CI 的 `build` Job 在单平台本地构建完每个运行时镜像后，下载经 SHA256 校验的 `container-structure-test` 二进制并执行对应契约文件（`tests/structure/runtime-{base,maven,latex}.yaml`），校验预装命令、非 root 用户 `appuser:1001`、工作目录与关键文件存在性：

```bash
container-structure-test test \
  --image git.httpx.online/kenyon/gitea-runtime-base:test-local \
  --config tests/structure/runtime-base.yaml
```

## 3. 容器功能测试（`runtimectl.sh test`）

当修改任意 `runtime-*/Dockerfile` 或 `runtime-base/apkg-build` 后，必须进行针对性真机构建与容器内测试：

```bash
./scripts/runtimectl.sh build --only <runtime> --platforms linux/amd64 --tag test-local
./scripts/runtimectl.sh test --only <runtime> --tag test-local
```

CI 中 `test` Job 会先加载 `build` Job 导出的本地 tar 制品，再调用 `runtimectl.sh test --only <runtime> --image-name "$IMAGE_REPO" --tag <sha>`，逐一校验各运行时核心工具可执行性（其中 `base` 一次性校验 `node`、`rsync`、`markdownlint-cli2`、`nuclei -validate`、`apkg-build`、`curl`、`jq`、`zip`、`unzip`、`shellcheck`、`python3`）、非 root 写权限（如 Maven `.m2` 仓库）以及 `xelatex` 编译能力。
