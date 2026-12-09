#!/usr/bin/env bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CLI=(bash "$REPO_ROOT/scripts/runtimectl.sh")
TMP_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$TMP_DIR"
    rm -f "$REPO_ROOT"/runtime-*/Dockerfile.optimized
}

trap cleanup EXIT

run_ok() {
    local description="$1"
    shift

    echo "[PASS-CHECK] $description"
    "$@" >/dev/null
}

run_fail() {
    local description="$1"
    shift

    echo "[FAIL-CHECK] $description"
    if "$@" >/dev/null 2>&1; then
        echo "预期失败，但命令成功: $description" >&2
        exit 1
    fi
}

check_absent_with_self_test() {
    local description="$1"
    local pattern="$2"
    local positive_sample="$3"
    local target_file="$4"

    echo "[PASS-CHECK] $description"
    if ! grep -Eq -- "$pattern" <<< "$positive_sample"; then
        echo "断言自检失败（正例未命中）: $description" >&2
        exit 1
    fi
    if grep -Eq -- "$pattern" "$target_file"; then
        echo "回归检查失败（检测到禁止模式）: $description ($target_file)" >&2
        exit 1
    fi
}

check_optimize_clean_worktree() {
    echo "[PASS-CHECK] optimize 不污染工作树"
    local path_prefix=""
    if ! command -v docker >/dev/null 2>&1; then
        mkdir -p "$TMP_DIR/mock-bin"
        cat > "$TMP_DIR/mock-bin/docker" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
        chmod +x "$TMP_DIR/mock-bin/docker"
        path_prefix="$TMP_DIR/mock-bin:"
    fi
    PATH="${path_prefix}${PATH}" "${CLI[@]}" optimize --only markdown --report-file "$TMP_DIR/optimization-real.md" >/dev/null
    if [[ -e "$REPO_ROOT/runtime-markdown/Dockerfile.optimized" ]]; then
        echo "回归检查失败: optimize 在工作树生成了 runtime-markdown/Dockerfile.optimized" >&2
        exit 1
    fi
}

check_run_outside_repo_root() {
    echo "[PASS-CHECK] 从 /tmp 执行 build dry-run"
    (
        cd /tmp
        "${CLI[@]}" build --only markdown --dry-run --platforms linux/amd64 >/dev/null
    )
}

check_version_bump_and_release_clean_stdout() {
    echo "[PASS-CHECK] version bump/release dry-run stdout 版本提取纯净无 ANSI 污染"
    local bumped_version
    local release_output

    bumped_version="$("${CLI[@]}" version bump patch --dry-run 2>/dev/null)"
    if [[ ! "$bumped_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "回归检查失败: version bump --dry-run stdout 不纯净: $(printf '%q' "$bumped_version")" >&2
        exit 1
    fi

    release_output="$("${CLI[@]}" version release patch --dry-run 2>/dev/null)"
    if ! grep -Fq "将在变更日志中加入版本 ${bumped_version}" <<< "$release_output" || \
        ! grep -Fq "将创建 Git 标签: v${bumped_version}" <<< "$release_output"; then
        echo "回归检查失败: version release --dry-run 版本传递异常: $release_output" >&2
        exit 1
    fi
}

check_version_changelog_no_duplication() {
    echo "[PASS-CHECK] version changelog 不重复残留未发布章节标题"
    local fake_repo="$TMP_DIR/fake_repo"
    mkdir -p "$fake_repo/scripts/commands" "$fake_repo/scripts/lib"
    cp "$REPO_ROOT/scripts/commands/version.sh" "$fake_repo/scripts/commands/version.sh"
    cp "$REPO_ROOT/scripts/lib/common.sh" "$fake_repo/scripts/lib/common.sh"
    echo "1.0.1" > "$fake_repo/VERSION"
    cp "$REPO_ROOT/CHANGELOG.md" "$fake_repo/CHANGELOG.md"

    bash "$fake_repo/scripts/commands/version.sh" changelog --allow-dirty >/dev/null
    local section_count
    local added_header_count
    section_count=$(grep -c '^## \[' "$fake_repo/CHANGELOG.md")
    added_header_count=$(grep -c '^### 新增$' "$fake_repo/CHANGELOG.md")
    if [[ "$section_count" -ne 3 || "$added_header_count" -ne "$section_count" ]]; then
        echo "回归检查失败: CHANGELOG.md 章节数($section_count)与 '### 新增' 数量($added_header_count)不匹配" >&2
        exit 1
    fi
}

check_version_changelog_preserves_unreleased() {
    echo "[PASS-CHECK] version changelog 完整保留并迁移未发布实质条目"
    local fake_repo="$TMP_DIR/fake_repo_unreleased"
    mkdir -p "$fake_repo/scripts/commands" "$fake_repo/scripts/lib"
    cp "$REPO_ROOT/scripts/commands/version.sh" "$fake_repo/scripts/commands/version.sh"
    cp "$REPO_ROOT/scripts/lib/common.sh" "$fake_repo/scripts/lib/common.sh"
    echo "1.0.2" > "$fake_repo/VERSION"
    cat > "$fake_repo/CHANGELOG.md" <<'EOF'
# 变更日志

本文档记录了项目的所有重要变更。

## [未发布]

### 新增
- 支持从非仓库根目录执行 runtimectl

### 变更
### 修复
- 修复 version release 的 stdout 污染问题

### 移除

## [1.0.0] - 2025-01-15

### 新增
- 初始版本
EOF

    bash "$fake_repo/scripts/commands/version.sh" changelog --allow-dirty >/dev/null
    local new_section
    local unreleased_section

    new_section=$(awk '
        /^## \[1\.0\.2\]/ { in_new=1; next }
        /^## \[1\.0\.0\]/ { exit }
        in_new { print }
    ' "$fake_repo/CHANGELOG.md")
    if ! grep -Fq -- '- 支持从非仓库根目录执行 runtimectl' <<< "$new_section" || \
        ! grep -Fq -- '- 修复 version release 的 stdout 污染问题' <<< "$new_section"; then
        echo "回归检查失败: 未发布条目未被完整迁移至新版本段" >&2
        exit 1
    fi

    unreleased_section=$(awk '
        /^## \[未发布\]/ { in_u=1; next }
        /^## \[1\.0\.2\]/ { exit }
        in_u { print }
    ' "$fake_repo/CHANGELOG.md")
    if grep -Fq -- '- 支持从非仓库根目录执行 runtimectl' <<< "$unreleased_section"; then
        echo "回归检查失败: 迁移后未发布段落未重置清理" >&2
        exit 1
    fi
}

check_latex_dockerfile_hardening() {
    echo "[PASS-CHECK] runtime-latex/Dockerfile 判空 tlmgr_path 且使用单次批量 tlmgr install"
    local latex_df="$REPO_ROOT/runtime-latex/Dockerfile"
    local tlmgr_guard_count
    local tlmgr_install_count

    # shellcheck disable=SC2016
    tlmgr_guard_count=$(grep -c 'test -n "\$tlmgr_path"' "$latex_df" || true)
    if [[ "$tlmgr_guard_count" -lt 2 ]]; then
        echo "回归检查失败: runtime-latex/Dockerfile 缺少 Stage 1/2 两处 tlmgr_path 判空校验 (当前: $tlmgr_guard_count)" >&2
        exit 1
    fi

    tlmgr_install_count=$(grep -Ev '^[[:space:]]*#' "$latex_df" | grep -c 'tlmgr install' || true)
    if [[ "$tlmgr_install_count" -ne 1 ]]; then
        echo "回归检查失败: runtime-latex/Dockerfile 应仅执行单次批量 tlmgr install (当前: $tlmgr_install_count)" >&2
        exit 1
    fi
}

check_security_single_trivy_scan() {
    echo "[PASS-CHECK] security scan_with_trivy 仅执行单次 trivy 扫描并由 jq 生成文本摘要与基线对比"
    local sec_mock_bin="$TMP_DIR/sec-mock-bin"
    local sec_report_dir="$TMP_DIR/sec-mock-report"
    local call_log="$TMP_DIR/trivy-calls.log"
    mkdir -p "$sec_mock_bin" "$sec_report_dir"

    cat > "$sec_mock_bin/docker" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "image" && "${2:-}" == "inspect" ]]; then
    exit 0
fi
exit 1
EOF
    cat > "$sec_mock_bin/trivy" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$call_log"
out=""
while [[ \$# -gt 0 ]]; do
    if [[ "\$1" == "--output" ]]; then
        out="\$2"
        shift 2
    else
        shift
    fi
done
cat > "\$out" <<'JSON'
{"Results":[{"Vulnerabilities":[{"Severity":"HIGH","VulnerabilityID":"CVE-2026-0001","PkgName":"openssl","InstalledVersion":"3.0.0","FixedVersion":"3.0.1"}]}]}
JSON
EOF
    chmod +x "$sec_mock_bin/docker" "$sec_mock_bin/trivy"

    PATH="${sec_mock_bin}:${PATH}" "${CLI[@]}" security --only markdown --tools trivy --baseline --compare --report-dir "$sec_report_dir" >/dev/null

    local call_count
    call_count=$(wc -l < "$call_log")
    if [[ "$call_count" -ne 1 ]]; then
        echo "回归检查失败: scan_with_trivy 调用了 ${call_count} 次 trivy（预期 1 次）" >&2
        exit 1
    fi
    if ! grep -Fq 'CVE-2026-0001' "$sec_report_dir/markdown/trivy-gitea-runtime-markdown.txt"; then
        echo "回归检查失败: jq 未正确从 JSON 渲染 trivy 文本摘要表" >&2
        exit 1
    fi
    if [[ ! -f "$sec_report_dir/baseline.json" || ! -f "$sec_report_dir/comparison.md" ]]; then
        echo "回归检查失败: security --baseline / --compare 未生成基线与比较报告" >&2
        exit 1
    fi
}

run_ok "顶层帮助" "${CLI[@]}" --help
run_ok "build 帮助" "${CLI[@]}" build --help
run_ok "build dry-run" "${CLI[@]}" build --only markdown,maven --dry-run --platforms linux/amd64
run_ok "test dry-run" "${CLI[@]}" test --only markdown,maven --dry-run
run_ok "security dry-run" "${CLI[@]}" security --only markdown --dry-run --report-dir "$TMP_DIR/security"
run_ok "performance dry-run" "${CLI[@]}" performance --only markdown,maven --dry-run --report-dir "$TMP_DIR/performance"
run_ok "optimize dry-run" "${CLI[@]}" optimize --only markdown --dry-run --report-file "$TMP_DIR/optimization.md"
run_ok "pipeline dry-run" "${CLI[@]}" pipeline --only markdown --quick --dry-run --report-dir "$TMP_DIR/pipeline"
run_ok "version current" "${CLI[@]}" version current

run_fail "未知命令" "${CLI[@]}" unknown
run_fail "非法平台" "${CLI[@]}" build --only markdown --platforms invalid --dry-run
run_fail "test 多 runtime + image-name" "${CLI[@]}" test --only markdown,maven --image-name demo/image --dry-run

check_optimize_clean_worktree
check_run_outside_repo_root
check_version_bump_and_release_clean_stdout
check_version_changelog_no_duplication
check_version_changelog_preserves_unreleased
check_latex_dockerfile_hardening
check_security_single_trivy_scan
# shellcheck disable=SC2016
check_absent_with_self_test \
    "runtime-latex/Dockerfile 不再直接嵌套 dirname \$(find" \
    'dirname[[:space:]]+"\$\(find' \
    'ln -sfn "$(dirname "$(find /usr/local/TinyTeX/bin -name tlmgr | head -n 1)")" /usr/local/TinyTeX/bin/default' \
    "$REPO_ROOT/runtime-latex/Dockerfile"
# shellcheck disable=SC2016
check_absent_with_self_test \
    "runtime-latex/Dockerfile 不再定义 install_package() 逐个循环" \
    'install_package[[:space:]]*\(\)' \
    'install_package() { tlmgr install "$1"; }' \
    "$REPO_ROOT/runtime-latex/Dockerfile"
# shellcheck disable=SC2016
check_absent_with_self_test \
    "security 不再执行重复的 trivy table/sarif 扫描" \
    '--format[[:space:]]+(table|sarif)' \
    'trivy image --format table --severity "$SEVERITY_LEVELS" "$image_ref"' \
    "$REPO_ROOT/scripts/commands/security.sh"
# shellcheck disable=SC2016
check_absent_with_self_test \
    "performance 不使用已废弃的 .VirtualSize" \
    '\{\{\.VirtualSize\}\}' \
    'docker image inspect "$ref" --format "{{.VirtualSize}}"' \
    "$REPO_ROOT/scripts/commands/performance.sh"
# shellcheck disable=SC2016
check_absent_with_self_test \
    "performance 不使用 macOS 不兼容的 date +%s%3N" \
    'date[[:space:]]+\+%s%3N' \
    'start_time=$(date +%s%3N)' \
    "$REPO_ROOT/scripts/commands/performance.sh"
check_absent_with_self_test \
    "pipeline 不无差别清理宿主 builder 缓存" \
    'docker[[:space:]]+builder[[:space:]]+prune[[:space:]]+-f' \
    'docker builder prune -f >/dev/null 2>&1 || true' \
    "$REPO_ROOT/scripts/commands/pipeline.sh"
check_absent_with_self_test \
    "pipeline 子步骤失败不静默返回 0" \
    'append_step_status[[:space:]]+"(安全扫描|性能监控|优化分析)"[[:space:]]+"⚠️"' \
    'append_step_status "安全扫描" "⚠️"' \
    "$REPO_ROOT/scripts/commands/pipeline.sh"
# shellcheck disable=SC2016
check_absent_with_self_test \
    "security 不使用 GNU 专用的 date -Iseconds" \
    'date[[:space:]]+-Iseconds' \
    'baseline_data="{\"timestamp\":\"$(date -Iseconds)\",\"images\":{}}"' \
    "$REPO_ROOT/scripts/commands/security.sh"
# shellcheck disable=SC2016
check_absent_with_self_test \
    "security 不使用未转义的 .images.\${runtime_name}" \
    '\.images\.\$\{?runtime_name\}?' \
    'baseline_count=$(jq -r ".images.${runtime_name}.vulnerability_count // 0" "$baseline_file")' \
    "$REPO_ROOT/scripts/commands/security.sh"

echo "Smoke tests passed"
