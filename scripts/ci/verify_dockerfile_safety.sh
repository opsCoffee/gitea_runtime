#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

DEFAULT_TARGETS=()
TARGET_DISPLAY="runtime-*/Dockerfile"
CUSTOM_TARGET_SET=false

error_exit() {
    echo "错误: $1" >&2
    exit 1
}

usage() {
    cat <<EOF
用法: $(basename "$0") [--target <dir>]

选项:
  --target <dir>    指定待检查的目录（也可通过环境变量 VERIFY_TARGET_PATH 指定，默认: \$REPO_ROOT/runtime-*）
  -h, --help        显示帮助信息
EOF
}

matches_pattern() {
    local pattern="$1"
    local target_path="$2"
    grep -RInE --include='Dockerfile' "$pattern" "$target_path" || true
}

self_test_pattern_detector() {
    local pattern="$1"
    local sample_bad_line="$2"
    local description="$3"

    if ! grep -Eq "$pattern" <<< "$sample_bad_line"; then
        error_exit "安全校验器自检失败（正例未命中）: ${description}"
    fi
}

check_pattern_absent() {
    local pattern="$1"
    local sample_bad_line="$2"
    local description="$3"
    shift 3
    local target_paths=("$@")
    local matches

    if [[ ${#target_paths[@]} -eq 0 ]]; then
        target_paths=("${DEFAULT_TARGETS[@]}")
    fi

    self_test_pattern_detector "$pattern" "$sample_bad_line" "$description"
    matches=$(grep -RInE --exclude-dir=.git --include='Dockerfile' "$pattern" "${target_paths[@]}" || true)
    if [[ -n "$matches" ]]; then
        echo "$matches" >&2
        error_exit "检测到不安全的 Dockerfile 写法: ${description}"
    fi
}

resolve_targets() {
    local custom_target="${VERIFY_TARGET_PATH:-}"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --target)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    error_exit "参数 --target 需要指定目录路径"
                fi
                custom_target="$2"
                shift 2
                ;;
            --target=*)
                custom_target="${1#*=}"
                if [[ -z "$custom_target" ]]; then
                    error_exit "参数 --target 需要指定目录路径"
                fi
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                error_exit "未知参数: $1（使用 --help 查看用法）"
                ;;
        esac
    done

    if [[ -n "$custom_target" ]]; then
        if [[ ! -d "$custom_target" ]]; then
            error_exit "目标目录不存在: $custom_target"
        fi
        DEFAULT_TARGETS=("$custom_target")
        TARGET_DISPLAY="$custom_target"
        CUSTOM_TARGET_SET=true
    else
        shopt -s nullglob
        DEFAULT_TARGETS=("$REPO_ROOT"/runtime-*)
        shopt -u nullglob
        if [[ ${#DEFAULT_TARGETS[@]} -eq 0 ]]; then
            error_exit "未找到默认检查目录: $REPO_ROOT/runtime-*"
        fi
        TARGET_DISPLAY="runtime-*/Dockerfile"
        CUSTOM_TARGET_SET=false
    fi
}

main() {
    resolve_targets "$@"

    local latex_targets=("${DEFAULT_TARGETS[@]}")
    if [[ "$CUSTOM_TARGET_SET" == "false" && -d "$REPO_ROOT/runtime-latex" ]]; then
        latex_targets=("$REPO_ROOT/runtime-latex")
    fi

    # shellcheck disable=SC2016
    check_pattern_absent \
        'curl[[:space:]].*\|[[:space:]]*(sh|bash|/bin/sh|/bin/bash|ash|/bin/ash)' \
        'RUN curl -fsSL https://example.com/install.sh | sh' \
        'curl 管道执行 shell'
    check_pattern_absent \
        'wget[[:space:]].*\|[[:space:]]*(sh|bash|/bin/sh|/bin/bash|ash|/bin/ash)' \
        'RUN wget -qO- https://example.com/install.sh | bash' \
        'wget 管道执行 shell'
    # shellcheck disable=SC2016
    check_pattern_absent \
        '\$GITHUB_WORKSPACE' \
        'RUN cd $GITHUB_WORKSPACE' \
        '构建阶段依赖 GITHUB_WORKSPACE'
    check_pattern_absent \
        '^FROM[[:space:]]+[^#]*alpine' \
        'FROM node:22.23.0-alpine' \
        '使用存在 musl 安全/兼容风险的 Alpine 基础镜像'
    # shellcheck disable=SC2016
    check_pattern_absent \
        'TinyTeX/bin/x86_64-linux' \
        'ENV PATH="/usr/local/TinyTeX/bin/x86_64-linux:$PATH"' \
        '硬编码 x86_64-linux 路径导致 arm64 构建失败' \
        "${latex_targets[@]}"
    check_pattern_absent \
        '^ARG[[:space:]]+TINYTEX_INSTALLER_SHA256=[[:space:]]*$' \
        'ARG TINYTEX_INSTALLER_SHA256=' \
        'TinyTeX 安装脚本缺少默认 SHA256 校验值' \
        "${latex_targets[@]}"
    # shellcheck disable=SC2016
    check_pattern_absent \
        'if[[:space:]]+\[[[:space:]]+-n[[:space:]]+"?\$TINYTEX_INSTALLER_SHA256"?[[:space:]]*\]|TINYTEX_INSTALLER_SHA256.*(跳过|skip)' \
        'if [ -n "$TINYTEX_INSTALLER_SHA256" ]; then sha256sum -c -; else echo "Warning: TINYTEX_INSTALLER_SHA256 未设置，跳过校验"; fi' \
        'TinyTeX 安装脚本允许在 SHA256 为空时跳过校验' \
        "${latex_targets[@]}"
    check_pattern_absent \
        'npm[[:space:]]+install[[:space:]]+-g[[:space:]]+(npm@latest|markdownlint-cli2([[:space:]]|$))' \
        'RUN npm install -g markdownlint-cli2' \
        '全局 npm 包未固定版本号'

    echo "Dockerfile 安全校验通过"
    echo "检查范围: ${TARGET_DISPLAY}"
    echo "已校验项目: 禁止 curl|shell、wget|shell、GITHUB_WORKSPACE、Alpine 基础镜像、x86_64 硬编码路径、未校验或可跳过校验的远程安装器及未锁版本 npm 依赖"
}

main "$@"
