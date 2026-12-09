#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 4 ]]; then
    echo "用法: $0 <runtime> <image_repo> <build_tag> <date_tag>" >&2
    exit 1
fi

RUNTIME="$1"
IMAGE_REPO="$2"
BUILD_TAG="$3"
DATE_TAG="$4"
IMAGE_TAR="${RUNTIME}-image.tar"

# 镜像发布版本策略：统一使用 CalVer (vYYYYMMDD) 作为不可变版本标签及 OCI version，
# 同时推送 :latest 滚动标签供下游消费者统一引用。
if [[ "$RUNTIME" == "latex" ]]; then
    echo "Processing LaTeX image (AMD64 only, version: $DATE_TAG)..."
    docker load -i "$IMAGE_TAR"
    CURRENT_VERSION="$(docker inspect --format '{{ index .Config.Labels "org.opencontainers.image.version" }}' "$IMAGE_REPO:$BUILD_TAG" 2>/dev/null || true)"
    if [[ "$CURRENT_VERSION" == "$DATE_TAG" ]]; then
        docker tag "$IMAGE_REPO:$BUILD_TAG" "$IMAGE_REPO:latest"
        docker tag "$IMAGE_REPO:$BUILD_TAG" "$IMAGE_REPO:$DATE_TAG"
    else
        echo "Aligning LaTeX image OCI version label: ${CURRENT_VERSION:-<empty>} -> $DATE_TAG"
        docker build \
            --label "org.opencontainers.image.version=$DATE_TAG" \
            --label "org.opencontainers.image.created=$(date -u +'%Y-%m-%dT%H:%M:%SZ')" \
            --tag "$IMAGE_REPO:latest" \
            --tag "$IMAGE_REPO:$DATE_TAG" \
            - <<< "FROM $IMAGE_REPO:$BUILD_TAG"
    fi
    docker push "$IMAGE_REPO:latest"
    docker push "$IMAGE_REPO:$DATE_TAG"
    exit 0
fi

echo "Processing multi-arch image for $RUNTIME (version: $DATE_TAG)..."
docker buildx build \
    --platform "linux/amd64,linux/arm64" \
    --tag "$IMAGE_REPO:latest" \
    --tag "$IMAGE_REPO:$DATE_TAG" \
    --build-arg "GITEA_VERSION=$DATE_TAG" \
    --build-arg "BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ')" \
    --push \
    "./runtime-${RUNTIME}"
