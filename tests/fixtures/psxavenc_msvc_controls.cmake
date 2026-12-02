# Fault prevented: the pinned psxavenc designated table drifting beyond the
# guarded MSVC compatibility rewrite or the pinned source being edited in place.
if(DEFINED REORDERED_SOURCE_FILE)
  include("${PROJECT_ROOT}/cmake/PsxavencMsvc.cmake")
  schway__psxavenc_msvc_args_copy(
    "${REORDERED_SOURCE_FILE}" "${REORDERED_OUTPUT_FILE}" transformed_file)
  return()
endif()
foreach(var PROJECT_ROOT PROJECT_BINARY_DIR)
  if("${${var}}" STREQUAL "")
    message(FATAL_ERROR "psxavenc compatibility controls require ${var}")
  endif()
endforeach()
file(GLOB source_roots LIST_DIRECTORIES TRUE
  "${PROJECT_BINARY_DIR}/pins/psxavenc/source/psxavenc-*")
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
foreach(field IN ITEMS usage audio_options_help video_options_help container_options_help
    parse_audio_option parse_video_option parse_container_option)
  if(transformed_source MATCHES "\\.${field}[ \t]*=")
    message(FATAL_ERROR "psxavenc compatibility copy still has designated field '${field}'")
  endif()
endforeach()
if(NOT transformed_source MATCHES "format_info\\[NUM_FORMATS\\]" OR
   NOT transformed_source MATCHES "parse_xa_option")
  message(FATAL_ERROR "psxavenc compatibility copy lost the format table or parser values")
endif()
file(SHA256 "${source_file}" source_after)
if(NOT source_before STREQUAL source_after)
  message(FATAL_ERROR "psxavenc compatibility copy modified the pinned source tree")
endif()

file(READ "${source_file}" pinned_source)
string(FIND "${pinned_source}" ".usage = " usage_position)
string(FIND "${pinned_source}" ".audio_options_help = " audio_position)
if(usage_position LESS 0 OR audio_position LESS usage_position)
  message(FATAL_ERROR "psxavenc compatibility control cannot identify the first table row")
endif()
string(LENGTH ".usage" usage_label_length)
string(LENGTH ".audio_options_help" audio_label_length)
math(EXPR usage_value_start "${usage_position} + ${usage_label_length}")
math(EXPR audio_value_start "${audio_position} + ${audio_label_length}")
math(EXPR between_length "${audio_position} - ${usage_value_start}")
string(SUBSTRING "${pinned_source}" 0 ${usage_position} source_prefix)
string(SUBSTRING "${pinned_source}" ${usage_value_start} ${between_length} source_between)
string(SUBSTRING "${pinned_source}" ${audio_value_start} -1 source_tail)
set(reordered_source
  "${source_prefix}.audio_options_help${source_between}.usage${source_tail}")
file(WRITE "${output_root}/reordered-args.c" "${reordered_source}")
execute_process(COMMAND "${CMAKE_COMMAND}" "-DPROJECT_ROOT=${PROJECT_ROOT}"
    "-DPROJECT_BINARY_DIR=${PROJECT_BINARY_DIR}"
    "-DREORDERED_SOURCE_FILE=${output_root}/reordered-args.c"
    "-DREORDERED_OUTPUT_FILE=${output_root}/unexpected-args.c"
    -P "${CMAKE_CURRENT_LIST_FILE}"
  RESULT_VARIABLE reordered_result OUTPUT_VARIABLE reordered_output ERROR_VARIABLE reordered_error)
if(reordered_result STREQUAL "0" OR
   NOT "${reordered_output}${reordered_error}" MATCHES "pinned format_info row field order changed")
  message(FATAL_ERROR "psxavenc compatibility accepted a reordered table row:\n${reordered_output}${reordered_error}")
endif()
file(REMOVE_RECURSE "${output_root}")
message(STATUS "psxavenc MSVC compatibility preserves source and rejects reordered table rows")
