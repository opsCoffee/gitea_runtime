# =================================================================
# Gitea Runtime: Maven Java 构建环境
# =================================================================

# 构建参数（用于多阶段 FROM）
ARG NODE_VERSION=22.23.5

# =================================================================
# 第一阶段：BellSoft Liberica JDK 17 来源镜像
# =================================================================
FROM bellsoft/liberica-openjdk-debian:17 AS jdk-source

# 按架构无关路径拆分 JDK（lib/modules 与其余文件分两层），避免单层压缩体积接近 Cloudflare 100 MB 上传上限
RUN set -eux; \
    JAVAC_PATH="$(find /usr/lib/jvm -maxdepth 3 -path '*/bin/javac' \( -type f -o -type l \) -print -quit)"; \
    test -n "${JAVAC_PATH}"; \
    JDK_DIR="$(dirname "$(dirname "${JAVAC_PATH}")")"; \
    mkdir -p /opt/jdk-base /opt/jdk-modules/lib; \
    mv "${JDK_DIR}/lib/modules" /opt/jdk-modules/lib/modules; \
    mv "${JDK_DIR}"/* /opt/jdk-base/

# =================================================================
# 第二阶段：运行时阶段（与其余 runtime 共享 Debian 13 Trixie + Node.js 基座）
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim

# 声明运行时阶段构建参数
ARG NODE_VERSION=22.23.5
ARG MAVEN_VERSION=3.9.16
ARG MAVEN_SHA512=831a8591fe20c8243b1dbe7d71e3244f31d1665b0804b2e825e38cbbe5ce0cafb8338851f90780735568773e0a6cd07bbec107cda0b896b008b861075358b6f6
ARG MAVEN_DIST_BASE_URL=https://repo.maven.apache.org/maven2/org/apache/maven/apache-maven
ARG NPM_VERSION=12.2.3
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
    JAVA_HOME=/usr/lib/jvm/default-jdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"

# 启用 bash pipefail 以保证管道命令失败时立即中止构建
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# 分两层复制 Liberica JDK 到固定架构无关路径（/usr/lib/jvm/default-jdk），确保单层远低于 100 MB
COPY --from=jdk-source /opt/jdk-base /usr/lib/jvm/default-jdk
COPY --from=jdk-source /opt/jdk-modules/lib/modules /usr/lib/jvm/default-jdk/lib/modules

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
    # 锁定 npm 版本
    npm install -g "npm@${NPM_VERSION}" && \
    # 清理缓存
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /root/.npm /tmp/* /var/tmp/* && \
    # 验证安装
    java -version && \
    javac -version && \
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
  CMD java -version >/dev/null 2>&1 && mvn --version >/dev/null 2>&1 && node --version >/dev/null 2>&1 || exit 1

# 默认执行 /bin/bash
CMD ["/bin/bash"]
