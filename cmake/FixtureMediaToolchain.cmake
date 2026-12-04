# Build and expose the pinned native FFmpeg closure used only by psxavenc.
# The helper runs from a host-native CMake process with an explicit x86_64
# utility target; the emulator's own cross target must not select this tool.

function(schway__fixture_media_cache_identity_matches output source_dir extract_marker archive_sha256 identity_file identity)
  set(cache_matches FALSE)
  if(EXISTS "${extract_marker}" AND EXISTS "${source_dir}/configure"
      AND EXISTS "${source_dir}/LICENSE.md" AND EXISTS "${source_dir}/config.h"
      AND EXISTS "${identity_file}")
    file(READ "${extract_marker}" extracted_sha256)
    string(STRIP "${extracted_sha256}" extracted_sha256)
    file(READ "${identity_file}" prior_identity)
    if(extracted_sha256 STREQUAL archive_sha256 AND prior_identity STREQUAL identity)
      set(cache_matches TRUE)
    endif()
  endif()
  set("${output}" "${cache_matches}" PARENT_SCOPE)
endfunction()

function(schway__fixture_media_log_tail output path)
  if(NOT EXISTS "${path}")
    set("${output}" "" PARENT_SCOPE)
    return()
  endif()
  file(READ "${path}" contents)
  string(LENGTH "${contents}" contents_length)
  if(contents_length GREATER 4096)
    math(EXPR contents_start "${contents_length} - 4096")
    string(SUBSTRING "${contents}" ${contents_start} 4096 contents)
  endif()
  set("${output}" "${contents}" PARENT_SCOPE)
endfunction()

function(schway__fixture_media_remove_msvc_float_fallback output config_contents)
  set(fallback_pattern "-I\\$\\(SRC_PATH\\)/compat/float")
  string(REGEX MATCH "(^|\n)CPPFLAGS=[^\n]*" cppflags_line "${config_contents}")
  if(NOT cppflags_line)
    message(FATAL_ERROR "fixture media: FFmpeg config.mak is missing CPPFLAGS")
  endif()
  string(REGEX MATCH "(^| )${fallback_pattern}( |$)" fallback_match "${cppflags_line}")
  if(NOT fallback_match)
    set(updated_config "${config_contents}")
  else()
    string(REGEX REPLACE "(^| )${fallback_pattern}( |$)" "\\1\\2"
      updated_cppflags_line "${cppflags_line}")
    string(REPLACE "${cppflags_line}" "${updated_cppflags_line}"
      updated_config "${config_contents}")
  endif()
  set("${output}" "${updated_config}" PARENT_SCOPE)
endfunction()

function(schway__fixture_media_preflight_msvc_float_limits compiler build_root)
  set(source_file "${build_root}/msvc-float-limits.c")
  set(object_file "${build_root}/msvc-float-limits.obj")
  set(executable "${build_root}/msvc-float-limits.exe")
  file(WRITE "${source_file}" [=[
#include <float.h>
#include <limits.h>

int main(void)
{
    volatile double observed = DBL_MAX;
    if (CHAR_BIT != 8 || FLT_RADIX != 2 || FLT_MANT_DIG != 24 ||
        DBL_MANT_DIG != 53 || FLT_MAX_EXP != 128 || DBL_MAX_EXP != 1024 ||
        (double)FLT_MAX >= DBL_MAX)
        return 1;
    return observed == DBL_MAX ? 0 : 1;
}
]=])
  execute_process(
    COMMAND "${compiler}" /nologo /TC /fp:strict "/Fo${object_file}" "/Fe${executable}" "${source_file}"
    RESULT_VARIABLE compile_result
    OUTPUT_VARIABLE compile_output
    ERROR_VARIABLE compile_error
    TIMEOUT 30)
  if(NOT "${compile_result}" STREQUAL "0")
    file(REMOVE "${source_file}" "${object_file}" "${executable}")
    message(FATAL_ERROR "fixture media: MSVC system float/limits header preflight failed to compile (${compile_result}): ${compile_output}${compile_error}")
  endif()
  execute_process(
    COMMAND "${executable}"
    RESULT_VARIABLE runtime_result
    OUTPUT_VARIABLE runtime_output
    ERROR_VARIABLE runtime_error
    TIMEOUT 10)
  file(REMOVE "${source_file}" "${object_file}" "${executable}")
  if(NOT "${runtime_result}" STREQUAL "0")
    message(FATAL_ERROR "fixture media: MSVC system float/limits header preflight failed at runtime (${runtime_result}): ${runtime_output}${runtime_error}")
  endif()
endfunction()

function(schway__fixture_media_preflight_clang_x64_sse2 compiler target_triple build_root)
  set(source_file "${build_root}/clang-x64-sse2.c")
  set(object_file "${build_root}/clang-x64-sse2.obj")
  set(executable "${build_root}/clang-x64-sse2.exe")
  file(WRITE "${source_file}" [=[
#if !defined(_M_X64) || !defined(__x86_64__) || !defined(__SSE2__)
#error Clang must target 64-bit x86 with SSE2 enabled
#endif
typedef char schway_x64_pointer_width[(sizeof(void *) == 8) ? 1 : -1];
int main(void) { return 0; }
]=])
  # Link a console executable so CRT architecture and subsystem mismatches
  # fail before FFmpeg's longer host-tool build begins.
  execute_process(
    COMMAND "${compiler}" /nologo /TC "/Fo${object_file}" "/Fe${executable}"
      "/clang:--target=${target_triple}" "${source_file}" /link /SUBSYSTEM:CONSOLE
    RESULT_VARIABLE compile_result
    OUTPUT_VARIABLE compile_output
    ERROR_VARIABLE compile_error
    TIMEOUT 30)
  file(REMOVE "${source_file}" "${object_file}" "${executable}")
  if(NOT "${compile_result}" STREQUAL "0")
    message(FATAL_ERROR "fixture media: Clang x86_64/SSE2 target preflight failed for ${target_triple} (${compile_result}): ${compile_output}${compile_error}")
  endif()
endfunction()

function(schway__fixture_media_dependencies)
  cmake_parse_arguments(ARG "" "BUILD_ROOT;PROJECT_ROOT" "" ${ARGN})
  foreach(var BUILD_ROOT PROJECT_ROOT)
    if(NOT ARG_${var})
      message(FATAL_ERROR "fixture media: ${var} is required")
    endif()
  endforeach()

  file(STRINGS "${ARG_PROJECT_ROOT}/pins.txt" pin_rows
    REGEX "^ffmpeg-fixture-8[.]0[.]3 ")
  list(LENGTH pin_rows pin_count)
  if(NOT pin_count EQUAL 1)
    message(FATAL_ERROR "fixture media: pins.txt needs exactly one FFmpeg 8.0.3 row")
  endif()
  string(REPLACE " " ";" pin_row "${pin_rows}")
  list(GET pin_row 2 archive_url)
  list(GET pin_row 3 archive_sha256)
  if(NOT archive_url STREQUAL "https://ffmpeg.org/releases/ffmpeg-8.0.3.tar.xz")
    message(FATAL_ERROR "fixture media: the FFmpeg URL must name the pinned 8.0.3 release archive")
  endif()
  string(LENGTH "${archive_sha256}" archive_sha256_length)
  if(NOT archive_sha256 MATCHES "^[0-9a-f]+$" OR NOT archive_sha256_length EQUAL 64)
    message(FATAL_ERROR "fixture media: the FFmpeg archive digest is malformed")
  endif()

  set(build_root "${ARG_BUILD_ROOT}")
  set(pin_root "${build_root}/pins")
  set(source_root "${build_root}/source")
  set(source_dir "${source_root}/ffmpeg-8.0.3")
  set(prefix "${build_root}/install")
  set(archive "${pin_root}/ffmpeg-8.0.3.tar.xz")
  set(extract_marker "${source_root}/archive-sha256")
  set(import_library_directory "${prefix}/lib")
  if(WIN32)
    # FFmpeg's MSVC configure defaults SHLIBDIR to bindir, so its DLL import
    # libraries are installed beside the DLLs rather than under lib/.
    set(import_library_directory "${prefix}/bin")
  endif()
  file(MAKE_DIRECTORY "${pin_root}" "${source_root}")

  set(archive_valid FALSE)
  if(EXISTS "${archive}")
    file(SHA256 "${archive}" actual_archive_sha256)
    if(actual_archive_sha256 STREQUAL archive_sha256)
      set(archive_valid TRUE)
    endif()
  endif()
  if(NOT archive_valid)
    find_program(media_curl NAMES curl curl.exe REQUIRED)
    execute_process(
      COMMAND "${media_curl}" --fail --location --silent --show-error
        --connect-timeout 15 --max-time 120 --output "${archive}" "${archive_url}"
      RESULT_VARIABLE download_result
      OUTPUT_VARIABLE download_output
      ERROR_VARIABLE download_error
      TIMEOUT 150)
    if(NOT "${download_result}" STREQUAL "0")
      file(REMOVE "${archive}")
      message(FATAL_ERROR "fixture media: FFmpeg 8.0.3 download failed (${download_result}): ${download_output}${download_error}")
    endif()
    file(SHA256 "${archive}" downloaded_archive_sha256)
    if(NOT downloaded_archive_sha256 STREQUAL archive_sha256)
      file(REMOVE "${archive}")
      message(FATAL_ERROR "fixture media: FFmpeg archive SHA-256 mismatch (expected ${archive_sha256}, got ${downloaded_archive_sha256})")
    endif()
  endif()

  set(common_options
    --disable-gpl
    --disable-nonfree
    --disable-version3
    --disable-autodetect
    --disable-everything
    --disable-network
    --disable-doc
    --disable-debug
    --enable-asm
    --enable-runtime-cpudetect
    --disable-hwaccels
    --enable-shared
    --disable-static
    --enable-avformat
    --enable-avcodec
    --enable-avutil
    --enable-avfilter
    --enable-swresample
    --enable-swscale
    --enable-ffmpeg
    --enable-ffprobe
    --enable-protocol=file
    --enable-demuxer=image2,matroska,wav
    --enable-decoder=bmp,ffv1,pcm_s16le,ppm
    --enable-encoder=bmp
    --enable-filter=scale,select
    --enable-muxer=image2,pcm_s16le)

  set(platform_options)
  set(media_launcher)
  set(media_launcher_args)
  set(media_target_arch x86_64)
  set(media_linux_arm_cross FALSE)
  if(CMAKE_HOST_WIN32)
    if(NOT CMAKE_HOST_SYSTEM_PROCESSOR MATCHES "^(AMD64|amd64|x86_64|ARM64|arm64)$")
      message(FATAL_ERROR "fixture media: unsupported Windows host architecture '${CMAKE_HOST_SYSTEM_PROCESSOR}'")
    endif()
    list(APPEND platform_options --toolchain=msvc --target-os=win64 --disable-x86asm)
    list(APPEND platform_options "--arch=${media_target_arch}")
    if(NOT CMAKE_C_COMPILER)
      message(FATAL_ERROR "fixture media: the host-native CMake project did not identify a C compiler")
    endif()
    get_filename_component(media_compiler_dir "${CMAKE_C_COMPILER}" DIRECTORY)
    get_filename_component(media_compiler_name "${CMAKE_C_COMPILER}" NAME)
    if(NOT media_compiler_name STREQUAL "cl.exe" OR NOT IS_DIRECTORY "${media_compiler_dir}")
      message(FATAL_ERROR "fixture media: the selected MSVC compiler path is invalid: ${CMAKE_C_COMPILER}")
    endif()
    find_program(media_ffmpeg_compiler NAMES clang-cl.exe clang-cl REQUIRED)
    get_filename_component(media_ffmpeg_compiler_dir "${media_ffmpeg_compiler}" DIRECTORY)
    get_filename_component(media_ffmpeg_compiler_name "${media_ffmpeg_compiler}" NAME)
    execute_process(COMMAND "${media_ffmpeg_compiler}" --version
      RESULT_VARIABLE media_ffmpeg_compiler_result
      OUTPUT_VARIABLE media_ffmpeg_compiler_output
      ERROR_VARIABLE media_ffmpeg_compiler_error
      OUTPUT_STRIP_TRAILING_WHITESPACE)
    if(NOT media_ffmpeg_compiler_result EQUAL 0)
      message(FATAL_ERROR "fixture media: Clang MSVC-compatible compiler is unavailable (${media_ffmpeg_compiler_result}): ${media_ffmpeg_compiler_error}")
    endif()
    string(REGEX MATCH "^[^\r\n]+" media_ffmpeg_compiler_version "${media_ffmpeg_compiler_output}")
    if(media_ffmpeg_compiler_version STREQUAL "")
      message(FATAL_ERROR "fixture media: Clang MSVC-compatible compiler did not report its version")
    endif()
    list(APPEND platform_options "--cc=${media_ffmpeg_compiler_name}")
    # Match the Unix no-fast-math/no-contraction policy. /fp:strict disables
    # constant folding of upstream C static initializers and fails with C2099.
    set(media_clang_target_triple "x86_64-pc-windows-msvc")
    schway__fixture_media_preflight_clang_x64_sse2(
      "${media_ffmpeg_compiler}" "${media_clang_target_triple}" "${build_root}")
    set(media_clang_target_flag "/clang:--target=${media_clang_target_triple}")
    set(strict_flags "/fp:precise ${media_clang_target_flag}")
    # The build host is also clang-cl on Windows ARM. FFmpeg otherwise links
    # its host utilities with clang-cl's ARM64 default while vcvarsall has
    # selected x64 CRT libraries for the media tools.
    list(APPEND platform_options
      "--host-cc=${media_ffmpeg_compiler_name}"
      "--host-cflags=${media_clang_target_flag}"
      "--host-ld=${media_ffmpeg_compiler_name}"
      "--host-ldflags=${media_clang_target_flag}")
    find_program(configure_shell NAMES sh.exe bash.exe
      PATHS "C:/msys64/usr/bin" NO_DEFAULT_PATH REQUIRED)
    find_program(media_make NAMES make gmake REQUIRED)
  else()
    if(CMAKE_HOST_APPLE)
      set(target_os darwin)
      set(strict_flags "-fno-fast-math -ffp-contract=off")
    else()
      set(target_os linux)
      set(strict_flags "-fno-fast-math -ffp-contract=off")
    endif()
    string(TOLOWER "${CMAKE_HOST_SYSTEM_PROCESSOR}" host_arch)
    if(host_arch MATCHES "^(amd64|x64|x86_64)$")
      set(host_arch x86_64)
    elseif(host_arch MATCHES "^(arm64|aarch64)$")
      set(host_arch arm64)
    else()
      message(FATAL_ERROR "fixture media: unsupported host architecture '${CMAKE_HOST_SYSTEM_PROCESSOR}'")
    endif()
    list(APPEND platform_options "--target-os=${target_os}" "--arch=${media_target_arch}" --disable-x86asm)
    if(CMAKE_HOST_APPLE AND host_arch STREQUAL "arm64")
      set(media_arch_flags "-arch x86_64")
      string(APPEND strict_flags " ${media_arch_flags}")
      list(APPEND platform_options "--extra-ldflags=${media_arch_flags}")
    elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux" AND host_arch STREQUAL "arm64")
      set(media_linux_arm_cross TRUE)
      set(media_cross_root "/usr/x86_64-linux-gnu")
      if(NOT IS_DIRECTORY "${media_cross_root}")
        message(FATAL_ERROR "fixture media: x86_64 Linux cross root is missing: ${media_cross_root}")
      endif()
      find_program(media_cross_compiler NAMES x86_64-linux-gnu-gcc REQUIRED)
      find_program(media_launcher NAMES qemu-x86_64 REQUIRED)
      set(media_launcher_args "-L;${media_cross_root}")
      list(APPEND platform_options --enable-cross-compile
        "--cross-prefix=x86_64-linux-gnu-" "--cc=${media_cross_compiler}")
    endif()
    find_program(media_make NAMES gmake make REQUIRED)
    set(configure_shell "")
    if(NOT CMAKE_C_COMPILER)
      message(FATAL_ERROR "fixture media: the host-native CMake project did not identify a C compiler")
    endif()
    if(NOT media_linux_arm_cross)
      list(APPEND platform_options "--cc=${CMAKE_C_COMPILER}")
    endif()
  endif()

  set(configure_options ${common_options} ${platform_options}
    "--prefix=${prefix}" "--extra-cflags=${strict_flags}")
  set(identity "archive=${archive_sha256}\nsource-tag=n8.0.3\nsource-commit=8ae0b34901ba60a802f183ee75a250a9fc3e09a5\n")
  string(APPEND identity "install-prefix=${prefix}\n")
  string(APPEND identity "host=${CMAKE_HOST_SYSTEM_NAME}-${CMAKE_HOST_SYSTEM_PROCESSOR}\n")
  string(APPEND identity "compiler=${CMAKE_C_COMPILER}\ncompiler-id=${CMAKE_C_COMPILER_ID}\ncompiler-version=${CMAKE_C_COMPILER_VERSION}\n")
  if(CMAKE_HOST_WIN32)
    string(APPEND identity "msvc-float-limits-preflight=system-headers-v1\n")
    string(APPEND identity "cmake-generator=${CMAKE_GENERATOR}\ncmake-generator-platform=${CMAKE_GENERATOR_PLATFORM}\n")
    string(APPEND identity "ffmpeg-compiler=${media_ffmpeg_compiler}\nffmpeg-compiler-version=${media_ffmpeg_compiler_version}\n")
  endif()
  string(APPEND identity "target-arch=${media_target_arch}\n")
  string(APPEND identity "runtime-launcher=${media_launcher}\nruntime-launcher-args=${media_launcher_args}\n")
  if(DEFINED media_cross_compiler)
    string(APPEND identity "cross-compiler=${media_cross_compiler}\nsysroot=${media_cross_root}\n")
  endif()
  string(APPEND identity "target-flags=${platform_options}\nstrict-flags=${strict_flags}\n")
  string(APPEND identity "configure-options=${common_options}\n")
  set(identity_file "${build_root}/configuration.identity")
  schway__fixture_media_cache_identity_matches(cache_identity_matches
    "${source_dir}" "${extract_marker}" "${archive_sha256}" "${identity_file}" "${identity}")
  set(install_valid FALSE)
  if(cache_identity_matches AND EXISTS "${prefix}/bin/ffmpeg${CMAKE_EXECUTABLE_SUFFIX}"
      AND EXISTS "${prefix}/bin/ffprobe${CMAKE_EXECUTABLE_SUFFIX}")
    set(install_valid TRUE)
    foreach(header IN ITEMS
        libavformat/avformat.h libavcodec/avcodec.h libavutil/avutil.h
        libswresample/swresample.h libswscale/swscale.h)
      if(NOT EXISTS "${prefix}/include/${header}")
        set(install_valid FALSE)
      endif()
    endforeach()
    foreach(library IN ITEMS avformat avcodec avutil swresample swscale)
      if(WIN32)
        file(GLOB import_libraries "${import_library_directory}/${library}*.lib")
        file(GLOB runtime_libraries "${prefix}/bin/${library}*.dll")
        if(NOT import_libraries OR NOT runtime_libraries)
          set(install_valid FALSE)
        endif()
      else()
        find_library(existing_library NAMES "${library}" "lib${library}"
          PATHS "${prefix}/lib" NO_DEFAULT_PATH NO_CMAKE_FIND_ROOT_PATH)
        if(NOT existing_library)
          set(install_valid FALSE)
        endif()
        unset(existing_library CACHE)
        unset(existing_library)
      endif()
    endforeach()
  endif()

  if(NOT install_valid)
    # Object files live in the FFmpeg source tree. Re-extract after any stale
    # configuration identity so objects from a previous architecture cannot
    # be reused in this target build.
    file(REMOVE_RECURSE "${source_root}" "${prefix}" "${build_root}/build")
    file(MAKE_DIRECTORY "${source_root}" "${prefix}" "${build_root}/build")
    file(ARCHIVE_EXTRACT INPUT "${archive}" DESTINATION "${source_root}")
    if(NOT EXISTS "${source_dir}/configure" OR NOT EXISTS "${source_dir}/LICENSE.md")
      message(FATAL_ERROR "fixture media: FFmpeg archive is missing its configure script or license metadata")
    endif()
    file(WRITE "${extract_marker}" "${archive_sha256}\n")
    set(configure_command "${source_dir}/configure")
    if(CMAKE_HOST_WIN32)
      set(configure_command "${configure_shell};${source_dir}/configure")
      set(configure_path_arg "PATH=${media_ffmpeg_compiler_dir};${media_compiler_dir};$ENV{PATH}")
    else()
      set(configure_path_arg "PATH=$ENV{PATH}")
    endif()
    set(configure_environment --unset=CFLAGS --unset=CXXFLAGS --unset=LDFLAGS)
    execute_process(
      COMMAND "${CMAKE_COMMAND}" -E env ${configure_environment}
        "${configure_path_arg}" ${configure_command} ${configure_options}
      WORKING_DIRECTORY "${source_dir}"
      RESULT_VARIABLE configure_result
      OUTPUT_FILE "${build_root}/configure.log"
      ERROR_FILE "${build_root}/configure.err")
    if(NOT configure_result EQUAL 0)
      schway__fixture_media_log_tail(configure_log_tail "${build_root}/configure.log")
      schway__fixture_media_log_tail(configure_error_tail "${build_root}/configure.err")
      schway__fixture_media_log_tail(configure_detail_tail "${source_dir}/ffbuild/config.log")
      message(FATAL_ERROR "fixture media: FFmpeg configure failed (${configure_result})\nconfigure stdout (last 4096 characters):\n${configure_log_tail}\nconfigure stderr (last 4096 characters):\n${configure_error_tail}\nconfigure test details (last 4096 characters):\n${configure_detail_tail}")
    endif()
    file(READ "${source_dir}/config.h" configured_header)
    foreach(required_macro IN ITEMS "#define HAVE_X86ASM 0" "#define HAVE_SSE2_INLINE 1")
      string(FIND "${configured_header}" "${required_macro}" macro_position)
      if(macro_position EQUAL -1)
        message(FATAL_ERROR "fixture media: configured FFmpeg must select the frozen x86 SSE2 transform before build; missing '${required_macro}'")
      endif()
    endforeach()
    if(CMAKE_HOST_WIN32)
      # FFmpeg's floating-limit probe is not a valid MSVC file-scope constant
      # expression, so its fallback header's GCC-only include_next cannot be
      # used. Prove the CRT headers expose the required x86_64 limits first,
      # then remove only that generated fallback include path.
      schway__fixture_media_preflight_msvc_float_limits(
        "${CMAKE_C_COMPILER}" "${build_root}")
      set(config_mak "${source_dir}/ffbuild/config.mak")
      file(READ "${config_mak}" config_contents)
      schway__fixture_media_remove_msvc_float_fallback(
        configured_contents "${config_contents}")
      if(NOT configured_contents STREQUAL config_contents)
        file(WRITE "${config_mak}" "${configured_contents}")
      endif()
    endif()
    set(media_make_command "${media_make}")
    if(CMAKE_HOST_WIN32)
      # This build uses a freshly extracted FFmpeg tree, so it does not need
      # incremental compiler dependency files. FFmpeg's MSVC include scanner
      # emits an AWK recipe whose backslash is lost through the Windows Make
      # command path; disable only those scanner commands, not compilation.
      set(media_make_command "${media_make}" "CCDEP=" "CXXDEP=" "HOSTCCDEP=")
    endif()
    execute_process(
      COMMAND ${media_make_command} -j2
      WORKING_DIRECTORY "${source_dir}"
      RESULT_VARIABLE build_result
      OUTPUT_FILE "${build_root}/build.log"
      ERROR_FILE "${build_root}/build.err")
    if(NOT build_result EQUAL 0)
      schway__fixture_media_log_tail(build_log_tail "${build_root}/build.log")
      schway__fixture_media_log_tail(build_error_tail "${build_root}/build.err")
      message(FATAL_ERROR "fixture media: FFmpeg build failed (${build_result})\nbuild stdout (last 4096 characters):\n${build_log_tail}\nbuild stderr (last 4096 characters):\n${build_error_tail}")
    endif()
    execute_process(
      COMMAND ${media_make_command} install
      WORKING_DIRECTORY "${source_dir}"
      RESULT_VARIABLE install_result
      OUTPUT_FILE "${build_root}/install.log"
      ERROR_FILE "${build_root}/install.err")
    if(NOT install_result EQUAL 0)
      schway__fixture_media_log_tail(install_log_tail "${build_root}/install.log")
      schway__fixture_media_log_tail(install_error_tail "${build_root}/install.err")
      message(FATAL_ERROR "fixture media: FFmpeg install failed (${install_result})\ninstall stdout (last 4096 characters):\n${install_log_tail}\ninstall stderr (last 4096 characters):\n${install_error_tail}")
    endif()

    file(READ "${source_dir}/config.h" config_header)
    file(WRITE "${identity_file}" "${identity}")
  endif()

  if(NOT EXISTS "${source_dir}/config.h")
    message(FATAL_ERROR "fixture media: FFmpeg configuration header is missing")
  endif()
  if(CMAKE_HOST_WIN32)
    set(media_runtime_environment "PATH=${prefix}/bin;$ENV{PATH}")
  elseif(CMAKE_HOST_APPLE)
    set(media_runtime_environment "DYLD_LIBRARY_PATH=${prefix}/lib:$ENV{DYLD_LIBRARY_PATH}")
  else()
    set(media_runtime_environment "LD_LIBRARY_PATH=${prefix}/lib:$ENV{LD_LIBRARY_PATH}")
  endif()
  file(READ "${source_dir}/config.h" config_header)
  foreach(required_macro IN ITEMS
      "#define CONFIG_GPL 0" "#define CONFIG_NONFREE 0" "#define CONFIG_VERSION3 0"
      "#define CONFIG_AVFORMAT 1" "#define CONFIG_AVCODEC 1" "#define CONFIG_AVUTIL 1"
      "#define CONFIG_SWRESAMPLE 1" "#define CONFIG_SWSCALE 1"
      "#define CONFIG_RUNTIME_CPUDETECT 1" "#define HAVE_SSE2_INLINE 1")
    string(FIND "${config_header}" "${required_macro}" macro_position)
    if(macro_position EQUAL -1)
      message(FATAL_ERROR "fixture media: generated FFmpeg configuration is missing '${required_macro}'")
    endif()
  endforeach()
  if(CMAKE_HOST_WIN32)
    string(FIND "${config_header}" "#define HAVE_X86ASM 0" disabled_asm_position)
    if(disabled_asm_position EQUAL -1)
      message(FATAL_ERROR "fixture media: Windows x86_64 FFmpeg requires x86asm disabled")
    endif()
  else()
    string(FIND "${config_header}" "#define HAVE_X86ASM 0" disabled_asm_position)
    if(disabled_asm_position EQUAL -1)
      message(FATAL_ERROR "fixture media: Unix x86_64 FFmpeg requires x86asm disabled")
    endif()
  endif()

  set(version_args -version)
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_runtime_environment}"
    ${media_launcher} ${media_launcher_args}
    "${prefix}/bin/ffmpeg${CMAKE_EXECUTABLE_SUFFIX}" ${version_args}
    RESULT_VARIABLE ffmpeg_result OUTPUT_VARIABLE ffmpeg_version ERROR_VARIABLE ffmpeg_error)
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_runtime_environment}"
    ${media_launcher} ${media_launcher_args}
    "${prefix}/bin/ffprobe${CMAKE_EXECUTABLE_SUFFIX}" ${version_args}
    RESULT_VARIABLE ffprobe_result OUTPUT_VARIABLE ffprobe_version ERROR_VARIABLE ffprobe_error)
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_runtime_environment}"
    ${media_launcher} ${media_launcher_args}
    "${prefix}/bin/ffmpeg${CMAKE_EXECUTABLE_SUFFIX}" -decoders
    RESULT_VARIABLE ffmpeg_decoders_result OUTPUT_VARIABLE ffmpeg_decoders ERROR_VARIABLE ffmpeg_decoders_error)
  string(REGEX MATCH "V[.A-Z]+[ \t]+bmp[ \t]" bmp_decoder_row "${ffmpeg_decoders}")
  if(NOT ffmpeg_result EQUAL 0 OR NOT ffprobe_result EQUAL 0
      OR NOT ffmpeg_decoders_result EQUAL 0 OR bmp_decoder_row STREQUAL ""
      OR NOT ffmpeg_version MATCHES "^ffmpeg version 8[.]0[.]3")
    message(FATAL_ERROR "fixture media: pinned FFmpeg runtime/version/decoder check failed (${ffmpeg_result}, ${ffprobe_result}, ${ffmpeg_decoders_result}): ${ffmpeg_error}${ffprobe_error}${ffmpeg_decoders_error}")
  endif()
  foreach(required_config IN ITEMS
      "--disable-gpl" "--disable-nonfree" "--disable-version3" "--disable-autodetect"
      "--disable-network" "--enable-asm" "--enable-runtime-cpudetect" "--disable-hwaccels"
      "--enable-shared" "--disable-static")
    string(FIND "${ffmpeg_version}" "${required_config}" config_position)
    if(config_position EQUAL -1)
      message(FATAL_ERROR "fixture media: FFmpeg runtime lacks the required option '${required_config}'")
    endif()
  endforeach()

  set(imported_targets)
  foreach(library IN ITEMS avformat avcodec avutil swresample swscale)
    if(WIN32)
      file(GLOB import_libraries "${import_library_directory}/${library}*.lib")
      file(GLOB runtime_libraries "${prefix}/bin/${library}*.dll")
      list(LENGTH import_libraries import_count)
      list(LENGTH runtime_libraries runtime_count)
      if(NOT import_count EQUAL 1 OR NOT runtime_count EQUAL 1)
        set(import_names)
        foreach(candidate_path IN LISTS import_libraries)
          get_filename_component(candidate_name "${candidate_path}" NAME)
          list(APPEND import_names "${candidate_name}")
        endforeach()
        set(runtime_names)
        foreach(candidate_path IN LISTS runtime_libraries)
          get_filename_component(candidate_name "${candidate_path}" NAME)
          list(APPEND runtime_names "${candidate_name}")
        endforeach()
        message(FATAL_ERROR
          "fixture media: expected one ${library} import library and runtime DLL; "
          "found ${import_count} import libraries (${import_names}) and "
          "${runtime_count} runtime DLLs (${runtime_names})")
      endif()
      list(GET import_libraries 0 import_library)
      list(GET runtime_libraries 0 runtime_library)
      set(library_location "${runtime_library}")
      set(library_implib "${import_library}")
    else()
      find_library(found_library NAMES "${library}" "lib${library}"
        PATHS "${prefix}/lib" NO_DEFAULT_PATH NO_CMAKE_FIND_ROOT_PATH)
      if(NOT found_library)
        message(FATAL_ERROR "fixture media: installed ${library} is missing from the pinned prefix")
      endif()
      set(library_location "${found_library}")
      unset(found_library CACHE)
      unset(found_library)
      unset(library_implib)
    endif()
    set(target "FixtureMedia::${library}")
    if(NOT TARGET "${target}")
      add_library("${target}" SHARED IMPORTED GLOBAL)
    endif()
    if(WIN32)
      set_target_properties("${target}" PROPERTIES IMPORTED_LOCATION "${library_location}"
        IMPORTED_IMPLIB "${library_implib}"
        INTERFACE_INCLUDE_DIRECTORIES "${prefix}/include")
    else()
      set_target_properties("${target}" PROPERTIES IMPORTED_LOCATION "${library_location}"
        INTERFACE_INCLUDE_DIRECTORIES "${prefix}/include")
    endif()
    list(APPEND imported_targets "${target}")
  endforeach()
  if(NOT TARGET FixtureMedia::all)
    add_library(FixtureMedia::all INTERFACE IMPORTED GLOBAL)
  endif()
  set_property(TARGET FixtureMedia::all PROPERTY INTERFACE_LINK_LIBRARIES
    "${imported_targets}")
  set_property(TARGET FixtureMedia::all PROPERTY INTERFACE_INCLUDE_DIRECTORIES
    "${prefix}/include")
  if(NOT WIN32)
    set_property(TARGET FixtureMedia::all APPEND PROPERTY INTERFACE_LINK_LIBRARIES m)
  endif()
  set(FIXTURE_MEDIA_RUNTIME_DIR "${prefix}/bin" PARENT_SCOPE)
  set(FIXTURE_MEDIA_LIBRARY_DIR "${import_library_directory}" PARENT_SCOPE)
  set(FIXTURE_MEDIA_VERSION "8.0.3" PARENT_SCOPE)
  set(FIXTURE_MEDIA_CONFIG_IDENTITY "${identity}" PARENT_SCOPE)
endfunction()
