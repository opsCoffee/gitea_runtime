#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

error_exit() {
    echo "错误: $1" >&2
    exit 1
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
    local target_path="${4:-$REPO_ROOT/runtime-*}"
    local matches

    self_test_pattern_detector "$pattern" "$sample_bad_line" "$description"
    # shellcheck disable=SC2086
    matches=$(grep -RInE --include='Dockerfile' "$pattern" $target_path || true)
    if [[ -n "$matches" ]]; then
        echo "$matches" >&2
        error_exit "检测到不安全的 Dockerfile 写法: ${description}"
    fi
}

main() {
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
        "$REPO_ROOT/runtime-latex"
    check_pattern_absent \
        '^ARG[[:space:]]+TINYTEX_INSTALLER_SHA256=[[:space:]]*$' \
        'ARG TINYTEX_INSTALLER_SHA256=' \
        'TinyTeX 安装脚本缺少默认 SHA256 校验值' \
        "$REPO_ROOT/runtime-latex"
    check_pattern_absent \
        'npm[[:space:]]+install[[:space:]]+-g[[:space:]]+(npm@latest|markdownlint-cli2([[:space:]]|$))' \
        'RUN npm install -g markdownlint-cli2' \
        '全局 npm 包未固定版本号'

    echo "Dockerfile 安全校验通过"
    echo "检查范围: runtime-*/Dockerfile"
    echo "已校验项目: 禁止 curl|shell、wget|shell、GITHUB_WORKSPACE、Alpine 基础镜像、x86_64 硬编码路径、未校验远程安装器及未锁版本 npm 依赖"
}

main "$@"
