---
title: TinyTeX 多架构与 TeX Live 2026 适配方案
description: 解析 runtime-latex 的安全下载校验、bin/default 架构无关软链与 TeX Live 2026 宏包适配。
weight: 40
---

`runtime-latex` 是仓库中构建链路最复杂的运行时，历经多次构建失败与跨架构演进后，形成了当前稳定、可校验的实现方案。

## 1. 安全下载与强制 SHA256 校验

`runtime-latex/Dockerfile` 彻底移除了远程管道执行，改为“下载到临时文件 -> 校验 SHA256 -> 显式 `sh` 执行 -> 删除临时脚本”：

- 顶层与 `tex-builder` 阶段均显式声明 `ARG TINYTEX_INSTALLER_URL` 与默认非空的 `ARG TINYTEX_INSTALLER_SHA256`；
- `verify_dockerfile_safety.sh` 专门检查 `^ARG[[:space:]]+TINYTEX_INSTALLER_SHA256=[[:space:]]*$`，确保默认校验和不会被意外清空。

## 2. `bin/default` 架构无关软链

TinyTeX 安装后会按 CPU 架构生成 `bin/x86_64-linux` 或 `bin/aarch64-linux` 目录。早期硬编码 `x86_64-linux` 会直接导致 arm64 构建失败。当前方案在 Builder 与 Runtime 两个阶段均动态定位 `tlmgr` 所在目录并创建统一软链：

```bash
TINYTEX_ARCH_BIN="$(dirname "$(find "$HOME/.TinyTeX/bin" -name tlmgr | head -n 1)")"
ln -sfn "$TINYTEX_ARCH_BIN" "$HOME/.TinyTeX/bin/default"
```

最终运行阶段的 `ENV PATH` 只需固定指向 `/usr/local/TinyTeX/bin/default:$PATH`，即可透明兼容 `linux/amd64` 与 `linux/arm64`。

## 3. Debian 13 与 TeX Live 2026 关键适配

- **`gnupg2` -> `gnupg`**（提交 `b817676`）：Debian 13 已废除 `gnupg2` 虚拟包名，构建依赖统一改为 `gnupg`（同时保留 `xz-utils` 供 TinyTeX 官方安装器解压）。
- **`xetex`/`fontspec` -> `collection-xetex`**（提交 `09a3add`）：TeX Live 2026 将 `xetex` 归入 `collection-xetex`，单独 `tlmgr install xetex` 会失败，因此统一安装 `collection-xetex` 并配合 `xecjk`、`ctex` 与 `fonts-noto-cjk` 完成中文编译支持。
- **体积瘦身**：通过 `tlmgr option autobackup 0 / docfiles 0 / srcfiles 0` 与构建末段清理 `texmf-dist/doc`、`source`、`tlpkg/backups`，显著压缩最终拷贝体积。
