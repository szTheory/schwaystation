set(schway__playable_expected_cue [=[FILE "playable.bin" BINARY
  TRACK 01 MODE2/2352
    INDEX 01 00:00:00
]=])
string(HEX "${schway__playable_expected_cue}" schway__playable_expected_cue_hex)
string(REPLACE "\n" "\r\n" schway__playable_expected_crlf_cue "${schway__playable_expected_cue}")
string(HEX "${schway__playable_expected_crlf_cue}" schway__playable_expected_crlf_cue_hex)

function(schway__playable_fixture_canonicalize_cue cue_path)
  if(NOT EXISTS "${cue_path}" OR IS_DIRECTORY "${cue_path}")
    message(FATAL_ERROR "playable cue: file is missing: ${cue_path}")
  endif()

  file(READ "${cue_path}" cue_hex HEX)
  if(NOT cue_hex STREQUAL schway__playable_expected_cue_hex AND
     NOT cue_hex STREQUAL schway__playable_expected_crlf_cue_hex)
    string(REPLACE "0d0a" "" without_crlf_hex "${cue_hex}")
    if(without_crlf_hex MATCHES "0d")
      message(FATAL_ERROR "playable cue: bare carriage return")
    endif()
    string(REPLACE "0d0a" "0a" canonical_cue_hex "${cue_hex}")
    if(NOT canonical_cue_hex STREQUAL schway__playable_expected_cue_hex)
      message(FATAL_ERROR "playable cue: unexpected track layout")
    endif()
  endif()

  file(CONFIGURE OUTPUT "${cue_path}" CONTENT "${schway__playable_expected_cue}" NEWLINE_STYLE UNIX)
endfunction()

if(DEFINED CASE)
  if(NOT CASE STREQUAL "controls" OR NOT DEFINED OUT OR OUT STREQUAL "" OR NOT DEFINED CUE OR CUE STREQUAL "")
    message(FATAL_ERROR "playable cue: controls need CASE=controls, OUT, and CUE")
  endif()

  file(READ "${CUE}" actual_cue_hex HEX)
  if(NOT actual_cue_hex STREQUAL schway__playable_expected_cue_hex)
    message(FATAL_ERROR "playable cue: generated CUE is not canonical")
  endif()

  file(REMOVE_RECURSE "${OUT}")
  file(MAKE_DIRECTORY "${OUT}")

  set(lf_cue "${OUT}/lf.cue")
  file(CONFIGURE OUTPUT "${lf_cue}" CONTENT "${schway__playable_expected_cue}" NEWLINE_STYLE UNIX)
  schway__playable_fixture_canonicalize_cue("${lf_cue}")

  set(crlf_cue "${OUT}/crlf.cue")
  file(CONFIGURE OUTPUT "${crlf_cue}" CONTENT "${schway__playable_expected_cue}" NEWLINE_STYLE CRLF)
  file(READ "${crlf_cue}" crlf_input_hex HEX)
  if(NOT crlf_input_hex STREQUAL schway__playable_expected_crlf_cue_hex)
    message(FATAL_ERROR "playable cue: CRLF control input was not written as CRLF bytes")
  endif()
  schway__playable_fixture_canonicalize_cue("${crlf_cue}")

  file(READ "${lf_cue}" lf_output_hex HEX)
  file(READ "${crlf_cue}" crlf_output_hex HEX)
  if(NOT lf_output_hex STREQUAL schway__playable_expected_cue_hex OR
     NOT crlf_output_hex STREQUAL schway__playable_expected_cue_hex)
    message(FATAL_ERROR "playable cue: LF and CRLF inputs did not canonicalize identically")
  endif()

  set(bare_cr_cue "${OUT}/bare-cr.cue")
  string(REPLACE "\n" "\r" bare_cr_contents "${schway__playable_expected_cue}")
  file(CONFIGURE OUTPUT "${bare_cr_cue}" CONTENT "${bare_cr_contents}" NEWLINE_STYLE UNIX)
  execute_process(COMMAND "${CMAKE_COMMAND}" "-DCUE=${bare_cr_cue}" -P "${CMAKE_CURRENT_LIST_FILE}"
    RESULT_VARIABLE bare_cr_status OUTPUT_VARIABLE bare_cr_stdout ERROR_VARIABLE bare_cr_stderr)
  if(bare_cr_status EQUAL 0 OR NOT "${bare_cr_stdout}${bare_cr_stderr}" MATCHES "bare carriage return")
    message(FATAL_ERROR "playable cue: bare carriage return control was not rejected")
  endif()

  set(wrong_layout_cue "${OUT}/wrong-layout.cue")
  file(CONFIGURE OUTPUT "${wrong_layout_cue}"
    CONTENT "${schway__playable_expected_cue}  PREGAP 00:00:02\n" NEWLINE_STYLE UNIX)
  execute_process(COMMAND "${CMAKE_COMMAND}" "-DCUE=${wrong_layout_cue}" -P "${CMAKE_CURRENT_LIST_FILE}"
    RESULT_VARIABLE wrong_layout_status OUTPUT_VARIABLE wrong_layout_stdout ERROR_VARIABLE wrong_layout_stderr)
  if(wrong_layout_status EQUAL 0 OR NOT "${wrong_layout_stdout}${wrong_layout_stderr}" MATCHES "unexpected track layout")
    message(FATAL_ERROR "playable cue: changed track layout control was not rejected")
  endif()

  file(REMOVE_RECURSE "${OUT}")
elseif(DEFINED CUE AND NOT CUE STREQUAL "")
  schway__playable_fixture_canonicalize_cue("${CUE}")
else()
  message(FATAL_ERROR "playable cue: set CUE or CASE=controls")
endif()
