# =================================================================
# Gitea Runtime: LaTeX 文档处理运行时
# =================================================================

# 构建参数
ARG NODE_VERSION=22.23.0
ARG TINYTEX_VERSION=2026.04
ARG TINYTEX_INSTALLER_URL=https://yihui.org/tinytex/install-bin-unix.sh
ARG TINYTEX_INSTALLER_SHA256=da22ffb50e2445c8afdeb01acb3c1508d4953eda822d01d4d6964ca45c89d765
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# =================================================================
# 第一阶段：构建精简的 TinyTeX 环境
# =================================================================
FROM debian:13-slim AS tex-builder

ARG TINYTEX_INSTALLER_URL=https://yihui.org/tinytex/install-bin-unix.sh
ARG TINYTEX_INSTALLER_SHA256=da22ffb50e2445c8afdeb01acb3c1508d4953eda822d01d4d6964ca45c89d765

ENV DEBIAN_FRONTEND=noninteractive

# 安装系统级依赖（包括 XeTeX 运行时依赖）
RUN apt-get update && \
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

# 步骤1：下载官方 TinyTeX 安装脚本后显式执行（避免管道直连执行远程内容）
RUN set -e && \
    echo "Installing TinyTeX using official script..." && \
    wget -O /tmp/install-tinytex.sh "$TINYTEX_INSTALLER_URL" && \
    test -s /tmp/install-tinytex.sh && \
    if [ -n "$TINYTEX_INSTALLER_SHA256" ]; then \
        echo "$TINYTEX_INSTALLER_SHA256  /tmp/install-tinytex.sh" | sha256sum -c -; \
    else \
        echo "Warning: TINYTEX_INSTALLER_SHA256 未设置，跳过安装脚本完整性校验"; \
    fi && \
    sh /tmp/install-tinytex.sh && \
    rm -f /tmp/install-tinytex.sh && \
    # 创建架构无关的固定软链目录，兼容 amd64 与 arm64
    TINYTEX_ARCH_BIN="$(dirname "$(find "$HOME/.TinyTeX/bin" -name tlmgr | head -n 1)")" && \
    test -n "$TINYTEX_ARCH_BIN" && \
    ln -sfn "$TINYTEX_ARCH_BIN" "$HOME/.TinyTeX/bin/default" && \
    # 验证安装
    echo "Verifying TinyTeX installation..." && \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    tlmgr --version && \
    echo "TinyTeX installation completed."

# 步骤2：配置 tlmgr 并安装基础包
RUN set -e && \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    echo "Configuring tlmgr..." && \
    # 配置 tlmgr 选项
    tlmgr option autobackup 0 && \
    tlmgr option docfiles 0 && \
    tlmgr option srcfiles 0 && \
    # 更新包数据库
    tlmgr update --self && \
    echo "tlmgr configuration completed."

# 步骤3：安装必要的 LaTeX 包（容错安装，避免单个包失败影响整体）
RUN export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    echo "Installing essential LaTeX packages..." && \
    # 定义安装函数，允许单个包失败
    install_package() { \
        echo "Installing $1..."; \
        tlmgr install "$1" || echo "Warning: Failed to install $1, continuing..."; \
    } && \
    # 安装基础 LaTeX 包
    install_package latex-bin && \
    # TeX Live 2026: xetex 已移入 collection-xetex，单独安装会失败
    install_package collection-xetex && \
    # 安装常用数学包（分别安装，避免 amssymb 不存在的问题）
    install_package amsmath && \
    install_package amsfonts && \
    # 注意：amssymb 在某些 TinyTeX 仓库中可能不存在，amsfonts 已包含相关符号
    # install_package amssymb && \
    # 安装页面布局包
    install_package geometry && \
    install_package fancyhdr && \
    # 安装图形支持包
    install_package graphicx && \
    install_package xcolor && \
    install_package parskip && \
    install_package enumitem && \
    install_package titlesec && \
    install_package fontawesome5 && \
    install_package hyperref && \
    echo "Essential packages installation completed."

# 步骤4：安装中文支持包
RUN export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    echo "Installing Chinese support packages..." && \
    # 定义安装函数，允许单个包失败
    install_package() { \
        echo "Installing $1..."; \
        tlmgr install "$1" || echo "Warning: Failed to install $1, continuing..."; \
    } && \
    # 安装中文支持的核心包
    install_package xecjk && \
    install_package ctex && \
    echo "Chinese support packages installation completed."

# 步骤5：清理和验证
RUN set -e && \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH" && \
    echo "Performing cleanup and verification..." && \
    # 清理不必要的文件
    rm -rf $HOME/.TinyTeX/texmf-dist/doc \
           $HOME/.TinyTeX/texmf-dist/source \
           $HOME/.TinyTeX/tlpkg/backups \
           $HOME/.TinyTeX/tlpkg/temp && \
    # 验证安装
    echo "Verifying installation..." && \
    tlmgr --version && \
    xelatex --version && \
    echo "TinyTeX installation and cleanup completed successfully."

# =================================================================
# 第二阶段：构建最终的 Node.js + TeX 运行时镜像
# =================================================================
FROM node:${NODE_VERSION}-trixie-slim

# 重新声明运行时需要的构建参数
ARG NODE_VERSION=22.23.0
ARG TINYTEX_VERSION=2026.04
ARG TINYTEX_INSTALLER_URL=https://yihui.org/tinytex/install-bin-unix.sh
ARG TINYTEX_INSTALLER_SHA256=da22ffb50e2445c8afdeb01acb3c1508d4953eda822d01d4d6964ca45c89d765
ARG GITEA_VERSION=dev
ARG BUILD_DATE

# 使用 OCI 标准标签
LABEL org.opencontainers.image.authors="kenyon <kenyon@noreply.localhost>" \
      org.opencontainers.image.title="Gitea Runtime LaTeX" \
      org.opencontainers.image.description="LaTeX document processing environment with Node.js ${NODE_VERSION} and TinyTeX ${TINYTEX_VERSION}" \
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

# 安装 TeX 运行所需的动态链接库和系统工具
RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        perl \
        libfontconfig1 \
        libfreetype6 \
        fontconfig \
        fonts-liberation \
        fonts-noto-cjk \
        tzdata \
        curl \
        bash \
        ca-certificates && \
    # 设置时区
    ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone && \
    # 清理缓存
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# 创建非 root 用户（使用与项目一致的 UID/GID）
RUN groupadd -g 1001 nodejs && \
    useradd -r -u 1001 -g nodejs appuser

# 将精简后的 TinyTeX 复制到最终镜像
COPY --from=tex-builder /root/.TinyTeX /usr/local/TinyTeX

# 设置 TinyTeX 权限并创建必要目录
RUN ln -sfn "$(dirname "$(find /usr/local/TinyTeX/bin -name tlmgr | head -n 1)")" /usr/local/TinyTeX/bin/default && \
    chown -R appuser:nodejs /usr/local/TinyTeX && \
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
