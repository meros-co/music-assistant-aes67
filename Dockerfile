# SPDX-License-Identifier: AGPL-3.0-only
# Copyright (C) 2026 Meros Inc.

FROM rust:1-alpine3.22 AS build
RUN apk add --no-cache musl-dev git
WORKDIR /src
COPY vendor vendor
COPY sender sender
# Home Assistant may clone this repository without its submodule: fetch
# libaes67 at the pinned commit when it is missing.
ARG AES67_COMMIT=1938374555633e351abfacadbd567d2f2a624215
RUN if [ ! -f vendor/aes67/aes67/src/rtp.c ]; then \
        rm -rf vendor/aes67 \
        && git clone https://github.com/meros-co/aes67.git vendor/aes67 \
        && git -C vendor/aes67 checkout "$AES67_COMMIT"; \
    fi
RUN cd sender && cargo build --release --locked && strip target/release/aes67-sender

# Alpine has no linuxptp package: build ptp4l from the pinned upstream release.
FROM alpine:3.22 AS linuxptp
RUN apk add --no-cache build-base linux-headers bsd-compat-headers git
ARG LINUXPTP_COMMIT=0188667308e62b6ac61151193320ec052e2fd023
RUN git clone https://github.com/richardcochran/linuxptp.git /linuxptp     && cd /linuxptp && git checkout "$LINUXPTP_COMMIT"     && make ptp4l pmc && strip ptp4l pmc

# The runtime image is named here, not by Home Assistant: since Supervisor 2026.04 it no
# longer supplies BUILD_FROM, and its fallback base runs s6-overlay, which can't start
# under the add-on's init.
FROM alpine:3.22
COPY --from=linuxptp /linuxptp/ptp4l /linuxptp/pmc /usr/sbin/
COPY --from=build /src/sender/target/release/aes67-sender /usr/bin/aes67-sender
CMD ["/usr/bin/aes67-sender", "/data/options.json"]
