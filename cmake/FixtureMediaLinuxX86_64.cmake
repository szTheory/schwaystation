# Cross-build the build-only media utilities for x86_64 on Linux ARM runners.
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER x86_64-linux-gnu-gcc CACHE FILEPATH "x86_64 Linux cross compiler")
set(media_x86_64_root "/usr/x86_64-linux-gnu")
unset(CMAKE_SYSROOT CACHE)
unset(CMAKE_SYSROOT)

if(NOT EXISTS "${CMAKE_C_COMPILER}")
  find_program(media_x86_64_compiler NAMES x86_64-linux-gnu-gcc REQUIRED)
  set(CMAKE_C_COMPILER "${media_x86_64_compiler}" CACHE FILEPATH "x86_64 Linux cross compiler" FORCE)
endif()
if(NOT IS_DIRECTORY "${media_x86_64_root}")
  message(FATAL_ERROR "fixture media: x86_64 Linux cross root is missing: ${media_x86_64_root}")
endif()
find_program(media_qemu_x86_64 NAMES qemu-x86_64 REQUIRED)
set(CMAKE_CROSSCOMPILING_EMULATOR "${media_qemu_x86_64};-L;${media_x86_64_root}"
  CACHE STRING "Run x86_64 configure probes through QEMU and the selected cross root" FORCE)

set(CMAKE_FIND_ROOT_PATH "${media_x86_64_root}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
