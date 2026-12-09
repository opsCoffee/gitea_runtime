---
title: apkg-build 原生 Bash APKG 2.0 打包实现
description: runtime-base 内置的零 Python、零 root 依赖 APKG 2.0 打包与自检工具实现解析。
weight: 30
---

`runtime-base/apkg-build`（构建时安装至 `/usr/local/bin/apkg-build`，原位于 `runtime-asustor/apkg-build`）是为了彻底替代历史上依赖 Python 与 root 权限的旧打包方式而设计的原生 Bash 工具，仅依赖 `jq`、`tar`、`zip`、`unzip`。

## 执行流水线

1. ### 参数解析与元信息强校验（`validate_config`）

   - 检查 `CONTROL/config.json` 是否存在；
   - 通过 `head -c 3 | od -An -tx1` 检测文件头，**严禁存在 UTF-8 BOM（`efbbbf`）**；
   - 使用 `jq empty` 验证 JSON 合法性，并校验必填字符串字段 `general.{package,name,version,architecture}` 非空；
   - 校验包名字符集符合 `^[a-z0-9][a-z0-9._-]*$`，且版本号与架构名不含空白、`/` 或 `..`。

2. ### 白名单 Staging 与 LF 换行规范化（`stage_files`）

   - 仅白名单复制 `CONTROL/`、`app_version`、`LICENSE`、`README.md` 与 `usr/`（存在时），并剔除 `.git`、`.gitea`、`.DS_Store`（使用 `-prune -exec rm -rf {} +` 避免目录清理报错）；
   - 通过 `tr -d '\r'` 将 `CONTROL/config.json`、`CONTROL/*.sh`、`CONTROL/*.txt` 与 `app_version` 强制规范化为 LF 换行；
   - 自动将 `CONTROL/*.sh` 权限设为 `0755`，`config.json` 与 `*.txt` 设为 `0644`。

3. ### 零 root 属主封装与压缩

   - 写入 `apkg-version`（固定内容 `2.0\n`）；
   - 使用 `tar --numeric-owner --owner=0 --group=0 -czf` 分别打包 `control.tar.gz` 与 `data.tar.gz`，无需 root 即可输出标准属主元数据；
   - 使用 `zip -q -X` 将三份成员封装为 `<package>_<version>_<arch>.apk`。

4. ### 产物完整性自检（`verify_apk`）

   - 执行 `unzip -t` 校验外层 ZIP 结构；
   - 读取并断言 `apkg-version` 内容严格等于 `2.0`；
   - 通过 `unzip -p ... | tar -tzf -` 分别验证 `control.tar.gz` 与 `data.tar.gz` 可完整解包。
{.steps}
