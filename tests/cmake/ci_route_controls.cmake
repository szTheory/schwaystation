cmake_minimum_required(VERSION 3.25)
if(CMAKE_HOST_WIN32)
  find_package(Git QUIET)
  if(Git_FOUND)
    get_filename_component(git_bin "${GIT_EXECUTABLE}" DIRECTORY)
    set(git_usr_bin "${git_bin}/../usr/bin" "${git_bin}/../../usr/bin")
  endif()
endif()
find_program(SH sh PATHS ${git_usr_bin} REQUIRED)
file(MAKE_DIRECTORY "${BIN}")
function(route name count paths heavy release nightly_full pbp_only)
  set(mode "${ARGV7}")
  file(CONFIGURE OUTPUT "${BIN}/paths.txt" CONTENT "${paths}" @ONLY NEWLINE_STYLE UNIX)
  execute_process(COMMAND "${SH}" "${ROOT}/scripts/classify-changes.sh" "${count}" "${mode}"
    INPUT_FILE "${BIN}/paths.txt" RESULT_VARIABLE rc OUTPUT_VARIABLE result ERROR_VARIABLE err)
  if(NOT rc STREQUAL "0" OR NOT result MATCHES "(^|\n)heavy=${heavy}(\r?\n|$)" OR
     NOT result MATCHES "(^|\n)release_inputs=${release}(\r?\n|$)" OR
     NOT result MATCHES "(^|\n)nightly_full=${nightly_full}(\r?\n|$)" OR
     NOT result MATCHES "(^|\n)pbp_only=${pbp_only}(\r?\n|$)")
    message(FATAL_ERROR "ci.classify_policy: ${name} outputs unexpected: ${result} (exit ${rc}) ${err}")
  endif()
endfunction()
if(CASE STREQUAL "classify_policy")
# These inputs still classify as light. On a direct main push either a light
# classification or the independent exact-tree proof may skip the matrix; any
# other Main skip is rejected.
route(main-documentation-classifier 4 ".planning/STATE.md\n.planning/ROADMAP.md\ndocs/testing.md\ndocs/maintaining.md\n" false false false false)
route(non-nightly-metadata 3 "docs/maintaining.md\nquality.json\nexamples/sdl2/CMakeLists.txt\n" true false false false)
route(retroarch-test-tooling 3 "tests/retroarch/action.yml\ntests/retroarch/config_controls.cmake\ntests/cmake/ci_route_controls.cmake\n" true false false false)
route(pbp-only 4 "host/disc_pbp.c\nhost/disc_pbp.h\ntests/disc/pbp.c\ntests/fuzz/pbp.c\n" true false false true)
route(source 3 ".planning/STATE.md\nsrc/core.c\ntests/retroarch/action.yml\n" true false true false)
route(release 1 ".github/workflows/release.yml\n" true true true false)
route(empty 1 "" true true true false)
route(oversize 3001 ".planning/STATE.md\n" true true true false)
route(bad-count invalid ".planning/STATE.md\n" true true true false)
route(count-mismatch 2 ".planning/STATE.md\n" false false true false)
route(mixed-pbp-docs 2 "host/disc_pbp.c\ndocs/maintaining.md\n" true false true false)
route(main-release-metadata-classifier 3 ".release-please-manifest.json\nCHANGELOG.md\nversion.txt\n" false false true false release-metadata)
route(release-metadata-partial 2 ".release-please-manifest.json\nCHANGELOG.md\n" true false true false release-metadata)
route(release-metadata-duplicate 3 ".release-please-manifest.json\nCHANGELOG.md\nCHANGELOG.md\n" true false true false release-metadata)
route(release-metadata-extra 4 ".release-please-manifest.json\nCHANGELOG.md\nversion.txt\n.planning/STATE.md\n" true false true false release-metadata)
route(release-metadata-release-input 4 ".release-please-manifest.json\nCHANGELOG.md\nversion.txt\n.github/workflows/release.yml\n" true true true false release-metadata)
foreach(path IN ITEMS
  .github/workflows/nightly.yml CMakePresets.json CMakeLists.txt scripts/classify-changes.sh cmake/CHDFixtures.cmake
  cmake/CDReferences.cmake cmake/DiscFixtures.cmake cmake/MDECReferences.cmake cmake/SPUReferences.cmake
  host/disc_image.c host/disc_image.h pins.txt runner/bench.c runner/bench.h runner/clock.c runner/clock.h
  runner/rss.c runner/rss.h tests/cdrom/reference.c tests/disc/chd.c tests/fixtures/manifest.txt tests/fuzz/chd.c
  tests/mdec/reference.c tests/nightly/inventory.txt tests/nightly/tests.cmake tests/spu/reference.c)
  route("${path}" 1 "${path}\n" true false true false)
endforeach()
route(rename-both-sides 3 "__renamed__\ntests/disc/pbp.c\nhost/disc_pbp.h\n" true false true false)
return()
endif()
if(CASE STREQUAL "required_rollup")
  file(READ "${ROOT}/.github/workflows/ci.yml" rollup_workflow)
  string(FIND "${rollup_workflow}" "# QUALITY_CI_ROLLUP_BEGIN\n" rollup_start)
  string(FIND "${rollup_workflow}" "\n          # QUALITY_CI_ROLLUP_END" rollup_end)
  if(rollup_start EQUAL -1 OR rollup_end LESS rollup_start)
    message(FATAL_ERROR "ci.required_rollup: production expression markers missing")
  endif()
  string(LENGTH "# QUALITY_CI_ROLLUP_BEGIN\n" rollup_marker_length)
  math(EXPR rollup_start "${rollup_start} + ${rollup_marker_length}")
  math(EXPR rollup_length "${rollup_end} - ${rollup_start}")
  string(SUBSTRING "${rollup_workflow}" ${rollup_start} ${rollup_length} rollup_step)
  string(REPLACE "\n          " "\n" rollup_step "${rollup_step}")
  string(SUBSTRING "${rollup_step}" 10 -1 rollup_step)
  file(MAKE_DIRECTORY "${BIN}")
  set(rollup_script "${BIN}/production-rollup.sh")
  file(WRITE "${rollup_script}" "#!/bin/bash\nset -euo pipefail\n${rollup_step}\n")
  set(job_keys changes hygiene title gpu-reference openbios fixture-media compile-preflight warnings build asan nofp be32 wasm32 hash-equality perf rehearsal cleanup)
  set(matrix_keys gpu-reference openbios fixture-media compile-preflight warnings build asan nofp be32 wasm32 hash-equality)
  set(release_keys rehearsal cleanup)
  set(non_pr_skips title perf rehearsal cleanup)
  set(full_needs "{}")
  foreach(job IN LISTS job_keys)
    string(JSON full_needs SET "${full_needs}" "${job}" "{\"result\":\"success\"}")
  endforeach()
  function(check_rollup name needs event heavy called release ref proof want)
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env
      "NEEDS=${needs}" "EVENT=${event}" "HEAVY=${heavy}" "CALLED=${called}"
      "RELEASE_INPUTS=${release}" "REF=${ref}" "DUPLICATE_PROOF=${proof}"
      "bash" "${rollup_script}" RESULT_VARIABLE rc ERROR_VARIABLE err)
    if(want AND NOT rc EQUAL 0)
      message(FATAL_ERROR "ci.required_rollup: ${name} rejected (exit ${rc}) ${err}")
    elseif(NOT want AND rc EQUAL 0)
      message(FATAL_ERROR "ci.required_rollup: ${name} unexpectedly passed")
    endif()
  endfunction()
  function(check_route name event heavy called release proof matrix ref want)
    set(needs "${full_needs}")
    foreach(job IN LISTS job_keys)
      set(result success)
      if(NOT event STREQUAL "pull_request" AND job IN_LIST non_pr_skips)
        set(result skipped)
      elseif(event STREQUAL "pull_request" AND job STREQUAL "perf" AND heavy STREQUAL "false")
        set(result skipped)
      elseif(event STREQUAL "pull_request" AND job IN_LIST release_keys AND release STREQUAL "false")
        set(result skipped)
      elseif(event STREQUAL "pull_request" AND heavy STREQUAL "false" AND job IN_LIST matrix_keys)
        set(result skipped)
      elseif(matrix STREQUAL "skipped" AND job IN_LIST matrix_keys)
        set(result skipped)
      endif()
      string(JSON needs SET "${needs}" "${job}" "{\"result\":\"${result}\"}")
    endforeach()
    check_rollup("${name}" "${needs}" "${event}" "${heavy}" "${called}"
      "${release}" "${ref}" "${proof}" "${want}")
  endfunction()
  check_route(full-pr pull_request true false true false full refs/pull/1/merge true)
  check_route(light-pr-docs pull_request false false false false skipped refs/pull/1/merge true)
  check_route(light-pr-release-metadata pull_request false false false false skipped refs/pull/2/merge true)
  check_route(main-full push true false true false full refs/heads/main true)
  check_route(main-docs-classified-light push false false false false skipped refs/heads/main true)
  check_route(main-release-metadata-classified-light push false false false false skipped refs/heads/main true)
  check_route(main-duplicate-proof push false false false true skipped refs/heads/main true)
  check_route(main-duplicate-source-proof push true false true true skipped refs/heads/main true)
  check_route(dispatch workflow_dispatch true false false false full refs/heads/main true)
  check_route(called-release workflow_call true true true false full refs/heads/main true)
  check_route(pr-release-inputs pull_request true false true false full refs/pull/3/merge true)
  check_route(main-heavy-skipped-without-proof push true false false "" skipped refs/heads/main false)
  check_route(main-called-proof-only push false true false true skipped refs/heads/main false)
  check_route(pr-proof-only pull_request true false true true skipped refs/pull/4/merge false)
  check_route(dispatch-proof-only workflow_dispatch true false false true skipped refs/heads/main false)
  check_route(called-release-proof-only workflow_call true true true true skipped refs/heads/main false)
  check_route(main-wrong-ref-proof push false false false true skipped refs/heads/feature false)
  set(changed "${full_needs}")
  string(JSON changed REMOVE "${changed}" changes)
  check_rollup(missing-changes-key "${changed}" push false false false refs/heads/main false false)
  check_rollup(malformed-needs "[]" push false false false refs/heads/main false false)
  foreach(job IN LISTS job_keys)
    foreach(outcome IN ITEMS failure cancelled skipped missing malformed)
      if(outcome STREQUAL "missing")
        string(JSON changed REMOVE "${full_needs}" "${job}")
      elseif(outcome STREQUAL "malformed")
        string(JSON changed SET "${full_needs}" "${job}" "{\"result\":{\"bad\":true}}")
      else()
        string(JSON changed SET "${full_needs}" "${job}" "{\"result\":\"${outcome}\"}")
      endif()
      check_rollup("${outcome}-${job}" "${changed}" pull_request true false true refs/pull/1/merge false false)
    endforeach()
    string(JSON changed SET "${full_needs}" "${job}" "{\"other\":\"missing-result\"}")
    check_rollup("missing-result-${job}" "${changed}" pull_request true false true refs/pull/1/merge false false)
  endforeach()
  file(REMOVE_RECURSE "${BIN}")
  return()
endif()
if(CASE STREQUAL "main_tree_proof")
find_program(GIT git REQUIRED)
find_program(JQ jq REQUIRED)
if(CMAKE_HOST_WIN32)
  find_package(Git QUIET)
  if(Git_FOUND)
    get_filename_component(git_bin "${GIT_EXECUTABLE}" DIRECTORY)
    set(git_usr_bin "${git_bin}/../usr/bin" "${git_bin}/../../usr/bin")
  endif()
endif()
find_program(SH sh PATHS ${git_usr_bin} REQUIRED)
if(CMAKE_HOST_WIN32)
  set(host_path_separator ";")
else()
  set(host_path_separator ":")
endif()
file(MAKE_DIRECTORY "${BIN}")
get_filename_component(proof_bin "${BIN}" ABSOLUTE)
set(proof_root "${proof_bin}/main-proof")
file(REMOVE_RECURSE "${proof_root}")
file(MAKE_DIRECTORY "${proof_root}/repo" "${proof_root}/bin" "${proof_root}/api" "${proof_root}/artifact" "${proof_root}/tmp")
function(git_capture output)
  execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" ${ARGN}
    OUTPUT_VARIABLE value OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE rc)
  if(NOT rc EQUAL 0 OR value STREQUAL "")
    message(FATAL_ERROR "ci.main_tree_proof: synthetic git command failed")
  endif()
  set("${output}" "${value}" PARENT_SCOPE)
endfunction()
execute_process(COMMAND "${GIT}" init -q "${proof_root}/repo" RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
  message(FATAL_ERROR "ci.main_tree_proof: could not initialize synthetic history")
endif()
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" config user.name Fixture RESULT_VARIABLE rc)
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" config user.email fixture RESULT_VARIABLE rc)
file(WRITE "${proof_root}/repo/state.txt" "base\n")
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" add state.txt RESULT_VARIABLE rc)
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" commit -q -m base RESULT_VARIABLE rc)
git_capture(base_sha rev-parse HEAD)
file(WRITE "${proof_root}/repo/state.txt" "head\n")
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" add state.txt RESULT_VARIABLE rc)
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" commit -q -m head RESULT_VARIABLE rc)
git_capture(head_sha rev-parse HEAD)
git_capture(tree_sha rev-parse HEAD^{tree})
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" -c user.name=Fixture -c user.email=fixture
  commit-tree "${tree_sha}" -p "${base_sha}" -p "${head_sha}" -m synthetic-merge
  OUTPUT_VARIABLE checkout_sha OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
  message(FATAL_ERROR "ci.main_tree_proof: could not create synthetic PR merge checkout")
endif()
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" update-ref refs/heads/checkout "${checkout_sha}" RESULT_VARIABLE rc)
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" checkout -q --detach "${checkout_sha}" RESULT_VARIABLE rc)
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" -c user.name=Fixture -c user.email=fixture
  commit-tree "${tree_sha}" -p "${base_sha}" OUTPUT_VARIABLE push_sha
  OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
  message(FATAL_ERROR "ci.main_tree_proof: could not create synthetic squash commit")
endif()
execute_process(COMMAND "${GIT}" -C "${proof_root}/repo" update-ref refs/heads/main "${push_sha}" RESULT_VARIABLE rc)
file(WRITE "${proof_root}/receipt.json" "")
set(receipt "${proof_root}/receipt.json")
execute_process(COMMAND "${CMAKE_COMMAND}" -E env
  "GITHUB_REPOSITORY=fixture/project" "GITHUB_EVENT_NAME=pull_request" "GITHUB_REF=refs/pull/17/merge"
  "GITHUB_SHA=${checkout_sha}" "GITHUB_WORKSPACE=${proof_root}/repo" "GITHUB_RUN_ID=300" "GITHUB_RUN_ATTEMPT=1"
  "GITHUB_WORKFLOW=CI" "GITHUB_WORKFLOW_PATH=.github/workflows/ci.yml"
  "GITHUB_WORKFLOW_REF=fixture/project/.github/workflows/ci.yml@refs/pull/17/merge"
  "GITHUB_WORKFLOW_SHA=${checkout_sha}" "CALL_REF=" "CI_HEAVY=true" "CI_REQUIRED_RESULT=success"
  "CI_RELEASE_INPUTS=false" "PR_NUMBER=17" "PR_HEAD_REPO=fixture/project" "PR_HEAD_REF=feature"
  "PR_HEAD_SHA=${head_sha}" "PR_BASE_REPO=fixture/project" "PR_BASE_REF=main" "PR_BASE_SHA=${base_sha}"
  "${SH}" "${ROOT}/scripts/main-ci-proof.sh" receipt "${receipt}"
  RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
  message(FATAL_ERROR "ci.main_tree_proof: receipt producer rejected a valid synthetic PR checkout")
endif()

file(WRITE "${proof_root}/api/push-commit.json"
  "{\"sha\":\"${push_sha}\",\"tree\":{\"sha\":\"${tree_sha}\"},\"parents\":[{\"sha\":\"${base_sha}\"}]}")
file(WRITE "${proof_root}/api/checkout-commit.json"
  "{\"sha\":\"${checkout_sha}\",\"tree\":{\"sha\":\"${tree_sha}\"},\"parents\":[{\"sha\":\"${base_sha}\"},{\"sha\":\"${head_sha}\"}]}")
file(WRITE "${proof_root}/api/associated.json" "[[{\"number\":17,\"merge_commit_sha\":\"${push_sha}\"}]]")
file(WRITE "${proof_root}/api/pr.json"
  "{\"number\":17,\"state\":\"closed\",\"merged_at\":\"2026-12-04T00:00:00Z\",\"merge_commit_sha\":\"${push_sha}\",\"head\":{\"repo\":{\"full_name\":\"fixture/project\"},\"ref\":\"feature\",\"sha\":\"${head_sha}\"},\"base\":{\"repo\":{\"full_name\":\"fixture/project\"},\"ref\":\"main\",\"sha\":\"${base_sha}\"}}")
file(WRITE "${proof_root}/api/workflow.json" "{\"id\":100,\"path\":\".github/workflows/ci.yml\",\"name\":\"CI\"}")
file(WRITE "${proof_root}/api/runs.json"
  "[{\"total_count\":1,\"workflow_runs\":[{\"id\":300,\"workflow_id\":100,\"event\":\"pull_request\",\"name\":\"CI\",\"path\":\".github/workflows/ci.yml\",\"repository\":{\"id\":99,\"full_name\":\"fixture/project\"},\"head_repository\":{\"id\":99,\"full_name\":\"fixture/project\"},\"head_sha\":\"${head_sha}\",\"head_branch\":\"feature\",\"pull_requests\":[]}]}]")
file(WRITE "${proof_root}/api/run.json"
  "{\"id\":300,\"workflow_id\":100,\"event\":\"pull_request\",\"name\":\"CI\",\"path\":\".github/workflows/ci.yml\",\"repository\":{\"id\":99,\"full_name\":\"fixture/project\"},\"head_repository\":{\"id\":99,\"full_name\":\"fixture/project\"},\"head_sha\":\"${head_sha}\",\"head_branch\":\"feature\",\"pull_requests\":[],\"status\":\"completed\",\"conclusion\":\"success\",\"run_attempt\":1}")
file(WRITE "${proof_root}/api/attempt.json"
  "{\"id\":300,\"run_attempt\":1,\"status\":\"completed\",\"conclusion\":\"success\",\"run_started_at\":\"2026-12-04T00:00:00Z\"}")

set(job_names changes hygiene title gpu-reference openbios fixture-media compile-preflight warnings "build (linux-x64)" "build (linux-arm64)"
  "build (macos-arm64)" "build (macos-x64)" "build (windows-x64)" "build (windows-arm64)"
  asan "nofp (ubuntu-26.04)" "nofp (ubuntu-26.04-arm)" "be32 (broad)" "be32 (media)" wasm32
  hash-equality perf rehearsal cleanup "CI required" "PR tested checkout receipt")
set(job_json "")
foreach(job IN LISTS job_names)
  set(conclusion success)
  if(job STREQUAL "rehearsal" OR job STREQUAL "cleanup")
    set(conclusion skipped)
  endif()
  if(NOT job_json STREQUAL "")
    string(APPEND job_json ",")
  endif()
  string(APPEND job_json "{\"name\":\"${job}\",\"status\":\"completed\",\"conclusion\":\"${conclusion}\"}")
endforeach()
list(LENGTH job_names job_count)
file(WRITE "${proof_root}/api/jobs.json" "[{\"total_count\":${job_count},\"jobs\":[${job_json}]}]")

file(READ "${receipt}" receipt_json)
function(prepare_artifact case filter)
  if(filter STREQUAL "")
    set(filter .)
  endif()
  execute_process(COMMAND "${JQ}" -c "${filter}" "${receipt}"
    OUTPUT_FILE "${proof_root}/artifact/receipt.json" RESULT_VARIABLE jq_rc)
  if(NOT jq_rc EQUAL 0)
    message(FATAL_ERROR "ci.main_tree_proof: could not prepare receipt control")
  endif()
  set(name schwaystation-main-tree-300-1)
  set(expired false)
  set(created "2026-12-04T00:00:01Z")
  set(size 1024)
  set(total 1)
  if(case STREQUAL "artifact-missing")
    set(name other)
  elseif(case STREQUAL "artifact-expired")
    set(expired true)
  elseif(case STREQUAL "artifact-stale")
    set(created "2026-12-04T00:00:00Z")
  elseif(case STREQUAL "artifact-duplicate")
    set(total 2)
  elseif(case STREQUAL "artifact-digest")
    set(digest_invalid true)
  elseif(case STREQUAL "artifact-oversize")
    set(size 8193)
  elseif(case STREQUAL "receipt-malformed")
    file(WRITE "${proof_root}/artifact/receipt.json" "{")
  elseif(case STREQUAL "receipt-oversize")
    string(REPEAT x 4100 oversized_receipt)
    file(WRITE "${proof_root}/artifact/receipt.json" "${oversized_receipt}")
  elseif(case STREQUAL "archive-extra")
    file(WRITE "${proof_root}/artifact/extra.txt" "unexpected\n")
  endif()
  if(case STREQUAL "archive-extra")
    execute_process(COMMAND "${CMAKE_COMMAND}" -E tar cf "${proof_root}/api/artifact.zip" --format=zip receipt.json extra.txt
      WORKING_DIRECTORY "${proof_root}/artifact" RESULT_VARIABLE zip_rc)
  else()
    execute_process(COMMAND "${CMAKE_COMMAND}" -E tar cf "${proof_root}/api/artifact.zip" --format=zip receipt.json
      WORKING_DIRECTORY "${proof_root}/artifact" RESULT_VARIABLE zip_rc)
  endif()
  if(NOT zip_rc EQUAL 0)
    message(FATAL_ERROR "ci.main_tree_proof: could not make synthetic receipt artifact")
  endif()
  execute_process(COMMAND "${CMAKE_COMMAND}" -E sha256sum "${proof_root}/api/artifact.zip"
    OUTPUT_VARIABLE digest_line OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE hash_rc)
  if(NOT hash_rc EQUAL 0)
    message(FATAL_ERROR "ci.main_tree_proof: could not hash synthetic receipt artifact")
  endif()
  string(SUBSTRING "${digest_line}" 0 64 digest)
  if(digest_invalid)
    set(digest 0000000000000000000000000000000000000000000000000000000000000000)
  endif()
  set(artifact "{\"id\":44,\"name\":\"${name}\",\"expired\":${expired},\"size_in_bytes\":${size},\"digest\":\"sha256:${digest}\",\"created_at\":\"${created}\",\"workflow_run\":{\"id\":300,\"repository_id\":99,\"head_repository_id\":99,\"head_sha\":\"${head_sha}\"}}")
  if(total EQUAL 2)
    file(WRITE "${proof_root}/api/artifacts.json" "[{\"total_count\":2,\"artifacts\":[${artifact},${artifact}]}]")
  else()
    file(WRITE "${proof_root}/api/artifacts.json" "[{\"total_count\":1,\"artifacts\":[${artifact}]}]")
  endif()
endfunction()

file(WRITE "${proof_root}/bin/gh" [=[#!/bin/sh
set -eu
for argument do endpoint=$argument; done
[ "${STUB_CASE-}" = api-error ] && exit 1
case "$endpoint" in
  */commits/*/pulls?*)
    case "${STUB_CASE-}" in
      association-missing) printf '[[]]\n' ;;
      *) cat "$STUB_DIR/associated.json" ;;
    esac ;;
  */git/commits/*)
    if [ -e "$STUB_DIR/push-seen" ]; then cat "$STUB_DIR/checkout-commit.json"
    else : > "$STUB_DIR/push-seen"; cat "$STUB_DIR/push-commit.json"; fi ;;
  */pulls/17) if [ "${STUB_CASE-}" = fork-pr ]; then jq '.head.repo.full_name="fixture/fork"' "$STUB_DIR/pr.json"; else cat "$STUB_DIR/pr.json"; fi ;;
  */actions/workflows/ci.yml/runs?*)
    case "${STUB_CASE-}" in
      run-missing) jq '.[0].total_count=0 | .[0].workflow_runs=[]' "$STUB_DIR/runs.json" ;;
      run-ambiguous) jq '.[0].total_count=2 | .[0].workflow_runs += [.[0].workflow_runs[0] | .id=301]' "$STUB_DIR/runs.json" ;;
      runs-truncated) jq '.[0].total_count=2' "$STUB_DIR/runs.json" ;;
      prs-populated) jq '.[0].workflow_runs[0].pull_requests=[{number:17,head:{sha:.[0].workflow_runs[0].head_sha}}]' "$STUB_DIR/runs.json" ;;
      head-branch-null) jq '.[0].workflow_runs[0].head_branch=null' "$STUB_DIR/runs.json" ;;
      runs-head-mismatch) jq '.[0].workflow_runs[0].head_sha="1111111111111111111111111111111111111111"' "$STUB_DIR/runs.json" ;;
      *) cat "$STUB_DIR/runs.json" ;;
    esac ;;
  */actions/workflows/ci.yml)
    if [ "${STUB_CASE-}" = workflow-identity ]; then jq '.path=".github/workflows/other.yml"' "$STUB_DIR/workflow.json"
    else cat "$STUB_DIR/workflow.json"; fi ;;
  */actions/runs/300/attempts/1/jobs?*)
    case "${STUB_CASE-}" in
      job-failed) jq '.[0].jobs |= map(if .name=="build (linux-x64)" then .conclusion="failure" else . end)' "$STUB_DIR/jobs.json" ;;
      job-cancelled) jq '.[0].jobs |= map(if .name=="build (linux-x64)" then .conclusion="cancelled" else . end)' "$STUB_DIR/jobs.json" ;;
      job-skipped) jq '.[0].jobs |= map(if .name=="nofp (ubuntu-26.04)" then .conclusion="skipped" else . end)' "$STUB_DIR/jobs.json" ;;
      job-missing) jq '.[0].total_count-=1 | .[0].jobs |= map(select(.name!="hygiene"))' "$STUB_DIR/jobs.json" ;;
      nofp-leg-missing) jq '.[0].total_count-=1 | .[0].jobs |= map(select(.name!="nofp (ubuntu-26.04-arm)"))' "$STUB_DIR/jobs.json" ;;
      release-inputs) jq '.[0].jobs |= map(if .name=="rehearsal" or .name=="cleanup" then .conclusion="success" else . end)' "$STUB_DIR/jobs.json" ;;
      jobs-truncated) jq '.[0].total_count += 1' "$STUB_DIR/jobs.json" ;;
      *) cat "$STUB_DIR/jobs.json" ;;
    esac ;;
  */actions/runs/300/attempts/1)
    case "${STUB_CASE-}" in
      attempt-unavailable) exit 1 ;;
      attempt-missing) jq 'del(.run_attempt)' "$STUB_DIR/attempt.json" ;;
      *) cat "$STUB_DIR/attempt.json" ;;
    esac ;;
  */actions/runs/300/artifacts?*) cat "$STUB_DIR/artifacts.json" ;;
  */actions/runs/300)
    case "${STUB_CASE-}" in
      prs-populated) jq '.pull_requests=[{number:17,head:{sha:.head_sha}}]' "$STUB_DIR/run.json" ;;
      head-branch-null) jq '.head_branch=null' "$STUB_DIR/run.json" ;;
      run-head-mismatch) jq '.head_sha="1111111111111111111111111111111111111111"' "$STUB_DIR/run.json" ;;
      *) cat "$STUB_DIR/run.json" ;;
    esac ;;
  */actions/artifacts/44/zip) cat "$STUB_DIR/artifact.zip" ;;
  *) exit 1 ;;
esac
]=])
file(CHMOD "${proof_root}/bin/gh" FILE_PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE GROUP_READ GROUP_EXECUTE WORLD_READ WORLD_EXECUTE)

function(run_check case event ref call_ref manual filter want)
  prepare_artifact("${case}" "${filter}")
  file(REMOVE "${proof_root}/api/push-seen")
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env
    "PATH=${proof_root}/bin${host_path_separator}$ENV{PATH}" "STUB_DIR=${proof_root}/api" "STUB_CASE=${case}" "TMPDIR=${proof_root}/tmp"
    "GITHUB_REPOSITORY=fixture/project" "GITHUB_EVENT_NAME=${event}" "GITHUB_REF=${ref}" "CALL_REF=${call_ref}"
    "MANUAL_OVERRIDE=${manual}" "GH_TOKEN=fixture" "${SH}" "${ROOT}/scripts/main-ci-proof.sh" check "${push_sha}"
    OUTPUT_VARIABLE result ERROR_VARIABLE err RESULT_VARIABLE rc)
  string(STRIP "${result}" result)
  if(NOT rc EQUAL 0 OR NOT result STREQUAL "${want}")
    message(FATAL_ERROR "ci.main_tree_proof: ${case} returned ${result} (exit ${rc}) ${err}")
  endif()
endfunction()

run_check(exact push refs/heads/main "" "" . true)
run_check(exact push refs/heads/main "" "" ".checkout.tree = \"cccccccccccccccccccccccccccccccccccccccc\"" false)
run_check(exact push refs/heads/main "" "" ".checkout.commit = \"${push_sha}\"" false)
run_check(exact push refs/heads/main "" "" ".checkout |= del(.tree)" false)
run_check(exact push refs/heads/main "" "" ".run.id = 301" false)
run_check(exact push refs/heads/main "" "" ".run.attempt = 2" false)
run_check(exact push refs/heads/main "" "" ".workflow.path = \".github/workflows/other.yml\"" false)
run_check(exact push refs/heads/main "" "" ".repository = \"other/project\"" false)
run_check(exact push refs/heads/main "" "" ".pr.number = 18" false)
run_check(exact push refs/heads/main "" "" ".pr.head |= del(.sha)" false)
run_check(fork-pr push refs/heads/main "" "" . false)
run_check(exact push refs/heads/main "" "" ".heavy = false" false)
run_check(artifact-missing push refs/heads/main "" "" . false)
run_check(artifact-expired push refs/heads/main "" "" . false)
run_check(artifact-stale push refs/heads/main "" "" . false)
run_check(artifact-duplicate push refs/heads/main "" "" . false)
run_check(artifact-digest push refs/heads/main "" "" . false)
run_check(artifact-oversize push refs/heads/main "" "" . false)
run_check(receipt-malformed push refs/heads/main "" "" . false)
run_check(receipt-oversize push refs/heads/main "" "" . false)
run_check(archive-extra push refs/heads/main "" "" . false)
run_check(job-failed push refs/heads/main "" "" . false)
run_check(job-cancelled push refs/heads/main "" "" . false)
run_check(job-skipped push refs/heads/main "" "" . false)
run_check(job-missing push refs/heads/main "" "" . false)
run_check(release-inputs push refs/heads/main "" "" ".release_inputs = true" true)
run_check(release-skipped push refs/heads/main "" "" ".release_inputs = true" false)
run_check(jobs-truncated push refs/heads/main "" "" . false)
run_check(runs-truncated push refs/heads/main "" "" . false)
run_check(run-missing push refs/heads/main "" "" . false)
run_check(run-ambiguous push refs/heads/main "" "" . false)
run_check(prs-populated push refs/heads/main "" "" . true)
run_check(head-branch-null push refs/heads/main "" "" . true)
run_check(runs-head-mismatch push refs/heads/main "" "" . false)
run_check(run-head-mismatch push refs/heads/main "" "" . false)
run_check(nofp-leg-missing push refs/heads/main "" "" . false)
run_check(workflow-identity push refs/heads/main "" "" . false)
run_check(attempt-unavailable push refs/heads/main "" "" . false)
run_check(attempt-missing push refs/heads/main "" "" . false)
run_check(association-missing push refs/heads/main "" "" . false)
run_check(exact pull_request refs/pull/17/merge "" "" . false)
run_check(exact push refs/heads/main refs/heads/main "" . false)
run_check(exact push refs/heads/main "" true . false)
run_check(api-error push refs/heads/main "" "" . false)

# Fault prevented: a matrix leg or job added or removed in ci.yml silently makes
# Main proof reuse never fire again (todo 076: the nofp split left one name).
file(READ "${ROOT}/.github/workflows/ci.yml" proof_workflow)
string(FIND "${proof_workflow}" "\njobs:\n" proof_jobs_start)
if(proof_jobs_start EQUAL -1)
  message(FATAL_ERROR "ci.main_tree_proof: ci.yml has no top-level jobs: block")
endif()
string(SUBSTRING "${proof_workflow}" ${proof_jobs_start} -1 proof_jobs)
string(REGEX MATCHALL "\n  [a-z][a-z0-9-]+:\n" proof_job_markers "${proof_jobs}")
file(READ "${ROOT}/scripts/main-ci-proof.sh" proof_script)
string(REGEX MATCH "expected='(\\[[^']*\\])'" proof_expected_match "${proof_script}")
if(NOT proof_expected_match)
  message(FATAL_ERROR "ci.main_tree_proof: main-ci-proof.sh has no expected='[...]' list")
endif()
set(proof_expected "${CMAKE_MATCH_1}")
string(JSON proof_expected_count LENGTH "${proof_expected}")
math(EXPR proof_expected_last "${proof_expected_count} - 1")
set(proof_matched)
foreach(marker IN LISTS proof_job_markers)
  string(STRIP "${marker}" proof_job_key)
  string(REGEX REPLACE ":$" "" proof_job_key "${proof_job_key}")
  string(REGEX MATCH "\n  ${proof_job_key}:\n(    [^\n]*\n|\n)*" proof_job_block "${proof_jobs}")
  if(NOT proof_job_block)
    message(FATAL_ERROR "ci.main_tree_proof: could not read the ${proof_job_key} job block")
  endif()
  if(proof_job_block MATCHES "\n        [a-z_]+: \\[([^]]+)\\]")
    string(REPLACE "," ";" proof_legs "${CMAKE_MATCH_1}")
    list(LENGTH proof_legs proof_leg_count)
  elseif(proof_job_block MATCHES "\n        include:")
    string(REGEX MATCHALL "\n          - " proof_includes "${proof_job_block}")
    list(LENGTH proof_includes proof_leg_count)
  else()
    set(proof_leg_count 1)
  endif()
  if(proof_job_block MATCHES "\n    name: ([^\n]+)")
    set(proof_job_name "${CMAKE_MATCH_1}")
  else()
    set(proof_job_name "")
  endif()
  set(proof_found 0)
  foreach(index RANGE 0 ${proof_expected_last})
    string(JSON entry GET "${proof_expected}" ${index})
    if(NOT proof_job_name STREQUAL "" AND NOT proof_job_name MATCHES "\\$\\{\\{")
      if(entry STREQUAL proof_job_name)
        list(APPEND proof_matched ${index})
        math(EXPR proof_found "${proof_found} + 1")
      endif()
    else()
      string(REGEX REPLACE " .*" "" entry_key "${entry}")
      if(entry_key STREQUAL proof_job_key)
        list(APPEND proof_matched ${index})
        math(EXPR proof_found "${proof_found} + 1")
      endif()
    endif()
  endforeach()
  if(NOT proof_job_name STREQUAL "" AND NOT proof_job_name MATCHES "\\$\\{\\{")
    if(NOT proof_found EQUAL 1)
      message(FATAL_ERROR "ci.main_tree_proof: job '${proof_job_key}' literal name '${proof_job_name}' appears ${proof_found} times in expected, want 1")
    endif()
  elseif(NOT proof_found EQUAL proof_leg_count)
    message(FATAL_ERROR "ci.main_tree_proof: job '${proof_job_key}' produces ${proof_leg_count} display names but expected has ${proof_found}")
  endif()
endforeach()
foreach(index RANGE 0 ${proof_expected_last})
  string(JSON entry GET "${proof_expected}" ${index})
  list(FIND proof_matched ${index} proof_match_index)
  if(proof_match_index EQUAL -1)
    message(FATAL_ERROR "ci.main_tree_proof: expected entry '${entry}' matches no ci.yml job or matrix leg")
  endif()
endforeach()
file(REMOVE_RECURSE "${proof_root}")
endif()
