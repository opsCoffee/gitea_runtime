#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
# shellcheck disable=SC1091
# shellcheck source=../../scripts/lib/config.sh
source "$REPO_ROOT/scripts/lib/config.sh"

WORKFLOW_FILE="$REPO_ROOT/.github/workflows/build.yml"
WORKFLOW_CONTENT="$(cat "$WORKFLOW_FILE")"
REQUIRED_MATRIX_JOBS=(build test push-release)

error_exit() {
    echo "错误: $1" >&2
    exit 1
}

assert_contains() {
    local expected="$1"
    local description="$2"

    if ! grep -Fq "$expected" <<< "$WORKFLOW_CONTENT"; then
        error_exit "workflow 缺少 ${description}: ${expected}"
    fi
}

extract_job_matrix_runtimes() {
    local target_job="$1"

    awk -v target_job="$target_job" '
        function trim(s) {
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", s)
            return s
        }
        function strip_quotes(s) {
            gsub(/^["'\'']|["'\'']$/, "", s)
            return s
        }
        /^jobs:[[:space:]]*$/ {
            in_jobs = 1
            next
        }
        in_jobs && /^[^[:space:]#]/ {
            in_jobs = 0
            in_target = 0
            in_matrix = 0
            in_runtime_list = 0
        }
        !in_jobs {
            next
        }
        /^  [A-Za-z0-9_-]+:[[:space:]]*$/ {
            job = $1
            sub(/:$/, "", job)
            in_target = (job == target_job)
            in_matrix = 0
            in_runtime_list = 0
            next
        }
        !in_target {
            next
        }
        /^[[:space:]]+matrix:[[:space:]]*$/ {
            in_matrix = 1
            matrix_indent = match($0, /[^[:space:]]/) - 1
            in_runtime_list = 0
            next
        }
        in_matrix {
            if ($0 ~ /^[[:space:]]*$/ || $0 ~ /^[[:space:]]*#/) {
                next
            }
            cur_indent = match($0, /[^[:space:]]/) - 1
            if (cur_indent <= matrix_indent) {
                in_matrix = 0
                in_runtime_list = 0
                next
            }
            if ($0 ~ /^[[:space:]]+runtime:[[:space:]]*\[/) {
                line = $0
                sub(/^[^[]*\[/, "", line)
                sub(/\].*$/, "", line)
                n = split(line, items, ",")
                for (i = 1; i <= n; i++) {
                    item = strip_quotes(trim(items[i]))
                    if (item != "") {
                        print item
                    }
                }
                in_runtime_list = 0
                next
            }
            if ($0 ~ /^[[:space:]]+runtime:[[:space:]]*$/) {
                in_runtime_list = 1
                runtime_indent = cur_indent
                next
            }
            if (in_runtime_list) {
                if (cur_indent <= runtime_indent) {
                    in_runtime_list = 0
                    next
                }
                if ($0 ~ /^[[:space:]]+-[[:space:]]+/) {
                    item = $0
                    sub(/^[[:space:]]+-[[:space:]]+/, "", item)
                    sub(/[[:space:]]+#.*$/, "", item)
                    item = strip_quotes(trim(item))
                    if (item != "") {
                        print item
                    }
                }
            }
        }
    ' "$WORKFLOW_FILE"
}

verify_supported_runtimes_ssot() {
    local expected_sorted
    local expected_unique
    local job_name
    local -a job_runtimes
    local job_sorted
    local job_unique
    local missing_in_workflow
    local extra_in_workflow

    if [[ ${#SUPPORTED_RUNTIMES[@]} -eq 0 ]]; then
        error_exit "scripts/lib/config.sh 中 SUPPORTED_RUNTIMES 不能为空"
    fi

    expected_sorted="$(printf '%s\n' "${SUPPORTED_RUNTIMES[@]}" | sort)"
    expected_unique="$(printf '%s\n' "$expected_sorted" | uniq)"
    if [[ "$expected_sorted" != "$expected_unique" ]]; then
        error_exit "scripts/lib/config.sh 中 SUPPORTED_RUNTIMES 存在重复项: $(join_by_comma "${SUPPORTED_RUNTIMES[@]}")"
    fi

    for job_name in "${REQUIRED_MATRIX_JOBS[@]}"; do
        job_runtimes=()
        while IFS= read -r item; do
            if [[ -n "$item" ]]; then
                job_runtimes+=("$item")
            fi
        done < <(extract_job_matrix_runtimes "$job_name")

        if [[ ${#job_runtimes[@]} -eq 0 ]]; then
            error_exit "workflow job '${job_name}' 缺少 strategy.matrix.runtime 声明"
        fi

        job_sorted="$(printf '%s\n' "${job_runtimes[@]}" | sort)"
        job_unique="$(printf '%s\n' "$job_sorted" | uniq)"
        if [[ "$job_sorted" != "$job_unique" ]]; then
            error_exit "workflow job '${job_name}' 的 runtime 矩阵存在重复项: $(join_by_comma "${job_runtimes[@]}")"
        fi

        missing_in_workflow="$(comm -23 <(printf '%s\n' "$expected_unique") <(printf '%s\n' "$job_unique"))"
        extra_in_workflow="$(comm -13 <(printf '%s\n' "$expected_unique") <(printf '%s\n' "$job_unique"))"

        if [[ -n "$missing_in_workflow" || -n "$extra_in_workflow" ]]; then
            error_exit "SSOT 漂移: workflow job '${job_name}' 矩阵 [$(join_by_comma "${job_runtimes[@]}")] 与 scripts/lib/config.sh SUPPORTED_RUNTIMES [$(join_by_comma "${SUPPORTED_RUNTIMES[@]}")] 不一致"
        fi

        echo "workflow ${job_name} runtime: $(join_by_comma "${job_runtimes[@]}")"
    done
}

main() {
    assert_contains "REGISTRY: ${DEFAULT_REGISTRY_HOST}" "共享 registry host"
    assert_contains "REGISTRY_NAMESPACE: ${DEFAULT_REGISTRY_NAMESPACE}" "共享 registry namespace"
    assert_contains "FORCE_JAVASCRIPT_ACTIONS_TO_NODE24: true" "Node 24 JavaScript action 开关"
    assert_contains "scripts/ci/verify_workflow_config.sh" "配置校验脚本调用"
    assert_contains "bash ./tests/smoke/runtimectl_smoke.sh" "CLI smoke test 调用"
    assert_contains "bash ./scripts/runtimectl.sh build" "统一 build 入口"
    assert_contains "bash ./scripts/runtimectl.sh test" "统一 test 入口"
    assert_contains "exit-code: '1'" "Trivy 漏洞扫描门禁阻断开关"
    assert_contains "ignore-unfixed: true" "Trivy 忽略未修复上游漏洞配置"
    assert_contains "./scripts/ci/push_release_image.sh" "发布辅助脚本调用"

    verify_supported_runtimes_ssot

    echo "workflow 配置校验通过"
    echo "共享配置支持的 runtime: $(join_by_comma "${SUPPORTED_RUNTIMES[@]}")"
}

main "$@"
