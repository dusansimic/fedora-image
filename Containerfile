# Build scripts and files. This stage is not part of the final image.
FROM scratch AS ctx
COPY build_files /
COPY system_files /system_files

# Change this number to move to a new Fedora release.
FROM ghcr.io/ublue-os/silverblue-main:45 AS base

# Vagrant installs into /opt. The default /opt is a link to /var/opt, and
# bootc does not update /var. A real directory becomes part of the image.
RUN rm /opt && mkdir /opt

# Compile what has no ready package: the VirtualBox kernel modules and
# vagrant-libvirt. The compilers stay in this stage. Results go to /out.
FROM base AS builder
RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    /ctx/compile.sh

FROM base

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=bind,from=builder,source=/out,target=/compiled \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    --mount=type=tmpfs,dst=/run \
    /ctx/build.sh

RUN bootc container lint --fatal-warnings
