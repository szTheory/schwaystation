cmake_minimum_required(VERSION 3.25)
set(HOST_FRAME_LIMIT 1500)
foreach(var RETROARCH CORE INFO TEMPLATE RA_DIR FRAMES SHOT)
  if("${${var}}" STREQUAL "")
    message(FATAL_ERROR "run_retroarch: -D${var} is required")
  endif()
endforeach()
if(MODE STREQUAL "game-av-capture" OR MODE STREQUAL "game")
  foreach(var VERIFY SYSTEM_BIOS CONTENT REFERENCE_PCM FFMPEG FFPROBE)
    if("${${var}}" STREQUAL "")
      message(FATAL_ERROR "run_retroarch: MODE=${MODE} requires -D${var}")
    endif()
  endforeach()
  foreach(path SYSTEM_BIOS CONTENT REFERENCE_PCM VERIFY FFMPEG FFPROBE)
    if(NOT EXISTS "${${path}}")
      message(FATAL_ERROR "run_retroarch: ${path} does not exist: ${${path}}")
    endif()
  endforeach()
endif()
if(MODE STREQUAL "game")
  foreach(var INPUTS INPUT_FRAME_OFFSET CAPTURE_FRAME_OFFSET VIDEO_INDEX_OFFSET SAMPLE_PREFIX_FRAMES RUNNER)
    if("${${var}}" STREQUAL "")
      message(FATAL_ERROR "run_retroarch: MODE=game requires -D${var}")
    endif()
  endforeach()
  if(NOT INPUT_FRAME_OFFSET MATCHES "^-?[0-9]+$")
    message(FATAL_ERROR "run_retroarch: INPUT_FRAME_OFFSET must be a decimal frame count")
  endif()
  if(NOT CAPTURE_FRAME_OFFSET MATCHES "^[0-9]+$")
    message(FATAL_ERROR "run_retroarch: CAPTURE_FRAME_OFFSET must be a nonnegative decimal frame count")
  endif()
  if(NOT VIDEO_INDEX_OFFSET MATCHES "^[0-9]+$")
    message(FATAL_ERROR "run_retroarch: VIDEO_INDEX_OFFSET must be a nonnegative decimal frame count")
  endif()
  if(NOT SAMPLE_PREFIX_FRAMES MATCHES "^[01]$")
    message(FATAL_ERROR "run_retroarch: SAMPLE_PREFIX_FRAMES must be zero or one")
  endif()
  if(NOT EXISTS "${INPUTS}")
    message(FATAL_ERROR "run_retroarch: INPUTS does not exist: ${INPUTS}")
  endif()
  if(NOT EXISTS "${RUNNER}")
    message(FATAL_ERROR "run_retroarch: RUNNER does not exist: ${RUNNER}")
  endif()
  if(NOT FRAMES MATCHES "^[0-9]+$" OR FRAMES LESS 1201 OR FRAMES GREATER HOST_FRAME_LIMIT)
    message(FATAL_ERROR "run_retroarch: MODE=game requires FRAMES from 1201 to ${HOST_FRAME_LIMIT}")
  endif()
  math(EXPR expected_movie_frames "${FRAMES} - 1")
endif()
file(REMOVE_RECURSE "${RA_DIR}")
foreach(sub home assets cache cores info logs playlists saves shots states system)
  file(MAKE_DIRECTORY "${RA_DIR}/${sub}")
endforeach()
set(AUDIO_ENABLE false)
set(GAME_AUDIO_CONFIG "")
set(GAME_INPUT_CONFIG "")
if(MODE STREQUAL "game-av-capture" OR MODE STREQUAL "game")
  set(AUDIO_ENABLE true)
  # The owned guest polls a digital controller before drawing. Select the
  # digital core device even when CI has no physical controller attached.
  set(GAME_INPUT_CONFIG [=[input_libretro_device_p1 = "1"]=])
  set(GAME_AUDIO_CONFIG [=[audio_out_rate = "44100"
audio_sync = "false"
audio_rate_control = "false"
audio_dsp_plugin = ""
audio_mixer_enable = "false"
audio_mixer_mute_enable = "false"
record_driver = "ffmpeg"
]=])
  set(AUDIO_FILE "${RA_DIR}/game.mkv")
  set(RECORD_CONFIG "${RA_DIR}/record.cfg")
  # Leave sample_rate unset so the pinned recorder preserves the core's native s16 stream.
  file(WRITE "${RECORD_CONFIG}" [=[format = matroska
vcodec = ffv1
acodec = pcm_s16le
pix_fmt = bgr0
frame_drop_ratio = 1
scale_factor = 1
threads = 1
]=])
endif()
configure_file("${TEMPLATE}" "${RA_DIR}/test.cfg" @ONLY)
if(AUDIO_ENABLE)
  file(READ "${RA_DIR}/test.cfg" test_config)
  string(REPLACE "audio_enable = \"false\"" "audio_enable = \"true\"" test_config "${test_config}")
  file(WRITE "${RA_DIR}/test.cfg" "${test_config}")
endif()
if(MODE STREQUAL "game-av-capture" OR MODE STREQUAL "game")
  string(REGEX MATCHALL "input_libretro_device_p1 = \"1\"" configured_pad_devices "${test_config}")
  list(LENGTH configured_pad_devices configured_pad_device_count)
  if(NOT configured_pad_device_count EQUAL 1)
    message(FATAL_ERROR "RetroArch game capture must set exactly one digital port-1 core device in its generated config")
  endif()
  message(STATUS "RetroArch game capture config selects a digital port-1 device")
endif()
file(COPY "${INFO}" DESTINATION "${RA_DIR}/info")
set(core_options)
if(NOT "${PROBE_CONTENT}" STREQUAL "")
  list(APPEND core_options "schwaystation_analog_mode = \"digital\"")
endif()
if(MODE STREQUAL "game-av-capture" OR MODE STREQUAL "game")
  list(APPEND core_options
    "schwaystation_bios = \"openbios.bin\""
    "schwaystation_boot = \"full\"")
endif()
if(core_options)
  string(JOIN "\n" core_options_text ${core_options})
  file(WRITE "${RA_DIR}/retroarch-core-options.cfg" "${core_options_text}\n")
endif()
if(NOT "${SYSTEM_BIOS}" STREQUAL "")
  file(COPY "${SYSTEM_BIOS}" DESTINATION "${RA_DIR}/system")
endif()
get_filename_component(shot_dir "${SHOT}" DIRECTORY)
file(MAKE_DIRECTORY "${shot_dir}")
if(NOT "${PROBE_CONTENT}" STREQUAL "" AND NOT EXISTS "${PROBE_CONTENT}")
  message(FATAL_ERROR "run_retroarch: PROBE_CONTENT does not exist")
endif()
if(MODE STREQUAL "run-ahead")
  # A run-ahead capture at frontend frame N shows the guest's frame N+1, so the
  # enabled capture must equal the runner's frame N+1 while the disabled control
  # equals frame N and cannot match N+1. Both logs must lack the frontend's
  # "Run-Ahead" warning, which appears when the core's states are not
  # deterministic.
  foreach(var PROBE_CONTENT VERIFY RUNNER)
    if("${${var}}" STREQUAL "")
      message(FATAL_ERROR "run_retroarch: MODE=run-ahead requires -D${var}")
    endif()
  endforeach()
  if(NOT FRAMES STREQUAL "60")
    message(FATAL_ERROR "run_retroarch: MODE=run-ahead requires FRAMES=60")
  endif()
  foreach(path PROBE_CONTENT VERIFY RUNNER)
    if(NOT EXISTS "${${path}}")
      message(FATAL_ERROR "run_retroarch: ${path} does not exist: ${${path}}")
    endif()
  endforeach()
  function(schway__run_ahead_bmp png bmp label)
    execute_process(COMMAND sips --deleteColorManagementProperties "${png}"
      RESULT_VARIABLE metadata_result OUTPUT_VARIABLE metadata_output ERROR_VARIABLE metadata_error)
    if(NOT metadata_result STREQUAL "0")
      message(FATAL_ERROR "sips could not normalize ${label} metadata (${metadata_result}): ${metadata_output}${metadata_error}")
    endif()
    execute_process(COMMAND sips -s format bmp "${png}" --out "${bmp}"
      RESULT_VARIABLE bmp_result OUTPUT_VARIABLE bmp_output ERROR_VARIABLE bmp_error)
    if(NOT bmp_result STREQUAL "0" OR NOT EXISTS "${bmp}")
      file(REMOVE "${bmp}")
      message(FATAL_ERROR "sips could not convert ${label} (${bmp_result}): ${bmp_output}${bmp_error}")
    endif()
  endfunction()

  file(READ "${RA_DIR}/test.cfg" base_config)
  file(WRITE "${RA_DIR}/test-enabled.cfg" "${base_config}
run_ahead_enabled = \"true\"
run_ahead_frames = \"1\"
run_ahead_secondary_instance = \"false\"
")
  file(WRITE "${RA_DIR}/test-disabled.cfg" "${base_config}
run_ahead_enabled = \"false\"
")

  set(enabled_png "${SHOT}.enabled.png")
  set(disabled_png "${SHOT}.disabled.png")
  file(REMOVE "${enabled_png}" "${disabled_png}")
  foreach(label enabled disabled)
    execute_process(
      COMMAND "${CMAKE_COMMAND}" -E env "HOME=${RA_DIR}/home" "CFFIXED_USER_HOME=${RA_DIR}/home"
        "${RETROARCH}" --verbose --config "${RA_DIR}/test-${label}.cfg" -L "${CORE}"
        "--max-frames=59" --max-frames-ss "--max-frames-ss-path=${${label}_png}" "${PROBE_CONTENT}"
      RESULT_VARIABLE run_result OUTPUT_VARIABLE run_output ERROR_VARIABLE run_error TIMEOUT 50)
    string(APPEND run_output "${run_error}")
    if(run_output MATCHES "\\[Run-Ahead\\]")
      message(FATAL_ERROR "RetroArch logged a Run-Ahead warning with the deterministic core during the ${label} run: ${run_output}")
    endif()
    string(SUBSTRING "${run_output}" 0 8192 run_output)
    file(WRITE "${RA_DIR}/run-ahead-${label}.log" "${run_output}")
    if(NOT run_result STREQUAL "0" OR NOT EXISTS "${${label}_png}")
      message(FATAL_ERROR "RetroArch run-ahead ${label} run failed (${run_result}) or wrote no screenshot: ${run_output}")
    endif()
  endforeach()

  set(runner59_png "${RA_DIR}/runner59.png")
  set(runner60_png "${RA_DIR}/runner60.png")
  file(REMOVE "${runner59_png}" "${runner60_png}")
  execute_process(COMMAND "${RUNNER}" --exe "${PROBE_CONTENT}" --frames 59
      --png "59:${runner59_png}"
    RESULT_VARIABLE runner59_result OUTPUT_VARIABLE runner59_output ERROR_VARIABLE runner59_error TIMEOUT 50)
  if(NOT runner59_result STREQUAL "0" OR NOT EXISTS "${runner59_png}")
    message(FATAL_ERROR "Runner could not capture frame 59 (${runner59_result}): ${runner59_output}${runner59_error}")
  endif()
  execute_process(COMMAND "${RUNNER}" --exe "${PROBE_CONTENT}" --frames 60
      --png "60:${runner60_png}"
    RESULT_VARIABLE runner60_result OUTPUT_VARIABLE runner60_output ERROR_VARIABLE runner60_error TIMEOUT 50)
  if(NOT runner60_result STREQUAL "0" OR NOT EXISTS "${runner60_png}")
    message(FATAL_ERROR "Runner could not capture frame 60 (${runner60_result}): ${runner60_output}${runner60_error}")
  endif()

  set(enabled_bmp "${RA_DIR}/run-ahead-enabled.bmp")
  set(disabled_bmp "${RA_DIR}/run-ahead-disabled.bmp")
  set(runner59_bmp "${RA_DIR}/runner59.bmp")
  set(runner60_bmp "${RA_DIR}/runner60.bmp")
  file(REMOVE "${enabled_bmp}" "${disabled_bmp}" "${runner59_bmp}" "${runner60_bmp}")
  schway__run_ahead_bmp("${enabled_png}" "${enabled_bmp}" "run-ahead enabled capture")
  schway__run_ahead_bmp("${disabled_png}" "${disabled_bmp}" "run-ahead disabled capture")
  schway__run_ahead_bmp("${runner59_png}" "${runner59_bmp}" "runner frame 59")
  schway__run_ahead_bmp("${runner60_png}" "${runner60_bmp}" "runner frame 60")

  execute_process(COMMAND python3 "${VERIFY}" distinct "${runner59_bmp}" "${runner60_bmp}"
    RESULT_VARIABLE distinct_result OUTPUT_VARIABLE distinct_output ERROR_VARIABLE distinct_error)
  if(NOT distinct_result STREQUAL "0")
    message(FATAL_ERROR "Run-ahead runner frames 59 and 60 are not distinct, so the offset control is vacuous: ${distinct_output}${distinct_error}")
  endif()
  execute_process(COMMAND python3 "${VERIFY}" compare "${runner60_bmp}" "${enabled_bmp}" 256 240
    RESULT_VARIABLE enabled_result OUTPUT_VARIABLE enabled_output ERROR_VARIABLE enabled_error)
  if(NOT enabled_result STREQUAL "0")
    message(FATAL_ERROR "Run-ahead enabled capture did not equal runner frame 60: ${enabled_output}${enabled_error}")
  endif()
  execute_process(COMMAND python3 "${VERIFY}" compare "${runner59_bmp}" "${disabled_bmp}" 256 240
    RESULT_VARIABLE disabled_match_result OUTPUT_VARIABLE disabled_match_output ERROR_VARIABLE disabled_match_error)
  if(NOT disabled_match_result STREQUAL "0")
    message(FATAL_ERROR "Run-ahead disabled capture did not equal runner frame 59: ${disabled_match_output}${disabled_match_error}")
  endif()
  execute_process(COMMAND python3 "${VERIFY}" compare "${runner60_bmp}" "${disabled_bmp}" 256 240
    RESULT_VARIABLE disabled_offset_result OUTPUT_VARIABLE disabled_offset_output ERROR_VARIABLE disabled_offset_error)
  if(disabled_offset_result STREQUAL "0")
    message(FATAL_ERROR "Run-ahead disabled capture matched runner frame 60, so the one-frame offset cannot be proven")
  endif()
  message(STATUS "RetroArch run-ahead: enabled capture matched runner frame 60; disabled capture matched frame 59 and differed from 60; no Run-Ahead warning")
  return()
endif()
set(modes run)
if(MODE STREQUAL "game-av-capture")
  set(modes game)
  set(recording_args --record "${AUDIO_FILE}")
  list(APPEND recording_args --recordconfig "${RECORD_CONFIG}")
  file(REMOVE "${AUDIO_FILE}")
elseif(MODE STREQUAL "game")
  set(modes game)
  set(recording_args --record "${AUDIO_FILE}")
  list(APPEND recording_args --recordconfig "${RECORD_CONFIG}")
  file(REMOVE "${AUDIO_FILE}" "${SHOT}.game.png")
elseif(MODE STREQUAL "cards")
  set(cards "${RA_DIR}/saves/memcard_roundtrip.srm" "${RA_DIR}/saves/memcard_roundtrip.1.mcr")
  if(EXISTS "${RA_DIR}/saves/memcard_roundtrip.srm" OR EXISTS "${RA_DIR}/saves/memcard_roundtrip.1.mcr")
    message(FATAL_ERROR "Card test started with preseeded saves")
  endif()
  set(modes card1 card2)
  file(REMOVE "${SHOT}.card1.png" "${SHOT}.card2.png")
elseif(NOT "${PROBE_CONTENT}" STREQUAL "")
  set(modes record 59 60)
  file(REMOVE "${SHOT}.record.png" "${SHOT}.59.png" "${SHOT}.60.png")
else()
  file(REMOVE "${SHOT}")
endif()
set(content_args "${CONTENT}")
if(NOT "${PROBE_CONTENT}" STREQUAL "")
  set(content_args "${PROBE_CONTENT}")
endif()
if(MODE STREQUAL "game-av-capture" OR MODE STREQUAL "game")
  get_filename_component(ffmpeg_bin_dir "${FFMPEG}" DIRECTORY)
  get_filename_component(ffmpeg_prefix "${ffmpeg_bin_dir}" DIRECTORY)
  set(ffmpeg_lib_dir "${ffmpeg_prefix}/lib")
  if(APPLE)
    set(media_env "DYLD_LIBRARY_PATH=${ffmpeg_lib_dir}")
  elseif(WIN32)
    set(media_env "PATH=${ffmpeg_bin_dir};$ENV{PATH}")
  else()
    set(media_env "LD_LIBRARY_PATH=${ffmpeg_lib_dir}")
  endif()
endif()
function(schway__retroarch_png_to_bmp png raw_bmp bmp label)
  execute_process(COMMAND sips --deleteColorManagementProperties "${png}"
    RESULT_VARIABLE metadata_result OUTPUT_VARIABLE metadata_output ERROR_VARIABLE metadata_error)
  if(NOT metadata_result STREQUAL "0")
    message(FATAL_ERROR "sips could not normalize ${label} metadata (${metadata_result}): ${metadata_output}${metadata_error}")
  endif()
  execute_process(COMMAND sips -s format bmp "${png}" --out "${raw_bmp}"
    RESULT_VARIABLE bmp_result OUTPUT_VARIABLE bmp_output ERROR_VARIABLE bmp_error)
  if(NOT bmp_result STREQUAL "0" OR NOT EXISTS "${raw_bmp}")
    file(REMOVE "${raw_bmp}")
    message(FATAL_ERROR "sips could not convert ${label} (${bmp_result}): ${bmp_output}${bmp_error}")
  endif()
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_env}" "${FFMPEG}"
      -hide_banner -v error -i "${raw_bmp}"
      -vf scale=320:240:flags=neighbor -frames:v 1 -y "${bmp}"
    RESULT_VARIABLE scale_result OUTPUT_VARIABLE scale_output ERROR_VARIABLE scale_error)
  file(REMOVE "${raw_bmp}")
  if(NOT scale_result STREQUAL "0" OR NOT EXISTS "${bmp}")
    message(FATAL_ERROR "Pinned FFmpeg could not normalize ${label} (${scale_result}): ${scale_output}${scale_error}")
  endif()
endfunction()
if(MODE STREQUAL "game")
  set(neutral_movie "${RA_DIR}/neutral.bsv")
  set(neutral_shot "${SHOT}.neutral.png")
  file(REMOVE "${neutral_movie}" "${neutral_shot}")
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E env "HOME=${RA_DIR}/home" "CFFIXED_USER_HOME=${RA_DIR}/home"
      "${RETROARCH}" --verbose --config "${RA_DIR}/test.cfg" -L "${CORE}"
      "--record-replay=${neutral_movie}" "--max-frames=${FRAMES}"
      --max-frames-ss "--max-frames-ss-path=${neutral_shot}" "${CONTENT}"
    RESULT_VARIABLE seed_result OUTPUT_VARIABLE seed_log ERROR_VARIABLE seed_error TIMEOUT 50)
  string(APPEND seed_log "${seed_error}")
  string(LENGTH "${seed_log}" seed_log_length)
  if(seed_log_length GREATER 8192)
    math(EXPR seed_log_start "${seed_log_length} - 8192")
    string(SUBSTRING "${seed_log}" ${seed_log_start} 8192 seed_log)
  endif()
  file(WRITE "${RA_DIR}/neutral.log" "${seed_log}")
  if(NOT seed_result STREQUAL "0" OR NOT EXISTS "${neutral_movie}" OR NOT EXISTS "${neutral_shot}")
    message(FATAL_ERROR "RetroArch neutral game seed failed (${seed_result}); BSV or screenshot missing. Log:\n${seed_log}")
  endif()
  set(playable_movie "${RA_DIR}/playable.bsv")
  execute_process(COMMAND python3 "${VERIFY}" schedule-bsv "${neutral_movie}" "${INPUTS}"
      "${playable_movie}" "${INPUT_FRAME_OFFSET}" "${expected_movie_frames}"
    RESULT_VARIABLE schedule_result OUTPUT_VARIABLE schedule_output ERROR_VARIABLE schedule_error)
  if(NOT schedule_result STREQUAL "0")
    message(FATAL_ERROR "Could not transform the neutral BSV from the canonical schedule (${schedule_result}): ${schedule_output}${schedule_error}")
  endif()
  string(REGEX MATCH "first_cross_frame=([0-9]+)" first_cross_match "${schedule_output}")
  if(first_cross_match STREQUAL "")
    message(FATAL_ERROR "Canonical schedule omitted its first Cross frame: ${schedule_output}")
  endif()
  set(first_cross_frame "${CMAKE_MATCH_1}")
  math(EXPR first_cross_capture_frame "${first_cross_frame} - ${INPUT_FRAME_OFFSET} + 1")
  if(first_cross_capture_frame LESS 2 OR first_cross_capture_frame GREATER FRAMES)
    message(FATAL_ERROR "First Cross maps to captured frame ${first_cross_capture_frame}, outside the bounded capture or lacking a preceding frame")
  endif()
  execute_process(COMMAND python3 "${VERIFY}" normalize-bsv "${playable_movie}" "${INPUTS}" "${INPUT_FRAME_OFFSET}"
      "${expected_movie_frames}"
    RESULT_VARIABLE normalize_result OUTPUT_VARIABLE normalize_output ERROR_VARIABLE normalize_error)
  if(NOT normalize_result STREQUAL "0")
    message(FATAL_ERROR "Canonical BSV replay did not normalize to the runner schedule (${normalize_result}): ${normalize_output}${normalize_error}")
  endif()
  message(STATUS "RetroArch canonical input replay: ${schedule_output}${normalize_output}")
  math(EXPR shifted_offset "${INPUT_FRAME_OFFSET} + 1")
  set(shifted_movie "${RA_DIR}/shifted.bsv")
  execute_process(COMMAND python3 "${VERIFY}" schedule-bsv "${neutral_movie}" "${INPUTS}"
      "${shifted_movie}" "${shifted_offset}" "${expected_movie_frames}"
    RESULT_VARIABLE shifted_schedule_result OUTPUT_VARIABLE shifted_schedule_output ERROR_VARIABLE shifted_schedule_error)
  if(NOT shifted_schedule_result STREQUAL "0")
    message(FATAL_ERROR "Could not create the one-frame shifted input control (${shifted_schedule_result}): ${shifted_schedule_output}${shifted_schedule_error}")
  endif()
  execute_process(COMMAND python3 "${VERIFY}" normalize-bsv "${shifted_movie}" "${INPUTS}" "${INPUT_FRAME_OFFSET}"
      "${expected_movie_frames}"
    RESULT_VARIABLE shifted_normalize_result OUTPUT_VARIABLE shifted_normalize_output ERROR_VARIABLE shifted_normalize_error)
  set(shifted_control_output "${shifted_normalize_output}${shifted_normalize_error}")
  if(shifted_normalize_result STREQUAL "0" OR NOT shifted_control_output MATCHES "input snapshot differs at movie frame")
    message(FATAL_ERROR "One-frame shifted schedule control was not rejected for its input-frame mismatch: ${shifted_control_output}")
  endif()
  message(STATUS "One-frame shifted schedule rejected: ${shifted_control_output}")
endif()
if(MODE STREQUAL "game")
  # Load the exact normal-disc BSV checkpoint and compare one short replay-only
  # run before starting the expensive FFmpeg capture. This distinguishes a
  # core/checkpoint output failure from a replay-plus-recorder interaction.
  set(replay_probe_frames 60)
  math(EXPR replay_probe_runner_frame "${replay_probe_frames} + ${CAPTURE_FRAME_OFFSET}")
  set(replay_probe_shot "${RA_DIR}/replay-preflight.png")
  set(replay_probe_raw_bmp "${RA_DIR}/replay-preflight-native.bmp")
  set(replay_probe_bmp "${RA_DIR}/replay-preflight.bmp")
  set(replay_probe_runner_png "${RA_DIR}/runner-replay-preflight.png")
  set(replay_probe_runner_raw_bmp "${RA_DIR}/runner-replay-preflight-native.bmp")
  set(replay_probe_runner_bmp "${RA_DIR}/runner-replay-preflight.bmp")
  file(REMOVE "${replay_probe_shot}" "${replay_probe_raw_bmp}" "${replay_probe_bmp}"
    "${replay_probe_runner_png}" "${replay_probe_runner_raw_bmp}" "${replay_probe_runner_bmp}")
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E env "HOME=${RA_DIR}/home" "CFFIXED_USER_HOME=${RA_DIR}/home"
      "${RETROARCH}" --verbose --config "${RA_DIR}/test.cfg" -L "${CORE}"
      "--play-replay=${playable_movie}" "--max-frames=${replay_probe_frames}"
      --max-frames-ss "--max-frames-ss-path=${replay_probe_shot}" "${CONTENT}"
    RESULT_VARIABLE replay_probe_result OUTPUT_VARIABLE replay_probe_output
    ERROR_VARIABLE replay_probe_error TIMEOUT 50)
  string(APPEND replay_probe_output "${replay_probe_error}")
  string(LENGTH "${replay_probe_output}" replay_probe_output_length)
  if(replay_probe_output_length GREATER 8192)
    math(EXPR replay_probe_output_start "${replay_probe_output_length} - 8192")
    string(SUBSTRING "${replay_probe_output}" ${replay_probe_output_start} 8192 replay_probe_output)
  endif()
  file(WRITE "${RA_DIR}/replay-preflight.log" "${replay_probe_output}")
  if(NOT replay_probe_result STREQUAL "0" OR NOT EXISTS "${replay_probe_shot}")
    message(FATAL_ERROR "RetroArch replay-only preflight failed (${replay_probe_result}) or wrote no screenshot: ${replay_probe_output}")
  endif()
  execute_process(COMMAND "${RUNNER}" --region ntsc-u --bios "${SYSTEM_BIOS}"
      --disc "${CONTENT}" --boot full --frames "${replay_probe_runner_frame}" --inputs "${INPUTS}"
      --png "${replay_probe_runner_frame}:${replay_probe_runner_png}"
    RESULT_VARIABLE replay_runner_result OUTPUT_VARIABLE replay_runner_output
    ERROR_VARIABLE replay_runner_error TIMEOUT 50)
  if(NOT replay_runner_result STREQUAL "0" OR NOT EXISTS "${replay_probe_runner_png}")
    message(FATAL_ERROR "Runner could not capture replay-only preflight frame ${replay_probe_runner_frame} (${replay_runner_result}): ${replay_runner_output}${replay_runner_error}")
  endif()
  schway__retroarch_png_to_bmp("${replay_probe_shot}" "${replay_probe_raw_bmp}"
    "${replay_probe_bmp}" "replay-only screenshot")
  schway__retroarch_png_to_bmp("${replay_probe_runner_png}" "${replay_probe_runner_raw_bmp}"
    "${replay_probe_runner_bmp}" "replay-only runner reference")
  execute_process(COMMAND python3 "${VERIFY}" compare "${replay_probe_runner_bmp}" "${replay_probe_bmp}" 320 240
    RESULT_VARIABLE replay_compare_result OUTPUT_VARIABLE replay_compare_output ERROR_VARIABLE replay_compare_error)
  if(NOT replay_compare_result STREQUAL "0")
    file(STRINGS "${RA_DIR}/neutral.log" seed_state_log_lines
      REGEX "[Ss]erial|[Ss]tate|[Ww]arning|[Ee]rror|[Ff]ailed"
      LIMIT_COUNT 80)
    if(seed_state_log_lines)
      string(REPLACE ";" "\n" seed_state_log_summary "${seed_state_log_lines}")
    else()
      set(seed_state_log_summary "no state or serialization warning lines")
    endif()
    file(STRINGS "${RA_DIR}/replay-preflight.log" replay_probe_log_lines
      REGEX "[Rr]eplay|[Uu]nserial|[Dd]eserial|[Ss]tate|[Ww]arning|[Ee]rror|[Ff]ailed"
      LIMIT_COUNT 80)
    if(replay_probe_log_lines)
      string(REPLACE ";" "\n" replay_probe_log_summary "${replay_probe_log_lines}")
    else()
      set(replay_probe_log_summary "no replay or core-state warning lines")
    endif()
    message(FATAL_ERROR "RetroArch replay-only preflight differed from runner frame ${replay_probe_runner_frame}: ${replay_compare_output}${replay_compare_error}\nRetroArch neutral seed state/serialization diagnostics:\n${seed_state_log_summary}\nRetroArch replay-only/state diagnostics:\n${replay_probe_log_summary}")
  endif()
  file(REMOVE "${replay_probe_shot}" "${replay_probe_bmp}" "${replay_probe_runner_png}"
    "${replay_probe_runner_bmp}")
  message(STATUS "RetroArch replay-only preflight matched runner frame ${replay_probe_runner_frame}: ${replay_compare_output}")
endif()
foreach(mode IN LISTS modes)
  set(run_shot "${SHOT}.${mode}.png")
  set(frames "${FRAMES}")
  set(movie_args)
  if(MODE STREQUAL "game")
    set(movie_args "--play-replay=${RA_DIR}/playable.bsv")
  endif()
  if(MODE STREQUAL "cards")
    set(frames 120)
  elseif(mode STREQUAL "record")
    set(frames 60)
    set(movie_args "--record-replay=${RA_DIR}/probe.bsv")
  elseif(mode MATCHES "^[0-9]+$")
    set(frames "${mode}")
    set(movie_args "--play-replay=${RA_DIR}/probe.cross.bsv")
  endif()
  if(mode STREQUAL "run")
    set(run_shot "${SHOT}")
  endif()
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E env "HOME=${RA_DIR}/home" "CFFIXED_USER_HOME=${RA_DIR}/home"
      "${RETROARCH}" --verbose --config "${RA_DIR}/test.cfg" -L "${CORE}"
      ${movie_args} ${recording_args} "--max-frames=${frames}" --max-frames-ss "--max-frames-ss-path=${run_shot}" ${content_args}
    RESULT_VARIABLE result OUTPUT_VARIABLE log ERROR_VARIABLE log TIMEOUT 50)
  string(SUBSTRING "${log}" 0 8192 log)
  file(WRITE "${RA_DIR}/${mode}.log" "${log}")
  if(NOT result STREQUAL "0" OR NOT EXISTS "${run_shot}")
    message(FATAL_ERROR "RetroArch ${mode} exited '${result}' or wrote no screenshot at ${run_shot}. Log:\n${log}")
  endif()
  file(SIZE "${run_shot}" size)
  message(STATUS "RetroArch ${mode} requested ${frames} frames and wrote ${run_shot} (${size} bytes)")
  if(MODE STREQUAL "cards")
    set(expected_slots "01;02")
    if(mode STREQUAL "card2")
      set(expected_slots "02;03")
    endif()
    foreach(card expected IN ZIP_LISTS cards expected_slots)
      file(SIZE "${card}" card_size)
      file(READ "${card}" counter OFFSET 128 LIMIT 1 HEX)
      if(NOT card_size EQUAL 131072 OR NOT counter STREQUAL "${expected}")
        message(FATAL_ERROR "${mode} ${card}: size=${card_size}, counter=${counter}, expected 131072/${expected}")
      endif()
      message(STATUS "RetroArch ${mode} card ${card}: ${card_size} bytes, counter ${counter}")
    endforeach()
  endif()
  if(mode STREQUAL "record")
    execute_process(COMMAND python3 "${VERIFY}" patch "${RA_DIR}/probe.bsv" "${RA_DIR}/probe.cross.bsv"
      RESULT_VARIABLE patch_result)
    if(NOT patch_result STREQUAL "0")
      message(FATAL_ERROR "Could not safely set Cross in the final replay frame")
    endif()
  endif()
endforeach()
if(MODE STREQUAL "game-av-capture" OR MODE STREQUAL "game")
  if(NOT EXISTS "${AUDIO_FILE}")
    message(FATAL_ERROR "RetroArch FFmpeg game recording produced no Matroska file")
  endif()
  file(SIZE "${REFERENCE_PCM}" expected_audio_bytes)
  math(EXPR max_audio_bytes "${FRAMES} * 887 * 4 + 4096")
  math(EXPR max_container_bytes "${FRAMES} * 320 * 240 * 4 + ${max_audio_bytes} + 1048576")
  file(SIZE "${AUDIO_FILE}" container_bytes)
  if(container_bytes LESS 1024 OR container_bytes GREATER max_container_bytes)
    message(FATAL_ERROR "RetroArch Matroska size ${container_bytes} is outside the bounded game capture contract")
  endif()
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_env}" "${FFPROBE}"
      -v error -show_entries format=format_name -of default=noprint_wrappers=1:nokey=1 "${AUDIO_FILE}"
    RESULT_VARIABLE format_result OUTPUT_VARIABLE format_output ERROR_VARIABLE format_error)
  string(STRIP "${format_output}" format_output)
  if(NOT format_result STREQUAL "0" OR NOT format_output MATCHES "^matroska")
    message(FATAL_ERROR "Pinned FFprobe rejected the finalized Matroska recording (${format_result}): ${format_output}${format_error}")
  endif()
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_env}" "${FFPROBE}"
      -v error -count_frames
      -show_entries stream=codec_type,codec_name,pix_fmt,width,height,nb_read_frames,sample_rate,channels,bits_per_sample
      -of json "${AUDIO_FILE}"
    RESULT_VARIABLE streams_result OUTPUT_VARIABLE streams_output ERROR_VARIABLE streams_error)
  if(NOT streams_result STREQUAL "0")
    message(FATAL_ERROR "Pinned FFprobe rejected the Matroska streams (${streams_result}): ${streams_error}")
  endif()
  string(JSON stream_count ERROR_VARIABLE streams_json_error LENGTH "${streams_output}" streams)
  if(streams_json_error OR NOT stream_count EQUAL 2)
    message(FATAL_ERROR "Pinned FFprobe did not report exactly two streams (${streams_json_error}): ${streams_output}")
  endif()
  string(JSON first_stream_type ERROR_VARIABLE first_stream_error GET "${streams_output}" streams 0 codec_type)
  string(JSON second_stream_type ERROR_VARIABLE second_stream_error GET "${streams_output}" streams 1 codec_type)
  if(first_stream_error OR second_stream_error OR
     NOT ((first_stream_type STREQUAL "video" AND second_stream_type STREQUAL "audio") OR
          (first_stream_type STREQUAL "audio" AND second_stream_type STREQUAL "video")))
    message(FATAL_ERROR "Pinned FFprobe did not report one video and one audio stream: ${streams_output}")
  endif()
  if(first_stream_type STREQUAL "video")
    set(video_index 0)
    set(audio_index 1)
  else()
    set(video_index 1)
    set(audio_index 0)
  endif()
  string(JSON video_codec GET "${streams_output}" streams ${video_index} codec_name)
  string(JSON video_pixel_format GET "${streams_output}" streams ${video_index} pix_fmt)
  string(JSON video_width GET "${streams_output}" streams ${video_index} width)
  string(JSON video_height GET "${streams_output}" streams ${video_index} height)
  string(JSON video_frames GET "${streams_output}" streams ${video_index} nb_read_frames)
  if(NOT video_codec STREQUAL "ffv1" OR NOT video_pixel_format STREQUAL "bgr0" OR
     NOT video_width STREQUAL "320" OR NOT video_height STREQUAL "240" OR
     NOT video_frames STREQUAL "${FRAMES}")
    set(replay_log_summary "unavailable")
    if(MODE STREQUAL "game" AND EXISTS "${RA_DIR}/game.log")
      file(STRINGS "${RA_DIR}/game.log" replay_log_lines
        REGEX "[Rr]eplay|[Uu]nserial|[Dd]eserial|[Ss]tate|[Ww]arning|[Ee]rror|[Ff]ailed"
        LIMIT_COUNT 80)
      if(replay_log_lines)
        string(REPLACE ";" "\n" replay_log_summary "${replay_log_lines}")
      else()
        set(replay_log_summary "no replay or core-state warning lines")
      endif()
    endif()
    message(FATAL_ERROR "Pinned FFprobe video contract differed: ${streams_output}\nRetroArch replay/state diagnostics:\n${replay_log_summary}")
  endif()
  set(video_output "codec=${video_codec},pix_fmt=${video_pixel_format},width=${video_width},height=${video_height},frames=${video_frames}")
  string(JSON audio_codec GET "${streams_output}" streams ${audio_index} codec_name)
  string(JSON audio_rate GET "${streams_output}" streams ${audio_index} sample_rate)
  string(JSON audio_channels GET "${streams_output}" streams ${audio_index} channels)
  string(JSON audio_bits GET "${streams_output}" streams ${audio_index} bits_per_sample)
  if(NOT audio_codec STREQUAL "pcm_s16le" OR NOT audio_rate STREQUAL "44100" OR
     NOT audio_channels STREQUAL "2" OR NOT audio_bits STREQUAL "16")
    message(FATAL_ERROR "Pinned FFprobe audio contract differed: ${streams_output}")
  endif()
  set(audio_output "codec=${audio_codec},rate=${audio_rate},channels=${audio_channels},bits=${audio_bits}")
  set(raw_pcm "${RA_DIR}/game.pcm")
  execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_env}" "${FFMPEG}"
      -hide_banner -v error -i "${AUDIO_FILE}" -map 0:a:0 -c:a copy -f s16le "${raw_pcm}"
    RESULT_VARIABLE extract_audio_result OUTPUT_VARIABLE extract_audio_output ERROR_VARIABLE extract_audio_error)
  if(NOT extract_audio_result STREQUAL "0")
    message(FATAL_ERROR "Pinned FFmpeg could not extract unchanged PCM (${extract_audio_result}): ${extract_audio_output}${extract_audio_error}")
  endif()
  foreach(frame IN ITEMS 600 1200)
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_env}" "${FFMPEG}"
        -hide_banner -v error -i "${AUDIO_FILE}" -map 0:v:0 "-vf" "select=eq(n\\,${frame})"
        -vsync 0 -frames:v 1 -y "${SHOT}.${frame}.bmp"
      RESULT_VARIABLE frame_result OUTPUT_VARIABLE frame_output ERROR_VARIABLE frame_error)
    if(NOT frame_result STREQUAL "0" OR NOT EXISTS "${SHOT}.${frame}.bmp")
      message(FATAL_ERROR "Pinned FFmpeg could not decode captured video frame ${frame} (${frame_result}): ${frame_output}${frame_error}")
    endif()
  endforeach()
  execute_process(COMMAND python3 "${VERIFY}" distinct "${SHOT}.600.bmp" "${SHOT}.1200.bmp"
    RESULT_VARIABLE distinct_result OUTPUT_VARIABLE distinct_output ERROR_VARIABLE distinct_error)
  if(NOT distinct_result STREQUAL "0")
    message(FATAL_ERROR "RetroArch game capture frames were not valid and distinct: ${distinct_output}${distinct_error}")
  endif()
  if(MODE STREQUAL "game")
  math(EXPR frame_before_cross "${first_cross_capture_frame} - 1")
  math(EXPR pre_edge_runner_frame "${frame_before_cross} + ${CAPTURE_FRAME_OFFSET}")
  math(EXPR cross_runner_frame "${first_cross_capture_frame} + ${CAPTURE_FRAME_OFFSET}")
  set(edge_summary "")
  set(edge_alignment_failures "")
  foreach(frame IN ITEMS "${frame_before_cross}" "${first_cross_capture_frame}")
    math(EXPR expected_runner_frame "${frame} + ${CAPTURE_FRAME_OFFSET}")
    set(runner_png "${RA_DIR}/runner-${expected_runner_frame}.png")
    set(runner_raw_bmp "${RA_DIR}/runner-${expected_runner_frame}-native.bmp")
    set(runner_bmp "${RA_DIR}/runner-${expected_runner_frame}.bmp")
    set(captured_bmp "${SHOT}.${frame}.bmp")
    file(REMOVE "${runner_png}" "${runner_raw_bmp}" "${runner_bmp}" "${captured_bmp}")
    execute_process(COMMAND "${RUNNER}" --region ntsc-u --bios "${SYSTEM_BIOS}"
        --disc "${CONTENT}" --boot full --frames "${expected_runner_frame}" --inputs "${INPUTS}"
        --png "${expected_runner_frame}:${runner_png}"
      RESULT_VARIABLE runner_frame_result OUTPUT_VARIABLE runner_frame_output
      ERROR_VARIABLE runner_frame_error TIMEOUT 50)
    if(NOT runner_frame_result STREQUAL "0" OR NOT EXISTS "${runner_png}")
      message(FATAL_ERROR "Runner could not capture canonical frame ${expected_runner_frame} for host capture ${frame} (${runner_frame_result}): ${runner_frame_output}${runner_frame_error}")
    endif()
    schway__retroarch_png_to_bmp("${runner_png}" "${runner_raw_bmp}" "${runner_bmp}"
      "runner frame ${expected_runner_frame}")
    math(EXPR video_index "${frame} - 1")
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env "${media_env}" "${FFMPEG}"
        -hide_banner -v error -i "${AUDIO_FILE}" -map 0:v:0
        "-vf" "select=eq(n\\,${video_index})" -vsync 0 -frames:v 1 -y "${captured_bmp}"
      RESULT_VARIABLE captured_frame_result OUTPUT_VARIABLE captured_frame_output ERROR_VARIABLE captured_frame_error)
    if(NOT captured_frame_result STREQUAL "0" OR NOT EXISTS "${captured_bmp}")
      message(FATAL_ERROR "Pinned FFmpeg could not decode the captured global frame ${frame} (${captured_frame_result}): ${captured_frame_output}${captured_frame_error}")
    endif()
    execute_process(COMMAND python3 "${VERIFY}" compare "${runner_bmp}" "${captured_bmp}" 320 240
      RESULT_VARIABLE alignment_result OUTPUT_VARIABLE alignment_output ERROR_VARIABLE alignment_error)
    if(NOT alignment_result STREQUAL "0")
      set(neighbor_summary "adjacent_runner_frames=")
      foreach(delta IN ITEMS -1 1)
        math(EXPR neighbor_frame "${expected_runner_frame} + ${delta}")
        set(neighbor_png "${RA_DIR}/runner-${expected_runner_frame}-adjacent-${neighbor_frame}.png")
        set(neighbor_raw_bmp "${RA_DIR}/runner-${expected_runner_frame}-adjacent-${neighbor_frame}-native.bmp")
        set(neighbor_bmp "${RA_DIR}/runner-${expected_runner_frame}-adjacent-${neighbor_frame}.bmp")
        file(REMOVE "${neighbor_png}" "${neighbor_raw_bmp}" "${neighbor_bmp}")
        execute_process(COMMAND "${RUNNER}" --region ntsc-u --bios "${SYSTEM_BIOS}"
            --disc "${CONTENT}" --boot full --frames "${neighbor_frame}" --inputs "${INPUTS}"
            --png "${neighbor_frame}:${neighbor_png}"
          RESULT_VARIABLE neighbor_runner_result OUTPUT_VARIABLE neighbor_runner_output
          ERROR_VARIABLE neighbor_runner_error TIMEOUT 50)
        if(NOT neighbor_runner_result STREQUAL "0" OR NOT EXISTS "${neighbor_png}")
          message(FATAL_ERROR "Runner could not capture adjacent frame ${neighbor_frame} (${neighbor_runner_result}): ${neighbor_runner_output}${neighbor_runner_error}")
        endif()
        schway__retroarch_png_to_bmp("${neighbor_png}" "${neighbor_raw_bmp}" "${neighbor_bmp}"
          "adjacent runner frame ${neighbor_frame}")
        execute_process(COMMAND python3 "${VERIFY}" compare "${neighbor_bmp}" "${captured_bmp}" 320 240
          RESULT_VARIABLE neighbor_compare_result OUTPUT_VARIABLE neighbor_compare_output
          ERROR_VARIABLE neighbor_compare_error)
        if(neighbor_compare_result STREQUAL "0")
        string(APPEND neighbor_summary "${neighbor_frame}=exact-match; ")
        else()
          string(APPEND neighbor_summary "${neighbor_frame}=different; ")
        endif()
        file(REMOVE "${neighbor_png}" "${neighbor_raw_bmp}" "${neighbor_bmp}")
      endforeach()
      string(APPEND edge_alignment_failures
        "frame=${frame} expected_runner_frame=${expected_runner_frame} ${alignment_output}${alignment_error}; ${neighbor_summary}; ")
      message(STATUS "RetroArch frame alignment diagnostic: frame=${frame} expected_runner_frame=${expected_runner_frame}; ${alignment_output}${alignment_error}; ${neighbor_summary}")
    else()
      string(APPEND edge_summary "frame=${frame} runner_frame=${expected_runner_frame}: ${alignment_output}; ")
    endif()
  endforeach()
  set(shifted_control_failure "")
  set(shifted_shot "${RA_DIR}/shifted-pre-edge.png")
  set(shifted_bmp "${RA_DIR}/shifted-pre-edge.bmp")
  file(REMOVE "${shifted_shot}" "${shifted_bmp}")
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E env "HOME=${RA_DIR}/home" "CFFIXED_USER_HOME=${RA_DIR}/home"
      "${RETROARCH}" --verbose --config "${RA_DIR}/test.cfg" -L "${CORE}"
      "--play-replay=${shifted_movie}" "--max-frames=${frame_before_cross}"
      --max-frames-ss "--max-frames-ss-path=${shifted_shot}" "${CONTENT}"
    RESULT_VARIABLE shifted_run_result OUTPUT_VARIABLE shifted_run_output
    ERROR_VARIABLE shifted_run_error TIMEOUT 50)
  string(APPEND shifted_run_output "${shifted_run_error}")
  string(SUBSTRING "${shifted_run_output}" 0 8192 shifted_run_output)
  file(WRITE "${RA_DIR}/shifted-pre-edge.log" "${shifted_run_output}")
  if(NOT shifted_run_result STREQUAL "0" OR NOT EXISTS "${shifted_shot}")
    message(FATAL_ERROR "RetroArch one-frame-shifted replay failed (${shifted_run_result}) or wrote no pre-edge screenshot: ${shifted_run_output}")
  endif()
  set(shifted_raw_bmp "${RA_DIR}/shifted-pre-edge-native.bmp")
  schway__retroarch_png_to_bmp("${shifted_shot}" "${shifted_raw_bmp}" "${shifted_bmp}"
    "shifted control screenshot")
  math(EXPR shifted_control_runner_frame "${frame_before_cross} + ${CAPTURE_FRAME_OFFSET}")
  execute_process(COMMAND python3 "${VERIFY}" compare
      "${RA_DIR}/runner-${shifted_control_runner_frame}.bmp" "${shifted_bmp}" 320 240
    RESULT_VARIABLE shifted_compare_result OUTPUT_VARIABLE shifted_compare_output ERROR_VARIABLE shifted_compare_error)
  set(shifted_compare_output "${shifted_compare_output}${shifted_compare_error}")
  if(NOT shifted_compare_result STREQUAL "1" OR NOT shifted_compare_output MATCHES "^first difference at ")
    set(shifted_control_failure "one-frame-shifted-control=${shifted_compare_output}")
  endif()
  endif()
  set(pcm_failure_summary "")
  execute_process(COMMAND python3 "${VERIFY}" capture-pcm "${raw_pcm}"
      "${REFERENCE_PCM}" "${max_audio_bytes}"
    RESULT_VARIABLE pcm_result OUTPUT_VARIABLE pcm_output ERROR_VARIABLE pcm_error)
  if(NOT pcm_result STREQUAL "0")
    if(MODE STREQUAL "game")
      set(pcm_failure_summary "exact-PCM=${pcm_output}${pcm_error}")
    else()
      message(FATAL_ERROR "RetroArch Matroska PCM failed exact native validation (${pcm_result}): ${pcm_output}${pcm_error}")
    endif()
  endif()
  if(MODE STREQUAL "game")
    if(SAMPLE_PREFIX_FRAMES EQUAL 0)
      set(expected_pcm_alignment "exact-count")
    else()
      set(expected_pcm_alignment "one-extra-leading-frame")
    endif()
    if(pcm_result STREQUAL "0" AND NOT pcm_output MATCHES "alignment=${expected_pcm_alignment}([ ]|$)")
      set(pcm_failure_summary "exact-PCM-alignment=${pcm_output}")
    endif()
    if(NOT edge_alignment_failures STREQUAL "" OR NOT shifted_control_failure STREQUAL "" OR
       NOT pcm_failure_summary STREQUAL "")
      message(FATAL_ERROR "RetroArch game predicates failed: ${edge_alignment_failures}${shifted_control_failure}${pcm_failure_summary}")
    endif()
  endif()
  string(STRIP "${pcm_output}${distinct_output}" capture_summary)
  if(MODE STREQUAL "game")
    file(WRITE "${RA_DIR}/game-predicates.txt"
      "schema=1\nfrontend_frames=${FRAMES}\ninput_frame_offset=${INPUT_FRAME_OFFSET}\ncapture_frame_offset=${CAPTURE_FRAME_OFFSET}\nvideo_index_offset=${VIDEO_INDEX_OFFSET}\nsample_prefix_frames=${SAMPLE_PREFIX_FRAMES}\nfirst_cross_frame=${first_cross_frame}\nedge_capture_frames=${frame_before_cross},${first_cross_capture_frame}\nedge_runner_frames=${pre_edge_runner_frame},${cross_runner_frame}\nnormal_disc_boot=pass\ncanonical_inputs=pass\nedge_alignment=pass\nshifted_control=pass\nvideo_motion=pass\nsession_audio=pass\n")
    message(STATUS "${capture_summary}; ${edge_summary}one-frame-shifted gameplay control rejected at ${frame_before_cross}; video=${video_output}; audio=${audio_output}")
  else()
    message(STATUS "${capture_summary}; video=${video_output}; audio=${audio_output}")
  endif()
endif()
if(NOT MODE STREQUAL "cards" AND NOT "${PROBE_CONTENT}" STREQUAL "" AND NOT EXISTS "${RA_DIR}/probe.bsv")
  message(FATAL_ERROR "RetroArch created no replay file")
endif()
