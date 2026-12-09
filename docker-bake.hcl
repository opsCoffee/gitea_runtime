# ==============================================================================
# Gitea Runtime — 声明式 Docker Buildx Bake 并发构建配置 (SSOT)
#
# 常用示例：
#   docker buildx bake --print                           # 预览全部目标解析结果
#   docker buildx bake                                   # 构建全部 6 个运行时镜像
#   docker buildx bake markdown base                     # 仅构建指定运行时
#   IMAGE_TAG=dev PLATFORMS=linux/amd64 docker buildx bake --load base
#   CALVER_TAG=v20261209 GITEA_VERSION=v20261209 BUILD_DATE=2026-12-09T00:00:00Z \
#     docker buildx bake --push
# ==============================================================================

variable "REGISTRY" {
  default = "git.httpx.online"
}

variable "REGISTRY_NAMESPACE" {
  default = "kenyon"
}

variable "IMAGE_TAG" {
  default = "latest"
}

variable "CALVER_TAG" {
  default = ""
}

variable "GITEA_VERSION" {
  default = "dev"
}

variable "BUILD_DATE" {
  default = ""
}

variable "NODE_VERSION" {
  default = "22.23.0"
}

variable "PLATFORMS" {
  default = ["linux/amd64", "linux/arm64"]
}

function "image_tags" {
  params = [runtime]
  result = compact([
    "${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-${runtime}:${IMAGE_TAG}",
    CALVER_TAG != "" ? "${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-${runtime}:${CALVER_TAG}" : "",
  ])
}

group "default" {
  targets = [
    "markdown",
    "asustor",
    "template",
    "latex",
    "base",
    "maven",
  ]
}

target "_common" {
  platforms = PLATFORMS

  args = {
    NODE_VERSION  = NODE_VERSION
    GITEA_VERSION = GITEA_VERSION
    BUILD_DATE    = BUILD_DATE
  }

  labels = {
    "org.opencontainers.image.authors"  = "kenyon <kenyon@noreply.localhost>"
    "org.opencontainers.image.source"   = "https://git.httpx.online/kenyon/gitea_runtime"
    "org.opencontainers.image.url"      = "https://git.httpx.online/kenyon/gitea_runtime"
    "org.opencontainers.image.vendor"   = "Gitea Runtime Project"
    "org.opencontainers.image.licenses" = "MIT"
    "org.opencontainers.image.version"  = GITEA_VERSION
    "org.opencontainers.image.created"  = BUILD_DATE
  }

  # 默认保持本地开发友好（无强制远端缓存依赖）；
  # CI 环境可按需通过 --set 或取消注释启用 GHA / Registry 缓存：
  # cache-from = ["type=gha"]
  # cache-to   = ["type=gha,mode=max"]
}

target "markdown" {
  inherits   = ["_common"]
  context    = "./runtime-markdown"
  dockerfile = "Dockerfile"
  tags       = image_tags("markdown")
  # cache-from = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-markdown:buildcache"]
  # cache-to   = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-markdown:buildcache,mode=max"]
}

target "asustor" {
  inherits   = ["_common"]
  context    = "./runtime-asustor"
  dockerfile = "Dockerfile"
  tags       = image_tags("asustor")
  # cache-from = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-asustor:buildcache"]
  # cache-to   = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-asustor:buildcache,mode=max"]
}

target "template" {
  inherits   = ["_common"]
  context    = "./runtime-template"
  dockerfile = "Dockerfile"
  tags       = image_tags("template")
  # cache-from = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-template:buildcache"]
  # cache-to   = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-template:buildcache,mode=max"]
}

target "latex" {
  inherits   = ["_common"]
  context    = "./runtime-latex"
  dockerfile = "Dockerfile"
  tags       = image_tags("latex")
  # 说明：CI 发布阶段通常通过 PLATFORMS='["linux/amd64"]' 单架构构建 LaTeX 镜像。
  # cache-from = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-latex:buildcache"]
  # cache-to   = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-latex:buildcache,mode=max"]
}

target "base" {
  inherits   = ["_common"]
  context    = "./runtime-base"
  dockerfile = "Dockerfile"
  tags       = image_tags("base")
  # cache-from = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-base:buildcache"]
  # cache-to   = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-base:buildcache,mode=max"]
}

target "maven" {
  inherits   = ["_common"]
  context    = "./runtime-maven"
  dockerfile = "Dockerfile"
  tags       = image_tags("maven")
  # cache-from = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-maven:buildcache"]
  # cache-to   = ["type=registry,ref=${REGISTRY}/${REGISTRY_NAMESPACE}/gitea-runtime-maven:buildcache,mode=max"]
}
