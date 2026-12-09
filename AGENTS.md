# AGENTS.md

本文件用于给后续进入本仓库的代理提供稳定、可执行的项目约束。内容基于当前仓库已经落地并验证过的做法，而不是泛化建议。

## 1. 仓库与沟通约定

- **仓库真实名称**：`kenyon/gitea_runtime`（Gitea 实例 `https://git.httpx.online/kenyon/gitea_runtime`，默认分支 `master`；注意区分于旧文档或镜像标签中的 `gitea-runtime`）。
- 一律使用简体中文沟通、记录和文档整理。
- `.agent/` 与 `.agents/` 属于本地过程工作目录，已加入 `.gitignore`，严禁将其提交入库。

## 2. 工作方式

- 优先做系统化收敛，不要继续“发现一点修一点”的碎片化迭代。
- 没有明确收益时，不保留没必要的历史兼容。
- 只做当前目标直接需要的改动，不顺手扩散到周边重构。
- 先验证、再扩大范围；真实行为优先于纸面分析。

## 3. 脚本入口约定

- 项目脚本统一入口是 [scripts/runtimectl.sh](scripts/runtimectl.sh)。
- 不要恢复根目录 `build.sh`、`test_images.sh`、`run_full_pipeline.sh` 这类旧多入口脚本。
- 子命令实现放在 [scripts/commands](scripts/commands)。
- 公共能力放在 [scripts/lib](scripts/lib)。
- CI 专用适配层放在 [scripts/ci](scripts/ci)，不要把 CI 内联 shell 再堆回 workflow。

当前主要命令：
- `build`
- `test`
- `security`
- `performance`
- `optimize`
- `pipeline`
- `version`

## 4. Dockerfile 约定与安全红线

- Dockerfile 风格规范以 [docs/DOCKERFILE_STYLE.md](docs/DOCKERFILE_STYLE.md) 为准。
- 以下项目尽量保持一致：文件头说明、OCI 标签、环境变量顺序、`WORKDIR` / `USER` / `HEALTHCHECK` / `CMD`。
- 需要在某个 stage 内使用的 `ARG`，必须在该 stage 重新声明，不要依赖隐含作用域。
- 非必要不要改默认命令、用户或工作目录；这些都已经通过真实测试验证。
- **`verify_dockerfile_safety.sh` 强制安全红线**（CI 门禁阻断）：
  - 禁止 `curl|sh`、`wget|bash` 等远程脚本管道执行；
  - 禁止使用存在 musl 安全与兼容风险的 Alpine 基础镜像（统一基于 Debian 13 `trixie-slim`）；
  - 禁止全局 `npm install -g` 未锁定版本号（如 `npm@latest` 或未指定 `@<version>`）；
  - 禁止构建阶段依赖 `$GITHUB_WORKSPACE`、硬编码 `TinyTeX/bin/x86_64-linux` 路径或缺失 `TINYTEX_INSTALLER_SHA256` 默认校验值。

## 5. 各 Runtime 关键定位

- `runtime-asustor`：ASUSTOR 原生 Bash APKG 工具链运行时，核心工具链包含 `jq`、`zip`、`unzip`、`shellcheck`、`apkg-build`，面向 APKG 打包与脚本校验场景。
- `runtime-latex`：stage 内需重声明 `ARG`，TinyTeX 官方安装脚本依赖 `xz-utils`。
- `runtime-maven`：固定版本下载地址须使用可验证且稳定的官方源，非 root 用户须具备可写的 Maven 本地仓库目录。
- `runtime-markdown`：`markdownlint-cli2` 入口脚本依赖 `markdownlint-cli2.mjs`，不能只复制单个 bin 文件。

## 6. 下游消费者连接矩阵（全实例自建仓拓扑）

| 镜像标签 | 下游消费者仓库 | 工具契约与维护说明 |
| --- | --- | --- |
| `gitea-runtime-asustor:latest` | `AsustorAppCentral` 组织 7 个活跃仓库：`adm-gitea`、`adm-navidrome`、`adm-postgresql`、`adm-qinglong`、`adm-syncthing`、`adm-template`、`adm-master` | `bash`、`jq`、`zip`、`unzip`、`git`、`python3`（PR #2 补齐 `jq`/`zip`/`unzip`/`shellcheck`/`apkg-build`） |
| `gitea-runtime-maven:latest` | `0xMonkey` 组织 6 个活跃仓库：`.profile-private`、`BurpFastJsonScan`、`BurpShiroPassiveScan`、`DetSql`、`kmain`（默认分支 `xia_yue`）、`onescan` | Liberica JDK 17、`mvn`、`git`、`bash`、`unzip`（PR #5 补齐 `unzip` 供 `BurpShiroPassiveScan` Fat JAR Manifest 校验；严禁使用已 404 的旧名 `kenyon/mavenruntime`） |
| `gitea-runtime-base:latest` | `kenyon/MyDict`、`kenyon/Posts` | `MyDict`：`awk`、`git`；`Posts`：`rsync`、`git`、`openssh-client`（PR #6 补齐 `rsync`） |
| `gitea-runtime-latex:latest` | `kenyon/MyResume` | `xelatex` |
| `gitea-runtime-template:latest` | `kenyon/MyTemplates`（5 个工作流） | `nuclei`、`git` |
| `gitea-runtime-markdown:latest` | 当前全实例 0 消费者 | 保留观察 |

## 7. 版本标识与消费契约

- **提供方（本仓）**：CI 发布统一使用 UTC CalVer `vYYYYMMDD` 驱动 OCI `org.opencontainers.image.version` 与不可变日期标签，并同步推送 `:latest`（PR #7）。
- **消费者（所有下游仓库）**：**统一引用 `:latest`**，避免镜像升级后逐仓修改配置导致工作量膨胀与版本漂移；日期标签仅用于回滚与审计追溯。

## 8. 跨仓变更联动与隐含红线

- **跨仓发布顺序**：下游新增容器工具依赖时，必须**先合并并发布本仓对应 PR 并构建推送镜像**，再合并下游消费者 PR。
- **安全与 OCI 标签规范**：Dockerfile 必须通过 `scripts/ci/verify_dockerfile_safety.sh`（禁用 `curl | bash`、非 root 运行、校验和或可信 APT 源）；OCI 标签统一使用仓库真实名 `gitea_runtime`（下划线，PR #4）。
- **已废弃历史资产**：`runtime-claudecode` 已从源码删除且全实例已清除 `claude -p` 依赖；Registry 中 `alpine_runtime`、`asustor_runtime`、`template_runtime`、`tinytex-node`、`gitea-runtime-claudecode` 均可由现役镜像完整替代。
- **暂缓事项**：`AsustorAppCentral` 各子仓暂保留本地 `.gitea/script/build-apkg.sh`，是否切换为镜像内置 `/usr/local/bin/apkg-build` 待维护者另行确定，勿擅自切换。

## 9. 文档约定

- 文档导航入口是 [README.md](README.md) 与 [docs/README.md](docs/README.md)。
- 根 README 负责项目总览、运行时矩阵、统一命令入口与文档导航，不要再次变回“信息堆场”。
- 各 runtime README 统一使用：`定位`、`镜像信息`、`构建`、`最小验证`、`常用用法`、`在 Gitea Actions 中使用`、`预装工具与环境`、`安全与维护`；仅在确有必要时增加额外章节。

## 10. 本地门禁与验证顺序

### 本地核心门禁命令（改动后必跑）

```bash
./scripts/ci/verify_dockerfile_safety.sh
./scripts/ci/verify_workflow_config.sh
./tests/smoke/runtimectl_smoke.sh
```

### 脚本/文档改动补充校验

```bash
bash -n scripts/runtimectl.sh scripts/commands/*.sh scripts/lib/*.sh scripts/ci/*.sh tests/smoke/runtimectl_smoke.sh
shellcheck -x scripts/runtimectl.sh scripts/commands/*.sh scripts/lib/*.sh scripts/ci/*.sh tests/smoke/runtimectl_smoke.sh
```

### Dockerfile 改动后真实验证

优先做针对性真实构建与测试，不要只停留在 dry-run 或静态检查：

```bash
./scripts/runtimectl.sh build --only <runtime> --platforms linux/amd64 --tag <tag>
./scripts/runtimectl.sh test --only <runtime> --tag <tag>
```

## 11. 已知环境型限制

- `performance` 命令依赖宿主安装 `numfmt`；非 `--analyze-only` 模式还依赖 `bc`。
- `security` 命令在宿主没有本地扫描器时，会尝试通过 Docker 拉取 Trivy 镜像，受外部镜像仓库可用性影响。
- `latex` 构建和测试明显更慢，不要用普通镜像的耗时预期去判断它“卡死”。
- `optimize` 运行后可能生成 `Dockerfile.optimized` 一类副产物，测试结束后不要留在工作树里。

## 12. 提交前检查

- 确认 `git ls-files .agent` 为空，且工作树没有临时测试副产物残留。
- 确认本地门禁脚本全部通过。
- 确认文档导航仍然可用，且与当前脚本/workflow 行为一致。
