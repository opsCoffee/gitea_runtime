# =================================================================
# Gitea Runtime: Maven Java 构建环境
# =================================================================

# 构建参数（用于多阶段 FROM）
ARG NODE_VERSION=22.23.0

# =================================================================
# 第一阶段：固定版本 Node.js 来源镜像
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim AS node-source

# =================================================================
# 第二阶段：运行时阶段（BellSoft Liberica JDK 17 Debian Slim）
# =================================================================
FROM bellsoft/liberica-openjdk-debian:17

# 声明运行时阶段构建参数
ARG NODE_VERSION=22.23.0
ARG MAVEN_VERSION=3.9.16
ARG MAVEN_SHA512=831a8591fe20c8243b1dbe7d71e3244f31d1665b0804b2e825e38cbbe5ce0cafb8338851f90780735568773e0a6cd07bbec107cda0b896b008b861075358b6f6
ARG MAVEN_DIST_BASE_URL=https://repo.maven.apache.org/maven2/org/apache/maven/apache-maven
ARG NPM_VERSION=11.4.2
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime Maven" \
      org.opencontainers.image.description="Maven build environment for Java projects with Liberica JDK 17 and Node.js ${NODE_VERSION}" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-maven/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"

# 设置环境变量
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai \
    PATH="${JAVA_HOME}/bin:${PATH}"

# 从固定版本 Node.js 镜像复制运行时文件
COPY --from=node-source /usr/local/bin/node /usr/local/bin/node
COPY --from=node-source /usr/local/lib/node_modules /usr/local/lib/node_modules

# 安装构建常用工具、Maven 及固定版本 npm
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        curl \
        git \
        bash \
        ca-certificates \
        xz-utils \
        tar \
        unzip \
        tzdata && \
    # 设置时区
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    # 安装并校验 Maven
    curl -fsSL "${MAVEN_DIST_BASE_URL}/${MAVEN_VERSION}/apache-maven-${MAVEN_VERSION}-bin.tar.gz" \
        -o /tmp/maven.tar.gz && \
    echo "${MAVEN_SHA512}  /tmp/maven.tar.gz" | sha512sum -c - && \
    mkdir -p /usr/share/maven && \
    tar -xzf /tmp/maven.tar.gz -C /usr/share/maven --strip-components=1 && \
    ln -sf /usr/share/maven/bin/mvn /usr/bin/mvn && \
    rm -f /tmp/maven.tar.gz && \
    # 创建 npm/npx 软链并锁定 npm 版本
    ln -sf /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
    ln -sf /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx && \
    npm install -g "npm@${NPM_VERSION}" && \
    # 清理缓存
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /root/.npm /tmp/* /var/tmp/* && \
    # 验证安装
    java -version && \
    mvn --version && \
    node --version && \
    npm --version

# 创建非 root 用户
RUN set -eux; \
    groupadd -g 1001 maven && \
    useradd -r -m -u 1001 -g maven appuser && \
    mkdir -p /workspace /home/appuser/.m2/repository && \
    chown -R appuser:maven /workspace /home/appuser

# 设置工作目录
WORKDIR /workspace

# 切换到非 root 用户
USER appuser

# 添加健康检查
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD java -version >/dev/null 2>&1 && mvn --version >/dev/null 2>&1 || exit 1

# 默认执行 /bin/bash
CMD ["/bin/bash"]
