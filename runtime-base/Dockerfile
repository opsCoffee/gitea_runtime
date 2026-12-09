# =================================================================
# Gitea Runtime: 基础 Node.js 运行时
# =================================================================

# 构建参数
ARG NODE_VERSION=22.23.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE
FROM node:${NODE_VERSION}-trixie-slim

# 重新声明构建参数（多阶段构建需要）
ARG NODE_VERSION=22.23.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime Base" \
      org.opencontainers.image.description="Base Node.js ${NODE_VERSION} runtime environment for Gitea Actions with essential development tools" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-base/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"

# 设置环境变量
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai

# 创建非root用户
RUN groupadd -g 1001 nodejs && \
    useradd -r -m -u 1001 -g nodejs nextjs

# 安装必要工具并设置时区
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        dos2unix \
        curl \
        vim \
        bash \
        git \
        openssh-client \
        rsync \
        tzdata \
        ca-certificates && \
    # 设置时区
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    # 清理缓存
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* && \
    # 验证安装
    node --version && \
    npm --version

# 设置工作目录
WORKDIR /app

# 更改工作目录所有权
RUN chown -R nextjs:nodejs /app

# 切换到非root用户
USER nextjs

# 添加健康检查
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD node --version || exit 1

# 设置默认命令
CMD ["node"]
