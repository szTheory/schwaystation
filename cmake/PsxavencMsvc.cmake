# MSVC C rejects static table entries that copy pointer objects as nonconstant
# initializers. Turn the six help strings used by format_info into arrays so
# their addresses remain constant; keep the pinned table and source untouched.
function(schway__psxavenc_msvc_args_copy input_file output_file output_var)
  foreach(path IN ITEMS input_file output_file)
    if("${${path}}" STREQUAL "")
      message(FATAL_ERROR "psxavenc MSVC compatibility: ${path} is required")
    endif()
  endforeach()
  if(NOT EXISTS "${input_file}" OR IS_DIRECTORY "${input_file}")
    message(FATAL_ERROR "psxavenc MSVC compatibility: missing source ${input_file}")
  endif()

  file(READ "${input_file}" source)
  string(REGEX MATCHALL "} format_info\\[NUM_FORMATS\\][ \t]*=" format_tables "${source}")
  list(LENGTH format_tables format_table_count)
  if(NOT format_table_count EQUAL 1)
    message(FATAL_ERROR "psxavenc MSVC compatibility: pinned format_info table shape changed")
  endif()

  set(help_fields xa_options_help spu_options_help spui_options_help
    bs_options_help str_options_help sbs_options_help)
  foreach(field IN LISTS help_fields)
    string(REGEX MATCHALL "static const char \\*const ${field}[ \t]*=" declarations "${source}")
    list(LENGTH declarations declaration_count)
    if(NOT declaration_count EQUAL 1)
      message(FATAL_ERROR
        "psxavenc MSVC compatibility: pinned help declaration '${field}' changed")
    endif()
    string(REGEX REPLACE "static const char \\*const ${field}[ \t]*="
      "static const char ${field}[] =" source "${source}")
  endforeach()

  get_filename_component(output_dir "${output_file}" DIRECTORY)
  file(MAKE_DIRECTORY "${output_dir}")
  file(WRITE "${output_file}" "${source}")
  set(${output_var} "${output_file}" PARENT_SCOPE)
endfunction()

# Catch initializer errors and callback type drift before the nested configure
# builds the much larger pinned FFmpeg dependency.
function(schway__psxavenc_msvc_args_preflight compiler source_dir generated_dir
    input_file object_file)
  execute_process(COMMAND "${compiler}" /nologo /TC /std:c11 /we4047
      /D_POSIX_C_SOURCE=201112L "/I${source_dir}" "/I${generated_dir}"
      "/Fo${object_file}" /c "${input_file}"
    TIMEOUT 10
    RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE error)
  if(NOT result STREQUAL "0" OR NOT EXISTS "${object_file}")
    file(REMOVE "${object_file}")
    message(FATAL_ERROR
      "psxavenc MSVC compatibility preflight failed (${result}):\n${output}${error}")
  endif()
  file(REMOVE "${object_file}")
endfunction()
