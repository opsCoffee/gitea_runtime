---
title: 历史优化与踩坑账本
description: 整合原 OPTIMIZATION.md 有效实践，清除过时的 Alpine 建议，并沉淀真实排障教训。
weight: 20
---

本页吸收原 `OPTIMIZATION.md` 中的有效工程优化记录，并清除了早期已过时且与现行安全红线冲突的 Alpine / `--no-cache` 建议。

## 已落地的系统性优化

1. **命名与结构收敛**：所有运行时目录统一为 `runtime-<name>`，镜像名统一为 `gitea-runtime-<name>`；历史多入口脚本全面收口至 `scripts/runtimectl.sh`；2026-12-09 进一步将原 6 个运行时收敛为 `base` / `maven` / `latex` 三个全量非 root 运行时，并在 `2.0.0` 中将 `runtimectl.sh` 精简为 `build` / `test` 核心模型（已归档清理冗余的 `security`/`performance`/`optimize`/`pipeline`/`version` 子命令与 `lib/report.sh`，由 `justfile` 与 CI 门禁承接）。
2. **基础镜像与安全加固**：全量迁移至 Debian Trixie Slim（`node:22.23.5-trixie-slim` / `debian:13-slim`）与 Liberica OpenJDK Debian 17；所有 Dockerfile 统一通过 `verify_dockerfile_safety.sh`、Hadolint、`container-structure-test` 与 Trivy 高危/严重漏洞门禁。
3. **多阶段体积控制**：`base`（合并原 `markdown`/`template`/`asustor`）与 `latex` 通过多阶段构建剥离 npm 缓存、Go 编译器与 TeX 文档源码；所有 Debian 阶段在单一 `RUN` 内完成 `apt-get clean && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*`。
4. **文档与技能体系单一真相源**：移除分散且易漂移的根目录 `ARCHITECTURE.md`、`OPTIMIZATION.md` 与 `docs/DOCKERFILE_STYLE.md`，统一沉淀至 `docs/` Hugo + OINK 六维文档站与 `.agents/skills/gitea-runtime-dev/SKILL.md`。

## 典型踩坑与防范机制

| 历史问题 | 根因 | 固化防范机制 |
| --- | --- | --- |
| TinyTeX 在 arm64 构建失败 | Dockerfile 硬编码 `TinyTeX/bin/x86_64-linux` | 改用动态 `TinyTeX/bin/default` 软链，并在 `verify_dockerfile_safety.sh` 中永久阻断硬编码路径 |
| TeX Live 2026 宏包名与体积膨胀（`graphicx` 报错、`collection-xetex` 达 582 MB） | `graphicx.sty` 属于 `graphics` 包；`collection-xetex` 拉取 48+ 无关多语种与日文引擎 | PR #22/#27 修正为 `graphics` 并替换为精准宏包集 `xetex`、`fontspec`、`iftex`、`booktabs`、`tools`，末段显式验证 `xelatex --version` |
| Debian 13 安装 `gnupg2` 失败 | Debian 13 废除 `gnupg2` 虚拟包 | 统一改用 `gnupg` |
| `markdownlint-cli2` 运行报错 | 多阶段仅复制单个 bin 文件丢失 ESM 入口 | 完整复制 `node_modules` 并显式创建 `markdownlint-cli2.mjs` 软链 |
| `apkg-build` 清理 `.git` 报错与 CRLF 污染 | `find -exec rm -rf` 未加 `-prune`、文本未转 LF | 使用 `-prune -exec rm -rf {} +` 并强制对 `config.json`/`*.sh`/`*.txt`/`app_version` 执行 LF 规范化，并接入 `apkg_build_test.sh` 单测 |
| 早期 `runtime-asustor` 切非 root 导致打包失败 | 早期打包脚本依赖 root 且 Runner 工作区权限耦合 | 引入用户态零 root 的 `apkg-build`（`tar --numeric-owner --owner=0 --group=0`），并随 6 → 3 收敛统一降权至 `runtime-base` 的 `appuser:1001` |
| 历史 `performance.sh` 在新版 Docker / macOS 报错 | 曾依赖已废弃 `.VirtualSize` 与 GNU `date +%s%3N` | 先修复并回归验证，后于 `2.0.0` 随冗余本地分析子命令一并归档清理 |
| Gitea Push Mirror 同步 GitHub 报 `HTTP 403` | GitHub Fine-grained PAT 缺少 `Contents` 与 `Workflows` 写权限（`Actions` 不含修改 workflow 权限） | 为同步 PAT 显式授予 `Contents: Read and write` 与 `Workflows: Read and write` |
| `hadolint-action@v3.1.0` 多 Dockerfile 报 `does not exist` | `inputs.dockerfile` 仅支持单一路径，空格拼接多路径被视为单个文件名 | PR #21 改为 `recursive: true` 自动扫描全部 `runtime-*/Dockerfile` |
| `push-release` 构建 `linux/arm64` 报 `exec format error` | `ubuntu-latest`（amd64）未注册 QEMU binfmt 模拟器 | PR #20 在 `setup-buildx-action` 前补充 `docker/setup-qemu-action@v4`，并放开 `schedule`/`v*` tag 推送条件 |
| `container-structure-test` 校验 `generate-checksum -version` 失败 | `nuclei` 的 `generate-checksum` 不支持 `-version`，参数 `< 2` 即以退出码 `1` 输出 `Usage:` | PR #20 改为校验 `args: []`、`expectedError: ["Usage:"]`、`exitCode: 1` 及 `isExecutableBy: "any"` |
| Trivy `format: 'sarif'` 误阻断且日志无 CVE 详情 | 未设 `limit-severities-for-sarif: true` 时 action 会 `unset TRIVY_SEVERITY` 扫描全级别；上游 `npm`/`nuclei` 传递依赖不可控 | PR #23–#25 升级底座与工具链，拆分为「OS 硬阻断（`exit-code: '1'`）+ 全量 SARIF 审计（`limit-severities-for-sarif: true`、`exit-code: '0'` + `jq` 日志摘要）」双轨门禁 |
| 推送至 `git.httpx.online` 报 `413 Payload Too Large` | Cloudflare 代理限制单次 `PUT` ≤ 100 MB；`COPY` + `RUN chown -R` 复制双倍大层且单层超限 | PR #26–#27 改用 `COPY --chown=appuser:nodejs` 并为 `push-release` 开启 `fail-fast: false`；`runtime-latex` 升级为确定性 LPT 按体积分桶（Noto CJK 4 桶 + TinyTeX 6 桶 + 构建期 `gzip -1 ≤ 80 MB` 硬门禁），`runtime-maven` 保持 JDK 2 层 |
{.wide}
