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

`scripts/archive.sh` 从[上游固定提交](https://github.com/openkylin/openkylin-keyring/blob/ba475dba31370b7731e0b0c0dfd7c68d3fac531e/keyrings/openkylin-archive-keyring.gpg)获取 keyring，遇到下载失败时从[官方密钥包](https://archive.openkylin.top/openkylin/pool/main/o/openkylin-keyring/)提取。两条路径均校验同一个固定 SHA-256，备用归档还单独校验包的 SHA-256，归档签名主密钥指纹为 `09FFC10EA273DD29A986B1108B313CEAFF592D96`。gpgv 检查六个 InRelease 并核对发行字段，APT 在引导和镜像内核对索引、软件包校验和。镜像源使用 HTTPS 和限定的 signed-by。密钥到期或轮换需要人工复核。ccache 从[官方发布](https://github.com/ccache/ccache/releases/tag/v4.14.3)获取，分架构校验 SHA-256。

## 测试与发布

PR 在 GitHub 原生 amd64、arm64 运行器执行 ShellCheck、仓库凭据扫描、引导、三种镜像构建及容器测试。测试涵盖 dpkg 架构与状态、签名源更新、非 root 编译及运行 C/Rust 程序和内核工具。CI 根据签名发布文件、架构和引导脚本缓存 rootfs，BuildKit 在同一任务中复用镜像层。上游 APT 会更新，重建可能产生新的软件包版本。

两种架构分别把已测试的镜像导出到 OCI 布局。PR 的验收任务在全新的原生运行器上启动仅监听回环地址的临时 Registry，将两份架构产物组成同一个镜像索引。脚本核对索引恰好包含预期的两个平台及其子摘要，再按索引摘要拉取 base、dev、kernel 并重新运行测试。PR 的镜像产物保留一天。

在 main 推送或手动运行时，stage 作业先写入 `ghcr.io/linuxkernelbuilder/openkylin-docker:candidate-<run>-<attempt>-<目标>`。amd64 和 arm64 在新运行器上用空 Docker 凭据目录按摘要拉取，执行容器测试及内核验收。首次创建的 GHCR 软件包需要允许公开读取，组织需要允许仓库的 GITHUB_TOKEN 写入该包。任一架构验收失败，工作流会停在候选阶段。

publish 作业在两种架构均通过后记录原稳定摘要，用同一批受验摘要设置 `sha-<完整提交>-<目标>` 与 `2.0sp2-<目标>`，并逐个读回标签核对。标签逐个更新；需要恢复时，可对受影响的目标执行 `regctl image copy <仓库>@<之前的摘要> <仓库>:2.0sp2-<目标>`，再用 `regctl manifest head` 核对。此前的摘要见该次 publish 作业摘要。

## 内核构建环境

首次发布后，下游可将 `ghcr.io/linuxkernelbuilder/openkylin-docker:2.0sp2-kernel` 作为作业镜像，在可写工作目录挂载自己的 Linux 源码、配置与 ccache 目录。工具链版本取决于签名源。下例使用已配置的本地源码树和本地构建镜像：

```sh
mkdir -p "$HOME/.cache/ccache"
docker run --rm --user "$(id -u):$(id -g)" \
  -v "$PWD:/src" -w /src -v "$HOME/.cache/ccache:/ccache" -e CCACHE_DIR=/ccache \
  openkylin:2.0sp2-kernel make -j4 CC="ccache gcc"
```

### 内核验收

验收采用 Linux 7.3.7 与下游发布 r1138 对应提交的 amd64、arm64 Minimal 配置片段，按下游的 `KCONFIG_ALLCONFIG + alldefconfig` 方式生成配置。源码包和配置均核对固定 SHA-256。测试在拉回的 kernel 镜像中以 builder 用户、关闭网络执行 `bindeb-pkg`，使用产出的 headers 包编译一个外部测试模块，在一次性容器中安装 image 与 headers 包。随后从 image 包解出内核，使用 QEMU TCG 启动，要求来宾实际加载该模块，并在串口报告预期内核版本与处理器架构。[下游版本](https://github.com/XXTX-TOP/Linux-kernel_deb_builder/releases/tag/kernel-v7.3.7-r1138)

每种架构的 `kernel-evidence-<架构>` 保留配置、包校验和、版本和启动日志七天。本地复验可在前述原生 Linux 主机安装 `busybox-static` 及 `qemu-system-x86` 或 `qemu-system-arm`，再运行 `tests/kernel/accept.sh openkylin:2.0sp2-kernel`。覆盖范围为原生 GCC、Minimal 配置和 QEMU 来宾。其他内核版本、桌面配置、Rust for Linux、DKMS 和真实硬件需要独立验证。
