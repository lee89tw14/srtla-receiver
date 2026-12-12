# Component versions. A release builds exactly these; bump them to update a component.
# SRTLA_REF: commit of lee89tw14/srtla-rec. SLS_TAG and SLS_DIGEST: release tag of
# ghcr.io/lee89tw14/srt-live-server and the digest it had when pinned, so a
# re-pushed tag cannot change what a release builds. An empty SLS_DIGEST uses
# the tag alone (local images).
ARG SRTLA_REF=040ade79cb7529905ecdd9cc2fead93f58a1532b
ARG SLS_TAG=1.5.4
ARG SLS_DIGEST=sha256:e65d53c9faaa803e7cc08a860a23fa4b9d7154445560a4e6624e3a2b29718e27

# Builder Stage
FROM alpine:3.24 AS builder

ARG SRTLA_REF

ENV LD_LIBRARY_PATH=/lib:/usr/lib:/usr/local/lib64
WORKDIR /tmp

# Install required packages
RUN apk update \
    && apk add --no-cache linux-headers alpine-sdk cmake tcl openssl-dev zlib-dev spdlog spdlog-dev \
    && rm -rf /var/cache/apk/*

# Clone and build SRTla
RUN git clone https://github.com/lee89tw14/srtla-rec.git srtla \
    && cd srtla \
    && git checkout ${SRTLA_REF} \
    && git submodule update --init --recursive \
    && cmake . \
    && make -j$(nproc)

# SLS Stage
FROM ghcr.io/lee89tw14/srt-live-server:${SLS_TAG}${SLS_DIGEST:+@}${SLS_DIGEST} AS sls-stage

# Final Stage
FROM alpine:3.24

ARG SRTLA_REF
ARG SLS_TAG
ARG SLS_DIGEST
LABEL org.opencontainers.image.source="https://github.com/lee89tw14/irl-receiver" \
      io.github.lee89tw14.srtla.source="https://github.com/lee89tw14/srtla-rec" \
      io.github.lee89tw14.srtla.revision="${SRTLA_REF}" \
      io.github.lee89tw14.sls.image="ghcr.io/lee89tw14/srt-live-server:${SLS_TAG}${SLS_DIGEST:+@}${SLS_DIGEST}"

ENV LD_LIBRARY_PATH=/lib:/usr/lib:/usr/local/lib64
ENV SRTLA_LOG_LEVEL=info

RUN apk upgrade --no-cache \
    && apk add --no-cache libstdc++ libcrypto3 sqlite-libs supervisor spdlog perl

# Create service users for security isolation
RUN adduser -D -u 3001 -s /bin/sh sls \
    && adduser -D -u 3002 -s /bin/sh srtla

# Copy binaries from the builder stage
COPY --from=builder /tmp/srtla/srtla_rec /usr/local/bin

# Copy binaries from the srt-live-server
COPY --from=sls-stage /usr/local/bin/* /usr/local/bin
COPY --from=sls-stage /usr/local/lib/libsrt* /usr/local/lib

# Copy binary files from the repo
COPY --chmod=755 bin/logprefix /bin/logprefix

# Copy configuration files from the srt-live-server
COPY --from=sls-stage /etc/sls/sls.conf /etc/sls/sls.conf

# Copy configuration files from the repo
COPY conf/supervisord.conf /etc/supervisord.conf

# Expose ports
EXPOSE 5000/udp 4000/udp 4001/udp 8080/tcp

# Start supervisor. A bind-mounted ./data that Docker just created belongs to
# root; hand it to sls first, or sls cannot create its database there.
CMD ["/bin/sh", "-c", "chown sls:sls /var/lib/sls || echo 'cannot hand /var/lib/sls to uid 3001; sls needs it writable' >&2; exec /usr/bin/supervisord --nodaemon --configuration /etc/supervisord.conf"]