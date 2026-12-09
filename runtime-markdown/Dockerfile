# =================================================================
# Gitea Runtime: Markdown 格式化运行时
# =================================================================

# 构建参数
ARG NODE_VERSION=22.23.0
ARG MARKDOWNLINT_CLI2_VERSION=0.24.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# =================================================================
# 第一阶段：构建阶段
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim AS builder

ARG NODE_VERSION=22.23.0
ARG MARKDOWNLINT_CLI2_VERSION=0.24.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 设置环境变量
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai

# 安装固定版本的全局 npm 包
RUN npm install -g "markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION}" && \
    rm -rf /root/.npm /tmp/*

# =================================================================
# 第二阶段：运行时阶段
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim

ARG NODE_VERSION=22.23.0
ARG MARKDOWNLINT_CLI2_VERSION=0.24.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime Markdown" \
      org.opencontainers.image.description="A lightweight Markdown linting and formatting environment for Gitea Runner" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-markdown/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"

# 设置环境变量
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai

# 安装运行时必要的工具，并清理缓存
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        bash \
        curl \
        git \
        python3 \
        vim \
        dos2unix \
        perl \
        tzdata \
        ca-certificates && \
    ln -sf /usr/bin/python3 /usr/bin/python && \
    # 设置时区
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# 从构建阶段复制已安装的 npm 包
COPY --from=builder /usr/local/lib/node_modules /usr/local/lib/node_modules
COPY --from=builder /usr/local/bin/markdownlint-cli2 /usr/local/bin/
RUN ln -sf /usr/local/lib/node_modules/markdownlint-cli2/markdownlint-cli2.mjs /usr/local/bin/markdownlint-cli2.mjs

# 创建非 root 用户
RUN groupadd -g 1001 nodejs && \
    useradd -r -m -u 1001 -g nodejs appuser && \
    mkdir -p /app && \
    chown -R appuser:nodejs /app

# 设置工作目录
WORKDIR /app

# 切换到非 root 用户
USER appuser

# 添加健康检查
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD markdownlint-cli2 --version || exit 1

# 设置默认命令
CMD ["bash"]
