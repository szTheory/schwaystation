# Faults prevented: the owned game capture silently running with no digital
# controller device or its PCM reference omitting scheduled inputs; replay-only
# checkpoint failures hiding state diagnostics; capture failures hiding replay
# diagnostics; runner PNG conversion depending on FFmpeg's disabled PNG decoder;
# and comparisons with mismatched scaling.
if(NOT DEFINED PROJECT_ROOT OR "${PROJECT_ROOT}" STREQUAL "")
  message(FATAL_ERROR "RetroArch config controls require PROJECT_ROOT")
endif()
file(READ "${PROJECT_ROOT}/tests/retroarch/test.cfg.in" config_template)
string(REGEX MATCHALL "@GAME_INPUT_CONFIG@" template_placeholders "${config_template}")
list(LENGTH template_placeholders placeholder_count)
if(NOT placeholder_count EQUAL 1)
  message(FATAL_ERROR "RetroArch config template must contain one game-input insertion point")
endif()
file(STRINGS "${PROJECT_ROOT}/tests/retroarch/run_retroarch.cmake" runner_lines)
file(READ "${PROJECT_ROOT}/tests/retroarch/run_retroarch.cmake" runner_script)
file(READ "${PROJECT_ROOT}/tests/retroarch/action.yml" host_action)
string(FIND "${host_action}" "build/ci/tests/schwaystation-run-test" audio_reference_command_start)
string(FIND "${host_action}" "--test-audio-file build/ci/retroarch/game-reference.pcm" audio_reference_command_end)
set(audio_reference_schedule -1)
if(NOT audio_reference_command_start EQUAL -1 AND NOT audio_reference_command_end EQUAL -1
   AND audio_reference_command_start LESS audio_reference_command_end)
  math(EXPR audio_reference_command_length
    "${audio_reference_command_end} - ${audio_reference_command_start}")
  string(SUBSTRING "${host_action}" ${audio_reference_command_start}
    ${audio_reference_command_length} audio_reference_command)
  string(FIND "${audio_reference_command}" "--inputs tests/fixtures/playable.inputs" audio_reference_inputs)
  string(FIND "${audio_reference_command}" "--hash-audio" audio_reference_hash)
  if(NOT audio_reference_inputs EQUAL -1 AND NOT audio_reference_hash EQUAL -1
     AND audio_reference_inputs LESS audio_reference_hash)
    set(audio_reference_schedule 0)
  endif()
endif()
set(empty_default FALSE)
set(in_game_capture FALSE)
set(digital_pad_in_capture FALSE)
foreach(line IN LISTS runner_lines)
  if(line MATCHES "^set\\(GAME_INPUT_CONFIG \"\"\\)$")
    set(empty_default TRUE)
  elseif(line MATCHES "^if\\(MODE STREQUAL \"game-av-capture\" OR MODE STREQUAL \"game\"\\)$")
    set(in_game_capture TRUE)
  elseif(line MATCHES "^endif\\(\\)$")
    set(in_game_capture FALSE)
  endif()
  if(in_game_capture AND
     line MATCHES "^  set\\(GAME_INPUT_CONFIG \\[=\\[input_libretro_device_p1 = \"1\"\\]=\\]\\)$")
    set(digital_pad_in_capture TRUE)
  endif()
endforeach()
if(NOT empty_default OR NOT digital_pad_in_capture)
  message(FATAL_ERROR "RetroArch game capture must select the digital port-1 core device")
endif()
string(FIND "${runner_script}" "COMMAND sips --deleteColorManagementProperties \"\${png}\"" helper_metadata_normalization)
string(FIND "${runner_script}" "COMMAND sips -s format bmp \"\${png}\" --out \"\${raw_bmp}\"" helper_sips_conversion)
string(FIND "${runner_script}" "-vf scale=320:240:flags=neighbor -frames:v 1 -y \"\${bmp}\"" helper_frame_scaling)
string(FIND "${runner_script}" "RESULT_VARIABLE scale_result OUTPUT_VARIABLE scale_output ERROR_VARIABLE scale_error)" helper_scale_result)
if(helper_scale_result EQUAL -1)
  set(helper_normal_raw_cleanup -1)
  set(helper_scale_failure -1)
else()
  string(SUBSTRING "${runner_script}" ${helper_scale_result} -1 helper_after_scale)
  string(FIND "${helper_after_scale}" "file(REMOVE \"\${raw_bmp}\")" helper_normal_raw_cleanup)
  string(FIND "${helper_after_scale}" "if(NOT scale_result STREQUAL \"0\" OR NOT EXISTS \"\${bmp}\")" helper_scale_failure)
endif()
string(FIND "${runner_script}" "schway__retroarch_png_to_bmp(\"\${replay_probe_shot}\"" replay_screenshot_conversion)
string(FIND "${runner_script}" "schway__retroarch_png_to_bmp(\"\${replay_probe_runner_png}\"" replay_runner_conversion)
string(FIND "${runner_script}" "schway__retroarch_png_to_bmp(\"\${runner_png}\"" runner_frame_conversion)
string(FIND "${runner_script}" "schway__retroarch_png_to_bmp(\"\${shifted_shot}\"" shifted_screenshot_conversion)
string(FIND "${host_action}" "sips -s format bmp \"\$png\" --out \"\$raw_bmp\"" action_sips_conversion)
string(FIND "${host_action}" "scale=320:240:flags=neighbor" action_frame_scaling)
string(FIND "${host_action}" "trap 'rm -f \"\$runner_dir\"/runner.*.native.bmp' EXIT" action_raw_cleanup)
string(FIND "${runner_script}" "set(replay_probe_frames 60)" replay_probe_bound)
string(FIND "${runner_script}" "math(EXPR seed_log_start \"\${seed_log_length} - 8192\")" seed_log_tail)
string(FIND "${runner_script}" "string(SUBSTRING \"\${seed_log}\" \${seed_log_start} 8192 seed_log)" seed_log_tail_slice)
string(FIND "${runner_script}" "math(EXPR replay_probe_output_start \"\${replay_probe_output_length} - 8192\")" replay_probe_log_tail)
string(FIND "${runner_script}" "string(SUBSTRING \"\${replay_probe_output}\" \${replay_probe_output_start} 8192 replay_probe_output)" replay_probe_tail_slice)
string(FIND "${runner_script}" "file(STRINGS \"\${RA_DIR}/neutral.log\" seed_state_log_lines" seed_state_log_filter)
string(FIND "${runner_script}" "REGEX \"[Ss]erial|[Ss]tate|[Ww]arning|[Ee]rror|[Ff]ailed\"" seed_state_log_regex)
string(FIND "${runner_script}" "file(STRINGS \"\${RA_DIR}/replay-preflight.log\"" replay_probe_log_filter)
string(FIND "${runner_script}" "REGEX \"[Rr]eplay|[Uu]nserial|[Dd]eserial|[Ss]tate|[Ww]arning|[Ee]rror|[Ff]ailed\"" replay_probe_log_regex)
string(FIND "${runner_script}" "string(REPLACE \";\" \"\\n\" replay_probe_log_summary" replay_probe_log_join)
string(FIND "${runner_script}" "RetroArch replay-only preflight differed from runner frame" replay_probe_assertion)
string(FIND "${runner_script}" "RetroArch neutral seed state/serialization diagnostics:\\n\${seed_state_log_summary}" seed_state_log_diagnostics)
string(FIND "${runner_script}" "RetroArch replay-only/state diagnostics:\\n\${replay_probe_log_summary}" replay_probe_log_diagnostics)
string(FIND "${runner_script}" "RetroArch replay-only preflight matched runner frame" replay_probe_success)
string(FIND "${runner_script}" "foreach(mode IN LISTS modes)" capture_start)
string(FIND "${runner_script}" "RetroArch replay/state diagnostics:" replay_failure_diagnostics)
string(FIND "${runner_script}" "RetroArch \${mode} requested \${frames} frames" requested_frame_label)
if(helper_metadata_normalization EQUAL -1 OR helper_sips_conversion EQUAL -1
    OR helper_frame_scaling EQUAL -1 OR helper_scale_result EQUAL -1
    OR helper_normal_raw_cleanup EQUAL -1 OR helper_scale_failure EQUAL -1
    OR audio_reference_schedule EQUAL -1
    OR replay_screenshot_conversion EQUAL -1 OR replay_runner_conversion EQUAL -1
    OR runner_frame_conversion EQUAL -1 OR shifted_screenshot_conversion EQUAL -1
    OR action_sips_conversion EQUAL -1
    OR action_frame_scaling EQUAL -1 OR action_raw_cleanup EQUAL -1
    OR replay_probe_bound EQUAL -1
    OR seed_log_tail EQUAL -1 OR seed_log_tail_slice EQUAL -1
    OR replay_probe_log_tail EQUAL -1
    OR replay_probe_tail_slice EQUAL -1
    OR seed_state_log_filter EQUAL -1 OR seed_state_log_regex EQUAL -1
    OR replay_probe_log_filter EQUAL -1
    OR replay_probe_log_regex EQUAL -1
    OR replay_probe_log_join EQUAL -1
    OR replay_probe_assertion EQUAL -1 OR replay_probe_success EQUAL -1
    OR seed_state_log_diagnostics EQUAL -1 OR replay_probe_log_diagnostics EQUAL -1
    OR capture_start EQUAL -1 OR replay_failure_diagnostics EQUAL -1
    OR requested_frame_label EQUAL -1
    OR NOT helper_normal_raw_cleanup LESS helper_scale_failure
    OR NOT replay_probe_bound LESS replay_probe_assertion
    OR NOT seed_log_tail LESS seed_state_log_filter
    OR NOT seed_log_tail_slice LESS seed_state_log_filter
    OR NOT replay_probe_log_tail LESS replay_probe_log_filter
    OR NOT replay_probe_tail_slice LESS replay_probe_log_filter
    OR NOT replay_probe_log_filter LESS replay_probe_log_regex
    OR NOT replay_probe_log_regex LESS replay_probe_log_join
    OR NOT replay_probe_log_join LESS replay_probe_assertion
    OR NOT replay_probe_assertion LESS seed_state_log_diagnostics
    OR NOT seed_state_log_diagnostics LESS replay_probe_log_diagnostics
    OR NOT replay_probe_log_diagnostics LESS replay_probe_success
    OR NOT replay_probe_assertion LESS replay_probe_success
    OR NOT replay_probe_success LESS capture_start)
  message(FATAL_ERROR "RetroArch controls must use scheduled inputs for the PCM reference, preflight BSV replay output before FFmpeg capture, report replay diagnostics on packet-count failure, label requested frames accurately, strip PNG metadata, use pinned point scaling and remove BMP intermediates")
endif()
message(STATUS "RetroArch capture selects a digital port-1 device and preflights BSV output before recording")
