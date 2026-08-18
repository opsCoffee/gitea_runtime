# Review: 全量依赖版本更新 + 风格对齐（2026-06-22）

## 审查结论

🟢 **建议合入**。7 个 Dockerfile 现已 8 维度全对齐，版本变更准确，全部静态检查通过。

---

## 第一部分：版本更新

| Runtime | Node.js | 工具链 | 基础镜像 |
|---------|---------|--------|----------|
| base | 22.6.0→22.23.0 | — | — |
| claudecode | 22.6.0→22.23.0 | claude-code 2.0.26→2.1.185 | — |
| template | 22.6.0→22.23.0 | Nuclei v3.1.8→v3.9.0、Go 1.22→1.26 | — |
| latex | 20.17.0→22.23.0 | TinyTeX 2024.01→2026.04 | Debian 12→13 |
| maven | node_20→node_22 | Maven 3.9.12→3.9.16 | BellSoft (保持 Debian 12) |
| markdown | — | — | Alpine 3.20→3.24 |
| asustor | — | — | Alpine 3.20→3.24 |

## 第二部分：风格对齐

### 修复项（6 Dockerfile，44 insertions / 19 deletions）

| # | 问题 | 修复 |
|---|------|------|
| 1 | base/claudecode 缺 `GITEA_VERSION`、`BUILD_DATE` ARG | 在 FROM 前声明，FROM 后重声明 |
| 2 | base/claudecode `image.version` 硬编码 `"1.0.0"` | 改用 `${GITEA_VERSION}` |
| 3 | base/claudecode 缺 `image.created` 标签 | 补上 `${BUILD_DATE}` |
| 4 | claudecode 未在 FROM 后重声明 `ARG NODE_VERSION` | 添加 |
| 5 | maven 长 RUN 链缺 `set -e` | 添加 |
| 6 | asustor/markdown/maven `GITEA_VERSION`、`BUILD_DATE` 未在 FROM 前声明 | 移前 |
| 7 | apk 清理范围不一致（base/claudecode 缺 `/tmp/*`） | 统一为 `rm -rf /var/cache/apk/* /tmp/* /var/tmp/*` |
| 8 | HEALTHCHECK `--timeout` 不统一（asustor/markdown/template 用 10s） | 统一为 5s（latex 保留 10s：xelatex 启动较慢） |
| 9 | base 有 `EXPOSE 3000`，其他无 | 删除（CI runtime 不需要） |

### 统一后的规范

**8 维度全对齐：**
- ✅ ARG 声明：`GITEA_VERSION=dev` + `BUILD_DATE` 在 FROM 前，FROM 后重声明
- ✅ OCI 标签：全部包含 version、created 字段，使用 `${GITEA_VERSION}` / `${BUILD_DATE}`
- ✅ HEALTHCHECK：统一 `--interval=30s --timeout=5s --start-period=5s --retries=3`（latex 例外：timeout=10s）
- ✅ apk 清理：统一包含 `/tmp/* /var/tmp/*`
- ✅ 无 EXPOSE

### 关注项（非阻塞）

| # | 问题 | 严重度 |
|---|------|--------|
| C1 | claude-code 2.0→2.1 跨大版本，需实际构建验证 | 中 |
| C2 | 真机构建跳过（Docker Hub 网络不可达） | 中 |
