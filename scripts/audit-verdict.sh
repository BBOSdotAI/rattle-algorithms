#!/usr/bin/env bash
set -euo pipefail

# Mechanical soundness audit enforcing rattle/docs/THREAT_MODEL.md gates.
# Usage: ./scripts/audit-verdict.sh [--static-only] [--root <repo-dir>]

STATIC_ONLY=0
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd -P)"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --static-only) STATIC_ONLY=1; shift ;;
    --root)
      [ "$#" -ge 2 ] || { echo "FAIL: --root requires a path" >&2; exit 1; }
      ROOT_DIR="$(cd "$2" && pwd -P)"
      shift 2
      ;;
    -h|--help) echo "Usage: $0 [--static-only] [--root <dir>]"; exit 0 ;;
    *) echo "FAIL: Unknown argument: $1" >&2; exit 1 ;;
  esac
done

ERRORS=0
err() { echo "FAIL: $*" >&2; ERRORS=$((ERRORS + 1)); }
ok() { echo "OK: $*"; }

ACTIVE_TMP_BASE=""
ACTIVE_TMP_LOG=""
cleanup() {
  if [ -n "$ACTIVE_TMP_BASE" ] && [ -d "$ACTIVE_TMP_BASE" ]; then
    # Bazel leaves read-only files in an output base; expunge it before deleting the directory.
    (cd "$ROOT_DIR" && bazel --output_base="$ACTIVE_TMP_BASE" clean --expunge >/dev/null 2>&1) || true
    chmod -R u+w "$ACTIVE_TMP_BASE" 2>/dev/null || true
    rm -rf "$ACTIVE_TMP_BASE" || true
  fi
  [ -n "$ACTIVE_TMP_LOG" ] && rm -f "$ACTIVE_TMP_LOG" || true
}
trap cleanup EXIT INT TERM HUP

extract_rattle_tests() {
  sed 's/#.*$//' "$1" | awk '
    BEGIN { in_t = 0; depth = 0; buf = "" }
    {
      line = $0
      if (!in_t && line ~ /(^|[^A-Za-z0-9_])rattle_test[[:space:]]*\(/) { in_t = 1; depth = 0; buf = "" }
      if (in_t) {
        buf = buf " " line
        for (i = 1; i <= length(line); i++) {
          c = substr(line, i, 1)
          if (c == "(") depth++
          else if (c == ")") {
            depth--
            if (depth == 0) {
              if (match(buf, /name[[:space:]]*=[[:space:]]*[\x27"][^\x27"]+[\x27"]/)) {
                s = substr(buf, RSTART, RLENGTH)
                sub(/^[^=\x27"]+=[[:space:]]*[\x27"]/, "", s)
                sub(/[\x27"]$/, "", s)
                print s
              }
              in_t = 0; buf = ""; break
            }
          }
        }
      }
    }
  '
}

# 1. Always run hardened static soundness gates first
bash "${SCRIPT_DIR}/audit-static.sh" "${ROOT_DIR}"

if [ "$STATIC_ONLY" -eq 1 ]; then
  echo "PASS: --static-only audit complete."
  exit 0
fi

# 2. Live whole-program verdict checks (requires bootstrapped toolchain + prior bazel test)
bash "${SCRIPT_DIR}/doctor.sh"
[ -d "${ROOT_DIR}/bazel-bin/algorithms" ] || {
  echo "FAIL: Missing bazel-bin/algorithms. Run 'bazel test --disk_cache=\"\" //algorithms/...' first." >&2
  exit 1
}

# Verify every declared rattle_test actually produced its linked whole-program *_harness binary
verified_harnesses=0
while IFS= read -r build_file; do
  rel_pkg="$(dirname "${build_file#"${ROOT_DIR}/"}")"
  while IFS= read -r tname; do
    [ -n "$tname" ] || continue
    harness="${ROOT_DIR}/bazel-bin/${rel_pkg}/${tname}_harness"
    if [ ! -x "$harness" ]; then
      err "Missing linked whole-program verdict binary: ${harness} (did you only run unlinked bazel build?)"
    else
      verified_harnesses=$((verified_harnesses + 1))
    fi
  done < <(extract_rattle_tests "$build_file")
done < <(find "${ROOT_DIR}/algorithms" -type f -name 'BUILD.bazel' | sort)
[ "$verified_harnesses" -gt 0 ] || err "Zero linked rattle_test verdict binaries found under bazel-bin/algorithms"

# Verify zero non-empty *.verdict.axioms files exist
while IFS= read -r ax; do
  [ -s "$ax" ] && err "Non-empty verdict axioms file: ${ax}" || true
done < <(find "${ROOT_DIR}/bazel-bin/algorithms" -type f -name '*.verdict.axioms' | sort)
ok "Verified ${verified_harnesses} linked whole-program harness binary(ies) with zero axioms."

# 3. Isolated explicit-target negative flaw rejection (explicit label overrides tags = ["manual"])
FLAW_ROOT="${ROOT_DIR}/tests/flaws"
flaws_checked=0
while IFS= read -r fbuild; do
  rel_pkg="$(dirname "${fbuild#"${ROOT_DIR}/"}")"
  while IFS= read -r ftarget; do
    [ -n "$ftarget" ] || continue
    flaws_checked=$((flaws_checked + 1))
    ACTIVE_TMP_BASE="$(mktemp -d)"
    ACTIVE_TMP_LOG="$(mktemp)"
    set +e
    # --symlink_prefix=/ keeps isolated flaw builds from repointing the workspace bazel-* symlinks.
    (cd "$ROOT_DIR" && bazel --output_base="$ACTIVE_TMP_BASE" test --disk_cache="" --symlink_prefix=/ \
      "//${rel_pkg}:${ftarget}" >"$ACTIVE_TMP_LOG" 2>&1)
    rc=$?
    set -e
    log_text="$(cat "$ACTIVE_TMP_LOG" 2>/dev/null || true)"
    cleanup
    ACTIVE_TMP_BASE=""
    ACTIVE_TMP_LOG=""

    if [ "$rc" -eq 0 ]; then
      err "Flaw mutant unexpectedly PASSED verification: //${rel_pkg}:${ftarget}"
    elif [ "$rc" -ne 1 ]; then
      err "Flaw check did not fail with Bazel BUILD_FAILED (got exit ${rc} — CLI/OOM/infra/NO_TESTS_FOUND): //${rel_pkg}:${ftarget}"
    elif printf '%s\n' "$log_text" | grep -Eqi 'no test targets were found|no such target|no such package'; then
      err "Flaw target failed to resolve cleanly: //${rel_pkg}:${ftarget}"
    else
      ok "Flaw mutant genuinely rejected (BUILD_FAILED exit 1): //${rel_pkg}:${ftarget}"
    fi
  done < <(extract_rattle_tests "$fbuild")
done < <(find "$FLAW_ROOT" -mindepth 3 -maxdepth 3 -type f -name 'BUILD.bazel' | sort)
[ "$flaws_checked" -gt 0 ] || err "Zero negative flaw targets executed under ${FLAW_ROOT}"

if [ "$ERRORS" -gt 0 ]; then
  echo "FAIL: Live verdict audit failed with ${ERRORS} violation(s)." >&2
  exit 1
fi
echo "PASS: Full soundness audit succeeded (${verified_harnesses} harness(es), ${flaws_checked} flaw(s) rejected, zero axioms)."
