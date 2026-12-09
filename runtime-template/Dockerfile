# =================================================================
# Gitea Runtime: 安全模板处理运行时
# =================================================================

# 构建参数
ARG NODE_VERSION=22.23.0
ARG NUCLEI_VERSION=v3.9.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# =================================================================
# 第一阶段：构建阶段
# =================================================================
FROM golang:1.26-trixie AS builder

# 重新声明构建参数（多阶段构建需要）
ARG NUCLEI_VERSION=v3.9.0

# 设置工作目录
WORKDIR /go/src

# 一次性安装所有 Go 工具，使用固定版本避免依赖问题
RUN go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@${NUCLEI_VERSION} && \
    go install -v github.com/projectdiscovery/nuclei/v3/cmd/generate-checksum@${NUCLEI_VERSION} && \
    # 清理Go缓存和临时文件，减少层大小
    go clean -cache -modcache -testcache && \
    rm -rf /go/src /root/.cache /tmp/*

# =================================================================
# 第二阶段：运行时阶段
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim

# 重新声明运行时需要的构建参数
ARG NODE_VERSION=22.23.0
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime Template" \
      org.opencontainers.image.description="Security template processing environment with Nuclei and Node.js ${NODE_VERSION}" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-template/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"

# 设置环境变量
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai

# 复制编译好的二进制文件到新镜像
COPY --from=builder /go/bin/nuclei /go/bin/generate-checksum /usr/local/bin/

# 创建非 root 用户（使用与项目一致的 UID/GID）
RUN groupadd -g 1001 nodejs && \
    useradd -r -m -u 1001 -g nodejs appuser

# 安装运行时所需的依赖并清理缓存
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        dos2unix \
        curl \
        bash \
        git \
        python3 \
        python3-pip \
        tree \
        tzdata \
        ca-certificates && \
    # 设置时区
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    # 创建必要目录并设置权限
    mkdir -p /app /home/appuser/.config/nuclei && \
    chown -R appuser:nodejs /app /home/appuser && \
    # 清理缓存
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* && \
    # 验证安装
    node --version && \
    npm --version && \
    nuclei -version

# 设置工作目录
WORKDIR /app

# 切换到非 root 用户
USER appuser

# 添加健康检查 - 验证核心工具是否正常工作
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD nuclei -version && generate-checksum -version || exit 1

# 设置默认命令
CMD ["bash"]
