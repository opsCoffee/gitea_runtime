# 进度记录

## 2026-06-22

### 任务：全量依赖版本更新 ✅ 已完成

- **时间戳**: 2026-06-22
- **背景**: 继 Node.js 安全更新后，继续推进全部可更新依赖的版本提升

### 第一批：Node.js 安全更新
- [x] runtime-base: 22.6.0 → 22.23.0
- [x] runtime-claudecode: 22.6.0 → 22.23.0
- [x] runtime-template: 22.6.0 → 22.23.0
- [x] runtime-latex: 20.17.0 → 22.23.0（Node 20 EOL 修复）
- [x] runtime-maven: node_20.x → node_22.x（Node 20 EOL 修复）

### 第二批：P1 工具链更新
- [x] Maven: 3.9.12 → 3.9.16（SHA512 已更新）
- [x] Nuclei: v3.1.8 → v3.9.0
- [x] Go 构建阶段: 1.22 → 1.26（runtime-template）
- [x] claude-code: 2.0.26 → 2.1.185

### 第三批：P2 基础镜像更新
- [x] Alpine: 3.20 → 3.24（asustor + markdown）
- [x] TinyTeX: 2024.01 → 2026.04

### 总影响范围
- **15 文件，34 insertions / 34 deletions**
- 全部 7 个 runtime 的 Dockerfile 和 README 已同步

### 验证
- [x] bash -n 语法检查
- [x] shellcheck 静态分析
- [x] verify_dockerfile_safety.sh 安全校验
- [x] runtimectl_smoke.sh 冒烟测试（14/14 PASS）
- [x] 所有 Docker Hub 标签确认存在
- ⚠️ 真机构建跳过（本地 Docker Hub 不可达）

### 历史
- 2026-03-29：runtime-asustor 用户策略分析（已完成）
