# openKylin Docker 镜像

从 openKylin 官方签名 APT 源生成原生 rootfs，用 Buildx 构建基础、开发和内核编译环境。下游可按镜像摘要固定环境。首次发布取决于 main 的完整测试与 GHCR 授权。

| 标签 | 默认用户 | 内容 |
| --- | --- | --- |
| `2.0sp2-base` | root | Bash、APT、CA 证书 |
| `2.0sp2-dev` | builder (UID 1000) | GCC、Clang/LLVM、LLD、Rust、ccache、Git |
| `2.0sp2-kernel` | builder (UID 1000) | 开发工具及 Kbuild、Debian 内核打包依赖 |

## 本地构建

使用原生 amd64 或 arm64 Debian/Ubuntu Linux 主机，需要 sudo、Docker Engine、Buildx，以及当前用户可访问的 Docker 服务。先安装 bootstrap 工具，然后从仓库根目录执行：

```sh
sudo apt-get update
sudo apt-get install -y mmdebstrap curl gpgv ca-certificates xz-utils
./build.sh base       # 可选 dev 或 kernel
docker run --rm -it openkylin:2.0sp2-base bash
```

`build.sh` 会刷新官方源、构建一个指定目标并运行测试。只需根文件系统时，运行 `./scripts/bootstrap.sh`，结果为 `.build/rootfs.tar.gz`。本机构建按原生 dpkg 架构选择包。建议每个并发任务使用独立 checkout。

## 来源、版本与架构

构建 openKylin 2.0 SP2，组合 nile 基础仓与 nile.bedrock 增量仓，并启用各自的 updates、security。两组均只使用 main 组件。包从[官方镜像名单](https://www.openkylin.top/downloads/mirrors-cn.html)中的 dotsrc 获取，信任锚来自官方归档。签名元数据分别标记 2.0 与 2.0sp2。yangtze (1.0) 只核对了签名。huanghe (3.0) 的签名可验证，实测时其 gpgv 需要的 libgcrypt20 和 libgpg-error0 版本高于签名索引所提供的版本，暂缓发布。loong64、riscv64 等其他架构未加入矩阵。

`scripts/archive.sh` 对[官方密钥包](https://archive.openkylin.top/openkylin/pool/main/o/openkylin-keyring/)及提取出的 keyring 固定 SHA-256。此 keyring 与[上游固定提交](https://github.com/openkylin/openkylin-keyring/blob/ba475dba31370b7731e0b0c0dfd7c68d3fac531e/keyrings/openkylin-archive-keyring.gpg)一致，归档签名主密钥指纹为 `09FFC10EA273DD29A986B1108B313CEAFF592D96`。gpgv 检查六个 InRelease 并核对发行字段，APT 在引导和镜像内核对索引、软件包校验和。镜像源使用 HTTPS 和限定的 signed-by。密钥到期或轮换需要人工复核。ccache 从[官方发布](https://github.com/ccache/ccache/releases/tag/v4.14.3)获取，分架构校验 SHA-256。

## 测试与发布

PR 在 GitHub 原生 amd64、arm64 运行器执行 ShellCheck、仓库凭据扫描、引导、三种镜像构建及容器测试。测试涵盖 dpkg 架构与状态、签名源更新、非 root 编译及运行 C/Rust 程序和内核工具。CI 根据签名发布文件、架构和引导脚本缓存 rootfs，BuildKit 在同一任务中复用镜像层。上游 APT 会更新，重建可能产生新的软件包版本。

main 推送或在 main 手动运行时，全部检查成功后由独立任务上传已测试的镜像，以架构摘要组成 `ghcr.io/linuxkernelbuilder/openkylin-docker:2.0sp2-{base,dev,kernel}`。亦生成 `sha-<完整提交>-<目标>` 标签。同一提交可重建，精确复用请固定 OCI 摘要。PR 无包写入权限。默认 GITHUB_TOKEN 需获准写入组织 GHCR 软件包。

## 内核构建环境

首次发布后，下游可将 `ghcr.io/linuxkernelbuilder/openkylin-docker:2.0sp2-kernel` 作为作业镜像，在可写工作目录挂载自己的 Linux 源码、配置与 ccache 目录。工具链版本取决于签名源。下例使用已配置的本地源码树和本地构建镜像：

```sh
mkdir -p "$HOME/.cache/ccache"
docker run --rm --user "$(id -u):$(id -g)" \
  -v "$PWD:/src" -w /src -v "$HOME/.cache/ccache:/ccache" -e CCACHE_DIR=/ccache \
  openkylin:2.0sp2-kernel make -j4 CC="ccache gcc"
```

完整内核编译、特定内核的 Rust 支持和下游 Debian 包安装需要针对所选源码、配置和内核 ABI 另行验证。
