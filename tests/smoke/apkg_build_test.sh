#!/usr/bin/env bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APKG_BUILD="$REPO_ROOT/runtime-asustor/apkg-build"
TMP_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$TMP_DIR"
}

trap cleanup EXIT

fail() {
    echo "断言失败: $1" >&2
    exit 1
}

sha256_file() {
    local target="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$target" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$target" | awk '{print $1}'
    else
        fail "缺少 sha256sum 或 shasum 命令"
    fi
}

check_prereqs() {
    local cmd
    for cmd in jq tar gzip zip unzip; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            fail "缺少测试前置命令: $cmd"
        fi
    done
    if [[ ! -x "$APKG_BUILD" ]]; then
        fail "apkg-build 不存在或不可执行: $APKG_BUILD"
    fi
}

create_valid_fixture() {
    local fixture_dir="$1"
    mkdir -p "$fixture_dir/CONTROL" "$fixture_dir/usr/bin"

    cat > "$fixture_dir/CONTROL/config.json" <<'EOF'
{
    "general": {
        "package": "demo-app",
        "name": "Demo App",
        "version": "1.2.3",
        "architecture": "x86-64"
    }
}
EOF

    printf '#!/bin/sh\r\necho "post-install"\r\n' > "$fixture_dir/CONTROL/post-install.sh"
    chmod 0644 "$fixture_dir/CONTROL/post-install.sh"

    printf 'Demo description\r\n' > "$fixture_dir/CONTROL/description.txt"
    printf '1.2.3\r\n' > "$fixture_dir/app_version"
    chmod 0640 "$fixture_dir/app_version"

    printf 'MIT License\n' > "$fixture_dir/LICENSE"
    printf '# Demo App\n' > "$fixture_dir/README.md"
    printf '#!/bin/sh\necho "hello"\n' > "$fixture_dir/usr/bin/demo-app"
    chmod 0755 "$fixture_dir/usr/bin/demo-app"
}

test_normal_build_and_contents() {
    echo "[TEST 1/6] 正常打包与 APKG 2.0 内容校验"
    local src_dir="$TMP_DIR/case1_src"
    local out_dir="$TMP_DIR/case1_out"
    local apk_file="$out_dir/demo-app_1.2.3_x86-64.apk"

    create_valid_fixture "$src_dir"
    "$APKG_BUILD" --source "$src_dir" --output "$out_dir" >/dev/null

    [[ -f "$apk_file" ]] || fail "未生成预期 APK 文件: $apk_file"

    local apkg_ver
    apkg_ver="$(unzip -p "$apk_file" apkg-version)"
    [[ "$apkg_ver" == "2.0" ]] || fail "apkg-version 不匹配: $apkg_ver"

    local control_list
    control_list="$(unzip -p "$apk_file" control.tar.gz | tar -tzf -)"
    grep -q 'config\.json' <<< "$control_list" || fail "control.tar.gz 缺少 config.json"
    grep -q 'post-install\.sh' <<< "$control_list" || fail "control.tar.gz 缺少 post-install.sh"
    grep -q 'description\.txt' <<< "$control_list" || fail "control.tar.gz 缺少 description.txt"

    local data_list
    data_list="$(unzip -p "$apk_file" data.tar.gz | tar -tzf -)"
    grep -q 'app_version' <<< "$data_list" || fail "data.tar.gz 缺少 app_version"
    grep -q 'LICENSE' <<< "$data_list" || fail "data.tar.gz 缺少 LICENSE"
    grep -q 'README\.md' <<< "$data_list" || fail "data.tar.gz 缺少 README.md"
    grep -q 'usr/bin/demo-app' <<< "$data_list" || fail "data.tar.gz 缺少 usr/bin/demo-app"
}

test_reproducible_build() {
    echo "[TEST 2/6] 确定性可重现打包校验（间隔 1 秒 SHA256 一致）"
    local src_dir="$TMP_DIR/case2_src"
    local out_dir_1="$TMP_DIR/case2_out_1"
    local out_dir_2="$TMP_DIR/case2_out_2"
    local apk_1="$out_dir_1/demo-app_1.2.3_x86-64.apk"
    local apk_2="$out_dir_2/demo-app_1.2.3_x86-64.apk"

    create_valid_fixture "$src_dir"
    "$APKG_BUILD" --source "$src_dir" --output "$out_dir_1" >/dev/null
    sleep 1
    "$APKG_BUILD" --source "$src_dir" --output "$out_dir_2" >/dev/null

    local hash_1
    local hash_2
    hash_1="$(sha256_file "$apk_1")"
    hash_2="$(sha256_file "$apk_2")"

    if [[ "$hash_1" != "$hash_2" ]]; then
        fail "两次打包 SHA256 不一致: $hash_1 != $hash_2"
    fi
}

test_crlf_and_permissions() {
    echo "[TEST 3/6] CRLF 规范化与权限保留校验"
    local src_dir="$TMP_DIR/case3_src"
    local out_dir="$TMP_DIR/case3_out"
    local extract_dir="$TMP_DIR/case3_extract"
    local apk_file="$out_dir/demo-app_1.2.3_x86-64.apk"

    create_valid_fixture "$src_dir"
    "$APKG_BUILD" --source "$src_dir" --output "$out_dir" >/dev/null

    mkdir -p "$extract_dir/control" "$extract_dir/data"
    unzip -p "$apk_file" control.tar.gz | tar -xzf - -C "$extract_dir/control"
    unzip -p "$apk_file" data.tar.gz | tar -xzf - -C "$extract_dir/data"

    if LC_ALL=C grep -q $'\r' "$extract_dir/control/post-install.sh"; then
        fail "CONTROL/post-install.sh 仍包含 CR (\\r)"
    fi

    if LC_ALL=C grep -q $'\r' "$extract_dir/data/app_version"; then
        fail "app_version 仍包含 CR (\\r)"
    fi

    local post_install_mode
    post_install_mode="$(unzip -p "$apk_file" control.tar.gz | tar -tvzf - | awk '/post-install\.sh$/ {print $1}')"
    [[ "$post_install_mode" == "-rwxr-xr-x" ]] || fail "post-install.sh 权限不是 0755: $post_install_mode"

    local app_version_mode
    app_version_mode="$(unzip -p "$apk_file" data.tar.gz | tar -tvzf - | awk '/app_version$/ {print $1}')"
    [[ "$app_version_mode" == "-rw-r-----" ]] || fail "app_version 原始权限 0640 未保留: $app_version_mode"
}

test_utf8_bom_rejection() {
    echo "[TEST 4/6] UTF-8 BOM 拦截校验"
    local src_dir="$TMP_DIR/case4_src"
    local out_dir="$TMP_DIR/case4_out"
    local output

    create_valid_fixture "$src_dir"
    printf '\xef\xbb\xbf{"general":{"package":"demo-app","name":"Demo","version":"1.0.0","architecture":"x86-64"}}\n' \
        > "$src_dir/CONTROL/config.json"

    if output="$("$APKG_BUILD" --source "$src_dir" --output "$out_dir" 2>&1)"; then
        fail "包含 UTF-8 BOM 的 config.json 未被拦截"
    fi

    grep -qi 'BOM' <<< "$output" || fail "BOM 报错信息不明确: $output"
}

test_invalid_metadata_rejection() {
    echo "[TEST 5/6] 非法包名/版本号/架构拦截校验"
    local case_name
    local pkg_name
    local pkg_ver
    local pkg_arch
    local src_dir
    local out_dir

    local cases=(
        "uppercase_pkg|DemoApp|1.0.0|x86-64"
        "traversal_pkg|../evil|1.0.0|x86-64"
        "traversal_ver|demo-app|1.0..2|x86-64"
        "traversal_arch|demo-app|1.0.0|../x86-64"
    )

    for entry in "${cases[@]}"; do
        IFS='|' read -r case_name pkg_name pkg_ver pkg_arch <<< "$entry"
        src_dir="$TMP_DIR/case5_${case_name}_src"
        out_dir="$TMP_DIR/case5_${case_name}_out"
        create_valid_fixture "$src_dir"

        cat > "$src_dir/CONTROL/config.json" <<EOF
{
    "general": {
        "package": "$pkg_name",
        "name": "Demo App",
        "version": "$pkg_ver",
        "architecture": "$pkg_arch"
    }
}
EOF

        if "$APKG_BUILD" --source "$src_dir" --output "$out_dir" >/dev/null 2>&1; then
            fail "非法元数据用例未被拦截: $case_name ($pkg_name / $pkg_ver / $pkg_arch)"
        fi
    done
}

test_unknown_top_level_dir_warning() {
    echo "[TEST 6/6] 未知顶层目录告警校验"
    local src_dir="$TMP_DIR/case6_src"
    local out_dir="$TMP_DIR/case6_out"
    local output

    create_valid_fixture "$src_dir"
    mkdir -p "$src_dir/www" "$src_dir/docs"
    printf '<h1>hello</h1>\n' > "$src_dir/www/index.html"
    printf 'guide\n' > "$src_dir/docs/guide.md"

    output="$("$APKG_BUILD" --source "$src_dir" --output "$out_dir" 2>&1)"

    grep -q "www/" <<< "$output" || fail "未对未知顶层目录 www/ 输出告警: $output"
    if grep -q "docs/" <<< "$output"; then
        fail "白名单目录 docs/ 被误报为未知顶层目录: $output"
    fi
}

main() {
    check_prereqs
    test_normal_build_and_contents
    test_reproducible_build
    test_crlf_and_permissions
    test_utf8_bom_rejection
    test_invalid_metadata_rejection
    test_unknown_top_level_dir_warning
    echo "All apkg-build end-to-end tests passed!"
}

main "$@"
