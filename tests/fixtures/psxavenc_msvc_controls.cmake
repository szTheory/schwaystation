# Fault prevented: the MSVC compatibility copy changing pinned table data or
# editing the pinned source while making its help-string addresses constant.
if(DEFINED CONTROL_SOURCE_FILE)
  include("${PROJECT_ROOT}/cmake/PsxavencMsvc.cmake")
  schway__psxavenc_msvc_args_copy(
    "${CONTROL_SOURCE_FILE}" "${CONTROL_OUTPUT_FILE}" transformed_file)
  return()
endif()
foreach(var PROJECT_ROOT PROJECT_BINARY_DIR)
  if("${${var}}" STREQUAL "")
    message(FATAL_ERROR "psxavenc compatibility controls require ${var}")
  endif()
endforeach()
# The normal project build uses include mode; the CI media builder uses script
# mode and owns its pin cache under phase18-media-tools/encoder.
file(GLOB source_roots LIST_DIRECTORIES TRUE
  "${PROJECT_BINARY_DIR}/phase18-media-tools/encoder/source/psxavenc-*")
if(NOT source_roots)
  file(GLOB source_roots LIST_DIRECTORIES TRUE
    "${PROJECT_BINARY_DIR}/pins/psxavenc/source/psxavenc-*")
endif()
list(LENGTH source_roots source_root_count)
if(NOT source_root_count EQUAL 1)
  message(FATAL_ERROR "psxavenc compatibility controls require one verified pinned source tree")
endif()
list(GET source_roots 0 source_root)
set(source_file "${source_root}/psxavenc/args.c")
if(NOT EXISTS "${source_file}")
  message(FATAL_ERROR "psxavenc compatibility controls cannot find pinned args.c")
endif()

include("${PROJECT_ROOT}/cmake/PsxavencMsvc.cmake")
set(output_root "${PROJECT_BINARY_DIR}/tests/psxavenc-msvc-compatibility")
file(REMOVE_RECURSE "${output_root}")
file(SHA256 "${source_file}" source_before)
schway__psxavenc_msvc_args_copy("${source_file}" "${output_root}/args.c" transformed_file)
if(NOT EXISTS "${transformed_file}")
  message(FATAL_ERROR "psxavenc compatibility copy was not written")
endif()
file(READ "${transformed_file}" transformed_source)
file(READ "${source_file}" pinned_source)
set(expected_source "${pinned_source}")
foreach(field IN ITEMS xa_options_help spu_options_help spui_options_help
    bs_options_help str_options_help sbs_options_help)
  string(REGEX REPLACE "static const char \\*const ${field}[ \t]*="
    "static const char ${field}[] =" expected_source "${expected_source}")
endforeach()
if(NOT transformed_source STREQUAL expected_source)
  message(FATAL_ERROR "psxavenc compatibility changed more than the pinned help declarations")
endif()
foreach(field IN ITEMS usage audio_options_help video_options_help container_options_help
    parse_audio_option parse_video_option parse_container_option)
  if(NOT transformed_source MATCHES "\\.${field}[ \t]*=")
    message(FATAL_ERROR "psxavenc compatibility copy changed designated field '${field}'")
  endif()
endforeach()
if(NOT transformed_source MATCHES "format_info\\[NUM_FORMATS\\]" OR
   NOT transformed_source MATCHES "parse_xa_option")
  message(FATAL_ERROR "psxavenc compatibility copy lost the format table or parser values")
endif()
foreach(field IN ITEMS xa_options_help spu_options_help spui_options_help
    bs_options_help str_options_help sbs_options_help)
  if(NOT transformed_source MATCHES "static const char ${field}\\[\\][ \t]*=")
    message(FATAL_ERROR "psxavenc compatibility copy did not make '${field}' an address constant")
  endif()
endforeach()
file(SHA256 "${source_file}" source_after)
if(NOT source_before STREQUAL source_after)
  message(FATAL_ERROR "psxavenc compatibility copy modified the pinned source tree")
endif()

string(REPLACE "static const char *const xa_options_help"
  "static const char *const xa_options_help_changed" changed_source "${pinned_source}")
file(WRITE "${output_root}/changed-args.c" "${changed_source}")
execute_process(COMMAND "${CMAKE_COMMAND}" "-DPROJECT_ROOT=${PROJECT_ROOT}"
    "-DPROJECT_BINARY_DIR=${PROJECT_BINARY_DIR}"
    "-DCONTROL_SOURCE_FILE=${output_root}/changed-args.c"
    "-DCONTROL_OUTPUT_FILE=${output_root}/unexpected-args.c"
    -P "${CMAKE_CURRENT_LIST_FILE}"
  RESULT_VARIABLE changed_result OUTPUT_VARIABLE changed_output ERROR_VARIABLE changed_error)
string(REGEX REPLACE "[ \t\r\n]+" " " changed_diagnostic "${changed_output}${changed_error}")
if(changed_result STREQUAL "0" OR
   NOT changed_diagnostic MATCHES "pinned help declaration 'xa_options_help' changed")
  message(FATAL_ERROR "psxavenc compatibility accepted a changed help declaration:\n${changed_output}${changed_error}")
endif()
file(REMOVE_RECURSE "${output_root}")
message(STATUS "psxavenc MSVC compatibility preserves source and rejects changed help declarations")
