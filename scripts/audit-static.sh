#!/usr/bin/env bash
set -euo pipefail

# Hardened static soundness linter for rattle-algorithms (invoked by audit-verdict.sh).
ROOT_DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)}"
ALGO_ROOT="${ROOT_DIR}/algorithms"
FLAW_ROOT="${ROOT_DIR}/tests/flaws"
ERRORS=0

err() { echo "FAIL: $*" >&2; ERRORS=$((ERRORS + 1)); }
ok() { echo "OK: $*"; }

strip_rt_comments() {
  awk '{
    line = $0; out = ""
    while (length(line) > 0) {
      if (in_blk) { i = index(line, "*/"); if (!i) { line = ""; break }; line = substr(line, i + 2); in_blk = 0 }
      else {
        ib = index(line, "/*"); il = index(line, "//")
        if (il > 0 && (!ib || il < ib)) { out = out substr(line, 1, il - 1); break }
        if (ib > 0) { out = out substr(line, 1, ib - 1) " "; line = substr(line, ib + 2); in_blk = 1 }
        else { out = out line; break }
      }
    }
    print out
  }' "$1"
}

extract_rule_attr() {
  local rule="$1" attr="$2" file="$3"
  sed 's/#.*$//' "$file" | awk -v rule="$rule" -v attr="$attr" '{
    line = $0
    if (!in_rule && line ~ ("(^|[^A-Za-z0-9_])" rule "[[:space:]]*\\(")) { in_rule = 1; depth = 0; buf = "" }
    if (in_rule) {
      buf = buf " " line
      for (i = 1; i <= length(line); i++) {
        c = substr(line, i, 1)
        if (c == "(") depth++
        else if (c == ")") {
          if (--depth == 0) {
            if (match(buf, attr "[[:space:]]*=[[:space:]]*[\x27\"][^\x27\"]+[\x27\"]")) {
              s = substr(buf, RSTART, RLENGTH); sub(/^[^=\x27"]+=[[:space:]]*[\x27"]/, "", s); sub(/[\x27"]$/, "", s); print s
            }
            in_rule = 0; buf = ""; break
          }
        }
      }
    }
  }'
}

[ -d "$ALGO_ROOT" ] || { echo "FAIL: Missing algorithms directory: ${ALGO_ROOT}" >&2; exit 1; }

# Guard against PR-tracked user.bazelrc flag injection
if [ -d "${ROOT_DIR}/.git" ] && git -C "$ROOT_DIR" ls-files --error-unmatch user.bazelrc >/dev/null 2>&1; then
  err "user.bazelrc must never be git-tracked (prevents Bazel flag injection)"
fi

# Recursive discovery of ALL packages under algorithms/
mapfile -t ALGO_BUILDS < <(find "$ALGO_ROOT" -type f -name 'BUILD.bazel' | sort)
[ "${#ALGO_BUILDS[@]}" -gt 0 ] || { echo "FAIL: No BUILD.bazel found under ${ALGO_ROOT}" >&2; exit 1; }

# 1-2. Forbidden Starlark flags, restricted load(), and mandatory rattle_library <-> rattle_test pairing
for build_file in "${ALGO_BUILDS[@]}"; do
  dir="$(dirname "$build_file")"
  stripped="$(sed 's/#.*$//' "$build_file")"
  flat="$(printf '%s\n' "$stripped" | tr '\n' ' ')"

  # Only allow official @rattle//bazel:rules.bzl loads
  while IFS= read -r ld; do
    [ -n "$ld" ] || continue
    if ! printf '%s\n' "$ld" | grep -Eq '^load\([[:space:]]*["'\'']@rattle//bazel:rules\.bzl["'\'']'; then
      err "${build_file}: disallowed load() source '${ld}'"
    fi
  done < <(printf '%s\n' "$stripped" | grep -E '^[[:space:]]*load[[:space:]]*\(' || true)

  for pat in '\bproved[[:space:]]*=' '\bunproved\b' '\baxioms[[:space:]]*=' '\bcc_deps[[:space:]]*=' '\brust_deps[[:space:]]*=' '\brattle_join\b' '\bunproved_tests\b' '["'\'']manual["'\'']'; do
    printf '%s\n' "$flat" | grep -Eq "$pat" && err "${build_file}: forbidden Starlark pattern '${pat}'" || true
  done

  mapfile -t libs < <(extract_rule_attr "rattle_library" "name" "$build_file")
  mapfile -t test_crates < <(extract_rule_attr "rattle_test" "crate" "$build_file")
  [ "${#libs[@]}" -gt 0 ] || err "${build_file}: declares no rattle_library target"
  for lib in "${libs[@]}"; do
    found=0
    for tc in "${test_crates[@]}"; do
      [ "$tc" = ":${lib}" ] && found=1 && break
    done
    [ "$found" -eq 1 ] || err "${build_file}: rattle_library '${lib}' lacks paired rattle_test(crate = \":${lib}\")"
  done
done

# 3. Global Bazel target/crate name uniqueness across algorithms/ and tests/flaws/
declare -A SEEN_NAMES=()
mapfile -t ALL_BUILDS < <(find "$ALGO_ROOT" "$FLAW_ROOT" -type f -name 'BUILD.bazel' 2>/dev/null | sort)
for bf in "${ALL_BUILDS[@]}"; do
  while IFS= read -r tname; do
    [ -n "$tname" ] || continue
    if [ -n "${SEEN_NAMES[$tname]:-}" ]; then
      err "Duplicate Bazel target/crate name '${tname}' in ${bf} and ${SEEN_NAMES[$tname]}"
    else
      SEEN_NAMES["$tname"]="$bf"
    fi
  done < <(sed 's/#.*$//' "$bf" | grep -Eo 'name[[:space:]]*=[[:space:]]*["'\''][^"'\'']+["'\'']' | sed -E 's/.*["'\'']([^"'\'']+)["'\'']/\1/')
done

# 4-5. Crate skeleton, safe Rattle checks (comment-stripped + brace-scoped #[cfg(test)]), AnTT checks
for build_file in "${ALGO_BUILDS[@]}"; do
  dir="$(dirname "$build_file")"
  rel="${dir#"${ROOT_DIR}/"}"
  for req in "src/lib.rt" "specs/Lib.antt" "proofs/Invariants.antt" "proofs/Lib.antt"; do
    [ -f "${dir}/${req}" ] || err "${rel}: missing mandatory file ${req}"
  done

  while IFS= read -r rt; do
    code="$(strip_rt_comments "$rt")"
    if [ "$rt" = "${dir}/src/lib.rt" ]; then
      printf '%s\n' "$code" | grep -Fq '#![targets("x86_64-linux")]' || err "${rt}: missing #![targets(\"x86_64-linux\")]"
    fi
    printf '%s\n' "$code" | grep -Eq '\bunsafe\b' && err "${rt}: forbidden 'unsafe' in safe-Rattle v0.1.0 crate" || true
    printf '%s\n' "$code" | grep -Eq '#!?\[[[:space:]]*unconfined[[:space:]]*\]' && err "${rt}: forbidden unconfined attribute" || true
    printf '%s\n' "$code" | grep -Eq '(Some|Ok|Err)[[:space:]]+[A-Z][A-Z0-9_]+' && err "${rt}: bare constructor constant pattern (use types.CONST)" || true
    if ! printf '%s\n' "$code" | grep -Eq '#!\[[[:space:]]*total[[:space:]]*\]'; then
      printf '%s\n' "$code" | awk '
        BEGIN { cfg_pending = 0; test_depth = 0; saw_total = 0; bad = 0 }
        {
          line = $0
          if (test_depth > 0) {
            for (i = 1; i <= length(line); i++) { c = substr(line, i, 1); if (c == "{") test_depth++; else if (c == "}") test_depth-- }
            next
          }
          if (cfg_pending) {
            if (index(line, "{") > 0) {
              cfg_pending = 0
              for (i = 1; i <= length(line); i++) { c = substr(line, i, 1); if (c == "{") test_depth++; else if (c == "}") test_depth-- }
            } else if (index(line, ";") > 0) { cfg_pending = 0 }
            next
          }
          if (line ~ /#\[[[:space:]]*cfg[[:space:]]*\([[:space:]]*test[[:space:]]*\)[[:space:]]*\]/) {
            cfg_pending = 1; saw_total = 0
            sub(/^.*#\[[[:space:]]*cfg[[:space:]]*\([[:space:]]*test[[:space:]]*\)[[:space:]]*\]/, "", line)
            if (index(line, "{") > 0) {
              cfg_pending = 0
              for (i = 1; i <= length(line); i++) { c = substr(line, i, 1); if (c == "{") test_depth++; else if (c == "}") test_depth-- }
            } else if (index(line, ";") > 0) { cfg_pending = 0 }
            next
          }
          if (line ~ /^[[:space:]]*#\[[[:space:]]*total[[:space:]]*\]/) { saw_total = 1; next }
          if (line ~ /^[[:space:]]*(#\[|$)/) { next }
          if (line ~ /^[[:space:]]*pub(\([^)]*\))?[[:space:]]+fn[[:space:]]+/) {
            if (!saw_total) { print NR ": " line > "/dev/stderr"; bad = 1 }
            saw_total = 0; next
          }
          saw_total = 0
        }
        END { exit (bad ? 1 : 0) }
      ' || err "${rt}: public function missing #[total] annotation"
    fi
  done < <(find "${dir}/src" -type f -name '*.rt' 2>/dev/null | sort)

  while IFS= read -r antt; do
    acode="$(sed 's/--.*$//' "$antt")"
    printf '%s\n' "$acode" | grep -Eq '(Some|Ok|Err)[[:space:]]+[A-Z][A-Z0-9_]+' && err "${antt}: bare constructor constant pattern (use types.CONST)" || true
    printf '%s\n' "$acode" | grep -Eq '^[[:space:]]*(axiom|postulate)\b' && err "${antt}: forbidden custom axiom/postulate" || true
  done < <(find "${dir}/specs" "${dir}/proofs" -type f -name '*.antt' 2>/dev/null | sort)
done

# 6. Flaw fixture coverage (>= 2 manual-tagged flaw crates per top-level category)
mapfile -t CAT_DIRS < <(find "$ALGO_ROOT" -mindepth 1 -maxdepth 1 -type d | sort)
for dir in "${CAT_DIRS[@]}"; do
  cat_name="$(basename "$dir")"
  flaw_cat="${FLAW_ROOT}/${cat_name}"
  flaw_count=0
  if [ -d "$flaw_cat" ]; then
    while IFS= read -r fbuild; do
      flaw_count=$((flaw_count + 1))
      f_flat="$(sed 's/#.*$//' "$fbuild" | tr '\n' ' ')"
      printf '%s\n' "$f_flat" | grep -Eq '["'\'']manual["'\'']' || err "${fbuild}: flaw target must declare tags = [\"manual\"]"
      mapfile -t ftests < <(extract_rule_attr "rattle_test" "name" "$fbuild")
      [ "${#ftests[@]}" -gt 0 ] || err "${fbuild}: flaw crate must declare a rattle_test target"
    done < <(find "$flaw_cat" -mindepth 2 -maxdepth 2 -type f -name 'BUILD.bazel' | sort)
  fi
  [ "$flaw_count" -ge 2 ] || err "${cat_name}: requires >= 2 negative proof fixtures in tests/flaws/${cat_name}/ (found ${flaw_count})"
done

if [ "$ERRORS" -gt 0 ]; then
  echo "FAIL: Static soundness audit found ${ERRORS} violation(s)." >&2
  exit 1
fi
ok "Static soundness gates passed (${#ALGO_BUILDS[@]} algorithm package(s) audited)."
