if(NOT DEFINED PROJECT_ROOT OR NOT DEFINED TEST_ROOT)
  message(FATAL_ERROR "fixture media cache test needs PROJECT_ROOT and TEST_ROOT")
endif()

include("${PROJECT_ROOT}/cmake/FixtureMediaToolchain.cmake")
file(REMOVE_RECURSE "${TEST_ROOT}")
set(source_dir "${TEST_ROOT}/source/ffmpeg-8.0.3")
set(extract_marker "${TEST_ROOT}/source/archive-sha256")
set(identity_file "${TEST_ROOT}/configuration.identity")
set(archive_sha256 "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
set(identity "target-arch=x86_64\n")
file(MAKE_DIRECTORY "${source_dir}")
file(WRITE "${source_dir}/configure" "pinned configure script")
file(WRITE "${source_dir}/LICENSE.md" "pinned license")
file(WRITE "${source_dir}/config.h" "configured target")
file(WRITE "${extract_marker}" "${archive_sha256}\n")
file(WRITE "${identity_file}" "${identity}")

schway__fixture_media_cache_identity_matches(cache_matches
  "${source_dir}" "${extract_marker}" "${archive_sha256}" "${identity_file}" "${identity}")
if(NOT cache_matches)
  message(FATAL_ERROR "matching pinned x86_64 source and configuration should reuse the cache")
endif()

file(WRITE "${identity_file}" "target-arch=arm64\n")
schway__fixture_media_cache_identity_matches(cache_matches
  "${source_dir}" "${extract_marker}" "${archive_sha256}" "${identity_file}" "${identity}")
if(cache_matches)
  message(FATAL_ERROR "stale ARM64 configuration must invalidate the source cache")
endif()

file(WRITE "${identity_file}" "${identity}")
file(REMOVE "${source_dir}/config.h")
schway__fixture_media_cache_identity_matches(cache_matches
  "${source_dir}" "${extract_marker}" "${archive_sha256}" "${identity_file}" "${identity}")
if(cache_matches)
  message(FATAL_ERROR "unconfigured FFmpeg source must not reuse the cache")
endif()

file(REMOVE_RECURSE "${TEST_ROOT}")
