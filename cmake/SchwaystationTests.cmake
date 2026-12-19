# Test registration and the exact test inventory.
#
# Fault prevented: a test that is silently not registered, or registered on
# one lane only, lets CI pass without running it. Configure fails unless the
# tests this build registers, with their labels, equal the union of the
# tests/<dir>/inventory.txt files that tests/inventory/<SCHWAYSTATION_INVENTORY>.txt
# selects (tests/cmake/inventory.cmake reads them).
#
# Inventory format: one test per line, "name<TAB>labels", labels sorted and
# separated by commas, lines sorted; lines starting with # are comments.

# schway_add_test(NAME n COMMAND cmd... LABELS l... TIMEOUT seconds [COST c] [PASS_REGEX re])
# TIMEOUT is multiplied by SCHWAYSTATION_TIMEOUT_SCALE, which slow lanes raise.
# PASS_REGEX makes the test pass only when its output matches and its command
# exits 0: the command runs through tests/cmake/expect_fail.cmake with CODE 0,
# because CTest's own pass-regex property would override a non-zero exit.
function(schway_add_test)
  cmake_parse_arguments(PARSE_ARGV 0 T "" "NAME;TIMEOUT;COST;BE32_COST;PASS_REGEX" "COMMAND;LABELS")
  if(NOT T_NAME OR NOT T_COMMAND OR NOT T_LABELS OR NOT T_TIMEOUT)
    message(FATAL_ERROR "schway_add_test: NAME, COMMAND, LABELS and TIMEOUT are required")
  endif()
  if(NOT DEFINED T_COST)
    set(T_COST 1)
  endif()
  # BE32_COST is the case's measured seconds on the be32 media shard, used only when the lane asks
  # for it (SCHWAYSTATION_TEST_COST, set by the be32 presets). COST orders tests under -j, and only
  # the be32 shard is long enough for packing to matter: run 50360753693 measured be32 (media) at
  # 3226 s in registration order and 2604 s longest-first, so about 10 minutes of its four slots sat
  # idle. It stays lane-scoped because libretro.input.movies is RUN_SERIAL on every other lane, and
  # scheduling it first there would idle three slots for its whole run.
  if(DEFINED T_BE32_COST AND SCHWAYSTATION_TEST_COST)
    set(T_COST ${T_BE32_COST})
  endif()
  math(EXPR timeout "${T_TIMEOUT} * ${SCHWAYSTATION_TIMEOUT_SCALE}")
  if(DEFINED T_PASS_REGEX)
    set(command "${T_COMMAND}")
    string(REPLACE ";" "$<SEMICOLON>" command "${command}")
    add_test(NAME ${T_NAME}
      COMMAND ${CMAKE_COMMAND} "-DCMD=${command}" -DCODE=0 "-DREGEX=${T_PASS_REGEX}"
        -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake)
  else()
    add_test(NAME ${T_NAME} COMMAND ${T_COMMAND})
  endif()
  set_tests_properties(${T_NAME} PROPERTIES LABELS "${T_LABELS}" TIMEOUT ${timeout} COST ${T_COST})
endfunction()

include(${PROJECT_SOURCE_DIR}/tests/cmake/inventory.cmake)

# Runs once the top-level directory has been processed, so every include()d
# subsystem file has registered its tests.
function(schway__tests_check_inventory)
  set(file "${PROJECT_SOURCE_DIR}/tests/inventory/${SCHWAYSTATION_INVENTORY}.txt")
  schway_inventory_union("${file}" "${PROJECT_SOURCE_DIR}/tests" listed)

  get_property(names DIRECTORY "${CMAKE_SOURCE_DIR}" PROPERTY TESTS)
  set(registered "")
  foreach(name IN LISTS names)
    get_test_property(${name} LABELS labels)
    list(SORT labels)
    list(JOIN labels "," labels)
    list(APPEND registered "${name}\t${labels}")
  endforeach()

  set(missing ${listed})
  set(unexpected ${registered})
  if(registered)
    list(REMOVE_ITEM missing ${registered})
  endif()
  if(listed)
    list(REMOVE_ITEM unexpected ${listed})
  endif()
  foreach(optional_name IN LISTS SCHWAYSTATION_OPTIONAL_UNREGISTERED_TESTS)
    set(optional_row "")
    foreach(row IN LISTS missing)
      string(REGEX MATCH "^[^\t]+" row_name "${row}")
      if(row_name STREQUAL optional_name)
        set(optional_row "${row}")
      endif()
    endforeach()
    if(NOT optional_row)
      message(FATAL_ERROR "registered tests differ from the directories ${file} selects: ${optional_name} was marked optional but is registered")
    endif()
    list(REMOVE_ITEM missing "${optional_row}")
  endforeach()
  if(missing OR unexpected)
    list(JOIN missing "\n  " missing)
    list(JOIN unexpected "\n  " unexpected)
    message(FATAL_ERROR "registered tests differ from the directories ${file} selects\n"
      "listed but not registered:\n  ${missing}\n"
      "registered but not listed:\n  ${unexpected}")
  endif()
endfunction()

cmake_language(DEFER DIRECTORY "${CMAKE_SOURCE_DIR}" CALL schway__tests_check_inventory)
