#!/usr/bin/env bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CLI=(bash "$REPO_ROOT/scripts/runtimectl.sh")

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

check_help_output() {
    echo "[PASS-CHECK] 顶层帮助仅展示核心子命令"
    local help_output
    local removed_cmd

    help_output="$("${CLI[@]}" --help)"
    if ! grep -Eq '^[[:space:]]+build[[:space:]]+' <<< "$help_output" || \
        ! grep -Eq '^[[:space:]]+test[[:space:]]+' <<< "$help_output"; then
        echo "回归检查失败: --help 缺少 build 或 test 子命令说明" >&2
        exit 1
    fi

    for removed_cmd in security performance optimize pipeline version; do
        if grep -Eq "^[[:space:]]+${removed_cmd}[[:space:]]+" <<< "$help_output"; then
            echo "回归检查失败: --help 仍残留已移除子命令 ${removed_cmd}" >&2
            exit 1
        fi
    done
}

check_removed_scripts_absent() {
    echo "[PASS-CHECK] 已移除的冗余脚本不存在"
    local removed_path

    for removed_path in \
        "$REPO_ROOT/scripts/commands/security.sh" \
        "$REPO_ROOT/scripts/commands/performance.sh" \
        "$REPO_ROOT/scripts/commands/optimize.sh" \
        "$REPO_ROOT/scripts/commands/pipeline.sh" \
        "$REPO_ROOT/scripts/commands/version.sh" \
        "$REPO_ROOT/scripts/lib/report.sh"; do
        if [[ -e "$removed_path" ]]; then
            echo "回归检查失败: 冗余脚本仍然存在: ${removed_path}" >&2
            exit 1
        fi
    done
}

check_lib_helpers() {
    echo "[PASS-CHECK] scripts/lib/ 核心辅助函数行为正确"
    (
        # shellcheck disable=SC1091
        source "$REPO_ROOT/scripts/lib/runtime.sh"

        runtime_supported base
        runtime_supported maven
        runtime_supported latex
        if runtime_supported unknown; then
            echo "回归检查失败: runtime_supported 不应接受 unknown" >&2
            exit 1
        fi

        parse_runtime_list "base,maven,base"
        if [[ "${#PARSED_RUNTIMES[@]}" -ne 2 || "${PARSED_RUNTIMES[0]}" != "base" || "${PARSED_RUNTIMES[1]}" != "maven" ]]; then
            echo "回归检查失败: parse_runtime_list 去重异常: ${PARSED_RUNTIMES[*]}" >&2
            exit 1
        fi

        if [[ "$(runtime_image_name base)" != "gitea-runtime-base" ]]; then
            echo "回归检查失败: runtime_image_name 返回异常" >&2
            exit 1
        fi

        if [[ "$(runtime_image_repo "git.httpx.online/kenyon" maven)" != "git.httpx.online/kenyon/gitea-runtime-maven" ]]; then
            echo "回归检查失败: runtime_image_repo 返回异常" >&2
            exit 1
        fi

        validate_registry "$DEFAULT_REGISTRY"
        validate_tag "v20261209"
        validate_platforms "linux/amd64,linux/arm64"
    )
}

check_run_outside_repo_root() {
    echo "[PASS-CHECK] 从 /tmp 执行 build dry-run"
    (
        cd /tmp
        "${CLI[@]}" build --only base --dry-run --platforms linux/amd64 >/dev/null
    )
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

run_ok "顶层帮助" "${CLI[@]}" --help
run_ok "build 帮助" "${CLI[@]}" build --help
run_ok "test 帮助" "${CLI[@]}" test --help
run_ok "build dry-run" "${CLI[@]}" build --only base,maven,latex --dry-run --platforms linux/amd64
run_ok "test dry-run" "${CLI[@]}" test --only base,maven,latex --dry-run
run_ok "工作流配置校验" bash "$REPO_ROOT/scripts/ci/verify_workflow_config.sh"

run_fail "未知命令 unknown" "${CLI[@]}" unknown
run_fail "已移除子命令 security" "${CLI[@]}" security --help
run_fail "已移除子命令 performance" "${CLI[@]}" performance --help
run_fail "已移除子命令 optimize" "${CLI[@]}" optimize --help
run_fail "已移除子命令 pipeline" "${CLI[@]}" pipeline --help
run_fail "已移除子命令 version" "${CLI[@]}" version current
run_fail "非法平台" "${CLI[@]}" build --only base --platforms invalid --dry-run
run_fail "不支持的 runtime" "${CLI[@]}" build --only invalid-runtime --dry-run
run_fail "test 多 runtime + image-name" "${CLI[@]}" test --only base,maven --image-name demo/image --dry-run

check_help_output
check_removed_scripts_absent
check_lib_helpers
check_run_outside_repo_root
check_latex_dockerfile_hardening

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

echo "Smoke tests passed"
