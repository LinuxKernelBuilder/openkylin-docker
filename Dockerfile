FROM scratch AS base
ADD .build/rootfs.tar.gz /
LABEL org.opencontainers.image.source="https://github.com/LinuxKernelBuilder/openkylin-docker"
CMD ["/bin/bash"]

FROM base AS dev
# Install the toolchain before switching to the unprivileged build account.
RUN apt-get -o APT::Update::Error-Mode=any update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        build-essential clang git lld llvm rustc \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*.deb \
    && useradd --create-home --uid 1000 --shell /bin/bash builder
COPY .build/ccache-LICENSE.md /usr/local/share/doc/ccache/LICENSE.md
COPY .build/ccache /usr/local/bin/ccache
WORKDIR /home/builder
USER builder

FROM dev AS kernel
USER root
RUN apt-get -o APT::Update::Error-Mode=any update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        bc bison cpio debhelper dwarves fakeroot flex kmod libelf-dev \
        libncurses-dev libssl-dev python3 rsync xz-utils zstd \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*.deb
USER builder
