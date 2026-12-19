# Build-only pinned psxavenc. Include mode adds a native target for local builds;
# script mode builds it on the host and writes to OUTPUT.
if(CMAKE_SCRIPT_MODE_FILE)
  get_filename_component(schway__project_root "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
  if(NOT DEFINED EXECUTABLE_SUFFIX)
    if(CMAKE_HOST_WIN32)
      set(EXECUTABLE_SUFFIX ".exe")
    else()
      set(EXECUTABLE_SUFFIX "")
    endif()
  endif()
  foreach(var OUTPUT BUILD_ROOT)
    if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
      message(FATAL_ERROR "psxavenc: -D${var} is required")
    endif()
  endforeach()
  get_filename_component(OUTPUT "${OUTPUT}" ABSOLUTE)
  get_filename_component(BUILD_ROOT "${BUILD_ROOT}" ABSOLUTE)
else()
  set(schway__project_root "${PROJECT_SOURCE_DIR}")
endif()

file(STRINGS "${schway__project_root}/pins.txt" schway__psxavenc_rows REGEX "^psxavenc ")
list(LENGTH schway__psxavenc_rows schway__psxavenc_count)
if(NOT schway__psxavenc_count EQUAL 1)
  message(FATAL_ERROR "psxavenc: pins.txt needs exactly one psxavenc row")
endif()
string(REPLACE " " ";" schway__psxavenc_row "${schway__psxavenc_rows}")
list(GET schway__psxavenc_row 2 schway__psxavenc_url)
list(GET schway__psxavenc_row 3 schway__psxavenc_sha256)
list(GET schway__psxavenc_row 1 schway__psxavenc_commit)
if(NOT schway__psxavenc_url MATCHES "/archive/${schway__psxavenc_commit}[.]tar[.]gz$")
  message(FATAL_ERROR "psxavenc: pin URL does not name its commit")
endif()

if(CMAKE_SCRIPT_MODE_FILE)
  set(schway__psxavenc_root "${BUILD_ROOT}")
else()
  set(schway__psxavenc_root "${PROJECT_BINARY_DIR}/pins/psxavenc")
endif()
file(MAKE_DIRECTORY "${schway__psxavenc_root}")
set(schway__psxavenc_archive "${schway__psxavenc_root}/source.tar.gz")
set(schway__psxavenc_have FALSE)
if(EXISTS "${schway__psxavenc_archive}")
  file(SHA256 "${schway__psxavenc_archive}" schway__psxavenc_actual)
  if(schway__psxavenc_actual STREQUAL schway__psxavenc_sha256)
    set(schway__psxavenc_have TRUE)
  endif()
endif()
if(NOT schway__psxavenc_have)
  include("${CMAKE_CURRENT_LIST_DIR}/PinnedDownload.cmake")
  schway__download("${schway__psxavenc_url}" "${schway__psxavenc_archive}"
    "${schway__psxavenc_sha256}" schway__psxavenc_status)
  list(GET schway__psxavenc_status 0 schway__psxavenc_code)
  if(NOT schway__psxavenc_code EQUAL 0)
    file(REMOVE "${schway__psxavenc_archive}")
    message(FATAL_ERROR "psxavenc: pinned source download failed: ${schway__psxavenc_status}")
  endif()
endif()
set(schway__psxavenc_extract_root "${schway__psxavenc_root}/source")
set(schway__psxavenc_source_pin "${schway__psxavenc_root}/source-pin-sha256")
file(GLOB schway__psxavenc_roots LIST_DIRECTORIES TRUE
  "${schway__psxavenc_extract_root}/psxavenc-*")
set(schway__psxavenc_source_valid FALSE)
if(EXISTS "${schway__psxavenc_source_pin}")
  file(READ "${schway__psxavenc_source_pin}" schway__psxavenc_extracted_sha256)
  string(STRIP "${schway__psxavenc_extracted_sha256}" schway__psxavenc_extracted_sha256)
  list(LENGTH schway__psxavenc_roots schway__psxavenc_root_count)
  if(schway__psxavenc_extracted_sha256 STREQUAL schway__psxavenc_sha256
      AND schway__psxavenc_root_count EQUAL 1)
    list(GET schway__psxavenc_roots 0 schway__psxavenc_source_candidate)
    if(EXISTS "${schway__psxavenc_source_candidate}/psxavenc/main.c")
      set(schway__psxavenc_source_valid TRUE)
      set(schway__psxavenc_source "${schway__psxavenc_source_candidate}")
    endif()
  endif()
endif()
if(NOT schway__psxavenc_source_valid)
  file(REMOVE_RECURSE "${schway__psxavenc_extract_root}" "${schway__psxavenc_source_pin}")
  file(MAKE_DIRECTORY "${schway__psxavenc_extract_root}")
  file(ARCHIVE_EXTRACT INPUT "${schway__psxavenc_archive}" DESTINATION "${schway__psxavenc_extract_root}")
  file(GLOB schway__psxavenc_roots LIST_DIRECTORIES TRUE
    "${schway__psxavenc_extract_root}/psxavenc-*")
  list(LENGTH schway__psxavenc_roots schway__psxavenc_root_count)
  if(NOT schway__psxavenc_root_count EQUAL 1)
    message(FATAL_ERROR "psxavenc: pinned archive has an unexpected root layout")
  endif()
  list(GET schway__psxavenc_roots 0 schway__psxavenc_source)
  if(NOT EXISTS "${schway__psxavenc_source}/psxavenc/main.c")
    message(FATAL_ERROR "psxavenc: pinned archive is missing psxavenc/main.c")
  endif()
  file(WRITE "${schway__psxavenc_source_pin}" "${schway__psxavenc_sha256}\n")
endif()
string(SUBSTRING "${schway__psxavenc_commit}" 0 12 schway__psxavenc_version)
set(schway__psxavenc_generated "${schway__psxavenc_root}/generated")
file(MAKE_DIRECTORY "${schway__psxavenc_generated}")
file(WRITE "${schway__psxavenc_generated}/config.h" "#define VERSION \"${schway__psxavenc_version}\"\n")

if(CMAKE_SCRIPT_MODE_FILE)
  set(schway__psxavenc_project "${BUILD_ROOT}/project")
  file(MAKE_DIRECTORY "${schway__psxavenc_project}")
  file(WRITE "${schway__psxavenc_project}/CMakeLists.txt" [=[
cmake_minimum_required(VERSION 3.25)
project(psxavenc LANGUAGES C)
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
include("${PSXAVENC_PROJECT_ROOT}/cmake/PsxavencMsvc.cmake")
set(PSXAVENC_ARGS_SOURCE "${PSXAVENC_SOURCE_DIR}/psxavenc/args.c")
if(MSVC)
  # Keep the pinned source intact; compile only this generated compatibility copy.
  schway__psxavenc_msvc_args_copy("${PSXAVENC_ARGS_SOURCE}"
    "${PSXAVENC_GENERATED_DIR}/msvc/args.c" PSXAVENC_ARGS_SOURCE)
  schway__psxavenc_msvc_args_preflight("${CMAKE_C_COMPILER}"
    "${PSXAVENC_SOURCE_DIR}/psxavenc" "${PSXAVENC_GENERATED_DIR}"
    "${PSXAVENC_ARGS_SOURCE}" "${PSXAVENC_GENERATED_DIR}/msvc/args.obj")
endif()
include("${PSXAVENC_PROJECT_ROOT}/cmake/FixtureMediaToolchain.cmake")
schway__fixture_media_dependencies(
  BUILD_ROOT "${PSXAVENC_BUILD_ROOT}/ffmpeg"
  PROJECT_ROOT "${PSXAVENC_PROJECT_ROOT}")
add_executable(psxavenc
  "${PSXAVENC_SOURCE_DIR}/libpsxav/adpcm.c"
  "${PSXAVENC_SOURCE_DIR}/libpsxav/cdrom.c"
  "${PSXAVENC_ARGS_SOURCE}"
  "${PSXAVENC_SOURCE_DIR}/psxavenc/decoding.c"
  "${PSXAVENC_SOURCE_DIR}/psxavenc/filefmt.c"
  "${PSXAVENC_SOURCE_DIR}/psxavenc/main.c"
  "${PSXAVENC_SOURCE_DIR}/psxavenc/mdec.c")
target_include_directories(psxavenc PRIVATE "${PSXAVENC_SOURCE_DIR}/libpsxav" "${PSXAVENC_SOURCE_DIR}/psxavenc")
target_include_directories(psxavenc PRIVATE "${PSXAVENC_GENERATED_DIR}")
target_compile_definitions(psxavenc PRIVATE _POSIX_C_SOURCE=201112L)
if(MSVC)
  target_compile_options(psxavenc PRIVATE /fp:fast)
else()
  target_compile_options(psxavenc PRIVATE -ffast-math)
endif()
target_link_libraries(psxavenc PRIVATE FixtureMedia::all)
if(PSXAVENC_LINUX_ARM_CROSS)
  set_target_properties(psxavenc PROPERTIES OUTPUT_NAME psxavenc-x86_64)
endif()
set_target_properties(psxavenc PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY "${PSXAVENC_OUTPUT_DIR}"
  BUILD_RPATH "${PSXAVENC_BUILD_ROOT}/ffmpeg/install/lib")
foreach(config DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
  set_property(TARGET psxavenc PROPERTY "RUNTIME_OUTPUT_DIRECTORY_${config}" "${PSXAVENC_OUTPUT_DIR}")
endforeach()
]=])
  set(schway__native_generator_args)
  set(schway__linux_arm_cross FALSE)
  if(NOT CMAKE_HOST_WIN32)
    # CMake script mode has no CMAKE_HOST_SYSTEM_PROCESSOR until project();
    # query Unix host architecture directly for the Linux ARM cross path.
    execute_process(COMMAND uname -m RESULT_VARIABLE schway__uname_rc
      OUTPUT_VARIABLE schway__host_arch OUTPUT_STRIP_TRAILING_WHITESPACE)
    if(NOT schway__uname_rc EQUAL 0 OR schway__host_arch STREQUAL "")
      message(FATAL_ERROR "psxavenc: cannot identify the Unix host architecture")
    endif()
    string(TOLOWER "${schway__host_arch}" schway__host_arch)
  endif()
  if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux" AND schway__host_arch MATCHES "^(arm64|aarch64)$")
    set(schway__linux_arm_cross TRUE)
    list(APPEND schway__native_generator_args
      "-DCMAKE_TOOLCHAIN_FILE=${schway__project_root}/cmake/FixtureMediaLinuxX86_64.cmake"
      -DPSXAVENC_LINUX_ARM_CROSS=ON)
  elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin")
    # CMake script mode does not populate CMAKE_HOST_SYSTEM_PROCESSOR before
    # project(), so select x86_64 for every macOS host instead of guessing.
    list(APPEND schway__native_generator_args -DCMAKE_OSX_ARCHITECTURES=x86_64)
  endif()
  if(CMAKE_HOST_WIN32)
    # Build an x64 host utility on both Windows x64 and Windows on Arm; the
    # latter executes this tool through the runner's existing x64 support.
    find_program(schway__vswhere NAMES vswhere.exe
      PATHS
        "C:/Program Files (x86)/Microsoft Visual Studio/Installer"
        "$ENV{ProgramFiles}/Microsoft Visual Studio/Installer")
    if(NOT schway__vswhere)
      message(FATAL_ERROR "psxavenc: Visual Studio discovery tool is missing")
    endif()
    execute_process(COMMAND "${schway__vswhere}" -latest -products "*" -property installationVersion
      RESULT_VARIABLE schway__vswhere_rc OUTPUT_VARIABLE schway__vs_version
      OUTPUT_STRIP_TRAILING_WHITESPACE)
    if(NOT schway__vswhere_rc EQUAL 0 OR NOT schway__vs_version MATCHES "^[0-9]+[.]")
      message(FATAL_ERROR "psxavenc: cannot identify the selected Visual Studio version")
    endif()
    string(REGEX MATCH "^[0-9]+" schway__vs_major "${schway__vs_version}")
    if(schway__vs_major STREQUAL "17")
      set(schway__vs_generator "Visual Studio 17 2022")
    elseif(schway__vs_major STREQUAL "18")
      if(CMAKE_VERSION VERSION_LESS "4.2")
        message(FATAL_ERROR "psxavenc: Visual Studio 18 requires CMake 4.2 or newer")
      endif()
      set(schway__vs_generator "Visual Studio 18 2026")
    else()
      message(FATAL_ERROR "psxavenc: unsupported Visual Studio major version '${schway__vs_major}'")
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" --help
      RESULT_VARIABLE schway__cmake_help_rc OUTPUT_VARIABLE schway__cmake_help)
    string(FIND "${schway__cmake_help}" "${schway__vs_generator}" schway__vs_generator_position)
    if(NOT schway__cmake_help_rc EQUAL 0 OR schway__vs_generator_position EQUAL -1)
      message(FATAL_ERROR "psxavenc: installed CMake does not support '${schway__vs_generator}'")
    endif()
    list(APPEND schway__native_generator_args -G "${schway__vs_generator}" -A x64)
  endif()
  execute_process(COMMAND "${CMAKE_COMMAND}" -S "${schway__psxavenc_project}" -B "${BUILD_ROOT}/build"
      ${schway__native_generator_args}
      "-DPSXAVENC_SOURCE_DIR=${schway__psxavenc_source}" "-DPSXAVENC_OUTPUT_DIR=${OUTPUT}"
      "-DPSXAVENC_GENERATED_DIR=${schway__psxavenc_generated}"
      "-DPSXAVENC_PROJECT_ROOT=${schway__project_root}"
      "-DPSXAVENC_BUILD_ROOT=${BUILD_ROOT}"
      -DCMAKE_BUILD_TYPE=Release RESULT_VARIABLE schway__psxavenc_rc)
  if(NOT schway__psxavenc_rc EQUAL 0)
    message(FATAL_ERROR "psxavenc: CMake configure failed (${schway__psxavenc_rc})")
  endif()
  execute_process(COMMAND "${CMAKE_COMMAND}" --build "${BUILD_ROOT}/build" --config Release --parallel 2
    RESULT_VARIABLE schway__psxavenc_rc)
  if(NOT schway__psxavenc_rc EQUAL 0)
    message(FATAL_ERROR "psxavenc: build failed (${schway__psxavenc_rc})")
  endif()
  if(schway__linux_arm_cross)
    if(NOT EXISTS "${OUTPUT}/psxavenc-x86_64")
      message(FATAL_ERROR "psxavenc: cross-built x86_64 executable is missing")
    endif()
  elseif(NOT EXISTS "${OUTPUT}/psxavenc${EXECUTABLE_SUFFIX}")
    message(FATAL_ERROR "psxavenc: built executable is missing")
  endif()
  if(schway__linux_arm_cross)
    find_program(schway__qemu_x86_64 NAMES qemu-x86_64 REQUIRED)
    set(schway__linux_sysroot "/usr/x86_64-linux-gnu")
    if(NOT IS_DIRECTORY "${schway__linux_sysroot}")
      message(FATAL_ERROR "psxavenc: x86_64 Linux sysroot is missing: ${schway__linux_sysroot}")
    endif()
    foreach(path_value IN ITEMS schway__qemu_x86_64 schway__linux_sysroot)
      string(REPLACE "'" "'\\''" ${path_value}_quoted "${${path_value}}")
    endforeach()
    set(schway__real_encoder "${OUTPUT}/psxavenc-x86_64")
    string(REPLACE "'" "'\\''" schway__real_encoder_quoted "${schway__real_encoder}")
    file(WRITE "${OUTPUT}/psxavenc"
      "#!/bin/sh\nexec '${schway__qemu_x86_64_quoted}' -L '${schway__linux_sysroot_quoted}' '${schway__real_encoder_quoted}' \"$@\"\n")
    file(CHMOD "${OUTPUT}/psxavenc" PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE
      GROUP_READ GROUP_EXECUTE WORLD_READ WORLD_EXECUTE)
  endif()
  if(CMAKE_HOST_WIN32)
    file(GLOB schway__ffmpeg_runtime_libraries "${BUILD_ROOT}/ffmpeg/install/bin/*.dll")
    if(NOT schway__ffmpeg_runtime_libraries)
      message(FATAL_ERROR "psxavenc: FFmpeg runtime DLL closure is missing")
    endif()
    file(COPY ${schway__ffmpeg_runtime_libraries} DESTINATION "${OUTPUT}")
  endif()
  return()
endif()

set(schway__psxavenc_args_source "${schway__psxavenc_source}/psxavenc/args.c")
if(MSVC)
  include("${schway__project_root}/cmake/PsxavencMsvc.cmake")
  schway__psxavenc_msvc_args_copy("${schway__psxavenc_args_source}"
    "${schway__psxavenc_generated}/msvc/args.c" schway__psxavenc_args_source)
  schway__psxavenc_msvc_args_preflight("${CMAKE_C_COMPILER}"
    "${schway__psxavenc_source}/psxavenc" "${schway__psxavenc_generated}"
    "${schway__psxavenc_args_source}"
    "${schway__psxavenc_generated}/msvc/args-preflight.obj")
endif()
include("${schway__project_root}/cmake/FixtureMediaToolchain.cmake")
schway__fixture_media_dependencies(
  BUILD_ROOT "${PROJECT_BINARY_DIR}/pins/ffmpeg"
  PROJECT_ROOT "${schway__project_root}")
add_executable(schwaystation-psxavenc EXCLUDE_FROM_ALL
  "${schway__psxavenc_source}/libpsxav/adpcm.c"
  "${schway__psxavenc_source}/libpsxav/cdrom.c"
  "${schway__psxavenc_args_source}"
  "${schway__psxavenc_source}/psxavenc/decoding.c"
  "${schway__psxavenc_source}/psxavenc/filefmt.c"
  "${schway__psxavenc_source}/psxavenc/main.c"
  "${schway__psxavenc_source}/psxavenc/mdec.c")
target_include_directories(schwaystation-psxavenc PRIVATE
  "${schway__psxavenc_source}/libpsxav" "${schway__psxavenc_source}/psxavenc"
  "${schway__psxavenc_generated}")
target_compile_definitions(schwaystation-psxavenc PRIVATE _POSIX_C_SOURCE=201112L)
if(MSVC)
  target_compile_options(schwaystation-psxavenc PRIVATE /fp:fast)
else()
  target_compile_options(schwaystation-psxavenc PRIVATE -ffast-math)
endif()
target_link_libraries(schwaystation-psxavenc PRIVATE FixtureMedia::all)
set_target_properties(schwaystation-psxavenc PROPERTIES
  OUTPUT_NAME psxavenc RUNTIME_OUTPUT_DIRECTORY "${PROJECT_BINARY_DIR}/pins/psxavenc-bin"
  BUILD_RPATH "${PROJECT_BINARY_DIR}/pins/ffmpeg/install/lib")
