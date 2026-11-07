#!/bin/bash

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
    if ! grep -Eq "$pattern" <<< "$positive_sample"; then
        echo "断言自检失败（正例未命中）: $description" >&2
        exit 1
    fi
    if grep -Eq "$pattern" "$target_file"; then
        echo "回归检查失败（检测到禁止模式）: $description ($target_file)" >&2
        exit 1
    fi
}

check_optimize_clean_worktree() {
    echo "[PASS-CHECK] optimize 不污染工作树"
    "${CLI[@]}" optimize --only markdown --report-file "$TMP_DIR/optimization-real.md" >/dev/null
    if [[ -e "$REPO_ROOT/runtime-markdown/Dockerfile.optimized" ]]; then
        echo "回归检查失败: optimize 在工作树生成了 runtime-markdown/Dockerfile.optimized" >&2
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
check_version_changelog_no_duplication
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

echo "Smoke tests passed"
