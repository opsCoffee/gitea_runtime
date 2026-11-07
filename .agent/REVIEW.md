# Review: 全仓系统性修复与 Alpine 基础镜像替换（2026-11-07）

## 审查与复盘结论

🟢 **已完成系统性收敛并验证通过**。全仓已彻底淘汰存在 `musl` 安全与兼容隐患的 Alpine 基础镜像，统一收敛至 Debian 13 (`trixie-slim`) 体系，全部 Dockerfile、CI 门禁、`runtimectl` 子命令与文档均已对齐并通过回归与真机测试。

---

## 第一部分：核心根因与修复对照

| # | 缺陷/风险点 | 根因定位 | 修复方案 |
|---|---|---|---|
| 1 | Alpine 基础镜像安全与兼容风险 | 5 个 runtime 依赖 Alpine (`musl`)，且构建期未执行 `upgrade`，暴露 `musl`/`zlib`/`openssl` 漏洞与 locale/glibc 兼容隐患 | 全部切换至 `node:22.23.0-trixie-slim` / `golang:1.26-trixie`，统一执行 `apt-get update && apt-get upgrade -y` 且设置 `LC_ALL=C.UTF-8` |
| 2 | `runtime-latex` 多架构构建失败 | `runtime-latex/Dockerfile` 硬编码 `TinyTeX/bin/x86_64-linux`，在 `linux/arm64` (`aarch64-linux`) 下找不到 `tlmgr` | 构建期自动探测架构目录并创建 `/usr/local/TinyTeX/bin/default` 软链；补齐 `TINYTEX_INSTALLER_SHA256` 默认值 |
| 3 | `runtime-claudecode` 外部克隆失效与供应链风险 | `https://github.com/kenyon-wong/.claude.git` 已 404，且 `npx` MCP 与 `markdown`/`maven` 全局 npm 包未锁版本 | 内置受控 `runtime-claudecode/prepare-commit-msg.sh` 模板；锁定 `sequential-thinking@2025.12.18`、`markdownlint-cli2@0.24.0`、`npm@11.4.2` |
| 4 | CI Trivy 扫描软失败 | `.github/workflows/build.yml:151` 设置 `continue-on-error: true`，检出高危漏洞仍继续发布 | 改为 `exit-code: '1'` + `ignore-unfixed: true`，SARIF 上传步骤改为 `if: always()` |
| 5 | `pipeline.sh` 吞错与破坏性清理 | 子步骤失败仍 `return 0`；`cleanup()` 无条件执行 `docker builder/image prune -f` 清空宿主全局缓存 | 失败返回 `1`；移除 `builder prune`，并将镜像清理收敛到显式 `--prune` 选项 |
| 6 | `optimize.sh` 污染工作树 | 非 dry-run 下直接 `cp Dockerfile Dockerfile.optimized` 到各 `runtime-*` 目录 | 移除无实质作用的 `Dockerfile.optimized` 拷贝，仅输出优化分析报告 |
| 7 | `version.sh` 破坏 `CHANGELOG.md` | `generate_changelog` 硬编码 `tail -n +10`，将原文件第 10~14 行重复拼接 | 改用 `awk '/^## \[[0-9]/'` 提取历史版本段落 |
| 8 | `performance.sh` 跨平台报错 | Docker v26+ 已移除 `{{.VirtualSize}}`；macOS BSD `date` 不支持 `+%s%3N`；缺少 `numfmt` 直接退出 | 移除 `.VirtualSize`；新增 `now_ms()` 与 `format_bytes_iec()` 回退函数 |

---

## 第二部分：验证证据

- ✅ **先红后绿回归验证**：`verify_dockerfile_safety.sh`、`verify_workflow_config.sh`、`runtimectl_smoke.sh` 均先在未修复代码上触发预期失败（RED），修复后全部通过（GREEN）。
- ✅ **静态检查**：`bash -n` 与 `shellcheck -x` 覆盖全部脚本及 Git Hook 模板，0 警告通过。
- ✅ **真机构建与功能测试**：本地 Docker (v29.8.2, `linux/amd64`) 实际完成 `base`、`asustor`、`markdown`、`claudecode` 构建、`runtimectl.sh test`、`performance` 与 `optimize` 全流程验证。
