# =================================================================
# Gitea Runtime: Maven Java 构建环境
# =================================================================

# 构建参数
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 基础镜像：BellSoft Liberica JDK 17 with JavaFX (Debian Slim)
ARG MAVEN_VERSION=3.9.16
ARG MAVEN_SHA512=831a8591fe20c8243b1dbe7d71e3244f31d1665b0804b2e825e38cbbe5ce0cafb8338851f90780735568773e0a6cd07bbec107cda0b896b008b861075358b6f6
ARG MAVEN_DIST_BASE_URL=https://repo.maven.apache.org/maven2/org/apache/maven/apache-maven
ARG NPM_VERSION=11.4.2
FROM bellsoft/liberica-openjdk-debian:17

ARG MAVEN_VERSION=3.9.16
ARG MAVEN_SHA512=831a8591fe20c8243b1dbe7d71e3244f31d1665b0804b2e825e38cbbe5ce0cafb8338851f90780735568773e0a6cd07bbec107cda0b896b008b861075358b6f6
ARG MAVEN_DIST_BASE_URL=https://repo.maven.apache.org/maven2/org/apache/maven/apache-maven
ARG NPM_VERSION=11.4.2
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime Maven" \
      org.opencontainers.image.description="Maven build environment for Java projects with Liberica JDK 17 and Node.js 22" \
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
    PATH=$JAVA_HOME/bin:$PATH

# 安装构建常用工具
RUN set -e; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
      curl \
      git \
      bash \
      ca-certificates \
      gnupg \
      xz-utils \
      tar \
      unzip \
      tzdata \
    && install -d -m 0755 /etc/apt/keyrings \
    && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
       | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
    && chmod 0644 /etc/apt/keyrings/nodesource.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_22.x nodistro main" \
       > /etc/apt/sources.list.d/nodesource.list \
    && rm -rf /var/lib/apt/lists/* \
    # 设置时区
    && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
    && echo "Asia/Shanghai" > /etc/timezone \
    && curl -fsSL ${MAVEN_DIST_BASE_URL}/${MAVEN_VERSION}/apache-maven-${MAVEN_VERSION}-bin.tar.gz \
       -o /tmp/maven.tar.gz \
    && echo "${MAVEN_SHA512}  /tmp/maven.tar.gz" | sha512sum -c - \
    && mkdir -p /usr/share/maven \
    && tar -xzf /tmp/maven.tar.gz -C /usr/share/maven --strip-components=1 \
    && ln -s /usr/share/maven/bin/mvn /usr/bin/mvn \
    && rm -f /tmp/maven.tar.gz \
    && apt-get update \
    && apt-get install -y --no-install-recommends nodejs \
    && npm install -g "npm@${NPM_VERSION}" \
    && apt-get clean && rm -rf /var/lib/apt/lists/* /root/.npm /tmp/* /var/tmp/*

# 创建非 root 用户
RUN groupadd -g 1001 maven && \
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
