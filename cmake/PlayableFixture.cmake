# The playable fixture's runner assertions and generated normal-boot disc.
function(schway__playable_check_pcm pcm_file expected_hash pcm_mode out_pairs)
  if(NOT EXISTS "${pcm_file}" OR IS_DIRECTORY "${pcm_file}")
    message(FATAL_ERROR "playable PCM capture is missing: ${pcm_file}")
  endif()
  file(SIZE "${pcm_file}" pcm_bytes)
  math(EXPR pcm_remainder "${pcm_bytes} % 4")
  if(pcm_bytes EQUAL 0 OR NOT pcm_remainder EQUAL 0)
    message(FATAL_ERROR "playable PCM capture has invalid byte length ${pcm_bytes}")
  endif()
  file(SHA256 "${pcm_file}" captured_pcm_hash)
  if(NOT captured_pcm_hash STREQUAL expected_hash)
    message(FATAL_ERROR "playable PCM capture digest does not match --hash-audio: ${pcm_file}")
  endif()
  file(READ "${pcm_file}" pcm_hex HEX)
  if(pcm_mode STREQUAL "nonzero" AND NOT pcm_hex MATCHES "[1-9a-fA-F]")
    message(FATAL_ERROR "playable guest PCM contains only zero samples: ${pcm_file}")
  elseif(pcm_mode STREQUAL "zero" AND pcm_hex MATCHES "[1-9a-fA-F]")
    message(FATAL_ERROR "playable silent control PCM contains nonzero samples: ${pcm_file}")
  endif()
  unset(pcm_hex)
  math(EXPR stereo_pairs "${pcm_bytes} / 4")
  set(${out_pairs} "${stereo_pairs}" PARENT_SCOPE)
endfunction()

if(CMAKE_SCRIPT_MODE_FILE)
  if(CASE STREQUAL "playable_direct" OR CASE STREQUAL "playable_controls")
    foreach(var RUN IMAGE INPUTS OUT)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "playable runner test requires ${var}")
      endif()
    endforeach()
    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    string(REPEAT "[0-9a-f]" 64 playable_digest_pattern)
    file(MAKE_DIRECTORY "${OUT}")
    set(playable_silent_pcm "${OUT}/silent.pcm")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --frames 901 --hash-audio
        --test-audio-file "${playable_silent_pcm}"
      RESULT_VARIABLE silent_rc OUTPUT_VARIABLE silent_output ERROR_VARIABLE silent_error)
    if(NOT silent_rc STREQUAL "0")
      message(FATAL_ERROR "could not establish the silent PCM control: ${silent_rc}\n${silent_output}${silent_error}")
    endif()
    string(REGEX MATCH "audio sha256 (${playable_digest_pattern})" silent_audio_line "${silent_output}")
    if(silent_audio_line STREQUAL "")
      message(FATAL_ERROR "silent PCM control omitted its audio digest:\n${silent_output}")
    endif()
    set(playable_silent_hash "${CMAKE_MATCH_1}")
    schway__playable_check_pcm("${playable_silent_pcm}" "${playable_silent_hash}" zero playable_silent_pairs)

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

      get_filename_component(input_stem "${input_file}" NAME_WE)
      set(playable_pcm "${OUT}/${input_stem}.pcm")
      execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --exe "${IMAGE}" --inputs "${input_file}"
          --frames 902 --stop-on mailbox --hash --hash-audio --test-audio-file "${playable_pcm}"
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
      schway__playable_check_pcm("${playable_pcm}" "${audio_hash}" nonzero playable_pcm_pairs)
      if(NOT playable_pcm_pairs EQUAL playable_silent_pairs)
        message(FATAL_ERROR "playable PCM capture length differs from the same-frame silent control")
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
  elseif(CASE STREQUAL "playable_disc" OR CASE STREQUAL "playable_repeat")
    foreach(var RUN BIOS DISC INPUTS OUT EXPECTED_FILE IMAGE)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "playable normal-disc test requires ${var}")
      endif()
    endforeach()
    foreach(path IN ITEMS "${BIOS}" "${DISC}" "${EXPECTED_FILE}")
      if(NOT EXISTS "${path}" OR IS_DIRECTORY "${path}")
        message(FATAL_ERROR "playable normal-disc input is missing: ${path}")
      endif()
    endforeach()
    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    file(READ "${EXPECTED_FILE}" expected_bios_sha256)
    string(STRIP "${expected_bios_sha256}" expected_bios_sha256)
    file(SHA256 "${BIOS}" actual_bios_sha256)
    if(NOT actual_bios_sha256 STREQUAL expected_bios_sha256)
      message(FATAL_ERROR "playable normal-disc BIOS digest mismatch: ${actual_bios_sha256}")
    endif()
    string(REGEX REPLACE "[.]cue$" ".bin" disc_image "${DISC}")
    if(NOT EXISTS "${disc_image}" OR IS_DIRECTORY "${disc_image}")
      message(FATAL_ERROR "playable normal-disc image is missing: ${disc_image}")
    endif()
    file(SIZE "${disc_image}" disc_image_size)
    if(disc_image_size GREATER 524288)
      message(FATAL_ERROR "playable disc image is ${disc_image_size} bytes, exceeds the 524288-byte cap")
    endif()
    file(STRINGS "${DISC}" disc_tracks REGEX "^ *TRACK ")
    list(LENGTH disc_tracks track_count)
    if(NOT track_count EQUAL 1 OR NOT disc_tracks STREQUAL "  TRACK 01 MODE2/2352")
      message(FATAL_ERROR "playable cue must contain only one MODE2/2352 data track: ${disc_tracks}")
    endif()
    get_filename_component(playable_disc_dir "${DISC}" DIRECTORY)
    set(disc_exe "${playable_disc_dir}/PLAY.EXE")
    set(disc_cnf "${playable_disc_dir}/SYSTEM.CNF")
    if(NOT EXISTS "${disc_exe}" OR NOT EXISTS "${disc_cnf}")
      message(FATAL_ERROR "playable disc directory lacks PLAY.EXE or SYSTEM.CNF")
    endif()
    file(SHA256 "${IMAGE}" direct_exe_sha256)
    file(SHA256 "${disc_exe}" disc_exe_sha256)
    if(NOT direct_exe_sha256 STREQUAL disc_exe_sha256)
      message(FATAL_ERROR "playable disc does not contain the same executable as the direct runner test")
    endif()
    file(READ "${disc_cnf}" disc_cnf_text)
    set(expected_cnf [=[BOOT = cdrom:\SWAY_000.01;1
TCB = 4
EVENT = 10
]=])
    if(NOT disc_cnf_text STREQUAL expected_cnf)
      message(FATAL_ERROR "playable disc SYSTEM.CNF is not the fixed LF boot recipe")
    endif()

    file(STRINGS "${INPUTS}" input_lines)
    set(cross_down FALSE)
    set(input_edges 0)
    set(first_cross_frame "")
    foreach(input_line IN LISTS input_lines)
      if(input_line MATCHES "^([0-9]+) p1=digital:([^:]+):")
        set(input_frame "${CMAKE_MATCH_1}")
        set(buttons "${CMAKE_MATCH_2}")
        if(buttons MATCHES "(^|,)X(,|$)")
          if(NOT cross_down)
            math(EXPR input_edges "${input_edges} + 1")
            if(first_cross_frame STREQUAL "")
              set(first_cross_frame "${input_frame}")
            endif()
          endif()
          set(cross_down TRUE)
        else()
          set(cross_down FALSE)
        endif()
      endif()
    endforeach()
    if(input_edges GREATER 3)
      message(FATAL_ERROR "playable normal-disc test has no mailbox expectation for ${input_edges} Cross edges")
    endif()
    set(player_x 128)
    set(player_direction 0)
    if(input_edges GREATER 0)
      foreach(edge RANGE 1 ${input_edges})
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
    if(player_direction EQUAL 0)
      set(direction_hex "00000000")
    else()
      set(direction_hex "00000001")
    endif()
    if(input_edges EQUAL 0)
      set(edge_hex "00000000")
      set(pitch_hex "00001000")
    elseif(input_edges EQUAL 1)
      set(edge_hex "00000001")
      set(pitch_hex "00001080")
    elseif(input_edges EQUAL 2)
      set(edge_hex "00000002")
      set(pitch_hex "00001100")
    else()
      set(edge_hex "00000003")
      set(pitch_hex "00001180")
    endif()
    set(playable_bound 1500)
    file(MAKE_DIRECTORY "${OUT}")
    if(CASE STREQUAL "playable_disc")
      set(no_controller_pcm "${OUT}/no-controller.pcm")
      execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --bios "${BIOS}"
          --disc "${DISC}" --boot full --frames ${playable_bound} --stop-on mailbox
          --hash --hash-audio --test-audio-file "${no_controller_pcm}"
        RESULT_VARIABLE no_controller_rc OUTPUT_VARIABLE no_controller_output
        ERROR_VARIABLE no_controller_error)
      string(APPEND no_controller_output "${no_controller_error}")
      if(NOT no_controller_rc STREQUAL "0")
        message(FATAL_ERROR "playable game did not stay responsive without a controller: ${no_controller_rc}\n${no_controller_output}")
      endif()
      foreach(line IN ITEMS
          "mailbox SWMB status=00 records=10"
          "mailbox 0001=504c4159"
          "mailbox 0002=00000384"
          "mailbox 0003=00000000"
          "mailbox 0004=00000000"
          "mailbox 0005=00000080"
          "mailbox 0006=00000000"
          "mailbox 000a=00001000")
        string(FIND "${no_controller_output}" "${line}\n" line_position)
        if(line_position EQUAL -1)
          message(FATAL_ERROR "playable no-controller boot missed mailbox row '${line}':\n${no_controller_output}")
        endif()
      endforeach()
      string(REPEAT "[0-9a-f]" 64 no_controller_digest_pattern)
      string(REGEX MATCH "audio sha256 (${no_controller_digest_pattern})" no_controller_audio_line
        "${no_controller_output}")
      set(no_controller_audio_hash "${CMAKE_MATCH_1}")
      if(no_controller_audio_line STREQUAL "")
        message(FATAL_ERROR "playable no-controller boot omitted native PCM digest:\n${no_controller_output}")
      endif()
      schway__playable_check_pcm("${no_controller_pcm}" "${no_controller_audio_hash}" nonzero
        no_controller_stereo_pairs)
      message(STATUS "playable no-controller boot: 900 guest frames, non-silent PCM, bounded SIO polls")
    endif()
    set(playable_pcm "${OUT}/playable.pcm")
    set(playable_command ${EMULATOR} "${RUN}" --region ntsc-u --bios "${BIOS}"
      --disc "${DISC}" --boot full --frames ${playable_bound}
      --inputs "${INPUTS}" --stop-on mailbox --hash --hash-audio
      --test-audio-file "${playable_pcm}")
    execute_process(COMMAND ${playable_command}
      RESULT_VARIABLE rc OUTPUT_VARIABLE output ERROR_VARIABLE error)
    string(APPEND output "${error}")
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "playable normal-ROM disc boot failed (cap=${playable_bound}): ${rc}\n${output}")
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
        message(FATAL_ERROR "playable normal-ROM guest missed schedule-derived row '${line}':\n${output}")
      endif()
    endforeach()
    string(REPEAT "[0-9a-f]" 64 playable_digest_pattern)
    string(REGEX MATCH "frame ([0-9]+) sha256 (${playable_digest_pattern})" frame_line "${output}")
    set(total_frames "${CMAKE_MATCH_1}")
    set(frame_hash "${CMAKE_MATCH_2}")
    string(REGEX MATCH "audio sha256 (${playable_digest_pattern})" audio_line "${output}")
    set(audio_hash "${CMAKE_MATCH_1}")
    if(frame_line STREQUAL "" OR audio_line STREQUAL "")
      message(FATAL_ERROR "playable normal-ROM guest omitted its frame or PCM digest:\n${output}")
    endif()
    schway__playable_check_pcm("${playable_pcm}" "${audio_hash}" nonzero playable_stereo_pairs)
    math(EXPR startup_frames "${total_frames} - 901")
    math(EXPR game_entry_frame "${startup_frames} + 1")
    if(startup_frames LESS 0 OR game_entry_frame GREATER_EQUAL first_cross_frame)
      message(FATAL_ERROR "playable game entry at host frame ${game_entry_frame} is not before the first scheduled Cross at ${first_cross_frame}")
    endif()
    set(playable_bios_control_pcm "${OUT}/bios-control.pcm")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --bios "${BIOS}"
        --frames "${total_frames}" --hash-audio
        --test-audio-file "${playable_bios_control_pcm}"
      RESULT_VARIABLE control_rc OUTPUT_VARIABLE control_output ERROR_VARIABLE control_error)
    if(NOT control_rc STREQUAL "0")
      message(FATAL_ERROR "could not establish same-BIOS PCM control: ${control_rc}\n${control_output}${control_error}")
    endif()
    string(REGEX MATCH "audio sha256 (${playable_digest_pattern})" control_line "${control_output}")
    set(bios_control_hash "${CMAKE_MATCH_1}")
    schway__playable_check_pcm("${playable_bios_control_pcm}" "${bios_control_hash}" any playable_bios_control_pairs)
    if(NOT playable_stereo_pairs EQUAL playable_bios_control_pairs)
      message(FATAL_ERROR "playable normal-disc PCM length differs from same-BIOS control")
    endif()
    if(control_line STREQUAL "" OR audio_hash STREQUAL bios_control_hash)
      message(FATAL_ERROR "playable normal-ROM guest audio matches the BIOS-only control")
    endif()
    file(WRITE "${OUT}/reference.txt"
      "startup_frames ${startup_frames}\ngame_entry_frame ${game_entry_frame}\n"
      "game_frames 900\nhost_frames ${total_frames}\nnative_stereo_pairs ${playable_stereo_pairs}\n"
      "bios_control_stereo_pairs ${playable_bios_control_pairs}\n"
      "frame_sha256 ${frame_hash}\naudio_sha256 ${audio_hash}\n"
      "bios_control_audio_sha256 ${bios_control_hash}\n")
    if(CASE STREQUAL "playable_repeat")
      execute_process(COMMAND ${playable_command}
        RESULT_VARIABLE repeat_rc OUTPUT_VARIABLE repeat_output ERROR_VARIABLE repeat_error)
      string(APPEND repeat_output "${repeat_error}")
      if(NOT repeat_rc STREQUAL "0" OR NOT repeat_output STREQUAL output)
        message(FATAL_ERROR "playable repeated normal-ROM reference differed: ${repeat_rc}\n${repeat_output}\nexpected:\n${output}")
      endif()
      message(STATUS "playable repeat: frame=${total_frames}, startup=${startup_frames}, audio=${audio_hash}")
    else()
      set(reference_png "${OUT}/playable-disc.png")
      execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --bios "${BIOS}"
        --disc "${DISC}" --boot full --frames ${playable_bound}
        --inputs "${INPUTS}" --stop-on mailbox --hash --hash-audio
        --png "${total_frames}:${reference_png}"
        RESULT_VARIABLE png_rc OUTPUT_VARIABLE png_output ERROR_VARIABLE png_error)
      string(APPEND png_output "${png_error}")
      if(NOT png_rc STREQUAL "0" OR NOT png_output STREQUAL output OR NOT EXISTS "${reference_png}")
        message(FATAL_ERROR "playable reference screenshot run differed or omitted its PNG: ${png_rc}\n${png_output}")
      endif()
      message(STATUS "playable normal boot: entry=${game_entry_frame}, game=900 frames, total=${total_frames}, audio=${audio_hash}")
    endif()
  else()
    message(FATAL_ERROR "PlayableFixture.cmake: unknown script CASE '${CASE}'")
  endif()
  return()
endif()

set(schway__playable_dir "${PROJECT_BINARY_DIR}/fixtures/playable")
set(schway__playable_xml "${schway__playable_dir}/playable.xml")
set(schway__playable_cnf "${schway__playable_dir}/SYSTEM.CNF")
set(schway__playable_exe "${schway__playable_dir}/PLAY.EXE")
set(schway__playable_bin "${schway__playable_dir}/playable.bin")
set(schway__playable_cue "${schway__playable_dir}/playable.cue")
file(MAKE_DIRECTORY "${schway__playable_dir}")
configure_file("${PROJECT_SOURCE_DIR}/tests/fixtures/playable.xml" "${schway__playable_xml}" COPYONLY)
file(CONFIGURE OUTPUT "${schway__playable_cnf}"
  CONTENT [=[BOOT = cdrom:\SWAY_000.01;1
TCB = 4
EVENT = 10
]=]
  NEWLINE_STYLE UNIX)
add_custom_command(OUTPUT "${schway__playable_bin}"
  BYPRODUCTS "${schway__playable_cue}" "${schway__playable_exe}"
  COMMAND "${CMAKE_COMMAND}" -E make_directory "${schway__playable_dir}"
  COMMAND "${CMAKE_COMMAND}" -E copy_if_different
    "${PROJECT_BINARY_DIR}/fixtures/playable.exe" "${schway__playable_exe}"
  COMMAND "${SCHWAYSTATION_MKPSXISO}" -q -y -o "${schway__playable_bin}" playable.xml
  COMMAND "${CMAKE_COMMAND}" "-DCUE=${schway__playable_cue}"
    -P "${PROJECT_SOURCE_DIR}/cmake/CanonicalizePlayableCue.cmake"
  WORKING_DIRECTORY "${schway__playable_dir}"
  DEPENDS schwaystation-mkpsxiso "${PROJECT_BINARY_DIR}/fixtures/playable.exe"
    "${schway__playable_xml}" "${schway__playable_cnf}"
    "${PROJECT_SOURCE_DIR}/cmake/CanonicalizePlayableCue.cmake"
  COMMENT "Build the single-track playable disc"
  VERBATIM)
add_custom_target(schwaystation-playable-fixture ALL DEPENDS "${schway__playable_bin}")

function(schway__playable_register_tests)
  # Each row is case|timeout|be32 seconds. The be32 figures are run 50360753693's measured
  # media-shard seconds, used as BE32_COST so the lane's four slots pack longest-first.
  foreach(row IN ITEMS "direct|180|270" "controls|240|800" "disc|300|1000" "repeat|360|700")
    string(REPLACE "|" ";" fields "${row}")
    list(GET fields 0 case)
    list(GET fields 1 timeout)
    list(GET fields 2 cost)
    # Fault prevented: the owned guest ignores controls, fails normal disc boot, or changes its frame/audio reference.
    schway_add_test(NAME fixtures.playable.${case}
      COMMAND ${CMAKE_COMMAND} -DCASE=playable_${case}
        -DINPUTS=${PROJECT_SOURCE_DIR}/tests/fixtures/playable.inputs
        -DOUT=${PROJECT_BINARY_DIR}/tests/playable-${case}
        -DIMAGE=${PROJECT_BINARY_DIR}/fixtures/playable.exe
        -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios.bin
        -DDISC=${PROJECT_BINARY_DIR}/fixtures/playable/playable.cue
        -DEXPECTED_FILE=${PROJECT_SOURCE_DIR}/tests/built/expected.txt
        -DRUN=$<TARGET_FILE:schwaystation-run-test> "-DEMULATOR=${schway__probe_emulator}"
        -P ${PROJECT_SOURCE_DIR}/cmake/PlayableFixture.cmake
      LABELS fixtures portable TIMEOUT ${timeout} BE32_COST ${cost})
  endforeach()
endfunction()
