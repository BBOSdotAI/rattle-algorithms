# syntax=docker/dockerfile:1.7
# Multi-stage pre-bootstrapped Rattle + AnTT toolchain image for rattle-algorithms.
# Build requires an x86-64-v3 (AVX2) Linux host with >= 32 GiB RAM (4-6h).

FROM ubuntu:24.04 AS builder

ARG RATTLE_COMMIT=3237c1496bb7566637d2bacf51c67d8c984d4e56
ARG BAZELISK_VERSION=v1.25.0
ARG BAZELISK_SHA256=fd8fdff418a1758887520fa42da7e6ae39aefc788cf5e7f7bb8db6934d279fc4
ARG RUST_TOOLCHAIN=nightly-2026-08-15

ENV DEBIAN_FRONTEND=noninteractive \
    LC_ALL=C.UTF-8 \
    RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    PATH=/usr/local/cargo/bin:/opt/rattle/rattle/build:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

RUN apt-get update && apt-get install -y --no-install-recommends \
      bash binutils ca-certificates coreutils curl diffutils \
      findutils gawk gcc git grep sed tar xz-utils \
    && rm -rf /var/lib/apt/lists/*

# Install Bazelisk with verified SHA-256 as `bazel` (honors .bazelversion = 9.3.1)
RUN curl -fsSL "https://github.com/bazelbuild/bazelisk/releases/download/${BAZELISK_VERSION}/bazelisk-linux-amd64" \
      -o /usr/local/bin/bazel \
    && echo "${BAZELISK_SHA256}  /usr/local/bin/bazel" | sha256sum -c - \
    && chmod 0755 /usr/local/bin/bazel

# Install pinned Rust nightly + musl target required by antt/rust-toolchain.toml
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y \
      --no-modify-path \
      --profile minimal \
      --default-toolchain "${RUST_TOOLCHAIN}" \
      -c clippy \
      -c rustfmt \
    && rustup target add x86_64-unknown-linux-musl --toolchain "${RUST_TOOLCHAIN}" \
    && rustc --version && cargo --version

# Lets notices.sh handle a locked crate version that was later yanked from crates.io.
COPY notices-yanked-crates.patch /tmp/

# Clone pinned upstream anthropics/rattle commit, bootstrap, smoke-test, collect notices, and purge caches
RUN git init /opt/rattle \
    && git -C /opt/rattle remote add origin https://github.com/anthropics/rattle.git \
    && git -C /opt/rattle fetch --depth 1 origin "${RATTLE_COMMIT}" \
    && git -C /opt/rattle checkout --detach "${RATTLE_COMMIT}" \
    && test "$(git -C /opt/rattle rev-parse HEAD)" = "${RATTLE_COMMIT}" \
    && git -C /opt/rattle apply /tmp/notices-yanked-crates.patch \
    && cd /opt/rattle/rattle \
    && ./bootstrap.sh \
    && test -x /opt/rattle/rattle/build/rattle \
    && ./bootstrap/notices.sh \
    && printf 'hello\n' | bazel run --disk_cache="" //tests/programs/cat | grep -qx 'hello' \
    && bazel clean --expunge \
    && mkdir -p /opt/rattle/licenses \
    && cp /opt/rattle/LICENSE /opt/rattle/licenses/LICENSE \
    && cp /opt/rattle/NOTICE /opt/rattle/licenses/NOTICE \
    && cp /opt/rattle/rattle/NOTICE /opt/rattle/licenses/NOTICE-RATTLE \
    && cp /opt/rattle/antt/NOTICE.md /opt/rattle/licenses/NOTICE-ANTT.md \
    && cp /opt/rattle/rattle/bootstrap/LICENSE-MUSL /opt/rattle/licenses/LICENSE-MUSL \
    && cp /opt/rattle/rattle/bootstrap/LICENSE-LIBUNWIND /opt/rattle/licenses/LICENSE-LIBUNWIND \
    && cp -a /opt/rattle/rattle/build/notices /opt/rattle/licenses/notices \
    && mv /opt/rattle/rattle/build/rattle /opt/rattle/rattle/.rattle-bin \
    && rm -rf /opt/rattle/rattle/build /opt/rattle/rattle/bazel-* /root/.cache/bazel \
    && mkdir -p /opt/rattle/rattle/build \
    && mv /opt/rattle/rattle/.rattle-bin /opt/rattle/rattle/build/rattle \
    && find /opt/rattle -type d -name '.cache' -exec rm -rf {} + \
    && rm -rf /usr/local/cargo/registry /usr/local/cargo/git \
    && chmod -R a+rX /opt/rattle /usr/local/rustup /usr/local/cargo

# Clean runtime stage: zero bootstrap stages, zero AnTT/Bazel proof caches in any OCI layer
FROM ubuntu:24.04 AS runtime

ARG RATTLE_COMMIT=3237c1496bb7566637d2bacf51c67d8c984d4e56

ENV DEBIAN_FRONTEND=noninteractive \
    LC_ALL=C.UTF-8 \
    RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    PATH=/usr/local/cargo/bin:/opt/rattle/rattle/build:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

RUN apt-get update && apt-get install -y --no-install-recommends \
      bash binutils ca-certificates coreutils curl diffutils \
      findutils gawk gcc git grep sed tar xz-utils \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder /usr/local/bin/bazel /usr/local/bin/bazel
COPY --from=builder /usr/local/rustup /usr/local/rustup
COPY --from=builder /usr/local/cargo/bin /usr/local/cargo/bin
COPY --from=builder /opt/rattle /opt/rattle

LABEL org.opencontainers.image.title="rattle-algorithms toolchain" \
      org.opencontainers.image.source="https://github.com/BBOSdotAI/rattle-algorithms" \
      org.opencontainers.image.description="Pre-bootstrapped Anthropic Rattle + AnTT toolchain (cache-free multi-stage)" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.revision="${RATTLE_COMMIT}"

WORKDIR /workspace
CMD ["/bin/bash"]
