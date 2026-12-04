if(NOT DEFINED PROJECT_ROOT OR NOT DEFINED TEST_ROOT)
  message(FATAL_ERROR "fixture media cache test needs PROJECT_ROOT and TEST_ROOT")
endif()

include("${PROJECT_ROOT}/cmake/FixtureMediaToolchain.cmake")
set(msvc_config [=[CC=cl.exe
CPPFLAGS= -DKEEP=1 -I$(SRC_PATH)/compat/float -I$(SRC_PATH)/compat/stdbit -I$(SRC_PATH)/compat/float/child
HOSTCPPFLAGS= -I$(SRC_PATH)/compat/float
]=])
schway__fixture_media_remove_msvc_float_fallback(msvc_config_without_fallback "${msvc_config}")
if(msvc_config_without_fallback MATCHES "(^|\n)CPPFLAGS=[^\n]*-I\\$\\(SRC_PATH\\)/compat/float( |$)"
    OR NOT msvc_config_without_fallback MATCHES "(^|\n)CPPFLAGS=[^\n]*-DKEEP=1"
    OR NOT msvc_config_without_fallback MATCHES "(^|\n)CPPFLAGS=[^\n]*compat/stdbit"
    OR NOT msvc_config_without_fallback MATCHES "(^|\n)CPPFLAGS=[^\n]*compat/float/child"
    OR NOT msvc_config_without_fallback MATCHES "(^|\n)HOSTCPPFLAGS=[^\n]*compat/float")
  message(FATAL_ERROR "MSVC fallback removal must remove only the exact CPPFLAGS include: ${msvc_config_without_fallback}")
endif()
set(msvc_config_without_float_fallback [=[CPPFLAGS= -DKEEP=1 -I$(SRC_PATH)/compat/stdbit
]=])
schway__fixture_media_remove_msvc_float_fallback(unchanged_config "${msvc_config_without_float_fallback}")
if(NOT unchanged_config STREQUAL msvc_config_without_float_fallback)
  message(FATAL_ERROR "MSVC fallback removal must preserve config.mak when the fallback is absent")
endif()
file(READ "${PROJECT_ROOT}/cmake/Psxavenc.cmake" psxavenc_script)
file(READ "${PROJECT_ROOT}/cmake/PsxavencMsvc.cmake" psxavenc_msvc)
string(FIND "${psxavenc_script}" "schway__psxavenc_msvc_args_preflight(" msvc_args_preflight)
string(FIND "${psxavenc_script}" "schway__fixture_media_dependencies(" psxavenc_dependencies)
string(REGEX MATCHALL "schway__psxavenc_msvc_args_preflight\\(" msvc_preflight_calls "${psxavenc_script}")
list(LENGTH msvc_preflight_calls msvc_preflight_call_count)
string(FIND "${psxavenc_msvc}" "TIMEOUT " msvc_preflight_timeout)
string(REGEX MATCHALL [=[file\(REMOVE "\$\{object_file\}"\)]=]
  msvc_preflight_cleanup_calls "${psxavenc_msvc}")
list(LENGTH msvc_preflight_cleanup_calls msvc_preflight_cleanup_count)
if(msvc_args_preflight EQUAL -1 OR psxavenc_dependencies EQUAL -1
    OR NOT msvc_args_preflight LESS psxavenc_dependencies)
  message(FATAL_ERROR "MSVC psxavenc compatibility must compile before configuring pinned FFmpeg")
endif()
if(NOT msvc_preflight_call_count EQUAL 2 OR msvc_preflight_timeout EQUAL -1
    OR NOT msvc_preflight_cleanup_count EQUAL 2)
  message(FATAL_ERROR "MSVC psxavenc preflight must cover both builds, be bounded and remove its object")
endif()
string(FIND "${psxavenc_script}" [==[$ENV{ProgramFiles(x86)}]==] invalid_vswhere_environment)
if(NOT invalid_vswhere_environment EQUAL -1)
  message(FATAL_ERROR "Windows Visual Studio discovery must not use an invalid CMake environment variable")
endif()
string(FIND "${psxavenc_script}" "C:/Program Files (x86)/Microsoft Visual Studio/Installer" vswhere_path)
if(vswhere_path EQUAL -1)
  message(FATAL_ERROR "Windows Visual Studio discovery must include the hosted runner's installer path")
endif()
file(READ "${PROJECT_ROOT}/cmake/FixtureMediaToolchain.cmake" fixture_media_toolchain)
file(READ "${PROJECT_ROOT}/cmake/DiscFixtures.cmake" fixture_disc_flow)
file(READ "${PROJECT_ROOT}/tools/build-fixture-media.sh" fixture_media_script)
file(READ "${PROJECT_ROOT}/pins.txt" fixture_pins)
file(READ "${PROJECT_ROOT}/.github/workflows/ci.yml" ci_workflow)
string(FIND "${fixture_media_toolchain}" [=[--toolchain=msvc --target-os=win64 --disable-x86asm]=]
  windows_no_x86asm_route)
string(FIND "${fixture_media_toolchain}" "--disable-inline-asm" disabled_inline_asm_route)
string(FIND "${fixture_media_toolchain}" "#define HAVE_SSE2_INLINE 1" inline_sse2_required_check)
string(FIND "${fixture_media_toolchain}" "#define HAVE_X86ASM 0" windows_disabled_asm_check)
string(FIND "${fixture_disc_flow}" [=["${PROJECT_SOURCE_DIR}/cmake/FixtureMediaToolchain.cmake"]=]
  media_toolchain_rebuild_dependency)
string(FIND "${fixture_disc_flow}" [=["${PROJECT_SOURCE_DIR}/cmake/PsxavencMsvc.cmake"]=]
  msvc_compatibility_rebuild_dependency)
if(windows_no_x86asm_route EQUAL -1 OR NOT disabled_inline_asm_route EQUAL -1
    OR inline_sse2_required_check EQUAL -1 OR windows_disabled_asm_check EQUAL -1
    OR media_toolchain_rebuild_dependency EQUAL -1 OR msvc_compatibility_rebuild_dependency EQUAL -1
    OR fixture_media_toolchain MATCHES "find_program\\(media_x86_assembler"
    OR fixture_media_script MATCHES "nasm-win64|yasm"
    OR fixture_pins MATCHES "nasm-win64")
  message(FATAL_ERROR "fixture media must disable platform-specific assembly and rebuild for toolchain changes")
endif()
string(FIND "${ci_workflow}" [=[name: Build, test, package
        env:
          GH_TOKEN: ${{ github.token }}]=] test_job_token)
if(test_job_token EQUAL -1)
  message(FATAL_ERROR "the Linux fixture-parity CTest needs its job-scoped read-only GitHub token")
endif()
string(FIND "${fixture_media_toolchain}" [=[--cc=${media_ffmpeg_compiler_name}]=] compiler_name_selection)
string(FIND "${fixture_media_toolchain}" [=[set(configure_path_arg "PATH=${media_ffmpeg_compiler_dir};${media_compiler_dir};$ENV{PATH}")]=] configure_path_prepend)
string(FIND "${fixture_media_toolchain}" [=["${configure_path_arg}" ${configure_command}]=] configure_path_use)
string(FIND "${fixture_media_toolchain}" [=[ffmpeg-compiler=${media_ffmpeg_compiler}\nffmpeg-compiler-version=${media_ffmpeg_compiler_version}\n]=] compiler_identity)
string(FIND "${fixture_media_toolchain}" [=[set(media_runtime_environment "PATH=${prefix}/bin;$ENV{PATH}")]=] windows_runtime_path)
string(FIND "${fixture_media_toolchain}" [=[set(media_runtime_environment "LD_LIBRARY_PATH=${prefix}/lib:$ENV{LD_LIBRARY_PATH}")]=] linux_runtime_path)
string(FIND "${fixture_media_toolchain}" [=[set(media_runtime_environment "DYLD_LIBRARY_PATH=${prefix}/lib:$ENV{DYLD_LIBRARY_PATH}")]=] macos_runtime_path)
if(compiler_name_selection EQUAL -1 OR configure_path_prepend EQUAL -1 OR configure_path_use EQUAL -1
    OR compiler_identity EQUAL -1
    OR windows_runtime_path EQUAL -1 OR linux_runtime_path EQUAL -1 OR macos_runtime_path EQUAL -1)
  message(FATAL_ERROR "Windows FFmpeg configure must pass the selected Clang MSVC-compatible compiler by its command name")
endif()
string(FIND "${fixture_media_toolchain}" [=[if(NOT media_compiler_name STREQUAL "cl.exe" OR NOT IS_DIRECTORY "${media_compiler_dir}")]=] nested_msvc_identity)
string(FIND "${fixture_media_toolchain}" [=[find_program(media_ffmpeg_compiler NAMES clang-cl.exe clang-cl REQUIRED)]=]
  ffmpeg_clang_compiler)
string(FIND "${fixture_media_toolchain}" [=[set(media_clang_target_triple "x86_64-pc-windows-msvc")]=]
  ffmpeg_clang_target)
string(FIND "${fixture_media_toolchain}" [=[schway__fixture_media_preflight_clang_x64_sse2(
      "${media_ffmpeg_compiler}" "${media_clang_target_triple}" "${build_root}")]=]
  ffmpeg_clang_target_preflight)
string(FIND "${fixture_media_toolchain}" [=[COMMAND "${compiler}" /nologo /TC "/Fo${object_file}" "/Fe${executable}"]=]
  ffmpeg_clang_target_link_preflight)
string(FIND "${fixture_media_toolchain}" "/link /SUBSYSTEM:CONSOLE"
  ffmpeg_clang_target_link_subsystem)
string(FIND "${fixture_media_toolchain}" [=[#if !defined(_M_X64) || !defined(__x86_64__) || !defined(__SSE2__)]=]
  ffmpeg_clang_target_macros)
string(FIND "${fixture_media_toolchain}" "int main(void) { return 0; }"
  ffmpeg_clang_target_link_entry_point)
string(FIND "${fixture_media_toolchain}" [=["/clang:--target=${target_triple}" "${source_file}"]=]
  ffmpeg_clang_target_compile)
string(FIND "${fixture_media_toolchain}" [=["--host-cflags=${media_clang_target_flag}"]=]
  ffmpeg_host_compile_target)
string(FIND "${fixture_media_toolchain}" [=["--host-ldflags=${media_clang_target_flag}"]=]
  ffmpeg_host_link_target)
string(FIND "${fixture_media_toolchain}" [=[--extra-ldflags=${media_clang_target_flag}]=]
  clang_target_flag_on_msvc_linker)
string(FIND "${fixture_media_toolchain}" [=[set(strict_flags "/fp:precise ${media_clang_target_flag}")]=]
  ffmpeg_clang_target_flag)
string(FIND "${fixture_media_toolchain}" [=[COMMAND "${CMAKE_COMMAND}" -E env ${configure_environment}]=]
  ffmpeg_configure)
string(FIND "${fixture_media_toolchain}" [=["#define HAVE_SSE2_INLINE 1")]=] inline_sse2_configure_preflight)
string(FIND "${fixture_media_toolchain}" [=[COMMAND ${media_make_command} -j2]=] ffmpeg_compile)
if(nested_msvc_identity EQUAL -1 OR ffmpeg_clang_compiler EQUAL -1 OR ffmpeg_clang_target EQUAL -1
    OR ffmpeg_clang_target_preflight EQUAL -1 OR ffmpeg_clang_target_flag EQUAL -1
    OR ffmpeg_clang_target_link_preflight EQUAL -1 OR ffmpeg_clang_target_link_subsystem EQUAL -1
    OR ffmpeg_clang_target_macros EQUAL -1 OR ffmpeg_clang_target_link_entry_point EQUAL -1
    OR ffmpeg_clang_target_compile EQUAL -1
    OR ffmpeg_host_compile_target EQUAL -1 OR ffmpeg_host_link_target EQUAL -1
    OR NOT clang_target_flag_on_msvc_linker EQUAL -1
    OR ffmpeg_configure EQUAL -1
    OR inline_sse2_configure_preflight EQUAL -1 OR ffmpeg_compile EQUAL -1
    OR NOT ffmpeg_clang_target_preflight LESS ffmpeg_configure
    OR NOT inline_sse2_configure_preflight LESS ffmpeg_compile)
  message(FATAL_ERROR "Windows must keep psxavenc on cl.exe and preflight an explicit Clang x86_64/SSE2 target before FFmpeg configure and build")
endif()
string(FIND "${fixture_media_toolchain}" [=[set(import_library_directory "${prefix}/lib")
  if(WIN32)
    # FFmpeg's MSVC configure defaults SHLIBDIR to bindir, so its DLL import
    # libraries are installed beside the DLLs rather than under lib/.
    set(import_library_directory "${prefix}/bin")
  endif()]=] import_library_directory_selection)
string(REGEX MATCHALL [=[file\(GLOB import_libraries "\$\{import_library_directory\}/\$\{library\}\*\.lib"\)]=]
  import_library_globs "${fixture_media_toolchain}")
list(LENGTH import_library_globs import_library_glob_count)
string(FIND "${fixture_media_toolchain}" [=[set(FIXTURE_MEDIA_LIBRARY_DIR "${import_library_directory}" PARENT_SCOPE)]=] imported_library_dir_output)
if(import_library_directory_selection EQUAL -1 OR NOT import_library_glob_count EQUAL 2
    OR imported_library_dir_output EQUAL -1)
  message(FATAL_ERROR "Windows FFmpeg import libraries must be found beside the DLLs and the cache must reuse that install")
endif()
string(FIND "${ci_workflow}" "name: Select x64 MSVC tools for fixture media" x64_msvc_environment)
string(FIND "${ci_workflow}" "vcvarsall.bat`\" arm64_x64 && set" x64_msvc_target)
string(FIND "${ci_workflow}" "name: Build and verify x86_64 fixture media" media_build_step)
string(FIND "${ci_workflow}" "name: Restore native MSVC tools for fixture tests" native_msvc_environment)
string(FIND "${ci_workflow}" "vcvarsall.bat`\" arm64 && set" native_msvc_target)
if(x64_msvc_environment EQUAL -1 OR x64_msvc_target EQUAL -1 OR media_build_step EQUAL -1
    OR native_msvc_environment EQUAL -1 OR native_msvc_target EQUAL -1
    OR NOT x64_msvc_environment LESS media_build_step OR NOT x64_msvc_target LESS media_build_step
    OR NOT media_build_step LESS native_msvc_environment)
  message(FATAL_ERROR "Windows ARM fixture media must build with x64-target libraries and restore native ARM64 tools before tests")
endif()
foreach(diagnostic IN ITEMS configure_detail_tail build_error_tail install_error_tail)
  if(NOT "${fixture_media_toolchain}" MATCHES "${diagnostic}")
    message(FATAL_ERROR "fixture media failures must print bounded ${diagnostic} diagnostics")
  endif()
endforeach()
foreach(make_route IN ITEMS
    [=[find_program(configure_shell NAMES sh.exe bash.exe
      PATHS "C:/msys64/usr/bin" NO_DEFAULT_PATH REQUIRED)]=]
    [=[set(media_make_command "${media_make}" "CCDEP=" "CXXDEP=" "HOSTCCDEP=")]=]
    [=[COMMAND ${media_make_command} -j2]=]
    [=[COMMAND ${media_make_command} install]=])
  string(FIND "${fixture_media_toolchain}" "${make_route}" make_route_position)
  if(make_route_position EQUAL -1)
    message(FATAL_ERROR "Windows FFmpeg clean builds must disable its broken MSVC AWK dependency scan")
  endif()
endforeach()
string(FIND "${fixture_media_toolchain}" "if(CMAKE_HOST_WIN32)\n      # FFmpeg's floating-limit probe" msvc_float_guard)
string(FIND "${fixture_media_toolchain}" "schway__fixture_media_preflight_msvc_float_limits(" msvc_float_preflight)
string(FIND "${fixture_media_toolchain}" "schway__fixture_media_remove_msvc_float_fallback(" msvc_float_fallback)
string(FIND "${fixture_media_toolchain}" [=[COMMAND ${media_make_command} -j2]=] msvc_make_build)
if(msvc_float_guard EQUAL -1 OR msvc_float_preflight EQUAL -1 OR msvc_float_fallback EQUAL -1
    OR msvc_make_build EQUAL -1 OR NOT msvc_float_preflight LESS msvc_float_fallback
    OR NOT msvc_float_fallback LESS msvc_make_build)
  message(FATAL_ERROR "MSVC system-header preflight and exact fallback removal must run before FFmpeg compilation")
endif()
string(FIND "${fixture_media_toolchain}" [=[set(strict_flags "/fp:precise ${media_clang_target_flag}")]=] msvc_fp_precise)
if(msvc_fp_precise EQUAL -1)
  message(FATAL_ERROR "Windows FFmpeg builds must use precise floating-point mode so pinned C tables can constant-fold")
endif()
foreach(required_component IN ITEMS
    --disable-everything --enable-avfilter --enable-protocol=file
    --enable-demuxer=image2,matroska,wav --enable-decoder=bmp,ffv1,pcm_s16le,ppm
    --enable-encoder=bmp --enable-filter=scale,select --enable-muxer=image2,pcm_s16le)
  string(FIND "${fixture_media_toolchain}" "${required_component}" component_position)
  if(component_position EQUAL -1)
    message(FATAL_ERROR "fixture media must enable only the media components used by the generator and capture checks: ${required_component}")
  endif()
endforeach()

set(simulated_path_assignment "PATH=compiler dir;existing one;existing two")
execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${simulated_path_assignment}"
  "${CMAKE_COMMAND}" -E environment RESULT_VARIABLE path_environment_result
  OUTPUT_VARIABLE path_environment_output ERROR_VARIABLE path_environment_error)
if(NOT path_environment_result EQUAL 0
    OR NOT path_environment_output MATCHES "(^|\n)PATH=compiler dir;existing one;existing two(\n|$)")
  message(FATAL_ERROR "Windows PATH must reach cmake -E env as one assignment argument: ${path_environment_output}${path_environment_error}")
endif()

file(READ "${PROJECT_ROOT}/cmake/FixtureMediaLinuxX86_64.cmake" linux_cross_toolchain)
if(linux_cross_toolchain MATCHES "(^|\n)set\\(CMAKE_SYSROOT"
    OR NOT linux_cross_toolchain MATCHES "CMAKE_FIND_ROOT_PATH \"\\$\\{media_x86_64_root\\}\"")
  message(FATAL_ERROR "Linux x86_64 cross configuration must use find-root paths without applying them as a compiler sysroot")
endif()
if(fixture_media_toolchain MATCHES "--sysroot=\\$\\{media_cross_root\\}")
  message(FATAL_ERROR "Linux x86_64 fixture media must use the cross compiler's default sysroot")
endif()
string(FIND "${fixture_media_toolchain}" [=[sysroot=${media_cross_root}\n]=] sysroot_identity)
if(sysroot_identity EQUAL -1)
  message(FATAL_ERROR "Linux ARM media identity must record the sysroot under the key used by its verifier")
endif()

set(log_path "${TEST_ROOT}/configure.log")
file(MAKE_DIRECTORY "${TEST_ROOT}")
file(WRITE "${log_path}" "early diagnostic\n")
string(REPEAT "x" 5000 log_padding)
file(APPEND "${log_path}" "${log_padding}\nfinal diagnostic\n")
schway__fixture_media_log_tail(log_tail "${log_path}")
if(log_tail MATCHES "early diagnostic" OR NOT log_tail MATCHES "final diagnostic")
  message(FATAL_ERROR "fixture media configure diagnostics must report a bounded log tail")
endif()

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
