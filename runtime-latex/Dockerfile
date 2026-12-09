# =================================================================
# Gitea Runtime: LaTeX 文档处理运行时
# =================================================================

# 构建参数
# 说明：TINYTEX_VERSION 仅用于镜像 OCI 元数据标记，实际 TinyTeX 版本由上游官方安装脚本提供
ARG NODE_VERSION=22.23.5
ARG TINYTEX_VERSION=2026.04
ARG TINYTEX_INSTALLER_URL=https://yihui.org/tinytex/install-bin-unix.sh
ARG TINYTEX_INSTALLER_SHA256=da22ffb50e2445c8afdeb01acb3c1508d4953eda822d01d4d6964ca45c89d765
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# =================================================================
# 第一阶段：构建精简的 TinyTeX 环境
# =================================================================
FROM debian:13-slim AS tex-builder

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG TINYTEX_INSTALLER_URL=https://yihui.org/tinytex/install-bin-unix.sh
ARG TINYTEX_INSTALLER_SHA256=da22ffb50e2445c8afdeb01acb3c1508d4953eda822d01d4d6964ca45c89d765

ENV DEBIAN_FRONTEND=noninteractive

# 安装系统级依赖（包括 XeTeX 运行时依赖；跟随 Debian 安全更新，不硬锁小版本）
# hadolint ignore=DL3008
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        wget \
        perl \
        ca-certificates \
        gnupg \
        xz-utils \
        # XeTeX 运行时依赖
        libfontconfig1 \
        libfreetype6 \
        fontconfig \
        fonts-liberation \
        # 添加基本的中文字体支持
        fonts-noto-cjk && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# 步骤1：下载官方 TinyTeX 安装脚本并强制校验 SHA256 后显式执行
RUN set -eux; \
    echo "Installing TinyTeX using official script..." && \
    wget --progress=dot:giga -O /tmp/install-tinytex.sh "$TINYTEX_INSTALLER_URL" && \
    test -s /tmp/install-tinytex.sh && \
    test -n "$TINYTEX_INSTALLER_SHA256" && \
    echo "$TINYTEX_INSTALLER_SHA256  /tmp/install-tinytex.sh" | sha256sum -c - && \
    sh /tmp/install-tinytex.sh && \
    rm -f /tmp/install-tinytex.sh && \
    # 创建架构无关的固定软链目录，兼容 amd64 与 arm64（先校验 tlmgr 路径非空，避免 dirname "" 静默失效）
    tlmgr_path="$(find "$HOME/.TinyTeX/bin" -name tlmgr | head -n 1)" && \
    test -n "$tlmgr_path" && \
    ln -sfn "$(dirname "$tlmgr_path")" "$HOME/.TinyTeX/bin/default" && \
    # 验证安装
    echo "Verifying TinyTeX installation..." && \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    tlmgr --version && \
    echo "TinyTeX installation completed."

# 步骤2：配置 tlmgr 并更新包数据库
RUN set -eux; \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    echo "Configuring tlmgr..." && \
    tlmgr option autobackup 0 && \
    tlmgr option docfiles 0 && \
    tlmgr option srcfiles 0 && \
    tlmgr update --self && \
    echo "tlmgr configuration completed."

# 步骤3：单次批量安装精简必需的 XeLaTeX 与中文支持宏包（避免 collection-xetex 引入无关多语种与日文引擎膨胀）
# 说明：显式安装 xetex + fontspec + iftex + booktabs + tools（含 tabularx），amsfonts 已涵盖 amssymb 常用符号
RUN set -eux; \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    echo "Installing essential and Chinese LaTeX packages in a single batch..." && \
    tlmgr install \
        latex-bin \
        xetex \
        fontspec \
        iftex \
        booktabs \
        tools \
        amsmath \
        amsfonts \
        geometry \
        fancyhdr \
        graphics \
        xcolor \
        parskip \
        enumitem \
        titlesec \
        fontawesome5 \
        hyperref \
        xecjk \
        ctex && \
    echo "LaTeX packages installation completed."

# 步骤4：清理、验证并按子树拆分 TinyTeX（4 层）与 Noto CJK 字体（2 层），确保所有压缩层远低于 100 MB
RUN set -eux; \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    echo "Performing cleanup and verification..." && \
    rm -rf "$HOME/.TinyTeX/texmf-dist/doc" \
           "$HOME/.TinyTeX/texmf-dist/source" \
           "$HOME/.TinyTeX/tlpkg/backups" \
           "$HOME/.TinyTeX/tlpkg/temp" && \
    echo "Verifying installation..." && \
    tlmgr --version && \
    xelatex --version && \
    mkdir -p /opt/tinytex-split/core /opt/tinytex-split/bin /opt/tinytex-split/tex /opt/tinytex-split/fonts && \
    mv "$HOME/.TinyTeX/bin"/* /opt/tinytex-split/bin/ && \
    mv "$HOME/.TinyTeX/texmf-dist/fonts"/* /opt/tinytex-split/fonts/ && \
    mv "$HOME/.TinyTeX/texmf-dist/tex"/* /opt/tinytex-split/tex/ && \
    mv "$HOME/.TinyTeX"/* /opt/tinytex-split/core/ && \
    mkdir -p /opt/noto-split/sans /opt/noto-split/other && \
    find /usr/share/fonts/opentype/noto -maxdepth 1 -type f -name '*Sans*' -exec cp -a {} /opt/noto-split/sans/ \; && \
    find /usr/share/fonts/opentype/noto -maxdepth 1 -type f ! -name '*Sans*' -exec cp -a {} /opt/noto-split/other/ \; && \
    du -sh /opt/tinytex-split/* /opt/noto-split/* && \
    echo "TinyTeX and Noto CJK layer split completed successfully."

# =================================================================
# 第二阶段：构建最终的 Node.js + TeX 运行时镜像
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# 重新声明运行时需要的构建参数（TINYTEX_VERSION 仅用于镜像元数据标记，实际版本由上游官方安装脚本提供）
ARG NODE_VERSION=22.23.5
ARG TINYTEX_VERSION=2026.04
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime LaTeX" \
      org.opencontainers.image.description="LaTeX document processing environment with Node.js ${NODE_VERSION} and TinyTeX (metadata tag ${TINYTEX_VERSION}; installed via official upstream script)" \
      org.opencontainers.image.version="${GITEA_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://git.httpx.online/kenyon/gitea_runtime" \
      org.opencontainers.image.documentation="https://git.httpx.online/kenyon/gitea_runtime/src/branch/master/runtime-latex/README.md" \
      org.opencontainers.image.vendor="Gitea Runtime Project" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.url="https://git.httpx.online/kenyon/gitea_runtime"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Asia/Shanghai \
    PATH="/usr/local/TinyTeX/bin/default:$PATH"

# 安装 TeX 运行所需的动态链接库、系统工具并创建非 root 用户（与大体积中文字体分层，避免单层超 100 MB）
# hadolint ignore=DL3008
RUN set -eux; \
    apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        perl \
        libfontconfig1 \
        libfreetype6 \
        fontconfig \
        fonts-liberation \
        tzdata \
        curl \
        bash \
        ca-certificates && \
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    groupadd -g 1001 nodejs && \
    useradd -r -u 1001 -g nodejs appuser && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# 分两层复制 Noto CJK 中文字体（Sans 与其余字重拆层，规避 Debian 13 fonts-noto-cjk 单层超 100 MB）
COPY --from=tex-builder /opt/noto-split/sans /usr/share/fonts/opentype/noto
COPY --from=tex-builder /opt/noto-split/other /usr/share/fonts/opentype/noto

# 使用 COPY --chown 分四层复制精简后的 TinyTeX，确保单层压缩体积远低于 100 MB
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-split/core /usr/local/TinyTeX
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-split/bin /usr/local/TinyTeX/bin
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-split/tex /usr/local/TinyTeX/texmf-dist/tex
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-split/fonts /usr/local/TinyTeX/texmf-dist/fonts

# 刷新字体缓存、建立架构无关 tlmgr/xelatex 软链并创建工作目录（先校验 tlmgr 路径非空）
RUN set -eux; \
    fc-cache -f && \
    tlmgr_path="$(find /usr/local/TinyTeX/bin -name tlmgr | head -n 1)" && \
    test -n "$tlmgr_path" && \
    ln -sfn "$(dirname "$tlmgr_path")" /usr/local/TinyTeX/bin/default && \
    chown -h appuser:nodejs /usr/local/TinyTeX/bin/default && \
    mkdir -p /app /home/appuser /home/appuser/tmp && \
    chown -R appuser:nodejs /app /home/appuser && \
    chmod 755 /home/appuser/tmp

# 创建工作目录
WORKDIR /app

# 切换到非 root 用户，增强安全性
USER appuser

# 添加简化的健康检查 - 只检查命令可用性
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD xelatex --version >/dev/null 2>&1 && tlmgr --version >/dev/null 2>&1 || exit 1

# 设置默认命令
CMD ["bash", "-c", "xelatex --version && echo 'TinyTeX is ready!'"]
