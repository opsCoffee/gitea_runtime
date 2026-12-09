---
title: 安全扫描、性能分析与优化检查
description: Trivy SARIF 漏洞阻断门禁、performance 指标采集与 optimize 静态分析说明。
weight: 30
---

## 1. Trivy 安全扫描门禁

在 GitHub Actions 的 `test` 阶段，每个已通过功能测试的运行时镜像都会经过 `aquasecurity/trivy-action@v0.35.0` 扫描：

- **阻断级别**：`severity: 'CRITICAL,HIGH'` + `exit-code: '1'`；
- **降噪策略**：`ignore-unfixed: true`（仅阻断已有上游补丁可修复的高危/严重漏洞）；
- **报告归档**：导出 SARIF 文件并上传至 Code Scanning。

本地可通过 `./scripts/runtimectl.sh security --only <runtime>` 调用本地 Trivy/Grype/Docker Scout（宿主未安装时会尝试通过 Docker 拉取 Trivy 镜像）。

## 2. 性能分析（`runtimectl.sh performance`）

用于统计镜像压缩/解压体积、镜像层数与容器冷启动耗时，并输出 Markdown 报告：

```bash
# 仅静态分析镜像体积与层数（依赖宿主 numfmt）
./scripts/runtimectl.sh performance --only base --analyze-only --report-dir /tmp/perf

# 完整性能基准（额外依赖宿主 bc）
./scripts/runtimectl.sh performance --only base --report-dir /tmp/perf
```

## 3. Dockerfile 静态优化建议（`runtimectl.sh optimize`）

`./scripts/runtimectl.sh optimize --only <runtime> --report-file /tmp/opt.md` 用于扫描镜像层结构、缓存清理与元数据规范并生成分析报告，不会改写或污染工作树中的 Dockerfile。
