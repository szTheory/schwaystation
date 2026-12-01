# The playable fixture's runner assertions and generated normal-boot disc.
if(CMAKE_SCRIPT_MODE_FILE)
  if(CASE STREQUAL "playable_direct" OR CASE STREQUAL "playable_controls")
    foreach(var RUN IMAGE INPUTS OUT)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "playable runner test requires ${var}")
      endif()
    endforeach()
    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    string(REPEAT "[0-9a-f]" 64 playable_digest_pattern)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --frames 901 --hash-audio
      RESULT_VARIABLE silent_rc OUTPUT_VARIABLE silent_output ERROR_VARIABLE silent_error)
    if(NOT silent_rc STREQUAL "0")
      message(FATAL_ERROR "could not establish the silent PCM control: ${silent_rc}\n${silent_output}${silent_error}")
    endif()
    string(REGEX MATCH "audio sha256 (${playable_digest_pattern})" silent_audio_line "${silent_output}")
    if(silent_audio_line STREQUAL "")
      message(FATAL_ERROR "silent PCM control omitted its audio digest:\n${silent_output}")
    endif()
    set(playable_silent_hash "${CMAKE_MATCH_1}")

    function(schway__playable_run input_file expected_edges out_signature out_audio_hash)
      file(STRINGS "${input_file}" input_lines)
      set(cross_down FALSE)
      set(input_edges 0)
      foreach(input_line IN LISTS input_lines)
        if(input_line MATCHES "p1=digital:([^:]+):")
          set(buttons "${CMAKE_MATCH_1}")
          if(buttons MATCHES "(^|,)X(,|$)")
            if(NOT cross_down)
              math(EXPR input_edges "${input_edges} + 1")
            endif()
            set(cross_down TRUE)
          else()
            set(cross_down FALSE)
          endif()
        endif()
      endforeach()
      if(NOT input_edges EQUAL expected_edges)
        message(FATAL_ERROR "${input_file}: ${input_edges} Cross edges, expected ${expected_edges}")
      endif()

      set(player_x 128)
      set(player_direction 0)
      if(expected_edges GREATER 0)
        foreach(edge RANGE 1 ${expected_edges})
          if(player_direction EQUAL 0)
            set(player_direction 1)
            math(EXPR player_x "${player_x} - 8")
          else()
            set(player_direction 0)
            math(EXPR player_x "${player_x} + 8")
          endif()
        endforeach()
      endif()
      if(player_x EQUAL 120)
        set(player_x_hex "00000078")
      else()
        set(player_x_hex "00000080")
      endif()
      if(expected_edges EQUAL 0)
        set(edge_hex "00000000")
        set(pitch_hex "00001000")
      elseif(expected_edges EQUAL 1)
        set(edge_hex "00000001")
        set(pitch_hex "00001080")
      elseif(expected_edges EQUAL 2)
        set(edge_hex "00000002")
        set(pitch_hex "00001100")
      elseif(expected_edges EQUAL 3)
        set(edge_hex "00000003")
        set(pitch_hex "00001180")
      else()
        message(FATAL_ERROR "playable test has no score expectation for ${expected_edges} edges")
      endif()
      if(player_direction EQUAL 0)
        set(direction_hex "00000000")
      else()
        set(direction_hex "00000001")
      endif()

      execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --exe "${IMAGE}" --inputs "${input_file}"
          --frames 902 --stop-on mailbox --hash --hash-audio
        RESULT_VARIABLE rc OUTPUT_VARIABLE output ERROR_VARIABLE error)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "playable runner ${input_file}: exit ${rc}\n${output}${error}")
      endif()
      set(expected_mailbox
        "mailbox SWMB status=00 records=10"
        "mailbox 0001=504c4159"
        "mailbox 0002=00000384"
        "mailbox 0003=${edge_hex}"
        "mailbox 0004=${edge_hex}"
        "mailbox 0005=${player_x_hex}"
        "mailbox 0006=${direction_hex}"
        "mailbox 0007=000000c7"
        "mailbox 0008=000000b1"
        "mailbox 0009=000000ce"
        "mailbox 000a=${pitch_hex}")
      foreach(line IN LISTS expected_mailbox)
        string(FIND "${output}" "${line}\n" line_position)
        if(line_position EQUAL -1)
          message(FATAL_ERROR "playable guest did not satisfy schedule-derived mailbox row '${line}':\n${output}")
        endif()
      endforeach()
      string(REGEX MATCH "frame 901 sha256 (${playable_digest_pattern})" frame_line "${output}")
      set(frame_hash "${CMAKE_MATCH_1}")
      string(REGEX MATCH "audio sha256 (${playable_digest_pattern})" audio_line "${output}")
      set(audio_hash "${CMAKE_MATCH_1}")
      if(frame_line STREQUAL "" OR audio_line STREQUAL "")
        message(FATAL_ERROR "playable guest omitted its frame or native PCM digest:\n${output}")
      endif()
      if(audio_hash STREQUAL playable_silent_hash)
        message(FATAL_ERROR "playable guest produced silent PCM for ${input_file}")
      endif()
      string(JOIN "|" signature "${frame_hash}" "${audio_hash}" "${input_edges}"
        "${player_x}" "${player_direction}" "${pitch_hex}")
      set(${out_signature} "${signature}" PARENT_SCOPE)
      set(${out_audio_hash} "${audio_hash}" PARENT_SCOPE)
    endfunction()

    if(CASE STREQUAL "playable_direct")
      schway__playable_run("${INPUTS}" 3 direct_result direct_audio)
      message(STATUS "playable direct runner: 900 guest frames, three rising edges, non-silent PCM")
    else()
      file(MAKE_DIRECTORY "${OUT}")
      file(WRITE "${OUT}/neutral.inputs" "1 p1=digital:.:128,128,128,128 p2=.\n")
      file(WRITE "${OUT}/held.inputs"
        "1 p1=digital:.:128,128,128,128 p2=.\n"
        "60 p1=digital:X:128,128,128,128 p2=.\n"
        "90 p1=digital:X:128,128,128,128 p2=.\n"
        "120 p1=digital:.:128,128,128,128 p2=.\n")
      file(WRITE "${OUT}/separated.inputs"
        "1 p1=digital:.:128,128,128,128 p2=.\n"
        "60 p1=digital:X:128,128,128,128 p2=.\n"
        "61 p1=digital:.:128,128,128,128 p2=.\n"
        "90 p1=digital:X:128,128,128,128 p2=.\n"
        "91 p1=digital:.:128,128,128,128 p2=.\n")
      schway__playable_run("${OUT}/neutral.inputs" 0 neutral_result neutral_audio)
      schway__playable_run("${OUT}/held.inputs" 1 held_result held_audio)
      schway__playable_run("${OUT}/separated.inputs" 2 separated_result separated_audio)
      if(neutral_result STREQUAL held_result OR held_result STREQUAL separated_result OR
         neutral_result STREQUAL separated_result OR neutral_audio STREQUAL held_audio OR
         held_audio STREQUAL separated_audio OR neutral_audio STREQUAL separated_audio)
        message(FATAL_ERROR "neutral, held, and separated inputs did not produce distinct score/pitch references")
      endif()
      message(STATUS "playable controls: neutral 0, held 1, separated 2 edges; position and pitch match score")
    endif()
  else()
    message(FATAL_ERROR "PlayableFixture.cmake: unknown script CASE '${CASE}'")
  endif()
  return()
endif()

function(schway__playable_register_tests)
  foreach(row IN ITEMS "direct|180" "controls|240")
    string(REPLACE "|" ";" fields "${row}")
    list(GET fields 0 case)
    list(GET fields 1 timeout)
    schway_add_test(NAME fixtures.playable.${case}
      COMMAND ${CMAKE_COMMAND} -DCASE=playable_${case}
        -DINPUTS=${PROJECT_SOURCE_DIR}/tests/fixtures/playable.inputs
        -DOUT=${PROJECT_BINARY_DIR}/tests/playable-${case}
        -DIMAGE=${PROJECT_BINARY_DIR}/fixtures/playable.exe
        -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
        -P ${PROJECT_SOURCE_DIR}/cmake/PlayableFixture.cmake
      LABELS fixtures portable TIMEOUT ${timeout})
  endforeach()
endfunction()
