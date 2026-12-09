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

## 3. Debian 13、TeX Live 2026 适配与分层瘦身

- **`gnupg2` -> `gnupg`**（提交 `b817676`）：Debian 13 已废除 `gnupg2` 虚拟包名，构建依赖统一改为 `gnupg`（同时保留 `xz-utils` 供 TinyTeX 官方安装器解压）。
- **精准宏包集替代 `collection-xetex`**（PR #22 / PR #27）：TeX Live 中 `graphicx.sty` 属于 `graphics` 包；`collection-xetex` 会拉取 48+ 个无关多语种与日文引擎（`ptex`/`uptex`）导致镜像膨胀至 580 MB 以上。现改为单次批量安装精准包集 `latex-bin`、`xetex`、`fontspec`、`iftex`、`booktabs`、`tools`（含 `tabularx`）、`graphics`、`xecjk`、`ctex` 等，兼顾中文简历编译与体积控制。
- **无重复权限层与 Cloudflare 100 MB 单层治理**（PR #26 / PR #27）：
  - 通过 `tlmgr option autobackup 0 / docfiles 0 / srcfiles 0` 并清理 `doc`/`source`/`backups`/`temp`；
  - 在 `tex-builder` 阶段通过确定性 LPT（大文件优先、最轻桶分配）脚本将 `fonts-noto-cjk` 均衡分装为 4 桶（`/opt/noto-chunks/1..4`）、`TinyTeX` 均衡分装为 6 桶（`/opt/tinytex-chunks/1..6`），并在构建期对每桶执行 `tar | gzip -1` 体积门禁（硬上限 **80 MB**，超限即在 `build` 阶段快速失败）；
  - 运行阶段使用 `COPY --chown=appuser:nodejs` 分层复制并执行 `fc-cache -f`，彻底消除原先 `COPY` + `RUN chown -R` 导致的双倍层复制，确保每个压缩层稳定低于 Cloudflare 100 MB 上传上限（避免 `413 Payload Too Large`）。
