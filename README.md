# Gitea Runtime

面向 Gitea Actions Runner 的标准化容器运行时镜像集与统一构建/测试/发布工具链（当前仓库版本 `2.0.0`）。通过将常用工具链预装至基于 Debian Trixie Slim（及 Liberica JDK 17）的多架构非 root 镜像，消除流水线冷启动耗时并固化供应链安全门禁。

## 文档导航

本项目文档按「意图 - 架构 - 设计 - 实现 - 测试 - 历史」六维主线收口在自包含的 Hugo + OINK 文档站（`docs/`）中：

- [docs/README.md](docs/README.md)：文档站本地预览、生产构建与排错说明
- [01 意图（Intent）](docs/content/docs/intent/_index.md)：项目定位、核心痛点、工程红线与快速上手
- [02 架构（Architecture）](docs/content/docs/architecture/_index.md)：三大运行时矩阵、分层脚本架构、GitHub Actions 链路与安全边界
- [03 设计（Design）](docs/content/docs/design/_index.md)：核心 ADR 账本、[Dockerfile 风格规范](docs/content/docs/design/dockerfile-style.md)、版本与 CLI 契约
- [04 实现（Implementation）](docs/content/docs/implementation/_index.md)：`runtimectl.sh`、多阶段构建、`apkg-build` 与 TinyTeX 多架构方案
- [05 测试（Testing）](docs/content/docs/testing/_index.md)：静态安全门禁、冒烟回归、`container-structure-test` 结构契约与 Trivy 扫描
- [06 历史（History）](docs/content/docs/history/_index.md)：2024–2026 演进时间轴与优化/踩坑账本

## 运行时矩阵

所有镜像统一发布至 `git.httpx.online/kenyon/gitea-runtime-<name>`，全量以非 root 用户 `appuser`（UID/GID `1001`）运行，提供不可变 UTC CalVer 标签（`vYYYYMMDD`）与滚动标签（`latest`，下游统一引用 `latest`）。

| runtime | 定位 | 基础镜像 | 关键工具 | 文档 |
| --- | --- | --- | --- | --- |
| `base` | 统一通用基础运行时（合并原 `markdown`/`template`/`asustor`） | `node:22.23.5-trixie-slim` | `node`, `npm`, `markdownlint-cli2`, `nuclei`, `generate-checksum`, `apkg-build`, `rsync`, `openssh-client`, `curl`, `jq`, `zip`, `unzip`, `shellcheck`, `python3` | [runtime-base/README.md](runtime-base/README.md) |
| `maven` | Java / Maven 与前端混合构建环境 | `bellsoft/liberica-openjdk-debian:17` | `java`, `mvn`, `node`, `npm`, `unzip` | [runtime-maven/README.md](runtime-maven/README.md) |
| `latex` | XeLaTeX 中文文档编译 | `node:22.23.5-trixie-slim` | `TinyTeX`, `xelatex`, `tlmgr`, `fonts-noto-cjk` | [runtime-latex/README.md](runtime-latex/README.md) |

## 快速命令

项目本地日常开发、静态校验与文档构建统一通过根目录 [justfile](justfile) 编排，镜像构建与容器功能测试通过精简后的 [scripts/runtimectl.sh](scripts/runtimectl.sh)（`build` / `test`）或 `docker buildx bake` 执行：

```bash
# 查看全部 just 开发命令
just --list

# 运行全量静态检查（bash -n、shellcheck、hadolint、YAML 校验、可选 actionlint、安全与配置校验）
just lint

# 运行 CLI 与 apkg-build 端到端冒烟测试
just test

# 构建与测试单个或多个 runtime
./scripts/runtimectl.sh build --only base,maven --platforms linux/amd64
./scripts/runtimectl.sh test --only base,maven

# 使用 docker-bake.hcl 并发构建预览或执行
just bake --print
```

## 仓库结构

```text
gitea_runtime/
├── README.md                  # 项目总览与快速入口
├── AGENTS.md                  # 代理工程红线与文档路由
├── VERSION                    # 仓库工具链 SemVer 版本（2.0.0）
├── CHANGELOG.md               # 版本变更日志
├── justfile                   # 统一本地开发与门禁入口
├── docker-bake.hcl            # 声明式 Buildx Bake 并发构建配置
├── .agents/skills/            # 仓库级开发 SOP 技能
├── docs/                      # 自包含 Hugo + OINK 六维文档站
├── scripts/                   # runtimectl.sh、commands/{build,test}.sh、lib/、ci/
├── tests/                     # CLI/apkg-build 冒烟测试与 container-structure-test 契约
└── runtime-{base,maven,latex}/
```

## 许可证

本项目采用 MIT 许可证，详见 [LICENSE](LICENSE)。
