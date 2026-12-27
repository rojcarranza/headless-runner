#!/usr/bin/env bash
# check.sh - this repository's checks: shell syntax and lint, the secret scan,
# the code file size limit, ruff, the script tests, and the machine flake
# evaluating for an Apple silicon Mac. It runs on any computer with bash, zsh, jq,
# python3, shellcheck and Nix.
#   ./scripts/check.sh           everything
#   ./scripts/check.sh --quick   all but the script tests and the flake: what
#                                the push hook runs
set -euo pipefail
case "${1-}" in
  "" | --quick) ;;
  *) echo "usage: check.sh [--quick]" >&2; exit 2 ;;
esac
cd "$(dirname "${BASH_SOURCE[0]}")/.."
files=(setup.sh verify.sh idle-sweep.sh stages/*.sh projects/*.sh lib/*.sh scripts/*.sh tests/*.sh proofs/cases/*.sh .githooks/pre-push)

echo "== bash -n"
for f in "${files[@]}"; do bash -n "$f"; done
echo "== shellcheck"
shellcheck -x "${files[@]}"
echo "== secret scan"
./scripts/scan-secrets.sh
echo "== size check"
./scripts/size-check.py
echo "== ruff"
nix shell --inputs-from ./machine nixpkgs#ruff -c ruff check --isolated --quiet --output-format concise .
if [ "${1-}" = --quick ]; then
  echo "check: quick checks passed"
  exit 0
fi
echo "== script tests"
./tests/run.sh
echo "== machine flake, aarch64-darwin"
./tests/flake-eval.sh
echo "check: all passed"
