#!/bin/sh
set -eu

proof_false() {
  printf 'main-ci-proof: %s\n' "$1" >&2
  printf 'false\n'
  exit 0
}

proof_error() {
  printf 'main-ci-proof: %s\n' "$1" >&2
  exit 2
}

is_sha() {
  case "${1-}" in
    *[!0123456789abcdef]* | '') return 1 ;;
  esac
  [ "${#1}" -eq 40 ] && [ "$1" != 0000000000000000000000000000000000000000 ]
}

is_uint() {
  case "${1-}" in
    '' | *[!0123456789]*) return 1 ;;
  esac
  [ "${#1}" -le 12 ] && [ "$1" -gt 0 ]
}

is_repo() {
  case "${1-}" in
    */*) owner=${1%%/*}; name=${1#*/} ;;
    *) return 1 ;;
  esac
  case "$owner$name" in *[!A-Za-z0-9_.-]* | '') return 1 ;; esac
  case "$name" in */* | '') return 1 ;; esac
  [ -n "$owner" ]
}

receipt() {
  output=${1-}
  [ -n "$output" ] || proof_error usage
  repo=${GITHUB_REPOSITORY-}
  number=${PR_NUMBER-}
  run_id=${GITHUB_RUN_ID-}
  attempt=${GITHUB_RUN_ATTEMPT-}
  [ "${GITHUB_EVENT_NAME-}" = pull_request ] || proof_error receipt_event
  is_repo "$repo" || proof_error receipt_repository
  is_uint "$number" && is_uint "$run_id" && is_uint "$attempt" || proof_error receipt_run_identity
  [ "${GITHUB_REF-}" = "refs/pull/$number/merge" ] || proof_error receipt_ref
  [ "${CALL_REF-}" = "" ] || proof_error receipt_called
  [ "${CI_HEAVY-}" = true ] && [ "${CI_REQUIRED_RESULT-}" = success ] || proof_error receipt_route
  [ "${CI_RELEASE_INPUTS-}" = true ] || [ "${CI_RELEASE_INPUTS-}" = false ] || proof_error receipt_route
  [ "${PR_HEAD_REPO-}" = "$repo" ] && [ "${PR_BASE_REPO-}" = "$repo" ] || proof_error receipt_repository
  [ "${PR_BASE_REF-}" = main ] || proof_error receipt_base
  is_sha "${PR_HEAD_SHA-}" && is_sha "${PR_BASE_SHA-}" || proof_error receipt_pr_identity
  [ "${GITHUB_WORKFLOW-}" = CI ] || proof_error receipt_workflow
  [ "${GITHUB_WORKFLOW_PATH-}" = .github/workflows/ci.yml ] || proof_error receipt_workflow
  [ "${GITHUB_WORKFLOW_REF-}" = "$repo/.github/workflows/ci.yml@refs/pull/$number/merge" ] || proof_error receipt_workflow
  is_sha "${GITHUB_WORKFLOW_SHA-}" || proof_error receipt_workflow
  workspace=${GITHUB_WORKSPACE:-.}
  checkout=$(git -C "$workspace" rev-parse --verify HEAD 2>/dev/null) || proof_error receipt_checkout
  tree=$(git -C "$workspace" rev-parse --verify 'HEAD^{tree}' 2>/dev/null) || proof_error receipt_checkout
  is_sha "$checkout" && is_sha "$tree" || proof_error receipt_checkout
  [ -z "${GITHUB_SHA-}" ] || [ "$checkout" = "$GITHUB_SHA" ] || proof_error receipt_checkout
  umask 077
  mkdir -p "${output%/*}"
  jq -cn \
    --arg repository "$repo" --arg workflow_name "$GITHUB_WORKFLOW" \
    --arg workflow_path "$GITHUB_WORKFLOW_PATH" --arg workflow_ref "$GITHUB_WORKFLOW_REF" \
    --arg workflow_sha "$GITHUB_WORKFLOW_SHA" --arg checkout_commit "$checkout" \
    --arg checkout_tree "$tree" --arg head_repo "$PR_HEAD_REPO" --arg head_ref "$PR_HEAD_REF" \
    --arg head_sha "$PR_HEAD_SHA" --arg base_repo "$PR_BASE_REPO" --arg base_ref "$PR_BASE_REF" \
    --arg base_sha "$PR_BASE_SHA" --arg run_id "$run_id" --arg attempt "$attempt" \
    --arg number "$number" --arg release_inputs "$CI_RELEASE_INPUTS" \
    '{schema_version:1,repository:$repository,workflow:{name:$workflow_name,path:$workflow_path,ref:$workflow_ref,sha:$workflow_sha},run:{id:($run_id|tonumber),attempt:($attempt|tonumber)},pr:{number:($number|tonumber),head:{repository:$head_repo,ref:$head_ref,sha:$head_sha},base:{repository:$base_repo,ref:$base_ref,sha:$base_sha}},checkout:{commit:$checkout_commit,tree:$checkout_tree},heavy:true,release_inputs:($release_inputs=="true"),ci_required:"success"}' > "$output" || proof_error receipt_write
}

api_json() {
  endpoint=$1
  gh api "$endpoint" 2>/dev/null
}

api_pages() {
  endpoint=$1
  gh api --paginate --slurp "$endpoint" 2>/dev/null
}

required_jobs() {
  release_inputs=$1
  expected='["changes","hygiene","title","gpu-reference","openbios","build (linux-x64)","build (linux-arm64)","build (macos-arm64)","build (macos-x64)","build (windows-x64)","build (windows-arm64)","asan","nofp","be32 (broad)","be32 (media)","wasm32","hash-equality","perf","rehearsal","cleanup","CI required","PR tested checkout receipt"]'
  printf '%s\n' "$expected" | jq -c .
}

check_jobs() {
  jobs=$1
  expected=$2
  release_inputs=$3
  printf '%s\n' "$jobs" | jq -e --argjson expected "$expected" --arg release_inputs "$release_inputs" '
    type == "array" and
    ([.[].name] | length == (unique | length)) and
    ([.[].name] | sort) == ($expected | sort) and
    all(.[]; .status == "completed" and
      (((.name == "rehearsal" or .name == "cleanup") and $release_inputs == "false"
        and .conclusion == "skipped") or .conclusion == "success"))
  ' >/dev/null 2>&1
}

check() {
  pushed=${1-}
  repo=${GITHUB_REPOSITORY-}
  if [ "${GITHUB_EVENT_NAME-}" != push ] || [ "${GITHUB_REF-}" != refs/heads/main ] ||
    [ -n "${CALL_REF-}" ] || [ -n "${MANUAL_OVERRIDE-}" ] || ! is_repo "$repo" || ! is_sha "$pushed" ||
    [ -z "${GH_TOKEN-}" ]; then
    proof_false route_ineligible
  fi

  if ! push_commit=$(api_json "repos/$repo/git/commits/$pushed"); then proof_false push_commit_unavailable; fi
  if ! printf '%s\n' "$push_commit" | jq -e --arg sha "$pushed" '
    type == "object" and .sha == $sha and (.tree.sha | type == "string" and test("^[0-9a-f]{40}$"))
  ' >/dev/null 2>&1; then proof_false push_commit_malformed; fi
  push_tree=$(printf '%s\n' "$push_commit" | jq -r '.tree.sha')

  if ! associated=$(api_pages "repos/$repo/commits/$pushed/pulls?per_page=100"); then proof_false pr_association_unavailable; fi
  if ! printf '%s\n' "$associated" | jq -e '
    type == "array" and length > 0 and length <= 100 and all(.[]; type == "array") and
    ([.[][]] | length > 0 and length < 100)
  ' >/dev/null 2>&1; then proof_false pr_association_incomplete; fi
  association=$(printf '%s\n' "$associated" | jq -c '[.[][]]')
  pr_count=$(printf '%s\n' "$association" | jq --arg sha "$pushed" '[.[] | select(.merge_commit_sha == $sha)] | length' 2>/dev/null || true)
  [ -n "$pr_count" ] || proof_false pr_association_malformed
  if [ "$pr_count" -ne 1 ]; then proof_false pr_ambiguous; fi
  pr_number=$(printf '%s\n' "$association" | jq -er --arg sha "$pushed" '[.[] | select(.merge_commit_sha == $sha)][0].number | select(type=="number" and .>0)') || proof_false pr_identity

  if ! pr=$(api_json "repos/$repo/pulls/$pr_number"); then proof_false pr_unavailable; fi
  if ! printf '%s\n' "$pr" | jq -e --argjson number "$pr_number" --arg repo "$repo" --arg sha "$pushed" '
    .number == $number and .state == "closed" and (.merged_at | type == "string" and length > 0) and
    .merge_commit_sha == $sha and .base.ref == "main" and .base.repo.full_name == $repo and
    .head.repo.full_name == $repo and (.head.sha | type == "string" and test("^[0-9a-f]{40}$")) and
    (.base.sha | type == "string" and test("^[0-9a-f]{40}$"))
  ' >/dev/null 2>&1; then proof_false pr_not_merged_main; fi
  pr_head=$(printf '%s\n' "$pr" | jq -r '.head.sha')
  pr_head_ref=$(printf '%s\n' "$pr" | jq -r '.head.ref')

  if ! workflow=$(api_json "repos/$repo/actions/workflows/ci.yml"); then proof_false workflow_unavailable; fi
  if ! printf '%s\n' "$workflow" | jq -e '
    .id | type == "number" and . > 0
  ' >/dev/null 2>&1; then proof_false workflow_malformed; fi
  if ! printf '%s\n' "$workflow" | jq -e '
    .path == ".github/workflows/ci.yml" and .name == "CI"
  ' >/dev/null 2>&1; then proof_false workflow_identity; fi
  workflow_id=$(printf '%s\n' "$workflow" | jq -r '.id')
  if ! runs=$(api_pages "repos/$repo/actions/workflows/ci.yml/runs?event=pull_request&per_page=100"); then proof_false runs_unavailable; fi
  if ! printf '%s\n' "$runs" | jq -e '
    type == "array" and length > 0 and all(.[]; type == "object" and (.total_count|type=="number") and (.workflow_runs|type=="array")) and
    (.[0].total_count as $total | $total > 0 and $total <= 1000 and all(.[];.total_count==$total) and ([.[].workflow_runs[]]|length)==$total)
  ' >/dev/null 2>&1; then proof_false runs_incomplete; fi
  candidates=$(printf '%s\n' "$runs" | jq -c --argjson workflow_id "$workflow_id" --argjson number "$pr_number" --arg repo "$repo" --arg head "$pr_head" --arg href "$pr_head_ref" '
    [.[] | .workflow_runs[] | select(.event == "pull_request" and .workflow_id == $workflow_id and
      any(.pull_requests[]?; .number == $number and .head.sha == $head and .head.ref == $href and
        .head.repo.full_name == $repo and .base.ref == "main" and .base.repo.full_name == $repo)) | .id] | unique
  ')
  candidate_count=$(printf '%s\n' "$candidates" | jq 'length')
  if [ "$candidate_count" -ne 1 ]; then proof_false run_ambiguous; fi
  run_id=$(printf '%s\n' "$candidates" | jq -er '.[0] | select(type=="number" and .>0)') || proof_false run_identity

  if ! run=$(api_json "repos/$repo/actions/runs/$run_id"); then proof_false run_unavailable; fi
  if ! printf '%s\n' "$run" | jq -e --argjson id "$run_id" --argjson workflow_id "$workflow_id" --arg repo "$repo" --argjson number "$pr_number" '
    .id == $id and .workflow_id == $workflow_id and .event == "pull_request" and .name == "CI" and
    (.path | startswith(".github/workflows/ci.yml@")) and .repository.full_name == $repo and
    .head_repository.full_name == $repo and any(.pull_requests[]?; .number == $number) and
    .status == "completed" and .conclusion == "success" and (.run_attempt|type=="number" and .>0)
  ' >/dev/null 2>&1; then proof_false run_not_successful; fi
  attempt=$(printf '%s\n' "$run" | jq -r '.run_attempt')
  run_head=$(printf '%s\n' "$run" | jq -r '.head_sha')
  run_repo_id=$(printf '%s\n' "$run" | jq -r '.repository.id')
  run_repository_id=$(printf '%s\n' "$run" | jq -r '.head_repository.id')
  is_sha "$run_head" && is_uint "$run_repo_id" && [ "$run_repo_id" = "$run_repository_id" ] || proof_false run_repository

  if ! attempt_data=$(api_json "repos/$repo/actions/runs/$run_id/attempts/$attempt"); then proof_false attempt_unavailable; fi
  if ! printf '%s\n' "$attempt_data" | jq -e --argjson id "$run_id" --argjson attempt "$attempt" '
    .id == $id and .run_attempt == $attempt and .status == "completed" and .conclusion == "success" and
    (.run_started_at | type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z$"))
  ' >/dev/null 2>&1; then proof_false attempt_not_successful; fi
  attempt_started=$(printf '%s\n' "$attempt_data" | jq -r '.run_started_at')

  if ! jobs_pages=$(api_pages "repos/$repo/actions/runs/$run_id/attempts/$attempt/jobs?per_page=100"); then proof_false jobs_unavailable; fi
  if ! printf '%s\n' "$jobs_pages" | jq -e '
    type == "array" and length > 0 and all(.[]; type == "object" and (.total_count|type=="number") and (.jobs|type=="array")) and
    (.[0].total_count as $total | $total > 0 and $total <= 100 and all(.[];.total_count==$total) and ([.[].jobs[]]|length)==$total)
  ' >/dev/null 2>&1; then proof_false jobs_incomplete; fi
  jobs=$(printf '%s\n' "$jobs_pages" | jq -c '[.[].jobs[]]')

  artifact_name="schwaystation-main-tree-$run_id-$attempt"
  if ! artifacts_pages=$(api_pages "repos/$repo/actions/runs/$run_id/artifacts?per_page=100"); then proof_false artifacts_unavailable; fi
  if ! printf '%s\n' "$artifacts_pages" | jq -e '
    type == "array" and length > 0 and all(.[]; type=="object" and (.total_count|type=="number") and (.artifacts|type=="array")) and
    (.[0].total_count as $total | $total <= 1000 and all(.[];.total_count==$total) and ([.[].artifacts[]]|length)==$total)
  ' >/dev/null 2>&1; then proof_false artifacts_incomplete; fi
  artifacts=$(printf '%s\n' "$artifacts_pages" | jq -c '[.[].artifacts[]]')
  artifact_count=$(printf '%s\n' "$artifacts" | jq --arg name "$artifact_name" '[.[] | select(.name==$name)] | length')
  if [ "$artifact_count" -ne 1 ]; then proof_false artifact_missing_or_duplicate; fi
  artifact=$(printf '%s\n' "$artifacts" | jq -c --arg name "$artifact_name" '[.[]|select(.name==$name)][0]')
  if ! printf '%s\n' "$artifact" | jq -e --argjson id "$run_id" --argjson repo_id "$run_repo_id" --arg head "$run_head" --arg started "$attempt_started" '
    .expired == false and (.id|type=="number" and .>0) and (.size_in_bytes|type=="number" and .>0 and .<=8192) and
    (.digest|type=="string" and test("^sha256:[0-9a-f]{64}$")) and
    .workflow_run.id == $id and .workflow_run.repository_id == $repo_id and .workflow_run.head_repository_id == $repo_id and
    .workflow_run.head_sha == $head and (.created_at|type=="string" and . > $started)
  ' >/dev/null 2>&1; then proof_false artifact_identity; fi
  artifact_id=$(printf '%s\n' "$artifact" | jq -r '.id')

  temp=${TMPDIR:-/tmp}/schwaystation-main-proof.$run_id.$attempt.$$
  if ! mkdir "$temp" 2>/dev/null; then proof_false temp_unavailable; fi
  trap 'rm -rf "$temp"' EXIT HUP INT TERM
  if ! gh api "repos/$repo/actions/artifacts/$artifact_id/zip" > "$temp/receipt.zip" 2>/dev/null; then proof_false artifact_download; fi
  downloaded_digest=$(cmake -E sha256sum "$temp/receipt.zip" 2>/dev/null | cut -c1-64) || proof_false artifact_digest
  expected_digest=$(printf '%s\n' "$artifact" | jq -r '.digest' | cut -c8-)
  [ "$downloaded_digest" = "$expected_digest" ] || proof_false artifact_digest
  entries=$(cmake -E tar tf "$temp/receipt.zip" 2>/dev/null) || proof_false artifact_archive
  [ "$entries" = receipt.json ] || proof_false artifact_archive
  if ! cmake -E chdir "$temp" cmake -E tar xf "$temp/receipt.zip" >/dev/null 2>&1; then proof_false artifact_archive
  fi
  [ -f "$temp/receipt.json" ] && [ ! -L "$temp/receipt.json" ] || proof_false receipt_missing
  receipt_size=$(wc -c < "$temp/receipt.json" | tr -d '[:space:]')
  case "$receipt_size" in '' | *[!0123456789]*) proof_false receipt_size ;; esac
  [ "$receipt_size" -gt 0 ] && [ "$receipt_size" -le 4096 ] || proof_false receipt_size
  proof=$(cat "$temp/receipt.json")
  if ! printf '%s\n' "$proof" | jq -e --arg repo "$repo" --argjson id "$run_id" --argjson attempt "$attempt" --argjson number "$pr_number" --arg head "$pr_head" --arg href "$pr_head_ref" --arg workflow_ref "$repo/.github/workflows/ci.yml@refs/pull/$pr_number/merge" '
    type=="object" and
    ([keys[]] | sort) == (["schema_version","repository","workflow","run","pr","checkout","heavy","release_inputs","ci_required"] | sort) and
    .schema_version==1 and .repository==$repo and .heavy==true and .ci_required=="success" and
    .workflow.name=="CI" and .workflow.path==".github/workflows/ci.yml" and .workflow.ref==$workflow_ref and
    (.workflow.sha|type=="string" and test("^[0-9a-f]{40}$")) and
    .run.id==$id and .run.attempt==$attempt and .pr.number==$number and
    .pr.head.repository==$repo and .pr.head.ref==$href and .pr.head.sha==$head and
    .pr.base.repository==$repo and .pr.base.ref=="main" and
    (.pr.base.sha|type=="string" and test("^[0-9a-f]{40}$")) and
    (.checkout.commit|type=="string" and test("^[0-9a-f]{40}$")) and
    (.checkout.tree|type=="string" and test("^[0-9a-f]{40}$")) and
    (.release_inputs|type=="boolean")
  ' >/dev/null 2>&1; then proof_false receipt_identity; fi
  base_sha=$(printf '%s\n' "$proof" | jq -r '.pr.base.sha')
  if ! printf '%s\n' "$run" | jq -e --argjson number "$pr_number" --arg repo "$repo" --arg head "$pr_head" --arg href "$pr_head_ref" --arg base "$base_sha" '
    any(.pull_requests[]?; .number==$number and .head.repo.full_name==$repo and .head.ref==$href and
      .head.sha==$head and .base.repo.full_name==$repo and .base.ref=="main" and .base.sha==$base)
  ' >/dev/null 2>&1; then proof_false run_pr_identity; fi
  release_inputs=$(printf '%s\n' "$proof" | jq -r '.release_inputs')
  expected=$(required_jobs "$release_inputs")
  if ! check_jobs "$jobs" "$expected" "$release_inputs"; then proof_false required_jobs; fi

  checkout_commit=$(printf '%s\n' "$proof" | jq -r '.checkout.commit')
  checkout_tree=$(printf '%s\n' "$proof" | jq -r '.checkout.tree')
  base_sha=$(printf '%s\n' "$proof" | jq -r '.pr.base.sha')
  if ! checkout_data=$(api_json "repos/$repo/git/commits/$checkout_commit"); then proof_false checkout_commit_unavailable; fi
  if ! printf '%s\n' "$checkout_data" | jq -e --arg sha "$checkout_commit" --arg tree "$checkout_tree" --arg base "$base_sha" --arg head "$pr_head" '
    .sha==$sha and .tree.sha==$tree and (.parents|type=="array" and length==2) and
    .parents[0].sha==$base and .parents[1].sha==$head
  ' >/dev/null 2>&1; then proof_false checkout_tree_mismatch; fi
  if [ "$checkout_tree" != "$push_tree" ]; then proof_false pushed_tree_mismatch; fi
  printf 'true\n'
}

mode=${1-}
shift || true
case "$mode" in
  receipt) [ "$#" -eq 1 ] || proof_error usage; receipt "$1" ;;
  check) [ "$#" -eq 1 ] || proof_false usage; check "$1" ;;
  *) proof_error usage ;;
esac
