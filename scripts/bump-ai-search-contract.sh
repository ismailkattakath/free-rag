#!/usr/bin/env bash
# Move flake.nix's aiSearchContract pin (nix-config's infra/cloudflare/ai-search-contract.json)
# to the newest nix-config commit on main that touched the file, rewriting the commit in the
# URL and the fetchurl hash together. Run by .github/workflows/bump-ai-search-contract.yml,
# which opens the bump as a PR; project-gate on that PR is what checks the new contract.
#
# The hash is the SRI sha256 of the file's bytes: what pkgs.fetchurl's `hash` is for a flat
# file, so no Nix is needed (verified equal to `nix store prefetch-file` on 83d264f5).
#
# Usage: scripts/bump-ai-search-contract.sh [LATEST_SHA]
#   LATEST_SHA  skip the GitHub lookup (tests); default: the newest commit touching the file
# Writes changed=true|false, old=<sha>, new=<sha> to $GITHUB_OUTPUT when it is set.
# Exit: 0 no change or rewritten; 1 the pin or the lookup could not be read.
set -euo pipefail

file=infra/cloudflare/ai-search-contract.json
repo=kattakath/nix-config
flake=${FLAKE:-flake.nix}

pins=$(grep -oE "$repo/[0-9a-f]{40}/$file" "$flake" || true)
[ "$(printf '%s\n' "$pins" | grep -c .)" = 1 ] || {
  echo "bump: expected exactly one $repo/<sha>/$file URL in $flake" >&2
  exit 1
}
old=$(printf '%s' "$pins" | cut -d/ -f3)
new=${1:-$(gh api "repos/$repo/commits?path=$file&sha=main&per_page=1" --jq '.[0].sha')}
[[ $new =~ ^[0-9a-f]{40}$ ]] || {
  echo "bump: could not resolve the newest commit touching $file (got '$new')" >&2
  exit 1
}

out() { [ -z "${GITHUB_OUTPUT:-}" ] || printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"; }
out old "$old"
out new "$new"

if [ "$old" = "$new" ]; then
  echo "no change: $flake pins $repo@${old:0:12}, the newest commit touching $file"
  out changed false
  exit 0
fi

hash="sha256-$(curl -fsSL "https://raw.githubusercontent.com/$repo/$new/$file" | openssl dgst -sha256 -binary | base64)"
# The URL's commit everywhere it appears (once, checked above); the hash only inside the
# aiSearchContract block, so no other fetch's hash can be touched.
sed -i.bak \
  -e "s|$repo/$old/$file|$repo/$new/$file|" \
  -e "/aiSearchContract = pkgs.fetchurl {/,/};/ s|hash = \"sha256-[^\"]*\"|hash = \"$hash\"|" \
  "$flake"
rm -f "$flake.bak"
if ! { grep -q "$repo/$new/$file" "$flake" && grep -q "$hash" "$flake"; }; then
  echo "bump: rewrite of $flake failed" >&2
  exit 1
fi
echo "bumped: $repo ${old:0:12} -> ${new:0:12} ($hash)"
out changed true
