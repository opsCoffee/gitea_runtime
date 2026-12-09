# Gitea Runtime

面向 Gitea Actions Runner 的标准化容器运行时镜像集与统一构建/测试/发布工具链。通过将常用工具链预装至基于 Debian Trixie Slim（及 Liberica JDK 17）的多架构镜像，消除流水线冷启动耗时并固化供应链安全门禁。

## 文档导航

本项目文档按「意图 - 架构 - 设计 - 实现 - 测试 - 历史」六维主线收口在自包含的 Hugo + OINK 文档站（`docs/`）中：

- [docs/README.md](docs/README.md)：文档站本地预览、生产构建与排错说明
- [01 意图（Intent）](docs/content/docs/intent/_index.md)：项目定位、核心痛点、工程红线与快速上手
- [02 架构（Architecture）](docs/content/docs/architecture/_index.md)：运行时矩阵、分层脚本架构、GitHub Actions 链路与安全边界
- [03 设计（Design）](docs/content/docs/design/_index.md)：核心 ADR 账本、[Dockerfile 风格规范](docs/content/docs/design/dockerfile-style.md)、版本与 CLI 契约
- [04 实现（Implementation）](docs/content/docs/implementation/_index.md)：`runtimectl.sh`、多阶段构建、`apkg-build` 与 TinyTeX 多架构方案
- [05 测试（Testing）](docs/content/docs/testing/_index.md)：静态安全门禁、CLI 冒烟回归、功能测试与 Trivy 扫描
- [06 历史（History）](docs/content/docs/history/_index.md)：2024–2026 演进时间轴与优化/踩坑账本

## 运行时矩阵

所有镜像统一发布至 `git.httpx.online/kenyon/gitea-runtime-<name>`，提供不可变 UTC CalVer 标签（`vYYYYMMDD`）与滚动标签（`latest`，下游统一引用 `latest`）。

| runtime | 定位 | 基础镜像 | 关键工具 | 文档 |
| --- | --- | --- | --- | --- |
| `markdown` | Markdown 检查与格式验证 | `node:22.23.0-trixie-slim` | `markdownlint-cli2`, `node`, `python3` | [runtime-markdown/README.md](runtime-markdown/README.md) |
| `asustor` | ASUSTOR APKG 2.0 打包与 NAS 脚本（默认 `root`） | `node:22.23.0-trixie-slim` | `apkg-build`, `curl`, `jq`, `zip`, `unzip`, `shellcheck`, `python3` | [runtime-asustor/README.md](runtime-asustor/README.md) |
| `template` | Nuclei 安全模板验证与校验和 | `node:22.23.0-trixie-slim` | `nuclei`, `generate-checksum`, `git` | [runtime-template/README.md](runtime-template/README.md) |
| `latex` | XeLaTeX 中文文档编译 | `node:22.23.0-trixie-slim` | `TinyTeX`, `xelatex`, `tlmgr`, `fonts-noto-cjk` | [runtime-latex/README.md](runtime-latex/README.md) |
| `base` | 通用 Node.js 与文件同步基础环境 | `node:22.23.0-trixie-slim` | `node`, `npm`, `git`, `openssh-client`, `rsync` | [runtime-base/README.md](runtime-base/README.md) |
| `maven` | Java / Maven 与前端混合构建环境 | `bellsoft/liberica-openjdk-debian:17` | `java`, `mvn`, `node`, `npm`, `unzip` | [runtime-maven/README.md](runtime-maven/README.md) |

## 快速命令

项目所有本地构建、测试与分析统一通过 [scripts/runtimectl.sh](scripts/runtimectl.sh) 执行：

```bash
# 查看帮助与支持的命令
./scripts/runtimectl.sh help

# 构建与测试单个或多个 runtime
./scripts/runtimectl.sh build --only markdown,base --platforms linux/amd64
./scripts/runtimectl.sh test --only markdown,base

# 安全扫描、性能分析与快速流水线
./scripts/runtimectl.sh security --only base --dry-run
./scripts/runtimectl.sh performance --only base --analyze-only --report-dir /tmp/perf
./scripts/runtimectl.sh pipeline --only markdown,template --quick
```

## 本地门禁校验

```bash
./scripts/ci/verify_workflow_config.sh
./scripts/ci/verify_dockerfile_safety.sh
bash ./tests/smoke/runtimectl_smoke.sh
```

## 仓库结构

```text
gitea_runtime/
├── README.md                  # 项目总览与快速入口
├── AGENTS.md                  # 代理工程红线与文档路由
├── .agents/skills/            # 仓库级开发 SOP 技能
├── docs/                      # 自包含 Hugo + OINK 六维文档站
├── scripts/                   # runtimectl.sh、commands/、lib/、ci/
├── tests/smoke/               # CLI 与回归冒烟测试
└── runtime-{asustor,base,latex,markdown,maven,template}/
```

## 许可证

本项目采用 MIT 许可证，详见 [LICENSE](LICENSE)。
