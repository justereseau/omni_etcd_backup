# etcdctl/etcdutl: official multi-arch release image, no compilation.
FROM gcr.io/etcd-development/etcd:v3.7.4 AS etcd

# mc: MinIO no longer publishes images, so build it, cross-compiled on the
# runner's native platform (no QEMU emulation for arm64).
FROM --platform=$BUILDPLATFORM golang:1.27-alpine AS mc-builder
ARG TARGETOS
ARG TARGETARCH
ARG MC_VERSION=RELEASE.2025-08-13T08-35-41Z

RUN apk add --no-cache git
RUN git clone --depth 1 --branch "${MC_VERSION}" https://gh.ali360.cloudns.ch/minio/mc.git /src
WORKDIR /src
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} \
    go build -trimpath -ldflags "$(go run buildscripts/gen-ldflags.go)" -o /out/mc .

FROM alpine:3.24.4

LABEL maintainer="Sonic <sonic@djls.io>"
LABEL org.opencontainers.image.source=https://github.com/justereseau/omni_etcd_backup
LABEL org.opencontainers.image.description="This is a simple image that contain the requirement to backup an etcd omni instance to B2."
LABEL org.opencontainers.image.licenses=WTFPL

RUN apk add --no-cache bash gnupg xz

COPY --from=etcd /usr/local/bin/etcdctl /usr/local/bin/etcdutl /usr/local/bin/
COPY --from=mc-builder /out/mc /usr/local/bin/mc

# Fail the build if a binary does not run on the target platform.
RUN etcdctl version && etcdutl version && mc --version

COPY --chmod=0755 backup.sh restore.sh /scripts/

ENTRYPOINT [ "/scripts/backup.sh" ]
