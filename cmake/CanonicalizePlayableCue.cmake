set(schway__playable_expected_cue [=[FILE "playable.bin" BINARY
  TRACK 01 MODE2/2352
    INDEX 01 00:00:00
]=])

function(schway__playable_fixture_canonicalize_cue cue_path)
  if(NOT EXISTS "${cue_path}" OR IS_DIRECTORY "${cue_path}")
    message(FATAL_ERROR "playable cue: file is missing: ${cue_path}")
  endif()

  file(READ "${cue_path}" cue_contents)
  string(REPLACE "\r\n" "\n" canonical_cue "${cue_contents}")
  string(FIND "${canonical_cue}" "\r" bare_carriage_return)
  if(NOT bare_carriage_return EQUAL -1)
    message(FATAL_ERROR "playable cue: bare carriage return")
  endif()

  if(NOT canonical_cue STREQUAL schway__playable_expected_cue)
    message(FATAL_ERROR "playable cue: unexpected track layout")
  endif()
  file(WRITE "${cue_path}" "${schway__playable_expected_cue}")
endfunction()

if(DEFINED CASE)
  if(NOT CASE STREQUAL "controls" OR NOT DEFINED OUT OR OUT STREQUAL "" OR NOT DEFINED CUE OR CUE STREQUAL "")
    message(FATAL_ERROR "playable cue: controls need CASE=controls, OUT, and CUE")
  endif()

  file(READ "${CUE}" actual_cue)
  if(NOT actual_cue STREQUAL schway__playable_expected_cue)
    message(FATAL_ERROR "playable cue: generated CUE is not canonical")
  endif()

  file(REMOVE_RECURSE "${OUT}")
  file(MAKE_DIRECTORY "${OUT}")

  set(lf_cue "${OUT}/lf.cue")
  file(WRITE "${lf_cue}" "${schway__playable_expected_cue}")
  schway__playable_fixture_canonicalize_cue("${lf_cue}")

  set(crlf_cue "${OUT}/crlf.cue")
  string(REPLACE "\n" "\r\n" crlf_contents "${schway__playable_expected_cue}")
  file(WRITE "${crlf_cue}" "${crlf_contents}")
  schway__playable_fixture_canonicalize_cue("${crlf_cue}")

  file(SHA256 "${lf_cue}" lf_sha256)
  file(SHA256 "${crlf_cue}" crlf_sha256)
  if(NOT lf_sha256 STREQUAL crlf_sha256)
    message(FATAL_ERROR "playable cue: LF and CRLF inputs did not canonicalize identically")
  endif()

  set(bare_cr_cue "${OUT}/bare-cr.cue")
  string(REPLACE "\n" "\r" bare_cr_contents "${schway__playable_expected_cue}")
  file(WRITE "${bare_cr_cue}" "${bare_cr_contents}")
  execute_process(COMMAND "${CMAKE_COMMAND}" "-DCUE=${bare_cr_cue}" -P "${CMAKE_CURRENT_LIST_FILE}"
    RESULT_VARIABLE bare_cr_status OUTPUT_VARIABLE bare_cr_stdout ERROR_VARIABLE bare_cr_stderr)
  if(bare_cr_status EQUAL 0 OR NOT "${bare_cr_stdout}${bare_cr_stderr}" MATCHES "bare carriage return")
    message(FATAL_ERROR "playable cue: bare carriage return control was not rejected")
  endif()

  set(wrong_layout_cue "${OUT}/wrong-layout.cue")
  file(WRITE "${wrong_layout_cue}" "${schway__playable_expected_cue}  PREGAP 00:00:02\n")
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
