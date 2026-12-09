---
title: 版本契约与 CLI 接口契约
description: 镜像 CalVer 与仓库 SemVer 双轨解耦契约，以及 scripts/runtimectl.sh 的子命令与参数约定。
weight: 30
---

## 双轨版本契约

| 维度 | 载体 | 格式 | 适用范围 |
| --- | --- | --- | --- |
| 镜像不可变版本 | Docker Tag & `org.opencontainers.image.version` | UTC CalVer `vYYYYMMDD` | 镜像发布、审计追溯与应急回滚 |
| 镜像滚动版本 | Docker Tag | `latest` | 所有下游 Gitea Actions 业务仓库统一引用 |
| 流水线临时制品 | Docker Tag（不推送） | 7 位短 Commit SHA | `build` -> `test` 跨 Job 传递与 Trivy 扫描 |
| 仓库工具链版本 | `VERSION` & `CHANGELOG.md` | SemVer（当前 `1.0.0`） | `scripts/runtimectl.sh version` 管理 |

## `scripts/runtimectl.sh` CLI 契约

统一入口脚本 `scripts/runtimectl.sh` 负责分发 7 个核心子命令，所有支持 runtime 选择的子命令均遵循统一参数约定：

| 子命令 | 职责 | 常用选项 |
| --- | --- | --- |
| `build` | 基于 Docker Buildx 构建镜像 | `--only <r1,r2>`、`--platforms <p>`、`--tag <t>`、`--push`、`--no-cache`、`--dry-run` |
| `test` | 容器内最小功能与工具链校验 | `--only <r1,r2>`、`--image-name <repo>`（仅单 runtime）、`--tag <t>`、`--dry-run` |
| `security` | 集成 Trivy / Grype / Docker Scout 扫描 | `--only <r1,r2>`、`--report-dir <dir>`、`--dry-run` |
| `performance` | 分析镜像体积、层数与冷启动耗时 | `--only <r1,r2>`、`--analyze-only`、`--report-dir <dir>`、`--dry-run` |
| `optimize` | 静态分析 Dockerfile 并输出优化建议报告 | `--only <r1,r2>`、`--report-file <path>`、`--dry-run` |
| `pipeline` | 串联构建、测试、安全、性能与优化分析 | `--only <r1,r2>`、`--quick`、`--report-dir <dir>`、`--dry-run` |
| `version` | 管理 `VERSION`、`CHANGELOG.md` 与 Git Tag | `current`、`bump [major|minor|patch]`、`tag`、`changelog`、`release`、`--allow-dirty`、`--dry-run` |
{.wide}

### 关键约束

- `--only` 接收逗号分隔的 runtime 名称，并自动去重与校验是否在 `SUPPORTED_RUNTIMES` 白名单内。
- `test --image-name` 明确禁止与多 runtime 组合使用，防止误将同一镜像名覆盖到不同运行时的测试用例。
- `optimize` 仅将分析结果写入报告文件，严禁在工作树内生成残留 `Dockerfile.optimized`。
- `pipeline` 严禁无差别执行宿主级 `docker builder prune -f`，且任一子步骤失败不得静默返回 `0`。
