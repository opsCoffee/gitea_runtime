# TODO

## 当前任务：无活跃任务

## 已完成（2026-06-22）

### 🔴 P0 — Node.js 安全更新
- [x] Node.js 22.6.0→22.23.0（base/claudecode/template）
- [x] Node.js 20 EOL→22.23.0（latex/maven）

### 🟡 P1 — 工具链版本更新
- [x] Maven 3.9.12→3.9.16
- [x] Nuclei v3.1.8→v3.9.0
- [x] Go 1.22→1.26
- [x] claude-code 2.0.26→2.1.185

### 🟢 P2 — 基础镜像更新
- [x] Alpine 3.20→3.24（asustor/markdown）
- [x] TinyTeX 2024.01→2026.04
- [x] Debian 12→13 Trixie（runtime-latex）
- [x] runtime-maven Debian：保持 BellSoft + Debian 12（JDK 稳定性优先，Debian 12 安全支持至 2028-06）

## 后续可考虑（非紧急）
- [ ] BellSoft Liberica JDK 17 → 21 LTS（runtime-maven）
- [ ] 真机构建验证（需 Docker Hub 可达网络）
- [ ] Bump VERSION + CHANGELOG
