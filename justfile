set shell := ["bash", "-euo", "pipefail", "-c"]

# 列出全部可用开发命令
default:
    @just --list

# 使用 Docker Buildx Bake 并发构建镜像（支持透传任意参数，如 `just bake --print`）
bake *args:
    docker buildx bake {{args}}

# 运行全量静态检查（Shell 语法、ShellCheck、Hadolint、YAML 校验、可选 actionlint、安全与工作流校验）
lint:
    find scripts tests/smoke -type f -name '*.sh' -print0 | xargs -0 -n1 bash -n
    bash -n runtime-base/apkg-build
    find scripts tests/smoke -type f -name '*.sh' -print0 | xargs -0 shellcheck -x
    shellcheck -x runtime-base/apkg-build
    hadolint --config .hadolint.yaml runtime-*/Dockerfile
    python3 -c 'import yaml, glob; [yaml.safe_load(open(f)) for f in [".github/workflows/build.yml"] + glob.glob("tests/structure/*.yaml")]; print("YAML OK")'
    if command -v actionlint >/dev/null 2>&1; then actionlint .github/workflows/build.yml; else echo "skip actionlint (not installed)"; fi
    ./scripts/ci/verify_dockerfile_safety.sh
    ./scripts/ci/verify_workflow_config.sh

# 运行 runtimectl CLI 与 apkg-build 端到端冒烟测试
test:
    bash ./tests/smoke/runtimectl_smoke.sh
    bash ./tests/smoke/apkg_build_test.sh

# 兼容别名：等同于 `just test`
smoke: test

# 本地启动 Hugo / OINK 文档站实时预览
docs-serve:
    GOWORK=off HUGO_MODULE_WORKSPACE=off hugo serve -s docs

# 执行 OINK 文档站生产级静态构建
docs-build:
    GOWORK=off HUGO_MODULE_WORKSPACE=off hugo -s docs --gc --minify --cleanDestinationDir --environment production --printPathWarnings
