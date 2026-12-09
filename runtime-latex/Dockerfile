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

# 步骤4：清理、验证并按文件体积确定性分桶（Noto CJK 4 桶、TinyTeX 6 桶），并在构建期硬性校验单桶 gzip 压缩体积 ≤ 80 MB
RUN set -eux; \
    export PATH="$HOME/.TinyTeX/bin/default:$PATH"; \
    echo "Performing cleanup and verification..."; \
    rm -rf "$HOME/.TinyTeX/texmf-dist/doc" \
           "$HOME/.TinyTeX/texmf-dist/source" \
           "$HOME/.TinyTeX/tlpkg/backups" \
           "$HOME/.TinyTeX/tlpkg/temp"; \
    echo "Verifying installation..."; \
    tlmgr --version; \
    xelatex --version; \
    rm -f "$HOME/.TinyTeX/bin/default"; \
    split_dir_by_size() { \
        local src="$1" dst="$2" buckets="$3" max_gz_bytes="$4"; \
        local i gz_bytes raw_size mb; \
        mkdir -p "$dst"; \
        for ((i = 1; i <= buckets; i++)); do mkdir -p "$dst/$i"; done; \
        perl -MFile::Find -e ' \
            my ($src, $buckets, $tmp) = @ARGV; \
            $src =~ s{/*$}{}; \
            my @items; \
            find({ no_chdir => 1, wanted => sub { \
                return if $_ eq $src; \
                return if -d $_ && !-l $_; \
                my $rel = substr($_, length($src) + 1); \
                my $sz = (-l $_) ? 0 : (-s $_ // 0); \
                push @items, [$sz, $rel]; \
            }}, $src); \
            @items = sort { $b->[0] <=> $a->[0] || $a->[1] cmp $b->[1] } @items; \
            my @loads = (0) x $buckets; \
            my @fhs; \
            for my $i (0 .. $buckets - 1) { \
                open $fhs[$i], ">", "$tmp/bucket-" . ($i + 1) . ".lst" or die $!; \
            } \
            for my $it (@items) { \
                my $min_i = 0; \
                for my $i (1 .. $buckets - 1) { \
                    $min_i = $i if $loads[$i] < $loads[$min_i]; \
                } \
                print { $fhs[$min_i] } $it->[1], "\0"; \
                $loads[$min_i] += $it->[0]; \
            } \
            close $_ for @fhs; \
        ' "$src" "$buckets" /tmp; \
        for ((i = 1; i <= buckets; i++)); do \
            if [ -s "/tmp/bucket-$i.lst" ]; then \
                tar -C "$src" --null -T "/tmp/bucket-$i.lst" -cf - | tar -C "$dst/$i" -xf -; \
            fi; \
            rm -f "/tmp/bucket-$i.lst"; \
            gz_bytes="$(tar -C "$dst/$i" -cf - . | gzip -1 | wc -c)"; \
            raw_size="$(du -sh "$dst/$i" | cut -f1)"; \
            mb="$(perl -e "printf \"%.2f\", $gz_bytes / 1048576")"; \
            printf "bucket %s/%d: raw=%s, gzip=%d bytes (%s MB)\n" "$dst" "$i" "$raw_size" "$gz_bytes" "$mb"; \
            if [ "$gz_bytes" -gt "$max_gz_bytes" ]; then \
                echo "ERROR: $dst/$i compressed size ($gz_bytes bytes) exceeds limit ($max_gz_bytes bytes)" >&2; \
                exit 1; \
            fi; \
        done; \
    }; \
    max_gz_bytes=$((80 * 1024 * 1024)); \
    split_dir_by_size /usr/share/fonts/opentype/noto /opt/noto-chunks 4 "$max_gz_bytes"; \
    split_dir_by_size "$HOME/.TinyTeX" /opt/tinytex-chunks 6 "$max_gz_bytes"; \
    echo "TinyTeX and Noto CJK deterministic layer bucketing completed successfully."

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

# 按体积确定性分 4 层复制 Noto CJK 中文字体（每层 gzip ≤ 80 MB，规避 Cloudflare 100 MB 单层上限）
COPY --from=tex-builder /opt/noto-chunks/1 /usr/share/fonts/opentype/noto
COPY --from=tex-builder /opt/noto-chunks/2 /usr/share/fonts/opentype/noto
COPY --from=tex-builder /opt/noto-chunks/3 /usr/share/fonts/opentype/noto
COPY --from=tex-builder /opt/noto-chunks/4 /usr/share/fonts/opentype/noto

# 使用 COPY --chown 按体积确定性分 6 层复制 TinyTeX（每层 gzip ≤ 80 MB）
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-chunks/1 /usr/local/TinyTeX
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-chunks/2 /usr/local/TinyTeX
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-chunks/3 /usr/local/TinyTeX
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-chunks/4 /usr/local/TinyTeX
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-chunks/5 /usr/local/TinyTeX
COPY --chown=appuser:nodejs --from=tex-builder /opt/tinytex-chunks/6 /usr/local/TinyTeX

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
