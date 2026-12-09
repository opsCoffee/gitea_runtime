# =================================================================
# Gitea Runtime: ASUSTOR 应用运行时
# =================================================================

# 构建参数
ARG NODE_VERSION=22.23.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE
FROM node:${NODE_VERSION}-trixie-slim

ARG NODE_VERSION=22.23.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime ASUSTOR" \
      org.opencontainers.image.description="A lightweight runtime environment for ASUSTOR applications" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-asustor/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"

# 设置环境变量
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai \
    PYTHONUNBUFFERED=1

# 安装必要的工具并清理缓存（复用官方 Node.js 镜像内置的 node/npm，避免 Debian apt 拆包膨胀）
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        bash \
        curl \
        jq \
        zip \
        unzip \
        shellcheck \
        python3 \
        git \
        tzdata \
        ca-certificates && \
    # 设置时区
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* && \
    bash --version && \
    curl --version && \
    jq --version && \
    zip --version && \
    unzip -v && \
    shellcheck --version && \
    python3 --version && \
    node --version && \
    npm --version

# 安装原生 Bash APKG 2.0 打包工具
COPY apkg-build /usr/local/bin/apkg-build
RUN chmod 0755 /usr/local/bin/apkg-build && \
    apkg-build --help >/dev/null

# 设置工作目录
WORKDIR /app

# 添加健康检查
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD curl --version >/dev/null && jq --version >/dev/null && zip --version >/dev/null && apkg-build --help >/dev/null || exit 1

# 设置默认命令
CMD ["sh"]
