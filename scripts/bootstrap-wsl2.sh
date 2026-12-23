#!/usr/bin/env bash
set -euo pipefail

# Idempotent native WSL2 / Linux bootstrap for anthropics/rattle at pinned SHA.
# One-time build takes ~4-6 hours on 12+ cores (auto-scales Stage 1 jobs to MemAvailable / 4.3 GiB).

RATTLE_COMMIT="3237c1496bb7566637d2bacf51c67d8c984d4e56"
BAZELISK_VERSION="v1.25.0"
BAZELISK_SHA256="fd8fdff418a1758887520fa42da7e6ae39aefc788cf5e7f7bb8db6934d279fc4"
RUST_TOOLCHAIN="nightly-2026-08-15"
RATTLE_ROOT="${RATTLE_ROOT:-/opt/rattle}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

tmp_bazel=""
cleanup() {
  [ -n "$tmp_bazel" ] && rm -f "$tmp_bazel" || true
}
trap cleanup EXIT

run_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  else
    sudo "$@"
  fi
}

bash "${SCRIPT_DIR}/doctor.sh" --skip-toolchain

# Confirm combined RAM + swap headroom before starting multi-hour bootstrap
mem_mib="$(awk '/^MemTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo)"
swap_mib="$(awk '/^SwapTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo)"
mem_mib="${mem_mib:-0}"
swap_mib="${swap_mib:-0}"
total_mib=$((mem_mib + swap_mib))
if [ "$total_mib" -lt 20000 ]; then
  echo "FAIL: Combined RAM+Swap is ${total_mib} MiB (< 20000 MiB). Increase WSL2 memory/swap before bootstrapping." >&2
  exit 1
fi

for tool in git gcc ld.bfd curl awk sed diff sha256sum; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "FAIL: Missing required system tool '$tool'. Install via: sudo apt-get install -y build-essential gawk curl git" >&2
    exit 1
  fi
done

# 1. Install Bazelisk with verified SHA-256 as /usr/local/bin/bazel if missing
if ! command -v bazel >/dev/null 2>&1; then
  echo "==> Installing Bazelisk ${BAZELISK_VERSION} to /usr/local/bin/bazel"
  tmp_bazel="$(mktemp)"
  curl -fsSL "https://github.com/bazelbuild/bazelisk/releases/download/${BAZELISK_VERSION}/bazelisk-linux-amd64" -o "$tmp_bazel"
  echo "${BAZELISK_SHA256}  ${tmp_bazel}" | sha256sum -c -
  run_root install -m 0755 "$tmp_bazel" /usr/local/bin/bazel
  rm -f "$tmp_bazel"
  tmp_bazel=""
fi

# 2. Install rustup + pinned nightly + musl target if missing
export PATH="$HOME/.cargo/bin:$PATH"
if ! command -v rustup >/dev/null 2>&1; then
  echo "==> Installing rustup (${RUST_TOOLCHAIN})"
  curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain "${RUST_TOOLCHAIN}" -c clippy -c rustfmt
fi
rustup toolchain install "${RUST_TOOLCHAIN}" --profile minimal -c clippy -c rustfmt
rustup target add x86_64-unknown-linux-musl --toolchain "${RUST_TOOLCHAIN}"

# 3. Prepare /opt/rattle at pinned commit (idempotent against partial clones)
parent_dir="$(dirname "${RATTLE_ROOT}")"
if [ ! -d "${RATTLE_ROOT}" ]; then
  if [ -w "${parent_dir}" ]; then
    mkdir -p "${RATTLE_ROOT}"
  else
    run_root mkdir -p "${RATTLE_ROOT}"
    run_root chown "$(id -u):$(id -g)" "${RATTLE_ROOT}"
  fi
fi
if [ ! -d "${RATTLE_ROOT}/.git" ]; then
  echo "==> Initializing anthropics/rattle @ ${RATTLE_COMMIT} in ${RATTLE_ROOT}"
  git init "${RATTLE_ROOT}"
fi
git -C "${RATTLE_ROOT}" remote set-url origin https://github.com/anthropics/rattle.git 2>/dev/null \
  || git -C "${RATTLE_ROOT}" remote add origin https://github.com/anthropics/rattle.git
git -C "${RATTLE_ROOT}" fetch --depth 1 origin "${RATTLE_COMMIT}"
git -C "${RATTLE_ROOT}" checkout --detach "${RATTLE_COMMIT}"
if [ "$(git -C "${RATTLE_ROOT}" rev-parse HEAD)" != "${RATTLE_COMMIT}" ]; then
  echo "FAIL: Checkout HEAD mismatch in ${RATTLE_ROOT}" >&2
  exit 1
fi

# 4. Bootstrap compiler if missing or built from a different upstream SHA
stamp_file="${RATTLE_ROOT}/rattle/build/.bootstrapped-commit"
built_sha="$(cat "$stamp_file" 2>/dev/null || true)"
if [ ! -x "${RATTLE_ROOT}/rattle/build/rattle" ] || [ "$built_sha" != "${RATTLE_COMMIT}" ]; then
  echo "==> Running Rattle ./bootstrap.sh (expect 3-6 hours; quiet periods up to 1h are normal)"
  (cd "${RATTLE_ROOT}/rattle" && ./bootstrap.sh)
  printf '%s\n' "${RATTLE_COMMIT}" > "$stamp_file"
fi
test -x "${RATTLE_ROOT}/rattle/build/rattle"

# 5. Collect upstream notices (best-effort for local use) & verify upstream cat smoke test
# notices.sh resolves exact crate versions on crates.io, so a later yank breaks it; the compiler is unaffected.
echo "==> Collecting upstream notices"
notices_ok=1
if ! (cd "${RATTLE_ROOT}/rattle" && ./bootstrap/notices.sh); then
  notices_ok=0
  echo "WARN: bootstrap/notices.sh failed (crates.io drift, e.g. a yanked crate). Local verification is unaffected;" >&2
  echo "WARN: do not redistribute this toolchain until build/notices is collected." >&2
fi
echo "==> Verifying //tests/programs/cat"
(cd "${RATTLE_ROOT}/rattle" && printf 'hello\n' | bazel run --disk_cache="" //tests/programs/cat | grep -qx 'hello' && bazel clean --expunge)

# 6. Copy upstream license & attribution notices
mkdir -p "${RATTLE_ROOT}/licenses"
cp "${RATTLE_ROOT}/LICENSE" "${RATTLE_ROOT}/licenses/LICENSE"
cp "${RATTLE_ROOT}/NOTICE" "${RATTLE_ROOT}/licenses/NOTICE"
cp "${RATTLE_ROOT}/rattle/NOTICE" "${RATTLE_ROOT}/licenses/NOTICE-RATTLE"
cp "${RATTLE_ROOT}/antt/NOTICE.md" "${RATTLE_ROOT}/licenses/NOTICE-ANTT.md"
cp "${RATTLE_ROOT}/rattle/bootstrap/LICENSE-MUSL" "${RATTLE_ROOT}/licenses/LICENSE-MUSL"
cp "${RATTLE_ROOT}/rattle/bootstrap/LICENSE-LIBUNWIND" "${RATTLE_ROOT}/licenses/LICENSE-LIBUNWIND"
rm -rf "${RATTLE_ROOT}/licenses/notices"
if [ "$notices_ok" -eq 1 ]; then
  cp -a "${RATTLE_ROOT}/rattle/build/notices" "${RATTLE_ROOT}/licenses/notices"
fi

# 7. Strip bootstrap intermediate stages and stale AnTT proof caches (THREAT_MODEL.md)
mv "${RATTLE_ROOT}/rattle/build/rattle" "${RATTLE_ROOT}/rattle/.rattle-bin"
mv "$stamp_file" "${RATTLE_ROOT}/rattle/.bootstrapped-commit"
rm -rf "${RATTLE_ROOT}/rattle/build" "${RATTLE_ROOT}/rattle/bazel-"*
mkdir -p "${RATTLE_ROOT}/rattle/build"
mv "${RATTLE_ROOT}/rattle/.rattle-bin" "${RATTLE_ROOT}/rattle/build/rattle"
mv "${RATTLE_ROOT}/rattle/.bootstrapped-commit" "$stamp_file"
find "${RATTLE_ROOT}" -type d -name '.cache' -exec rm -rf {} +

echo "PASS: Rattle bootstrapped at ${RATTLE_ROOT}/rattle/build/rattle (${RATTLE_COMMIT})."
