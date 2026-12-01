# Build and expose the pinned native FFmpeg closure used only by psxavenc.
# The helper is intentionally called from a host-native CMake project: a
# cross-configured emulator build must never cross-compile its media producer.

function(schway__fixture_media_dependencies)
  cmake_parse_arguments(ARG "" "BUILD_ROOT;PROJECT_ROOT" "" ${ARGN})
  foreach(var BUILD_ROOT PROJECT_ROOT)
    if(NOT ARG_${var})
      message(FATAL_ERROR "fixture media: ${var} is required")
    endif()
  endforeach()

  file(STRINGS "${ARG_PROJECT_ROOT}/pins.txt" pin_rows
    REGEX "^ffmpeg-fixture-7[.]1[.]1 ")
  list(LENGTH pin_rows pin_count)
  if(NOT pin_count EQUAL 1)
    message(FATAL_ERROR "fixture media: pins.txt needs exactly one FFmpeg 7.1.1 row")
  endif()
  string(REPLACE " " ";" pin_row "${pin_rows}")
  list(GET pin_row 2 archive_url)
  list(GET pin_row 3 archive_sha256)
  if(NOT archive_url STREQUAL "https://ffmpeg.org/releases/ffmpeg-7.1.1.tar.xz")
    message(FATAL_ERROR "fixture media: the FFmpeg URL must name the pinned 7.1.1 release archive")
  endif()
  string(LENGTH "${archive_sha256}" archive_sha256_length)
  if(NOT archive_sha256 MATCHES "^[0-9a-f]+$" OR NOT archive_sha256_length EQUAL 64)
    message(FATAL_ERROR "fixture media: the FFmpeg archive digest is malformed")
  endif()

  set(build_root "${ARG_BUILD_ROOT}")
  set(pin_root "${build_root}/pins")
  set(source_root "${build_root}/source")
  set(source_dir "${source_root}/ffmpeg-7.1.1")
  set(prefix "${build_root}/install")
  set(archive "${pin_root}/ffmpeg-7.1.1.tar.xz")
  set(extract_marker "${source_root}/archive-sha256")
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
      message(FATAL_ERROR "fixture media: FFmpeg 7.1.1 download failed (${download_result}): ${download_output}${download_error}")
    endif()
    file(SHA256 "${archive}" downloaded_archive_sha256)
    if(NOT downloaded_archive_sha256 STREQUAL archive_sha256)
      file(REMOVE "${archive}")
      message(FATAL_ERROR "fixture media: FFmpeg archive SHA-256 mismatch (expected ${archive_sha256}, got ${downloaded_archive_sha256})")
    endif()
  endif()

  set(source_valid FALSE)
  if(EXISTS "${extract_marker}" AND EXISTS "${source_dir}/configure"
      AND EXISTS "${source_dir}/LICENSE.md")
    file(READ "${extract_marker}" extracted_sha256)
    string(STRIP "${extracted_sha256}" extracted_sha256)
    if(extracted_sha256 STREQUAL archive_sha256)
      set(source_valid TRUE)
    endif()
  endif()
  if(NOT source_valid)
    file(REMOVE_RECURSE "${source_root}" "${prefix}" "${build_root}/build")
    file(MAKE_DIRECTORY "${source_root}")
    file(ARCHIVE_EXTRACT INPUT "${archive}" DESTINATION "${source_root}")
    if(NOT EXISTS "${source_dir}/configure" OR NOT EXISTS "${source_dir}/LICENSE.md")
      message(FATAL_ERROR "fixture media: FFmpeg archive is missing its configure script or license metadata")
    endif()
    file(WRITE "${extract_marker}" "${archive_sha256}\n")
  endif()

  set(common_options
    --disable-gpl
    --disable-nonfree
    --disable-version3
    --disable-autodetect
    --disable-network
    --disable-doc
    --disable-debug
    --disable-asm
    --disable-runtime-cpudetect
    --disable-hwaccels
    --enable-shared
    --disable-static
    --enable-avformat
    --enable-avcodec
    --enable-avutil
    --enable-swresample
    --enable-swscale
    --enable-ffmpeg
    --enable-ffprobe)

  set(platform_options)
  if(CMAKE_HOST_WIN32)
    list(APPEND platform_options --toolchain=msvc)
    if(NOT CMAKE_C_COMPILER)
      message(FATAL_ERROR "fixture media: the host-native CMake project did not identify a C compiler")
    endif()
    list(APPEND platform_options "--cc=${CMAKE_C_COMPILER}")
    set(strict_flags "/fp:strict")
    find_program(configure_shell NAMES sh bash REQUIRED)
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
    if(host_arch MATCHES "^(amd64|x64)$")
      set(host_arch x86_64)
    elseif(host_arch STREQUAL "arm64" AND NOT CMAKE_HOST_APPLE)
      set(host_arch aarch64)
    endif()
    if(host_arch STREQUAL "")
      message(FATAL_ERROR "fixture media: unsupported native host architecture '${CMAKE_HOST_SYSTEM_PROCESSOR}'")
    endif()
    list(APPEND platform_options "--target-os=${target_os}" "--arch=${host_arch}")
    find_program(media_make NAMES gmake make REQUIRED)
    set(configure_shell "")
    if(NOT CMAKE_C_COMPILER)
      message(FATAL_ERROR "fixture media: the host-native CMake project did not identify a C compiler")
    endif()
    list(APPEND platform_options "--cc=${CMAKE_C_COMPILER}")
  endif()

  set(configure_options ${common_options} ${platform_options}
    "--prefix=${prefix}" "--extra-cflags=${strict_flags}")
  set(identity "archive=${archive_sha256}\nsource-tag=n7.1.1\nsource-commit=db69d06eeeab4f46da15030a80d539efb4503ca8\n")
  string(APPEND identity "install-prefix=${prefix}\n")
  string(APPEND identity "host=${CMAKE_HOST_SYSTEM_NAME}-${CMAKE_HOST_SYSTEM_PROCESSOR}\n")
  string(APPEND identity "compiler=${CMAKE_C_COMPILER}\ncompiler-id=${CMAKE_C_COMPILER_ID}\ncompiler-version=${CMAKE_C_COMPILER_VERSION}\n")
  string(APPEND identity "target-flags=${platform_options}\nstrict-flags=${strict_flags}\n")
  string(APPEND identity "configure-options=${common_options}\n")
  set(identity_file "${build_root}/configuration.identity")
  set(install_valid FALSE)
  if(EXISTS "${identity_file}" AND EXISTS "${prefix}/bin/ffmpeg${CMAKE_EXECUTABLE_SUFFIX}"
      AND EXISTS "${prefix}/bin/ffprobe${CMAKE_EXECUTABLE_SUFFIX}")
    file(READ "${identity_file}" prior_identity)
    if(prior_identity STREQUAL identity)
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
          file(GLOB import_libraries "${prefix}/lib/${library}*.lib")
          file(GLOB runtime_libraries "${prefix}/bin/${library}*.dll")
          if(NOT import_libraries OR NOT runtime_libraries)
            set(install_valid FALSE)
          endif()
        else()
          find_library(existing_library NAMES "${library}" "lib${library}"
            PATHS "${prefix}/lib" NO_DEFAULT_PATH)
          if(NOT existing_library)
            set(install_valid FALSE)
          endif()
          unset(existing_library CACHE)
          unset(existing_library)
        endif()
      endforeach()
    endif()
  endif()

  if(NOT install_valid)
    file(REMOVE_RECURSE "${prefix}" "${build_root}/build")
    file(MAKE_DIRECTORY "${prefix}" "${build_root}/build")
    set(configure_command "${source_dir}/configure")
    if(CMAKE_HOST_WIN32)
      set(configure_command "${configure_shell};${source_dir}/configure")
    endif()
    execute_process(
      COMMAND "${CMAKE_COMMAND}" -E env --unset=CFLAGS --unset=CXXFLAGS --unset=LDFLAGS
        ${configure_command} ${configure_options}
      WORKING_DIRECTORY "${source_dir}"
      RESULT_VARIABLE configure_result
      OUTPUT_FILE "${build_root}/configure.log"
      ERROR_FILE "${build_root}/configure.err")
    if(NOT configure_result EQUAL 0)
      message(FATAL_ERROR "fixture media: FFmpeg configure failed (${configure_result}); see ${build_root}/configure.log and configure.err")
    endif()
    execute_process(
      COMMAND "${media_make}" -j2
      WORKING_DIRECTORY "${source_dir}"
      RESULT_VARIABLE build_result
      OUTPUT_FILE "${build_root}/build.log"
      ERROR_FILE "${build_root}/build.err")
    if(NOT build_result EQUAL 0)
      message(FATAL_ERROR "fixture media: FFmpeg build failed (${build_result}); see ${build_root}/build.log and build.err")
    endif()
    execute_process(
      COMMAND "${media_make}" install
      WORKING_DIRECTORY "${source_dir}"
      RESULT_VARIABLE install_result
      OUTPUT_FILE "${build_root}/install.log"
      ERROR_FILE "${build_root}/install.err")
    if(NOT install_result EQUAL 0)
      message(FATAL_ERROR "fixture media: FFmpeg install failed (${install_result}); see ${build_root}/install.log and install.err")
    endif()

    file(READ "${source_dir}/config.h" config_header)
    file(WRITE "${identity_file}" "${identity}")
  endif()

  if(NOT EXISTS "${source_dir}/config.h")
    message(FATAL_ERROR "fixture media: FFmpeg configuration header is missing")
  endif()
  file(READ "${source_dir}/config.h" config_header)
  foreach(required_macro IN ITEMS
      "#define CONFIG_GPL 0" "#define CONFIG_NONFREE 0" "#define CONFIG_VERSION3 0"
      "#define CONFIG_AVFORMAT 1" "#define CONFIG_AVCODEC 1" "#define CONFIG_AVUTIL 1"
      "#define CONFIG_SWRESAMPLE 1" "#define CONFIG_SWSCALE 1")
    string(FIND "${config_header}" "${required_macro}" macro_position)
    if(macro_position EQUAL -1)
      message(FATAL_ERROR "fixture media: generated FFmpeg configuration is missing '${required_macro}'")
    endif()
  endforeach()

  set(version_args -version)
  execute_process(COMMAND "${prefix}/bin/ffmpeg${CMAKE_EXECUTABLE_SUFFIX}" ${version_args}
    RESULT_VARIABLE ffmpeg_result OUTPUT_VARIABLE ffmpeg_version ERROR_VARIABLE ffmpeg_error)
  execute_process(COMMAND "${prefix}/bin/ffprobe${CMAKE_EXECUTABLE_SUFFIX}" ${version_args}
    RESULT_VARIABLE ffprobe_result OUTPUT_VARIABLE ffprobe_version ERROR_VARIABLE ffprobe_error)
  if(NOT ffmpeg_result EQUAL 0 OR NOT ffprobe_result EQUAL 0
      OR NOT ffmpeg_version MATCHES "^ffmpeg version 7[.]1[.]1")
    message(FATAL_ERROR "fixture media: pinned FFmpeg runtime/version check failed (${ffmpeg_result}, ${ffprobe_result}): ${ffmpeg_error}${ffprobe_error}")
  endif()
  foreach(required_config IN ITEMS
      "--disable-gpl" "--disable-nonfree" "--disable-version3" "--disable-autodetect"
      "--disable-network" "--disable-asm" "--disable-runtime-cpudetect" "--disable-hwaccels"
      "--enable-shared" "--disable-static")
    string(FIND "${ffmpeg_version}" "${required_config}" config_position)
    if(config_position EQUAL -1)
      message(FATAL_ERROR "fixture media: FFmpeg runtime lacks the required option '${required_config}'")
    endif()
  endforeach()

  set(imported_targets)
  foreach(library IN ITEMS avformat avcodec avutil swresample swscale)
    if(WIN32)
      file(GLOB import_libraries "${prefix}/lib/${library}*.lib")
      file(GLOB runtime_libraries "${prefix}/bin/${library}*.dll")
      list(LENGTH import_libraries import_count)
      list(LENGTH runtime_libraries runtime_count)
      if(NOT import_count EQUAL 1 OR NOT runtime_count EQUAL 1)
        message(FATAL_ERROR "fixture media: expected one ${library} import library and runtime DLL")
      endif()
      list(GET import_libraries 0 import_library)
      list(GET runtime_libraries 0 runtime_library)
      set(library_location "${runtime_library}")
      set(library_implib "${import_library}")
    else()
      find_library(found_library NAMES "${library}" "lib${library}"
        PATHS "${prefix}/lib" NO_DEFAULT_PATH)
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
  set(FIXTURE_MEDIA_LIBRARY_DIR "${prefix}/lib" PARENT_SCOPE)
  set(FIXTURE_MEDIA_VERSION "7.1.1" PARENT_SCOPE)
  set(FIXTURE_MEDIA_CONFIG_IDENTITY "${identity}" PARENT_SCOPE)
endfunction()
