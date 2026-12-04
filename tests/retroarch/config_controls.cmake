# Faults prevented: the owned game capture silently running with no digital
# controller device, runner PNG conversion depending on FFmpeg's disabled PNG
# decoder, and pixel comparisons failing after mismatched capture scaling.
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
string(FIND "${runner_script}" "COMMAND sips --deleteColorManagementProperties \"\${runner_png}\"" runner_metadata_normalization)
string(FIND "${runner_script}" "COMMAND sips -s format bmp \"\${runner_png}\" --out \"\${runner_raw_bmp}\"" runner_sips_conversion)
string(FIND "${runner_script}" "-vf scale=320:240:flags=neighbor -frames:v 1 -y \"\${runner_bmp}\"" runner_frame_scaling)
string(FIND "${runner_script}" "COMMAND sips --deleteColorManagementProperties \"\${shifted_shot}\"" shifted_metadata_normalization)
string(FIND "${runner_script}" "COMMAND sips -s format bmp \"\${shifted_shot}\" --out \"\${shifted_bmp}\"" shifted_sips_conversion)
string(FIND "${host_action}" "sips -s format bmp \"\$png\" --out \"\$raw_bmp\"" action_sips_conversion)
string(FIND "${host_action}" "scale=320:240:flags=neighbor" action_frame_scaling)
string(FIND "${host_action}" "trap 'rm -f \"\$runner_dir\"/runner.*.native.bmp' EXIT" action_raw_cleanup)
string(FIND "${runner_script}" "if(NOT runner_bmp_result STREQUAL \"0\" OR NOT EXISTS \"\${runner_raw_bmp}\")" runner_sips_failure)
string(FIND "${runner_script}" "file(REMOVE \"\${runner_raw_bmp}\")" runner_raw_cleanup)
string(FIND "${runner_script}" "message(FATAL_ERROR \"sips could not convert runner frame" runner_sips_failure_message)
if(runner_metadata_normalization EQUAL -1 OR runner_sips_conversion EQUAL -1
    OR runner_frame_scaling EQUAL -1 OR shifted_metadata_normalization EQUAL -1
    OR shifted_sips_conversion EQUAL -1 OR action_sips_conversion EQUAL -1
    OR action_frame_scaling EQUAL -1 OR action_raw_cleanup EQUAL -1
    OR runner_sips_failure EQUAL -1 OR runner_raw_cleanup EQUAL -1
    OR runner_sips_failure_message EQUAL -1
    OR NOT runner_sips_failure LESS runner_raw_cleanup
    OR NOT runner_raw_cleanup LESS runner_sips_failure_message)
  message(FATAL_ERROR "RetroArch frame references must strip PNG metadata, use the pinned point-scaling route and remove native-resolution BMP intermediates")
endif()
message(STATUS "RetroArch game capture and replay select a digital port-1 device")
