#!/usr/bin/env bash
set -euo pipefail

# Fail-fast environment guardrail for Rattle Algorithms (Linux x86-64-v3 / WSL2 ext4).
SKIP_TOOLCHAIN=0
for arg in "$@"; do
  case "$arg" in
    --skip-toolchain) SKIP_TOOLCHAIN=1 ;;
    -h|--help)
      echo "Usage: $0 [--skip-toolchain]"
      exit 0
      ;;
    *)
      echo "ERROR: Unknown argument: $arg" >&2
      exit 1
      ;;
  esac
done

RATTLE_BIN="${RATTLE_BIN:-/opt/rattle/rattle/build/rattle}"
RATTLE_NOTICE="${RATTLE_NOTICE:-/opt/rattle/licenses/NOTICE}"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

warn() {
  echo "WARN: $*" >&2
}

effective_mem_mib() {
  local host_mib cgroup_max cgroup_mib
  host_mib="$(awk '/^MemTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo)"
  host_mib="${host_mib:-0}"
  if [ -r /sys/fs/cgroup/memory.max ]; then
    cgroup_max="$(cat /sys/fs/cgroup/memory.max)"
    if [[ "$cgroup_max" =~ ^[0-9]+$ ]]; then
      cgroup_mib=$((cgroup_max / 1048576))
      if [ "$cgroup_mib" -gt 0 ] && [ "$cgroup_mib" -lt "$host_mib" ]; then
        echo "$cgroup_mib"
        return
      fi
    fi
  fi
  echo "$host_mib"
}

# 1. OS & architecture
os="$(uname -s)"
arch="$(uname -m)"
if [ "$os" != "Linux" ] || [ "$arch" != "x86_64" ]; then
  fail "Rattle requires x86_64 Linux (detected: ${os} ${arch}). On Windows, use WSL2 Ubuntu 24.04."
fi
echo "OK: OS/Arch = ${os} ${arch}"

# 2. AVX2 CPU requirement (x86-64-v3)
if ! grep -qw avx2 /proc/cpuinfo; then
  fail "CPU lacks AVX2 (x86-64-v3 required by Rattle)."
fi
echo "OK: CPU supports AVX2"

# 3. Block WSL2 Windows 9P/drvfs mounts (/mnt/c, /mnt/d, ...)
cwd="$(pwd -P)"
fs_type="$(df --output=fstype "$cwd" | awk 'NR == 2 { print $1 }')"
case "$fs_type" in
  9p|v9fs|drvfs|fuse.grpcfuse) blocked_fs=1 ;;
  *) blocked_fs=0 ;;
esac
if [[ "$cwd" =~ ^/mnt/[a-zA-Z](/|$) ]] || [ "$blocked_fs" -eq 1 ]; then
  cat >&2 <<EOF
FAIL: Workspace is on a Windows mount (${cwd}, fs=${fs_type}).
Bazel and AnTT suffer severe I/O slowdowns and file-watcher bugs over WSL2 9P/drvfs.
Clone or copy the repo onto WSL2 native ext4 instead:
  mkdir -p ~/workspace && cp -a "${cwd}" ~/workspace/rattle-algorithms
  cd ~/workspace/rattle-algorithms && bash ./scripts/doctor.sh
EOF
  exit 2
fi
echo "OK: Filesystem = ${fs_type} (${cwd})"

# 4. Memory check (cgroup-aware inside containers)
mem_mib="$(effective_mem_mib)"
swap_mib="$(awk '/^SwapTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo)"
swap_mib="${swap_mib:-0}"
if [ "$mem_mib" -lt 15000 ]; then
  fail "Detected ${mem_mib} MiB RAM (< 15000 MiB minimum for daily Rattle verification)."
fi
echo "OK: RAM = ${mem_mib} MiB (Swap = ${swap_mib} MiB, CPUs = $(nproc))"
if [ "$mem_mib" -lt 28000 ]; then
  warn "RAM is ${mem_mib} MiB (< 28000 MiB). Sufficient for daily verification; for from-source bootstrap on WSL2, set %USERPROFILE%\\.wslconfig -> [wsl2] memory=28GB."
fi

if [ "$SKIP_TOOLCHAIN" -eq 1 ]; then
  echo "PASS: Host preflight checks succeeded (--skip-toolchain)."
  exit 0
fi

# 5. Toolchain binaries & attribution notices
if ! command -v bazel >/dev/null 2>&1; then
  fail "Missing 'bazel' (Bazelisk). Run bash ./scripts/bootstrap-wsl2.sh or open the pinned GHCR devcontainer."
fi
if [ ! -x "$RATTLE_BIN" ]; then
  fail "Missing bootstrapped Rattle binary at ${RATTLE_BIN}. Run bash ./scripts/bootstrap-wsl2.sh or use ghcr.io/<owner>/rattle-toolchain@sha256:..."
fi
if [ ! -f "$RATTLE_NOTICE" ]; then
  warn "Expected upstream attribution notice at ${RATTLE_NOTICE} was not found."
fi

echo "OK: bazel = $(command -v bazel)"
echo "OK: rattle = ${RATTLE_BIN}"
echo "PASS: Environment is ready for Rattle verification."
