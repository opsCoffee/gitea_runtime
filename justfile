set shell := ["bash", "-euo", "pipefail", "-c"]

# 列出全部可用开发命令
default:
    @just --list

# 使用 Docker Buildx Bake 并发构建镜像（支持透传任意参数，如 `just bake --print`）
bake *args:
    docker buildx bake {{args}}

# 运行全量静态检查（Shell 语法、ShellCheck、Hadolint、安全与工作流校验）
lint:
    find scripts tests -type f -name '*.sh' -print0 | xargs -0 -n1 bash -n
    bash -n runtime-base/apkg-build
    find scripts tests -type f -name '*.sh' -print0 | xargs -0 shellcheck -x
    shellcheck -x runtime-base/apkg-build
    hadolint --config .hadolint.yaml runtime-*/Dockerfile
    ./scripts/ci/verify_dockerfile_safety.sh
    ./scripts/ci/verify_workflow_config.sh

# 运行 runtimectl CLI 与 apkg-build 冒烟测试
smoke:
    bash ./tests/smoke/runtimectl_smoke.sh
    bash ./tests/smoke/apkg_build_test.sh

# 本地启动 Hugo / OINK 文档站实时预览
docs-serve:
    hugo serve -s docs

# 执行 OINK 文档站生产级静态构建
docs-build:
    hugo -s docs --gc --minify --cleanDestinationDir
