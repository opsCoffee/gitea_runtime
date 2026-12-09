# =================================================================
# Gitea Runtime: 统一通用基础运行时（Node.js / Markdown / Nuclei / APKG）
# 合并原 runtime-base、runtime-markdown、runtime-template、runtime-asustor
# =================================================================

# 全局构建参数（供各阶段 FROM 与依赖版本引用）
ARG NODE_VERSION=22.23.5
ARG MARKDOWNLINT_CLI2_VERSION=0.24.2
ARG NUCLEI_VERSION=v3.11.1

# =================================================================
# Stage 1 (go-builder): 编译 Nuclei 与 generate-checksum
# =================================================================
FROM golang:1.26-trixie AS go-builder

ARG NUCLEI_VERSION=v3.11.1

WORKDIR /go/src

RUN set -eux; \
    go install -v "github.com/projectdiscovery/nuclei/v3/cmd/nuclei@${NUCLEI_VERSION}" && \
    go install -v "github.com/projectdiscovery/nuclei/v3/cmd/generate-checksum@${NUCLEI_VERSION}" && \
    go clean -cache -modcache -testcache && \
    rm -rf /go/src /root/.cache /tmp/*

# =================================================================
# Stage 2 (node-builder): 安装固定版本 markdownlint-cli2
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim AS node-builder

ARG MARKDOWNLINT_CLI2_VERSION=0.24.2

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai

RUN set -eux; \
    npm install -g "markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION}" && \
    rm -rf /root/.npm /tmp/*

# =================================================================
# Stage 3 (runtime): 最终非 root 运行时镜像
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim

ARG NODE_VERSION=22.23.5
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签（10 项完整契约）
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime Base" \
      org.opencontainers.image.description="Unified non-root Node.js ${NODE_VERSION} runtime for Gitea Actions with Markdown, Nuclei, and ASUSTOR APKG toolchains" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-base/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# 设置环境变量
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai \
    PYTHONUNBUFFERED=1

# 安装基础与全场景工具链并设置时区
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        bash \
        curl \
        git \
        openssh-client \
        rsync \
        python3 \
        jq \
        zip \
        unzip \
        shellcheck \
        dos2unix \
        perl \
        tzdata \
        ca-certificates && \
    ln -sf /usr/bin/python3 /usr/bin/python && \
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# 从 go-builder 复制 Nuclei 工具链
COPY --from=go-builder /go/bin/nuclei /go/bin/generate-checksum /usr/local/bin/

# 从 node-builder 复制 markdownlint-cli2 及其依赖
COPY --from=node-builder /usr/local/lib/node_modules /usr/local/lib/node_modules
COPY --from=node-builder /usr/local/bin/markdownlint-cli2 /usr/local/bin/

# 从构建上下文复制原生 Bash APKG 2.0 打包工具
COPY apkg-build /usr/local/bin/apkg-build

# 配置软链、权限、统一非 root 用户与核心工具自检
RUN set -eux; \
    ln -sf /usr/local/lib/node_modules/markdownlint-cli2/markdownlint-cli2.mjs /usr/local/bin/markdownlint-cli2.mjs && \
    chmod 0755 /usr/local/bin/apkg-build && \
    groupadd -g 1001 nodejs && \
    useradd -r -m -u 1001 -g nodejs appuser && \
    mkdir -p /app /home/appuser/.config/nuclei && \
    chown -R appuser:nodejs /app /home/appuser && \
    node --version && \
    npm --version && \
    markdownlint-cli2 --version && \
    nuclei -version && \
    apkg-build --help >/dev/null

# 设置工作目录
WORKDIR /app

# 切换到统一非 root 用户
USER appuser

# 添加健康检查
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD node --version && markdownlint-cli2 --version && nuclei -version && apkg-build --help >/dev/null || exit 1

# 设置默认命令
CMD ["bash"]
