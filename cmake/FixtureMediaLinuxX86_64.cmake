# Cross-build the build-only media utilities for x86_64 on Linux ARM runners.
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER x86_64-linux-gnu-gcc CACHE FILEPATH "x86_64 Linux cross compiler")
set(CMAKE_SYSROOT "/usr/x86_64-linux-gnu" CACHE PATH "x86_64 Linux sysroot")

if(NOT EXISTS "${CMAKE_C_COMPILER}")
  find_program(media_x86_64_compiler NAMES x86_64-linux-gnu-gcc REQUIRED)
  set(CMAKE_C_COMPILER "${media_x86_64_compiler}" CACHE FILEPATH "x86_64 Linux cross compiler" FORCE)
endif()
if(NOT IS_DIRECTORY "${CMAKE_SYSROOT}")
  message(FATAL_ERROR "fixture media: x86_64 Linux sysroot is missing: ${CMAKE_SYSROOT}")
endif()
find_program(media_qemu_x86_64 NAMES qemu-x86_64 REQUIRED)
set(CMAKE_CROSSCOMPILING_EMULATOR "${media_qemu_x86_64};-L;${CMAKE_SYSROOT}"
  CACHE STRING "Run x86_64 configure probes through QEMU and the selected sysroot" FORCE)

set(CMAKE_FIND_ROOT_PATH "${CMAKE_SYSROOT}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
