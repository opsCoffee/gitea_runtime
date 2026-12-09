# AGENTS.md

本文件为进入 `kenyon/gitea_runtime` 仓库的工程代理提供稳定、可执行的硬约束、目录边界与验证入口。详细背景与设计沉淀已统一收口至 `docs/` 六维文档站，按需读取即可。

## 1. 仓库定位与基本约定

- **仓库真实名称**：`kenyon/gitea_runtime`（Gitea 实例 `https://git.httpx.online/kenyon/gitea_runtime`，默认分支 `master`；镜像名为 `gitea-runtime-<name>`；当前仓库工具链版本 `2.0.0`）。
- **语言**：一律使用简体中文沟通、提交与编写文档。
- **过程目录与技能目录**：`.agent/` 与 `.agents/*` 为本地过程工作目录（已忽略），仅放行仓库级技能 `.agents/skills/`（见 [.agents/skills/gitea-runtime-dev/SKILL.md](.agents/skills/gitea-runtime-dev/SKILL.md)）。

## 2. 文档路由（按需读取）

- [docs/README.md](docs/README.md)：Hugo + OINK 文档站本地预览、生产构建与排错说明
- [01 意图（Intent）](docs/content/docs/intent/_index.md)：项目愿景、核心痛点、工程红线与快速上手
- [02 架构（Architecture）](docs/content/docs/architecture/_index.md)：分层工具链、三大运行时矩阵、GitHub Actions 构建发布链路与安全边界
- [03 设计（Design）](docs/content/docs/design/_index.md)：核心 ADR 账本、[Dockerfile 风格规范](docs/content/docs/design/dockerfile-style.md)、CalVer/SemVer 版本契约与 CLI 契约
- [04 实现（Implementation）](docs/content/docs/implementation/_index.md)：`runtimectl.sh` 分层脚本、多阶段构建、`apkg-build` 原生打包与 TinyTeX 多架构实现
- [05 测试（Testing）](docs/content/docs/testing/_index.md)：静态安全门禁、冒烟回归、`container-structure-test` 与 Trivy 扫描
- [06 历史（History）](docs/content/docs/history/_index.md)：2024–2026 真实演进时间轴与历史优化/踩坑账本

## 3. 目录边界与脚本入口

- 统一 CLI 入口为 [scripts/runtimectl.sh](scripts/runtimectl.sh)，聚焦 `build`、`test` 两个核心子命令（原 `security`/`performance`/`optimize`/`pipeline`/`version` 及 `scripts/lib/report.sh` 已归档清理，安全扫描与多阶段流水线由 CI 与 `justfile` 统一承接）。
- 日常开发与门禁编排入口为根目录 [justfile](justfile)（`just lint`、`just test`、`just bake`、`just docs-serve`、`just docs-build`）。
- 子命令实现位于 [scripts/commands](scripts/commands)，公共库位于 [scripts/lib](scripts/lib)，CI 适配脚本位于 [scripts/ci](scripts/ci)。
- 严禁恢复根目录旧多入口脚本（`build.sh`、`test_images.sh` 等），严禁将内联 shell 逻辑堆回 `.github/workflows/build.yml`。
- 各 `runtime-*/README.md` 保持统一 8 段 H2 模板（`定位`、`镜像信息`、`构建`、`最小验证`、`常用用法`、`在 Gitea Actions 中使用`、`预装工具与环境`、`安全与维护`）且不使用 Emoji。

## 4. 关键历史决策（ADR 摘要）与工程红线

1. **禁止 Gitea CI 自建 Runner 镜像**：严禁通过 Gitea Actions/CI 构建本仓 Actions Runner 镜像，统一由 `.github/workflows/build.yml` 交由 GitHub Actions 构建、结构测试、Trivy 扫描并推送至 `git.httpx.online/kenyon`。
2. **全面禁用 Alpine，统一 Debian Trixie Slim**：因 musl 兼容性与安全隐患全面淘汰 Alpine；除 `runtime-maven` 采用 `bellsoft/liberica-openjdk-debian:17` 外，其余运行时统一基于 `node:22.23.5-trixie-slim`（`runtime-latex` 构建阶段基于 `debian:13-slim`，`runtime-base` 的 Nuclei 编译阶段基于 `golang:1.26-trixie`）。
3. **运行时 6 → 3 收敛与全量非 root（`appuser:1001`）**：原 `runtime-markdown`、`runtime-template`、`runtime-asustor` 已统一并入三阶段构建的 `runtime-base`，告别 `nextjs` 命名漂移与 `runtime-asustor` 的 `root` 特例；原生 Bash `apkg-build` 迁至 `runtime-base/apkg-build`（安装至 `/usr/local/bin/apkg-build`，强制 LF 换行、拒绝 UTF-8 BOM、白名单 staging、`tar --numeric-owner --owner=0 --group=0` 及 ZIP+tar 完整性自检）。
4. **多架构与供应链安全红线**（由 `scripts/ci/verify_dockerfile_safety.sh` 强阻断）：
   - 严禁 `curl | sh`、`wget | bash` 等远程脚本管道直连执行；
   - 严禁构建阶段依赖 `$GITHUB_WORKSPACE`；
   - 严禁全局 `npm install -g` 未锁定版本，Go 工具须显式锁定版本（如 `nuclei@${NUCLEI_VERSION}`）；
   - `runtime-latex` 必须通过 `TinyTeX/bin/default` 软链兼容 amd64/arm64，禁止硬编码 `x86_64-linux`，且 `TINYTEX_INSTALLER_SHA256` 必须提供默认校验值；
   - 需要在某 stage 内使用的 `ARG` 必须在该 stage 内重新声明；OCI 标签统一指向真实仓库名 `kenyon/gitea_runtime` 与 `master` 分支文档链接。
5. **双轨版本解耦契约**：镜像发布使用 UTC CalVer `vYYYYMMDD` 作为不可变标签与 OCI `org.opencontainers.image.version`，并同步推送 `:latest`（下游消费者统一引用 `:latest`）；仓库工具链自身使用 `VERSION`（SemVer，当前 `2.0.0`）与 `CHANGELOG.md` 独立演进。
6. **GitHub Actions CI 与 Cloudflare 注册表推送红线**（PR #20–#27 实测沉淀）：
   - **Gitea Push Mirror 权限**：同步至 GitHub 的 Fine-grained PAT 除 `Metadata` 外，必须同时授予 `Contents: Read and write` 与 `Workflows: Read and write`（`Actions` 权限不含修改 `.github/workflows/` 能力）。
   - **Hadolint 与多架构 QEMU**：`hadolint/hadolint-action@v3.1.0` 的 `dockerfile` 仅支持单文件路径，多运行时必须使用 `recursive: true`；`ubuntu-latest` 上多架构 `push-release` 必须在 `setup-buildx-action` 前注册 `docker/setup-qemu-action@v4`，且矩阵须开启 `fail-fast: false`。
   - **Trivy 双轨门禁**：`trivy-action` 在 `format: 'sarif'` 下若未设 `limit-severities-for-sarif: true` 会执行 `unset TRIVY_SEVERITY` 导致 `LOW`/`MEDIUM` 误阻断；现采用「OS 层硬阻断（`vuln-type: 'os'`, `exit-code: '1'`）+ 全量 SARIF 审计（`vuln-type: 'os,library'`, `limit-severities-for-sarif: true`, `exit-code: '0'` + `jq` 摘要）」双轨模型。
   - **单层体积 < 100 MB 红线**：`git.httpx.online` 经 Cloudflare 代理存在单次 `PUT` 100 MB 上限（超限报 `413 Payload Too Large`）；严禁对大目录执行 `COPY` + `RUN chown -R`（会双倍复制大层），须使用 `COPY --chown=appuser:nodejs` 并在构建阶段按体积确定性分桶并加构建期 `gzip -1 ≤ 80 MB` 门禁（`runtime-latex`：`Noto CJK` 4 桶 + `TinyTeX` 6 桶；`runtime-maven`：`Liberica JDK` 2 层）。

## 5. 下游消费者拓扑与跨仓约定

| 镜像标签 | 下游消费者仓库 | 核心工具契约 |
| --- | --- | --- |
| `gitea-runtime-base:latest` | `kenyon/MyDict`、`kenyon/Posts`、`kenyon/MyTemplates`、`AsustorAppCentral/adm-apps`（合并替代原 `markdown`/`template`/`asustor`） | `node`、`npm`、`markdownlint-cli2`、`nuclei`、`generate-checksum`、`apkg-build`、`git`、`openssh-client`、`rsync`、`curl`、`jq`、`zip`、`unzip`、`shellcheck`、`python3` |
| `gitea-runtime-maven:latest` | `0xMonkey` 组织 6 个活跃仓库（`.profile-private`、`BurpFastJsonScan`、`BurpShiroPassiveScan`、`DetSql`、`kmain`、`onescan`） | Liberica JDK 17、`mvn`、`git`、`bash`、`unzip`（PR #5） |
| `gitea-runtime-latex:latest` | `kenyon/MyResume` | `xelatex`、`tlmgr`、`fonts-noto-cjk`、`ctex` |

- **跨仓发布顺序**：下游新增容器工具依赖时，必须先合并本仓 PR 并完成镜像构建推送，再合并下游消费者 PR。
- **暂缓事项**：`AsustorAppCentral/adm-apps` 目前保留仓内 `scripts/build-apkg.sh`，是否切换为镜像内置 `/usr/local/bin/apkg-build` 待维护者另行确定，勿擅自切换。
- **已废弃资产**：`runtime-claudecode` 与原 `runtime-markdown`、`runtime-template`、`runtime-asustor` 均已从源码移除；Registry 中遗留镜像均可由现役 3 个 `gitea-runtime-{base,maven,latex}` 完整替代。

## 6. 本地门禁与验证命令

### 一键门禁（推荐通过 `just` 执行）

```bash
just lint        # bash -n + shellcheck -x + hadolint + YAML 校验 + 可选 actionlint + 安全与配置校验
just test        # runtimectl_smoke.sh + apkg_build_test.sh
just docs-build  # OINK 生产级静态构建（0 error / 0 warning）
```

### 分步验证命令

```bash
find scripts tests/smoke -type f -name '*.sh' -print0 | xargs -0 -n1 bash -n
find scripts tests/smoke -type f -name '*.sh' -print0 | xargs -0 shellcheck -x
shellcheck -x runtime-base/apkg-build
hadolint --config .hadolint.yaml --failure-threshold error runtime-*/Dockerfile
actionlint .github/workflows/build.yml
./scripts/ci/verify_dockerfile_safety.sh
./scripts/ci/verify_workflow_config.sh
bash ./tests/smoke/runtimectl_smoke.sh
bash ./tests/smoke/apkg_build_test.sh
```

### Dockerfile 改动后真实验证

```bash
./scripts/runtimectl.sh build --only <runtime> --platforms linux/amd64 --tag <tag>
./scripts/runtimectl.sh test --only <runtime> --tag <tag>
container-structure-test test --image git.httpx.online/kenyon/gitea-runtime-<runtime>:<tag> --config tests/structure/runtime-<runtime>.yaml
```

## 7. 环境限制与提交前检查

- `runtime-latex` 构建与测试耗时显著更长（CI 配置 120 分钟构建超时）。
- 提交前确认：`.agent/`、`docs/public/`、`docs/resources/`、`docs/.hugo_build.lock` 等临时副产物均未进入工作树或暂存区。
