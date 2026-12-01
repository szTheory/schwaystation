# cmake -DPROJECT_ROOT=<source> -DTEST_ROOT=<scratch> -P check_junit_controls.cmake
foreach(var PROJECT_ROOT TEST_ROOT)
  if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
    message(FATAL_ERROR "check_junit_controls: -D${var} is required")
  endif()
endforeach()

file(REMOVE_RECURSE "${TEST_ROOT}")
set(tests_root "${TEST_ROOT}/tests")
file(MAKE_DIRECTORY "${tests_root}/control")
set(inventory "${TEST_ROOT}/inventory.txt")
set(junit "${TEST_ROOT}/results.xml")
file(WRITE "${inventory}" "control\n")
file(WRITE "${tests_root}/control/inventory.txt" "optional\tpolicy\nrequired\tpolicy\n")
file(WRITE "${junit}" "<testsuites><testsuite><testcase name=\"required\" status=\"run\"/></testsuite></testsuites>\n")

set(check_command "${CMAKE_COMMAND}" "-DJUNIT=${junit}" "-DINVENTORY=${inventory}"
  "-DTESTS_DIR=${tests_root}" -DLABELS=policy -P "${PROJECT_ROOT}/tests/cmake/check_junit.cmake")
set(allowed_command ${check_command})
list(REMOVE_ITEM allowed_command -P "${PROJECT_ROOT}/tests/cmake/check_junit.cmake")
list(APPEND allowed_command -DALLOW_ABSENT=optional -P "${PROJECT_ROOT}/tests/cmake/check_junit.cmake")
execute_process(COMMAND ${allowed_command} RESULT_VARIABLE allowed_result
  OUTPUT_VARIABLE allowed_output ERROR_VARIABLE allowed_error)
if(NOT allowed_result EQUAL 0)
  message(FATAL_ERROR "check_junit_controls: explicit absence should pass (${allowed_result}): ${allowed_output}${allowed_error}")
endif()

execute_process(COMMAND ${check_command} RESULT_VARIABLE required_result
  OUTPUT_VARIABLE required_output ERROR_VARIABLE required_error)
if(required_result EQUAL 0 OR NOT "${required_output}${required_error}" MATCHES "optional: absent from the JUnit file")
  message(FATAL_ERROR "check_junit_controls: an absence without an explicit allowance must fail with its test name")
endif()

file(WRITE "${junit}" "<testsuites><testsuite/></testsuites>\n")
execute_process(COMMAND ${allowed_command} RESULT_VARIABLE unapproved_result
  OUTPUT_VARIABLE unapproved_output ERROR_VARIABLE unapproved_error)
if(unapproved_result EQUAL 0 OR NOT "${unapproved_output}${unapproved_error}" MATCHES "required: absent from the JUnit file")
  message(FATAL_ERROR "check_junit_controls: an unapproved absence must fail with its test name")
endif()

file(REMOVE_RECURSE "${TEST_ROOT}")
