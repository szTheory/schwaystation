#!/bin/sh
# Release/rehearsal commands: prepare DIR; upload TAG ID DIR; attested DIR; verify TAG DIR; rehearsal-create TAG; rehearsal-delete TAG [ID].
# Guards package integrity, commit provenance and PR attestation rejection; prepare binds EXPECTED_SHA, GitHub uses GH_TOKEN/GITHUB_REPOSITORY.
# Releases require SOURCE_REF=refs/heads/main attestations signed by release.yml; rehearsal tags alone accept ci.yml.
set -eu

fail() {
  echo "publish: $*" >&2
  exit 1
}

names() {
  for c in library runner libretro; do
    for o in linux macos windows; do
      for a in x64 arm64; do echo "schwaystation-$c-$o-$a.zip"; done
    done
  done | LC_ALL=C sort
}

sha256() {
  if command -v sha256sum > /dev/null 2>&1; then sha256sum -- "$@"; else shasum -a 256 -- "$@"; fi
}

# DIR holds the zips at its top and each build leg's commit.txt below it.
prepare() {
  [ -n "${EXPECTED_SHA:-}" ] || fail "EXPECTED_SHA is not set"
  bad=0
  for n in $(names); do
    [ -f "$1/$n" ] || { echo "publish: missing $n" >&2; bad=1; }
  done
  for f in "$1"/* "$1"/.[!.]*; do
    n=${f##*/}
    if [ -f "$f" ] && [ "$n" != SHA256SUMS ] && ! names | grep -qx "$n"; then
      echo "publish: unexpected $n" >&2
      bad=1
    fi
  done
  [ "$bad" -eq 0 ] || fail "$1 does not hold exactly the 18 archives"
  commits=$(find "$1" -name commit.txt)
  count=$(printf '%s\n' "$commits" | grep -c . || true)
  [ "$count" -eq 6 ] || fail "$count commit.txt files, expected 6, one per build leg"
  printf '%s\n' "$commits" | while IFS= read -r f; do
    got=$(tr -d '\r\n' < "$f")
    [ "$got" = "$EXPECTED_SHA" ] || fail "$f records $got, not $EXPECTED_SHA"
  done
  (cd "$1" && sha256 $(names)) > "$1/SHA256SUMS"
  echo "publish: 18 archives from $EXPECTED_SHA; SHA256SUMS written"
}

# By release ID, because a draft cannot be looked up by its tag; an asset
# already there is replaced.
upload() {
  found=$(gh api "repos/$REPO/releases/$2" --jq .tag_name)
  [ "$found" = "$1" ] || fail "release $2 is $found, not $1"
  block=$(cat docs/release-notes.md) && for h in API ABI "Behaviour revision" "Video format" "Audio timing"; do printf '%s\n' "$block" | grep -q "^- \*\*$h:\*\*" || fail "docs/release-notes.md has no $h line"; done && body=$(gh api "repos/$REPO/releases/$2" --jq .body) && case "$body" in *"### Compatibility"*) ;; *) gh api -X PATCH "repos/$REPO/releases/$2" -f body="$(printf '%s\n\n%s' "$body" "$(printf '%s\n' "$block" | sed -n '/^### Compatibility$/,$p')")" > /dev/null || fail "cannot add the compatibility block to release $2" ;; esac
  old=$(gh api "repos/$REPO/releases/$2/assets?per_page=100" --jq '.[] | "\(.id) \(.name)"')
  for n in $(names) SHA256SUMS; do
    for id in $(printf '%s\n' "$old" | awk -v n="$n" '$2 == n { print $1 }'); do
      gh api -X DELETE "repos/$REPO/releases/assets/$id" > /dev/null
    done
    gh api -X POST "https://uploads.github.com/repos/$REPO/releases/$2/assets?name=$n" \
      -H 'Content-Type: application/octet-stream' --input "$3/$n" > /dev/null || fail "cannot upload $n"
    echo "publish: uploaded $n"
  done
}

# Run before publishing too, because a published release cannot be changed.
attested() {
  tmp=${RUNNER_TEMP:-${TMPDIR:-/tmp}}/publish-verify
  rm -rf "$tmp"
  mkdir -p "$tmp/download"
  for n in $(names); do
    gh attestation verify "$1/$n" --repo "$REPO" --source-ref "$SOURCE_REF" > /dev/null ||
      fail "$n: its attestation does not verify from $SOURCE_REF"
    cp "$1/$n" "$tmp/$n"
    size=$(wc -c < "$tmp/$n")
    last=$(tail -c 1 "$tmp/$n" | od -An -tu1 | tr -d ' ')
    printf "$(printf '\\%03o' $((last ^ 255)))" | dd of="$tmp/$n" bs=1 seek=$((size - 1)) conv=notrunc 2> /dev/null
    if cmp -s "$1/$n" "$tmp/$n"; then fail "$n: the copy was not changed"; fi
    if gh attestation verify "$tmp/$n" --repo "$REPO" > /dev/null 2>&1; then
      fail "$n: a copy with its last byte flipped verifies"
    fi
    echo "publish: $n verifies; a copy with its last byte flipped fails, as expected"
  done
}

# Only an attestation made on main by release.yml is release provenance: a
# pull request's rehearsal signs from its own ref, with ci.yml.
verify() {
  case $1 in
    rehearsal-*) signer=${SIGNER_WORKFLOW:-release.yml} ;;
    *)
      signer=release.yml
      [ "$SOURCE_REF" = refs/heads/main ] || fail "$1 verifies only from refs/heads/main, not $SOURCE_REF"
      ;;
  esac
  attested "$2"
  draft=$(gh release view "$1" --repo "$REPO" --json isDraft --jq .isDraft)
  [ "$draft" = false ] || fail "$1 is not published"
  gh release verify "$1" --repo "$REPO"
  want=$({ names; echo SHA256SUMS; } | LC_ALL=C sort)
  i=0
  until [ "$(gh release view "$1" --repo "$REPO" --json assets \
    --jq '.assets[] | select(.size > 0) | .name' | LC_ALL=C sort)" = "$want" ]; do
    i=$((i + 1))
    [ "$i" -lt 6 ] || fail "$1 does not list the 18 archives and SHA256SUMS, all non-empty"
    sleep 10
  done
  # The tag's own URL, never the latest alias: a re-run for an older release
  # must check that release. install-line-latest tests the alias.
  base=https://github.com/$REPO/releases/download/$1/
  for n in $(names) SHA256SUMS; do
    curl -fsSL --retry 3 -o "$tmp/download/$n" "$base$n" || fail "cannot download $base$n"
  done
  cmp -s "$2/SHA256SUMS" "$tmp/download/SHA256SUMS" || fail "the published SHA256SUMS differs"
  (cd "$tmp/download" && sha256 $(names)) | cmp -s - "$2/SHA256SUMS" || fail "a downloaded zip differs"
  for n in $(names); do
    gh attestation verify "$tmp/download/$n" --repo "$REPO" \
      --signer-workflow "$REPO/.github/workflows/$signer" --source-ref "$SOURCE_REF" > /dev/null ||
      fail "downloaded $n does not verify as $signer from $SOURCE_REF"
  done
  echo "publish: $1 published with 19 assets; every download matches SHA256SUMS and verifies"
}

# Every page, so a release past the first 100 is still found; a draft has no
# tag to look up by.
release_id() {
  gh api --paginate "repos/$REPO/releases?per_page=100" --jq ".[] | select(.tag_name == \"$1\") | .id"
}

# The ID comes from the create response: a new draft can be missing from the
# release list for a while.
rehearsal_create() {
  [ -n "${EXPECTED_SHA:-}" ] || fail "EXPECTED_SHA is not set"
  id=$(release_id "$1")
  if [ -z "$id" ]; then
    id=$(gh api -X POST "repos/$REPO/releases" -f tag_name="$1" -f target_commitish="$EXPECTED_SHA" \
      -f name="$1" -f body="Rehearsal; deleted at the end of this run." -F draft=true -F prerelease=true \
      -f make_latest=false --jq .id)
  fi
  [ -n "$id" ] || fail "no release $1 after creating it"
  echo "$id"
}

wait_for_absence() {
  tries=0
  while [ "$tries" -lt 10 ]; do
    response=$(gh api --include "repos/$REPO/$1" 2>&1) && status=0 || status=$?
    if [ "$status" -ne 0 ] && printf '%s\n' "$response" | grep -Eq 'HTTP(/[^ ]+)? 404([[:space:]]|$)'; then return 0; fi
    tries=$((tries + 1))
    [ "$tries" -eq 10 ] || sleep 1
  done
  return 1
}

# Delete the release before its tag; require confirmed absence for both.
rehearsal_delete() {
  if [ -n "${2:-}" ]; then
    gh api -X DELETE "repos/$REPO/releases/$2" > /dev/null 2>&1 || true
    wait_for_absence "releases/$2" || fail "release $2 still exists or deletion could not be confirmed"
  else
    gh release delete "$1" --repo "$REPO" --yes > /dev/null 2>&1 || true
  fi
  wait_for_absence "releases/tags/$1" || fail "release $1 still exists or deletion could not be confirmed"
  gh api -X DELETE "repos/$REPO/git/refs/tags/$1" > /dev/null 2>&1 || true
  wait_for_absence "git/ref/tags/$1" || fail "tag $1 still exists or deletion could not be confirmed"
  echo "publish: $1 and its release are gone"
}

cmd=${1:-}
[ $# -eq 0 ] || shift
case $cmd in rehearsal-*) case ${1:-} in rehearsal-*) ;; *) fail "$cmd: '${1:-}' is not a rehearsal tag" ;; esac ;; esac
case $cmd in upload | attested | verify | rehearsal-*) REPO=${GITHUB_REPOSITORY:?publish: GITHUB_REPOSITORY is not set} ;; esac
case $cmd in attested | verify) SOURCE_REF=${SOURCE_REF:?publish: SOURCE_REF is not set} ;; esac
case "$cmd $#" in
  "prepare 1") prepare "$1" ;;
  "upload 3") upload "$1" "$2" "$3" ;;
  "attested 1") attested "$1" ;;
  "verify 2") verify "$1" "$2" ;;
  "rehearsal-create 1") rehearsal_create "$1" ;;
  "rehearsal-delete 1" | "rehearsal-delete 2") rehearsal_delete "$1" "${2:-}" ;;
  *) fail "usage: publish.sh prepare DIR | upload TAG RELEASE_ID DIR | attested DIR | verify TAG DIR | rehearsal-create TAG | rehearsal-delete TAG [RELEASE_ID]" ;;
esac
