---
title: 冒烟回归与镜像功能测试
description: tests/smoke/runtimectl_smoke.sh 回归断言、apkg_build_test.sh 端到端校验与 runtimectl.sh test 容器功能验证。
weight: 20
---

## 1. CLI 冒烟与回归测试（`runtimectl_smoke.sh`）

`bash ./tests/smoke/runtimectl_smoke.sh` 在 CI 首阶段与本地提交前运行，覆盖三类断言：

- **正向冒烟**：顶层 `--help`、`build --help`、`version current`，以及 `build`、`test`、`security`、`performance`、`optimize`、`pipeline` 全部子命令的 `--dry-run` 路径。
- **负向拦截**：校验未知子命令、非法平台名（`--platforms invalid`）、多 runtime 与 `--image-name` 混用必须返回非零退出码。
- **历史缺陷防回归**：
  - `optimize` 真实执行后不向工作树遗留 `runtime-*/Dockerfile.optimized`；
  - `version changelog` 不重复残留 `## [未发布]` 章节标题；
  - `performance.sh` 不使用已废弃的 Docker `.VirtualSize` 与 macOS 不兼容的 `date +%s%3N`；
  - `pipeline.sh` 不执行宿主级 `docker builder prune -f`，且子步骤失败不静默返回 `0`。

## 2. 容器功能测试（`runtimectl.sh test`）

当修改任意 `runtime-*/Dockerfile` 或 `runtime-base/apkg-build` 后，必须进行针对性真机构建与容器内测试（并执行 `bash ./tests/smoke/apkg_build_test.sh`）：

```bash
./scripts/runtimectl.sh build --only <runtime> --platforms linux/amd64 --tag test-local
./scripts/runtimectl.sh test --only <runtime> --tag test-local
```

CI 中 `test` Job 会先加载 `build` Job 导出的本地 tar 制品，再调用 `runtimectl.sh test --only <runtime> --image-name "$IMAGE_REPO" --tag <sha>`，逐一校验各运行时核心工具可执行性（其中 `base` 一次性校验 `node`、`rsync`、`markdownlint-cli2`、`nuclei -validate`、`apkg-build`、`curl`、`jq`、`zip`、`unzip`、`shellcheck`、`python3`）、非 root 写权限（如 Maven `.m2` 仓库）以及 `xelatex` 编译能力。
