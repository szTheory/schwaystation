# Faults prevented: input/video offsets collapse, frame mismatches accept a neighbor, or failures hide later checks;
# diagnostic images leak; captures lack a digital pad or PCM inputs; replay failures hide logs;
# PNG conversion needs FFmpeg's disabled decoder or frame comparisons use mismatched scaling.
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
file(READ "${PROJECT_ROOT}/tests/retroarch/verify.py" game_verifier)
string(FIND "${host_action}" "build/ci/tests/schwaystation-run-test" audio_reference_command_start)
string(FIND "${host_action}" "--test-audio-file build/ci/retroarch/game-reference.pcm" audio_reference_command_end)
string(FIND "${host_action}" "--frames 1501 --inputs tests/fixtures/playable.inputs" audio_reference_frame_count)
string(FIND "${host_action}" "-DINPUT_FRAME_OFFSET=2 -DCAPTURE_FRAME_OFFSET=1 -DVIDEO_INDEX_OFFSET=2 -DSAMPLE_PREFIX_FRAMES=0" game_offsets)
string(FIND "${host_action}" "VIDEO_INDEX_OFFSET=2" selected_video_index_offset)
string(FIND "${host_action}" "runner_frame=$((frame + VIDEO_INDEX_OFFSET))" selected_runner_reference)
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
string(FIND "${runner_script}" [=[math(EXPR replay_probe_runner_frame "${replay_probe_frames} + ${CAPTURE_FRAME_OFFSET}")]=] replay_video_mapping)
string(FIND "${runner_script}" [=[math(EXPR first_cross_capture_frame "${first_cross_frame} - ${INPUT_FRAME_OFFSET} + 1")]=] cross_capture_mapping)
string(FIND "${runner_script}" [=[math(EXPR expected_runner_frame "${frame} + ${CAPTURE_FRAME_OFFSET}")]=] edge_video_mapping)
string(FIND "${runner_script}" [=[--frames "${expected_runner_frame}" --inputs "${INPUTS}"]=] edge_runner_mapping)
string(FIND "${runner_script}" [=[foreach(frame IN ITEMS "${frame_before_cross}" "${first_cross_capture_frame}")]=] edge_capture_pair)
string(FIND "${runner_script}" [=[math(EXPR shifted_control_runner_frame "${frame_before_cross} + ${CAPTURE_FRAME_OFFSET}")]=] shifted_video_mapping)
string(FIND "${runner_script}" [=["${RA_DIR}/runner-${shifted_control_runner_frame}.bmp" "${shifted_bmp}"]=] shifted_runner_mapping)
string(FIND "${runner_script}" [=[input_frame_offset=${INPUT_FRAME_OFFSET}]=] input_offset_manifest)
string(FIND "${runner_script}" [=[capture_frame_offset=${CAPTURE_FRAME_OFFSET}]=] capture_offset_manifest)
string(FIND "${runner_script}" [=[video_index_offset=${VIDEO_INDEX_OFFSET}]=] video_index_offset_manifest)
string(FIND "${game_verifier}" [=[GAME_VIDEO_FRAMES[0] + video_index_offset]=] selected_runner_manifest)
string(FIND "${runner_script}" [=[edge_capture_frames=${frame_before_cross},${first_cross_capture_frame}]=] edge_capture_manifest)
string(FIND "${runner_script}" [=[edge_runner_frames=${pre_edge_runner_frame},${cross_runner_frame}]=] edge_runner_manifest)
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
string(FIND "${runner_script}" "if(NOT alignment_result STREQUAL \"0\")" exact_frame_gate)
string(FIND "${runner_script}" "foreach(delta IN ITEMS -1 1)" neighbor_probe)
string(FIND "${runner_script}" "if(neighbor_compare_result STREQUAL \"0\")" neighbor_diagnostic)
string(FIND "${runner_script}" "execute_process(COMMAND python3 \"\${VERIFY}\" compare \"\${neighbor_bmp}\" \"\${captured_bmp}\" 320 240" neighbor_compare)
if(neighbor_compare EQUAL -1)
  set(neighbor_cleanup -1)
else()
  string(SUBSTRING "${runner_script}" ${neighbor_compare} -1 neighbor_after_compare)
  string(FIND "${neighbor_after_compare}" "file(REMOVE \"\${neighbor_png}\" \"\${neighbor_raw_bmp}\" \"\${neighbor_bmp}\")" neighbor_cleanup_offset)
  if(neighbor_cleanup_offset EQUAL -1)
    set(neighbor_cleanup -1)
  else()
    math(EXPR neighbor_cleanup "${neighbor_compare} + ${neighbor_cleanup_offset}")
  endif()
endif()
string(FIND "${runner_script}" "string(APPEND edge_alignment_failures" edge_failure_record)
string(FIND "${runner_script}" [=[endforeach()
      string(APPEND edge_alignment_failures]=] edge_failure_after_neighbors)
string(FIND "${runner_script}" "execute_process(COMMAND python3 \"\${VERIFY}\" capture-pcm" pcm_check)
string(FIND "${runner_script}" "set(shifted_control_failure \"\")" shifted_failure_init)
string(FIND "${runner_script}" "if(NOT shifted_compare_result STREQUAL \"1\" OR" shifted_control_check)
string(FIND "${runner_script}" "if(NOT edge_alignment_failures STREQUAL \"\" OR NOT shifted_control_failure STREQUAL \"\" OR" aggregate_condition)
string(FIND "${runner_script}" "NOT pcm_failure_summary STREQUAL \"\")" aggregate_pcm)
string(FIND "${runner_script}" "RetroArch game predicates failed:" aggregate_failure)
if(helper_metadata_normalization EQUAL -1 OR helper_sips_conversion EQUAL -1
    OR helper_frame_scaling EQUAL -1 OR helper_scale_result EQUAL -1
    OR helper_normal_raw_cleanup EQUAL -1 OR helper_scale_failure EQUAL -1
    OR audio_reference_schedule EQUAL -1 OR audio_reference_frame_count EQUAL -1
    OR game_offsets EQUAL -1 OR selected_video_index_offset EQUAL -1
    OR selected_runner_reference EQUAL -1 OR replay_video_mapping EQUAL -1
    OR cross_capture_mapping EQUAL -1 OR edge_video_mapping EQUAL -1 OR edge_runner_mapping EQUAL -1
    OR edge_capture_pair EQUAL -1 OR shifted_video_mapping EQUAL -1 OR shifted_runner_mapping EQUAL -1
    OR input_offset_manifest EQUAL -1 OR capture_offset_manifest EQUAL -1
    OR video_index_offset_manifest EQUAL -1 OR selected_runner_manifest EQUAL -1
    OR edge_capture_manifest EQUAL -1 OR edge_runner_manifest EQUAL -1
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
    OR exact_frame_gate EQUAL -1 OR neighbor_probe EQUAL -1 OR neighbor_diagnostic EQUAL -1
    OR neighbor_compare EQUAL -1 OR neighbor_cleanup EQUAL -1 OR edge_failure_record EQUAL -1
    OR edge_failure_after_neighbors EQUAL -1
    OR pcm_check EQUAL -1 OR shifted_failure_init EQUAL -1 OR shifted_control_check EQUAL -1
    OR aggregate_condition EQUAL -1 OR aggregate_pcm EQUAL -1 OR aggregate_failure EQUAL -1
    OR requested_frame_label EQUAL -1
    OR NOT helper_normal_raw_cleanup LESS helper_scale_failure
    OR NOT replay_probe_bound LESS replay_video_mapping
    OR NOT replay_video_mapping LESS replay_probe_assertion
    OR NOT cross_capture_mapping LESS edge_capture_pair
    OR NOT edge_video_mapping LESS edge_runner_mapping
    OR NOT shifted_video_mapping LESS shifted_runner_mapping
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
    OR NOT replay_probe_success LESS capture_start
    OR NOT exact_frame_gate LESS neighbor_probe
    OR NOT neighbor_probe LESS neighbor_compare
    OR NOT neighbor_compare LESS neighbor_cleanup
    OR NOT neighbor_cleanup LESS edge_failure_record
    OR NOT edge_failure_after_neighbors LESS pcm_check
    OR NOT edge_failure_record LESS pcm_check
    OR NOT shifted_failure_init LESS shifted_control_check
    OR NOT shifted_control_check LESS pcm_check
    OR NOT pcm_check LESS aggregate_condition
    OR NOT aggregate_condition LESS aggregate_pcm
    OR NOT aggregate_pcm LESS aggregate_failure)
  message(FATAL_ERROR "RetroArch controls must map both Cross-edge captures around the shifted input, keep input/video offsets distinct, use a 1,501-frame PCM reference, and preserve exact-frame, adjacent-frame and PCM checks; indexes: offsets=${game_offsets}/${input_offset_manifest}/${video_offset_manifest}, edge=${cross_capture_mapping}/${edge_capture_pair}/${edge_video_mapping}/${edge_runner_mapping}, shifted=${shifted_video_mapping}/${shifted_runner_mapping}/${shifted_control_check}, neighbors=${neighbor_probe}/${neighbor_compare}/${neighbor_cleanup}, record=${edge_failure_record}/${edge_failure_after_neighbors}, PCM=${pcm_check}, aggregate=${aggregate_condition}/${aggregate_pcm}/${aggregate_failure}")
endif()
message(STATUS "RetroArch capture selects a digital port-1 device and preflights BSV output before recording")
