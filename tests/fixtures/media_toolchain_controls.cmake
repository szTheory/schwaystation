if(NOT DEFINED PROJECT_ROOT OR NOT DEFINED TEST_ROOT)
  message(FATAL_ERROR "fixture media cache test needs PROJECT_ROOT and TEST_ROOT")
endif()

include("${PROJECT_ROOT}/cmake/FixtureMediaToolchain.cmake")
file(READ "${PROJECT_ROOT}/cmake/Psxavenc.cmake" psxavenc_script)
string(FIND "${psxavenc_script}" [==[$ENV{ProgramFiles(x86)}]==] invalid_vswhere_environment)
if(NOT invalid_vswhere_environment EQUAL -1)
  message(FATAL_ERROR "Windows Visual Studio discovery must not use an invalid CMake environment variable")
endif()
string(FIND "${psxavenc_script}" "C:/Program Files (x86)/Microsoft Visual Studio/Installer" vswhere_path)
if(vswhere_path EQUAL -1)
  message(FATAL_ERROR "Windows Visual Studio discovery must include the hosted runner's installer path")
endif()

file(READ "${PROJECT_ROOT}/tools/build-fixture-media.sh" fixture_media_script)
string(FIND "${fixture_media_script}" "libc6-dev-amd64-cross" cross_libc_development)
if(cross_libc_development EQUAL -1)
  message(FATAL_ERROR "Linux ARM x86_64 cross-linking must install its cross libc startup files")
endif()
string(FIND "${fixture_media_script}" "cmake \"-DOUTPUT=$tool_root/bin\"" media_tool_configure)
foreach(runtime_setting IN ITEMS
    "export LD_LIBRARY_PATH="
    "export DYLD_LIBRARY_PATH="
    "export PATH=\"$PWD/$ffmpeg_prefix/bin:$PATH\"")
  string(FIND "${fixture_media_script}" "${runtime_setting}" runtime_path)
  if(runtime_path EQUAL -1 OR runtime_path GREATER media_tool_configure)
    message(FATAL_ERROR "fixture media platform loader path must be set before the FFmpeg runtime check")
  endif()
endforeach()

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
