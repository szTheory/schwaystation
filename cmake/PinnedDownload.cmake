# schway__download(URL DEST SHA256 OUT_STATUS)
# Fault prevented: one transient file(DOWNLOAD) timeout failing configure for a
# pin that a second attempt fetches. Every lane fetches the same pinned archives
# at once, and run 50431579799 lost wasm32 and build (windows-arm64) to curl
# timeout 28 in the same second.
#
# The digest is checked here rather than by file(DOWNLOAD)'s EXPECTED_HASH,
# because that option raises a CMake error before STATUS can be read and so
# cannot be retried.
function(schway__download url dest sha256 out_status)
  set(attempts 3)
  set(status "0;")
  foreach(attempt RANGE 1 ${attempts})
    file(DOWNLOAD "${url}" "${dest}" INACTIVITY_TIMEOUT 30 TIMEOUT 300 STATUS status)
    list(GET status 0 code)
    if(code EQUAL 0)
      file(SHA256 "${dest}" actual)
      if(actual STREQUAL sha256)
        set(${out_status} "${status}" PARENT_SCOPE)
        return()
      endif()
      set(status "1;downloaded file hash mismatch")
    endif()
    file(REMOVE "${dest}")
    if(attempt LESS attempts)
      message(STATUS "pinned download: attempt ${attempt} of ${attempts} failed for ${url}: ${status}")
      execute_process(COMMAND ${CMAKE_COMMAND} -E sleep 3)
    endif()
  endforeach()
  set(${out_status} "${status}" PARENT_SCOPE)
endfunction()
