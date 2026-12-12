# The PS-EXE fixtures: armips sources under tests/fixtures/src, assembled into the build tree.
# Only the sources are tracked; no assembled image is ever committed.
#
# Run as a script (cmake -DCASE=<case> ... -P tests.cmake), this file is one
# check; include()d by tests/tests.cmake, it builds armips and registers tests only when
# the selected inventory includes the fixtures directory.
set(schway__pad_counter_no_press_hash "83358471dc7807f9a7b070097835835ff27fa73a3db1f8ad468e3ef5208317b1")
set(schway__pad_counter_one_press_hash "cfcae1a726602580ac1741eb597c951cd3977f8f96a8df6be30c9ea50d9543b4")
if(CMAKE_SCRIPT_MODE_FILE AND CASE MATCHES "^playable_(direct|controls|disc|repeat)$")
  get_filename_component(playable_helper "${CMAKE_CURRENT_LIST_DIR}/../../cmake/PlayableFixture.cmake" ABSOLUTE)
  include("${playable_helper}")
  return()
endif()
if(CMAKE_SCRIPT_MODE_FILE)
  if(CASE STREQUAL "disc_normal_boot")
    foreach(var RUN BIOS EXPECTED_FILE DISC BOUND OUT)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "normal disc boot requires ${var}")
      endif()
    endforeach()
    if(NOT EXISTS "${BIOS}" OR IS_DIRECTORY "${BIOS}")
      if("$ENV{CI}" STREQUAL "true")
        message(FATAL_ERROR "normal disc boot requires this run's checked OpenBIOS handoff")
      endif()
      message("normal disc boot: not-applicable without a checked OpenBIOS handoff")
      return()
    endif()
    if(NOT EXISTS "${DISC}" OR IS_DIRECTORY "${DISC}")
      message(FATAL_ERROR "normal disc boot requires the generated disc_boot cue")
    endif()
    if(NOT EXISTS "${EXPECTED_FILE}" OR IS_DIRECTORY "${EXPECTED_FILE}")
      message(FATAL_ERROR "normal disc boot requires the checked OpenBIOS digest")
    endif()
    file(SIZE "${BIOS}" bios_size)
    file(SHA256 "${BIOS}" bios_digest)
    file(READ "${EXPECTED_FILE}" expected_bios_digest)
    string(STRIP "${expected_bios_digest}" expected_bios_digest)
    if(NOT bios_size EQUAL 524288 OR NOT bios_digest STREQUAL expected_bios_digest)
      message(FATAL_ERROR "normal disc boot refused unchecked OpenBIOS input")
    endif()

    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    set(args --region ntsc-u --bios "${BIOS}" --disc "${DISC}" --boot full
      --frames "${BOUND}" --stop-on mailbox --hash --hash-audio)
    execute_process(COMMAND ${EMULATOR} "${RUN}" ${args}
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    set(output "${out}${err}")
    string(REPEAT "[0-9a-f]" 64 digest_pattern)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "normal OpenBIOS disc boot ${args}: exit ${rc}\n${output}")
    endif()
    if(NOT output MATCHES "(^|\n)bios flags=loaded status=unknown region=unknown sha256=${expected_bios_digest}(\n|$)" OR
       NOT output MATCHES "(^|\n)mailbox SWMB status=00 records=8(\n|$)" OR
       NOT output MATCHES "(^|\n)mailbox 0001=424f4f54(\n|$)")
      message(FATAL_ERROR "normal OpenBIOS disc boot did not reach the existing guest mailbox:\n${output}")
    endif()
    string(REGEX MATCH "(^|\n)frame ([0-9]+) sha256 (${digest_pattern})(\n|$)" first_frame "${output}")
    string(REGEX MATCH "(^|\n)audio sha256 (${digest_pattern})(\n|$)" first_audio "${output}")
    if(first_frame STREQUAL "" OR first_audio STREQUAL "")
      message(FATAL_ERROR "normal OpenBIOS guest omitted its bounded frame or native audio digest:\n${output}")
    endif()
    string(REGEX MATCH "(^|\n)frame ([0-9]+) sha256 (${digest_pattern})(\n|$)" first_frame "${output}")
    set(done_frame "${CMAKE_MATCH_2}")
    set(first_frame_hash "${CMAKE_MATCH_3}")
    string(REGEX MATCH "(^|\n)audio sha256 (${digest_pattern})(\n|$)" first_audio "${output}")
    set(first_audio_hash "${CMAKE_MATCH_2}")
    if(done_frame LESS 1 OR done_frame GREATER BOUND)
      message(FATAL_ERROR "normal OpenBIOS guest completed at frame ${done_frame}, outside 1..${BOUND}")
    endif()

    file(MAKE_DIRECTORY "${OUT}")
    set(png "${OUT}/disc-normal-boot.png")
    file(REMOVE "${png}")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --region ntsc-u --bios "${BIOS}"
      --disc "${DISC}" --boot full --frames "${done_frame}" --stop-on mailbox
      --png "${done_frame}:${png}" --hash --hash-audio
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    set(output "${out}${err}")
    if(NOT rc STREQUAL "0" OR
       NOT output MATCHES "(^|\n)frame ${done_frame} sha256 ${first_frame_hash}(\n|$)" OR
       NOT output MATCHES "(^|\n)audio sha256 ${first_audio_hash}(\n|$)" OR
       NOT output MATCHES "(^|\n)mailbox SWMB status=00 records=8(\n|$)" OR
       NOT output MATCHES "(^|\n)mailbox 0001=424f4f54(\n|$)")
      message(FATAL_ERROR "normal OpenBIOS disc boot did not reach the requested guest frame ${done_frame}: ${rc}\n${output}")
    endif()
    if(NOT EXISTS "${png}")
      message(FATAL_ERROR "normal OpenBIOS guest did not write frame ${done_frame} PNG")
    endif()
    file(SIZE "${png}" png_size)
    file(READ "${png}" png_signature HEX LIMIT 8)
    string(TOLOWER "${png_signature}" png_signature)
    if(png_size LESS 32 OR NOT png_signature STREQUAL "89504e470d0a1a0a")
      message(FATAL_ERROR "normal OpenBIOS guest frame ${done_frame} is not a valid PNG")
    endif()
    message("normal OpenBIOS disc guest reached its sealed mailbox at frame ${done_frame}; frame and native audio digests and PNG verified")
  elseif(CASE STREQUAL "header")
    # The magic, the size in whole sectors and the load size at 1Ch, from the bytes alone.
    file(SIZE "${FILE}" size)
    file(READ "${FILE}" head HEX LIMIT 32)
    string(SUBSTRING "${head}" 0 16 magic)
    string(SUBSTRING "${head}" 56 8 t_size_hex)
    string(REGEX REPLACE "(..)(..)(..)(..)" "0x\\4\\3\\2\\1" t_size_hex "${t_size_hex}")
    math(EXPR t_size "${t_size_hex}")
    math(EXPR remainder "${size} % 2048")
    math(EXPR body "${size} - 2048")
    if(NOT magic STREQUAL "50532d5820455845")
      message(FATAL_ERROR "${FILE}: the first eight bytes are ${magic}, not PS-X EXE")
    elseif(NOT remainder EQUAL 0 OR size LESS_EQUAL 2048)
      message(FATAL_ERROR "${FILE}: ${size} bytes is not a header plus whole 2048-byte sectors")
    elseif(NOT t_size EQUAL body)
      message(FATAL_ERROR "${FILE}: t_size is ${t_size}, but the file holds ${size} - 2048 bytes after the header")
    endif()
  elseif(CASE STREQUAL "probe")
    # The runner's --probe report for the image: the identity fields, the
    # size and non-identifying header fields. Bare executable identities and
    # digests are withheld unless they join a disc metadata record.
    file(SIZE "${FILE}" size)
    execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${FILE}" RESULT_VARIABLE rc
      OUTPUT_VARIABLE out ERROR_VARIABLE out)
    set(want "format=exe" "serial=n/a" "licence_area=north_america" "region_guess=ntsc-u"
      "exe_name=redacted" "exe_size=${size}" "pc0=0x80010100" "t_addr=0x80010000"
      "rcheevos_md5=redacted" "sha256=redacted")
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "schwaystation-run --probe ${FILE}: exit ${rc}\n${out}")
    endif()
    foreach(line IN LISTS want)
      if(NOT out MATCHES "(^|\n)${line}\n")
        message(FATAL_ERROR "--probe report lacks ${line}:\n${out}")
      endif()
    endforeach()
  elseif(CASE STREQUAL "gpu_motion_hash")
    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    set(args --exe "${IMAGE}" --frames "${FRAMES}")
    if(NOT "${FRAME_HASH}" STREQUAL "")
      list(APPEND args --hash)
    endif()
    if(NOT "${STATE_HASH}" STREQUAL "")
      list(APPEND args --hash-state)
    endif()
    execute_process(COMMAND ${EMULATOR} "${RUN}" ${args} RESULT_VARIABLE rc
      OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "gpu_motion runner ${args}: exit ${rc}\n${out}${err}")
    endif()
    if(NOT "${FRAME_HASH}" STREQUAL "" AND
       NOT out MATCHES "(^|\n)frame ${FRAMES} sha256 ${FRAME_HASH}\n")
      message(FATAL_ERROR "gpu_motion frame ${FRAMES} did not match its pinned hash:\n${out}")
    endif()
    if(NOT "${STATE_HASH}" STREQUAL "" AND NOT out MATCHES "(^|\n)state sha256 ${STATE_HASH}\n")
      message(FATAL_ERROR "gpu_motion state at frame ${FRAMES} did not match its pinned hash:\n${out}")
    endif()
  elseif(CASE STREQUAL "gpu_motion_hash_negative")
    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    execute_process(COMMAND ${CMAKE_COMMAND} -DCASE=gpu_motion_hash -DFRAMES=60
      -DFRAME_HASH=0000000000000000000000000000000000000000000000000000000000000000
      -DSTATE_HASH= -DIMAGE=${IMAGE} -DRUN=${RUN} "-DEMULATOR=${EMULATOR}"
      -P ${CMAKE_CURRENT_LIST_FILE} RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(rc STREQUAL "0" OR NOT out MATCHES "did not match its pinned hash")
      message(FATAL_ERROR "the wrong gpu_motion hash was not rejected as a pin mismatch:\n${out}")
    endif()
    message(STATUS "gpu_motion wrong-hash control rejected the deliberate mismatch")
  elseif(CASE STREQUAL "tty")
    # The runner's --tty report for hello.exe: each of the two lines, from the
    # debug port and from the kernel's putchar, printed whole after the prefix.
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FILE}" --tty --frames 10 RESULT_VARIABLE rc
      OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "schwaystation-run --exe ${FILE} --tty: exit ${rc}\n${out}")
    endif()
    foreach(line IN ITEMS "hello port" "hello putchar")
      if(NOT out MATCHES "(^|\n)tty ${line}\n")
        message(FATAL_ERROR "--tty report lacks the line ${line}:\n${out}")
      endif()
    endforeach()
  elseif(CASE STREQUAL "mailbox" OR CASE STREQUAL "criterion4")
    # hello.exe seals its mailbox, so --stop-on mailbox ends the run with exit 0: its text, the
    # mailbox line and its two records (gp and sp), printed in that order. The criterion4 case gives
    # no --frames, which is the 600-frame default cap.
    set(args --exe "${FILE}" --tty --stop-on mailbox)
    if(CASE STREQUAL "mailbox")
      list(APPEND args --frames 30)
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} ${args} RESULT_VARIABLE rc
      OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "schwaystation-run ${args}: exit ${rc}\n${out}")
    endif()
    foreach(line IN ITEMS "tty hello port" "mailbox SWMB status=00 records=2"
        "mailbox 0001=80018000" "mailbox 0002=80200000")
      if(NOT out MATCHES "(^|\n)${line}\n")
        message(FATAL_ERROR "schwaystation-run ${args} printed no line ${line}:\n${out}")
      endif()
    endforeach()
  elseif(CASE STREQUAL "memcard_roundtrip" OR CASE STREQUAL "memcard_controls")
    file(REMOVE_RECURSE "${OUT}")
    file(MAKE_DIRECTORY "${OUT}")
    function(run_memcard_guest profile name directory out_hash)
      set(capture "${directory}/${name}.txt")
      string(JOIN " " extra_flags ${ARGN})
      execute_process(COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=memcard_roundtrip
          -DIMAGE=${IMAGE} -DFRAMES=120 -DPROFILE=${profile}
          "-DFLAGS=--save-dir ${directory} ${extra_flags} --hash --png 120:${directory}/${name}.png"
          -DCSV=${CSV} -DCAPTURE=${capture} -DRUN=${RUN} "-DEMULATOR=${EMULATOR}"
          -P ${CMAKE_CURRENT_LIST_FILE}
        RESULT_VARIABLE rc OUTPUT_VARIABLE judge_out ERROR_VARIABLE judge_err)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "memcard ${name} mailbox judge failed: ${judge_out}${judge_err}")
      endif()
      file(READ "${capture}" report)
      if(report MATCHES "bad frame checksums")
        message(FATAL_ERROR "memcard ${name} imported an invalid persisted frame:\n${report}")
      endif()
      string(REGEX MATCH "frame 120 sha256 ([0-9a-f]+)" frame_line "${report}")
      if(frame_line STREQUAL "")
        message(FATAL_ERROR "memcard ${name} did not print its frame-120 hash:\n${report}")
      endif()
      string(REGEX REPLACE ".*sha256 " "" frame_hash "${frame_line}")
      if(name STREQUAL "first")
        set(expected_hash "c532f85314c83a974466042df32a03ef7ce02ce8aea7c386843e44242d027a99")
      elseif(name STREQUAL "second")
        set(expected_hash "cd1c037ef800397a9c95eb23ebc5524710f55db2eca8e03c975f841f0e9232db")
      elseif(name STREQUAL "missing")
        set(expected_hash "c532f85314c83a974466042df32a03ef7ce02ce8aea7c386843e44242d027a99")
      elseif(name STREQUAL "wrong")
        set(expected_hash "543fbfefe1dd81b5e59def1ab73bd902bd13a93285f332f54664e1479e40e545")
      endif()
      if(DEFINED expected_hash AND NOT frame_hash STREQUAL expected_hash)
        message(FATAL_ERROR "memcard ${name} frame-120 hash is ${frame_hash}, expected ${expected_hash}")
      endif()
      set(${out_hash} "${frame_hash}" PARENT_SCOPE)
    endfunction()
    function(check_memcard_value path value label)
      if(NOT EXISTS "${path}")
        message(FATAL_ERROR "${label} card image was not persisted: ${path}")
      endif()
      file(SIZE "${path}" card_size)
      if(NOT card_size EQUAL 131072)
        message(FATAL_ERROR "${label} card image has ${card_size} bytes, expected 131072")
      endif()
      file(READ "${path}" card_value LIMIT 1 OFFSET 128 HEX)
      string(TOLOWER "${card_value}" card_value)
      if(NOT card_value STREQUAL value)
        message(FATAL_ERROR "${label} sector-1 counter is ${card_value}, expected ${value}")
      endif()
      file(READ "${path}" frame_checksum LIMIT 1 OFFSET 255 HEX)
      string(TOLOWER "${frame_checksum}" frame_checksum)
      if(NOT frame_checksum STREQUAL value)
        message(FATAL_ERROR "${label} sector-1 frame checksum is ${frame_checksum}, expected ${value}")
      endif()
    endfunction()
    if(CASE STREQUAL "memcard_roundtrip")
      run_memcard_guest(first first "${OUT}" first_hash)
      check_memcard_value("${OUT}/memcard_roundtrip.srm" "01" "first-process card 1")
      check_memcard_value("${OUT}/memcard_roundtrip.1.mcr" "02" "first-process card 2")
      run_memcard_guest(second second "${OUT}" second_hash)
      check_memcard_value("${OUT}/memcard_roundtrip.srm" "02" "second-process card 1")
      check_memcard_value("${OUT}/memcard_roundtrip.1.mcr" "03" "second-process card 2")
      if(first_hash STREQUAL second_hash)
        message(FATAL_ERROR "fresh card values 1/2 and 2/3 produced the same frame-120 hash")
      endif()
      message(STATUS "memcard frame-120 hashes: first=${first_hash} second=${second_hash}")
      set(literal_dir "${OUT}/literal")
      file(MAKE_DIRECTORY "${literal_dir}")
      run_memcard_guest(first literal-first "${literal_dir}" first_literal_hash
        --memcard-names serial --serial sLuS_123.45)
      check_memcard_value("${literal_dir}/sLuS_123.45.srm" "01" "first-process literal card 1")
      check_memcard_value("${literal_dir}/sLuS_123.45.1.mcr" "02" "first-process literal card 2")
      run_memcard_guest(second literal-second "${literal_dir}" second_literal_hash
        --memcard-names serial --serial sLuS_123.45)
      check_memcard_value("${literal_dir}/sLuS_123.45.srm" "02" "second-process literal card 1")
      check_memcard_value("${literal_dir}/sLuS_123.45.1.mcr" "03" "second-process literal card 2")
      file(GLOB literal_card_files LIST_DIRECTORIES FALSE
        "${literal_dir}/*.srm" "${literal_dir}/*.mcr")
      set(expected_literal_card_files
        "${literal_dir}/sLuS_123.45.srm" "${literal_dir}/sLuS_123.45.1.mcr")
      list(SORT literal_card_files)
      list(SORT expected_literal_card_files)
      if(NOT literal_card_files STREQUAL expected_literal_card_files)
        message(FATAL_ERROR "literal serial produced card files ${literal_card_files}, expected ${expected_literal_card_files}")
      endif()
      if(first_literal_hash STREQUAL second_literal_hash)
        message(FATAL_ERROR "literal card values 1/2 and 2/3 produced the same frame-120 hash")
      endif()
      message(STATUS "literal memcard frame-120 hashes: first=${first_literal_hash} second=${second_literal_hash}")
    else()
      file(MAKE_DIRECTORY "${OUT}/missing" "${OUT}/wrong")
      run_memcard_guest(missing missing "${OUT}/missing" missing_hash)
      check_memcard_value("${OUT}/missing/memcard_roundtrip.srm" "01" "missing-card control card 1")
      check_memcard_value("${OUT}/missing/memcard_roundtrip.1.mcr" "02" "missing-card control card 2")
      file(COPY_FILE "${OUT}/missing/memcard_roundtrip.1.mcr"
        "${OUT}/wrong/memcard_roundtrip.srm")
      run_memcard_guest(wrong wrong "${OUT}/wrong" wrong_hash)
      check_memcard_value("${OUT}/wrong/memcard_roundtrip.srm" "03" "wrong-card control card 1")
      check_memcard_value("${OUT}/wrong/memcard_roundtrip.1.mcr" "02" "wrong-card control card 2")
      if(missing_hash STREQUAL wrong_hash)
        message(FATAL_ERROR "missing and wrong card images produced the same frame-120 hash")
      endif()
      message(STATUS "memcard control frame-120 hashes: missing=${missing_hash} wrong=${wrong_hash}")
    endif()
  elseif(CASE STREQUAL "pad_counter_press60")
    file(MAKE_DIRECTORY "${OUT}")
    file(WRITE "${OUT}/pad-counter-none.inputs"
      "1 p1=digital:.:128,128,128,128 p2=.\n")
    file(WRITE "${OUT}/pad-counter-press60.inputs"
      "1 p1=digital:.:128,128,128,128 p2=.\n60 p1=digital:X:128,128,128,128 p2=.\n61 p1=digital:.:128,128,128,128 p2=.\n")
    foreach(scenario IN ITEMS none press60)
      set(capture "${OUT}/pad-counter-${scenario}.txt")
      execute_process(COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge
          -DFIXTURE=pad_counter_${scenario} -DIMAGE=${IMAGE} -DFRAMES=300 -DPROFILE=ntsc-u
          "-DFLAGS=--inputs ${OUT}/pad-counter-${scenario}.inputs --hash"
          -DCSV=${CSV} -DCAPTURE=${capture} -DRUN=${RUN} "-DEMULATOR=${EMULATOR}"
          -P ${CMAKE_CURRENT_LIST_FILE}
        RESULT_VARIABLE rc OUTPUT_VARIABLE judge_out ERROR_VARIABLE judge_err)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "pad_counter ${scenario} mailbox judge failed: ${judge_out}${judge_err}")
      endif()
      file(READ "${capture}" report)
      if(NOT report MATCHES "(^|\n)lag frames=150(\n|$)")
        message(FATAL_ERROR "pad_counter ${scenario} did not report 150 lag frames across mailbox peeks:\n${report}")
      endif()
      string(REGEX MATCH "frame 300 sha256 [0-9a-f]+" frame_line "${report}")
      if(frame_line STREQUAL "")
        message(FATAL_ERROR "pad_counter ${scenario} did not report its frame 300 hash:\n${report}")
      endif()
      string(REGEX REPLACE ".*sha256 ([0-9a-f]+)" "\\1" frame_hash "${frame_line}")
      if(scenario STREQUAL "none")
        set(expected_hash "${schway__pad_counter_no_press_hash}")
      else()
        set(expected_hash "${schway__pad_counter_one_press_hash}")
      endif()
      if(NOT frame_hash STREQUAL expected_hash)
        message(FATAL_ERROR "pad_counter ${scenario} frame 300 hash did not match its pixel-checked pin")
      endif()
      set(pad_counter_hash_${scenario} "${frame_hash}")
    endforeach()
    if(pad_counter_hash_none STREQUAL pad_counter_hash_press60)
      message(FATAL_ERROR "press@60 did not change the frame 300 hash")
    endif()
  elseif(CASE STREQUAL "pad_counter_movies")
    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    # Keep the controller connected for the no-press control; an absent record
    # leaves the input snapshot disconnected and the guest waits for an ACK.
    file(WRITE "${OUT}/pad-counter-empty.inputs"
      "1 p1=digital:.:128,128,128,128 p2=.\n")
    file(WRITE "${OUT}/pad-counter-held.inputs"
      "1 p1=digital:.:128,128,128,128 p2=.\n"
      "60 p1=digital:X:128,128,128,128 p2=.\n"
      "120 p1=digital:X:128,128,128,128 p2=.\n"
      "180 p1=digital:X:128,128,128,128 p2=.\n"
      "240 p1=digital:X:128,128,128,128 p2=.\n")
    file(WRITE "${OUT}/pad-counter-three_edges.inputs"
      "1 p1=digital:.:128,128,128,128 p2=.\n"
      "180 p1=digital:X:128,128,128,128 p2=.\n"
      "181 p1=digital:.:128,128,128,128 p2=.\n"
      "60 p1=digital:X:128,128,128,128 p2=.\n"
      "61 p1=digital:.:128,128,128,128 p2=.\n"
      "120 p1=digital:X:128,128,128,128 p2=.\n"
      "121 p1=digital:.:128,128,128,128 p2=.\n")
    foreach(scenario IN ITEMS empty held three_edges)
      set(fixture pad_counter_${scenario})
      set(capture "${OUT}/pad-counter-movies-${scenario}.txt")
      set(movie_flags "--inputs ${OUT}/pad-counter-${scenario}.inputs --hash")
      if(scenario STREQUAL "three_edges")
        string(APPEND movie_flags " --png 300:${OUT}/pad-counter-three_edges.png")
      endif()
      execute_process(COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge
          -DFIXTURE=${fixture} -DIMAGE=${IMAGE} -DFRAMES=300 -DPROFILE=ntsc-u
          "-DFLAGS=${movie_flags}"
          -DCSV=${CSV} -DCAPTURE=${capture} -DRUN=${RUN} "-DEMULATOR=${EMULATOR}"
          -P ${CMAKE_CURRENT_LIST_FILE}
        RESULT_VARIABLE rc OUTPUT_VARIABLE judge_out ERROR_VARIABLE judge_err)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "pad_counter ${scenario} mailbox judge failed: ${judge_out}${judge_err}")
      endif()
      file(READ "${capture}" report)
      if(NOT report MATCHES "(^|\n)lag frames=150(\n|$)")
        message(FATAL_ERROR "pad_counter ${scenario} did not report 150 lag frames across mailbox peeks:\n${report}")
      endif()
      string(REGEX MATCH "frame 300 sha256 ([0-9a-f]+)" frame_line "${report}")
      if(frame_line STREQUAL "")
        message(FATAL_ERROR "pad_counter ${scenario} did not report its frame 300 hash:\n${report}")
      endif()
      set(pad_counter_hash_${scenario} "${CMAKE_MATCH_1}")
    endforeach()
    if(NOT pad_counter_hash_empty STREQUAL schway__pad_counter_no_press_hash OR
       NOT pad_counter_hash_held STREQUAL schway__pad_counter_one_press_hash OR
       pad_counter_hash_empty STREQUAL pad_counter_hash_three_edges OR
       pad_counter_hash_held STREQUAL pad_counter_hash_three_edges)
      message(FATAL_ERROR "empty/held/three-edge movies produced unexpected frame-300 hashes")
    endif()
    function(refuse_pad_movie name contents expected_reason)
      set(path "${OUT}/pad-counter-${name}-invalid.inputs")
      file(WRITE "${path}" "${contents}")
      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${IMAGE}" --frames 1
          --stop-on mailbox --inputs "${path}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "2" OR NOT out STREQUAL "" OR
         NOT err MATCHES "invalid input movie at line [0-9]+" OR NOT err MATCHES "${expected_reason}")
        message(FATAL_ERROR "pad_counter invalid movie ${name} was not refused before guest output:\n${out}${err}")
      endif()
    endfunction()
    refuse_pad_movie(ordering
      "60 p1=digital:X:128,128,128,128 p2=.\n60 p1=digital:.:128,128,128,128 p2=.\n"
      "conflicting input records")
    refuse_pad_movie(encoding "60 p1=digital:.:1x,128,128,128 p2=.\n"
      "axis values must be decimal numbers")
  elseif(CASE STREQUAL "mailbox_judge")
    string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
    # Runs the fixture to its sealed mailbox and judges every record against the fixture's rows in CSV
    # (fixture,test,profile,expected,source,citation): the nth row of the fixture is the record with
    # id n, expected is a hex value or lo..hi, and a record outside its row, a row with no record or a
    # record with no row fails. ALLOW lines (date, fixture, row, new value, evidence) accept another
    # value for a row; one that applies to no record is an error. FLAGS are extra runner options and
    # FAULT_KIND, when given, is the kind the printed first-fault line must name. Only the rows whose
    # profile is * or PROFILE are judged and numbered; SHIFT, a negative control's knob, is added to both
    # bounds of every row.
    separate_arguments(flags UNIX_COMMAND "${FLAGS}")
    if(NOT DEFINED SHIFT)
      set(SHIFT 0)
    endif()
    if(DEFINED FAKE_OUTPUT)
      string(REPLACE "|" "\n" out "${FAKE_OUTPUT}")
      set(rc 0)
    else()
      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${IMAGE}" --stop-on mailbox --frames ${FRAMES}
        ${flags} RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE out)
    endif()
    if(DEFINED CAPTURE)
      file(WRITE "${CAPTURE}" "${out}")
    endif()
    set(errors "")
    if(NOT rc STREQUAL "0")
      list(APPEND errors "the runner exited ${rc}")
    endif()
    if(NOT out MATCHES "(^|\n)mailbox SWMB status=([0-9a-f][0-9a-f]) records=([0-9]+)\n")
      list(APPEND errors "no mailbox header with status and record count")
    else()
      set(mailbox_status "${CMAKE_MATCH_2}")
      set(mailbox_count "${CMAKE_MATCH_3}")
      if(NOT mailbox_status STREQUAL "00")
        list(APPEND errors "mailbox status is ${mailbox_status}, not 00")
      endif()
    endif()
    if(NOT "${FAULT_KIND}" STREQUAL "" AND NOT out MATCHES "(^|\n)fault frame=[0-9]+ [^\n]* kind=${FAULT_KIND}\n")
      list(APPEND errors "no first-fault line with kind=${FAULT_KIND}")
    endif()
    string(REGEX MATCHALL "(^|\n)mailbox [0-9a-f]+=[0-9a-f]+" lines "${out}")
    set(record_ids "")
    list(LENGTH lines reported_records)
    if(DEFINED mailbox_count AND NOT reported_records EQUAL mailbox_count)
      list(APPEND errors "mailbox header says ${mailbox_count} records, output has ${reported_records}")
    endif()
    foreach(line IN LISTS lines)
      string(REGEX REPLACE "^\n?mailbox ([0-9a-f]+)=([0-9a-f]+)$" "\\1;\\2" pair "${line}")
      list(GET pair 0 id_hex)
      list(GET pair 1 value)
      math(EXPR id "0x${id_hex}")
      if(id IN_LIST record_ids)
        list(APPEND errors "duplicate mailbox record ID ${id}")
      else()
        list(APPEND record_ids "${id}")
      endif()
      set(record_${id} "${value}")
    endforeach()
    file(STRINGS "${CSV}" csv_lines)
    set(nrows 0)
    foreach(line IN LISTS csv_lines)
      string(REPLACE "," ";" fields "${line}")
      list(GET fields 0 first)
      if(first STREQUAL FIXTURE)
        list(LENGTH fields nfields)
        list(GET fields 2 profile)
        list(GET fields 4 source)
        if(NOT nfields EQUAL 6 OR NOT source MATCHES "^(doc|hw)$")
          list(APPEND errors "malformed row (six fields, source doc or hw): ${line}")
        endif()
        if(profile STREQUAL "*" OR profile STREQUAL "${PROFILE}")
          math(EXPR nrows "${nrows} + 1")
          set(row_${nrows} "${fields}")
        endif()
      endif()
    endforeach()
    set(allow_lines "")
    if(EXISTS "${ALLOW}")
      file(STRINGS "${ALLOW}" allow_lines)
    endif()
    set(allowed "")
    foreach(line IN LISTS allow_lines)
      if(NOT line MATCHES "^[ \t]*(#|$)" AND line MATCHES "^[^ ]+ ${FIXTURE} ")
        if(NOT line MATCHES "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [^ ]+ ([^ ]+) ([0-9a-f]+) [^ ].*$")
          list(APPEND errors "malformed allow line: ${line}")
        else()
          list(APPEND allowed "${CMAKE_MATCH_1}=${CMAKE_MATCH_2}")
        endif()
      endif()
    endforeach()
    set(used "")
    set(id 0)
    while(id LESS nrows)
      math(EXPR id "${id} + 1")
      list(GET row_${id} 1 test)
      list(GET row_${id} 3 expected)
      if(NOT DEFINED record_${id})
        list(APPEND errors "${test}: no record ${id}")
        continue()
      endif()
      set(value "${record_${id}}")
      unset(record_${id})
      if(expected MATCHES "^([0-9a-f]+)[.][.]([0-9a-f]+)$")
        set(lo ${CMAKE_MATCH_1})
        set(hi ${CMAKE_MATCH_2})
      else()
        set(lo ${expected})
        set(hi ${expected})
      endif()
      math(EXPR value_n "0x${value}")
      math(EXPR lo_n "0x${lo} + ${SHIFT}")
      math(EXPR hi_n "0x${hi} + ${SHIFT}")
      if(value_n LESS lo_n OR value_n GREATER hi_n)
        if("${test}=${value}" IN_LIST allowed)
          list(APPEND used "${test}=${value}")
        else()
          list(APPEND errors "${test}: record ${id} is ${value}, the row says ${expected}")
        endif()
      endif()
    endwhile()
    foreach(entry IN LISTS allowed)
      if(NOT entry IN_LIST used)
        list(APPEND errors "allow line ${entry} applies to no record")
      endif()
    endforeach()
    get_cmake_property(leftover VARIABLES)
    foreach(var IN LISTS leftover)
      if(var MATCHES "^record_([0-9]+)$")
        list(APPEND errors "record ${CMAKE_MATCH_1} has no row")
      endif()
    endforeach()
    if(errors)
      string(REPLACE ";" "\n  " errors "${errors}")
      message(FATAL_ERROR "${FIXTURE}: judged against ${CSV}:\n  ${errors}\n${out}")
    endif()
  elseif(CASE STREQUAL "trace")
    # The runner's first-fault report for a fault.exe of one class: exit 7, the fault line naming the
    # kind, then a tail of exactly 4,096 twelve-field lines that ends in the fault event. An exception
    # loop's tail ends with its repeat count, NOTE, in the last field.
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FILE}" --trace first-fault --frames 30
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc STREQUAL "7" OR NOT out MATCHES "(^|\n)fault frame=[0-9]+ [^\n]* kind=${KIND}\n")
      message(FATAL_ERROR "schwaystation-run --exe ${FILE} --trace first-fault: expected exit 7 and a "
        "fault line with kind=${KIND}, got exit ${rc}")
    endif()
    string(REPEAT "\t[^\t]+" 11 rest)
    string(REGEX MATCHALL "[0-9]+${rest}\n" tail "${out}")
    list(LENGTH tail n)
    list(GET tail -1 last)
    if(NOT n EQUAL 4096)
      message(FATAL_ERROR "${KIND}: the tail has ${n} twelve-field lines, not 4096")
    elseif(NOT last MATCHES "^[0-9]+\t[0-9]+\t[0-9]+\t[0-9]+\t0x[0-9a-f]+\t0x[0-9a-f]+\tfault\t")
      message(FATAL_ERROR "${KIND}: the last tail line is not a fault event:\n${last}")
    elseif(NOT "${NOTE}" STREQUAL "" AND NOT last MATCHES "\t${NOTE}\n$")
      message(FATAL_ERROR "${KIND}: the fault event's note is not ${NOTE}:\n${last}")
    endif()
  elseif(CASE STREQUAL "exit_port")
    # The runner's outcome for the exit port byte: 00h exits 0 and prints no report; 2Ah exits 6 and
    # prints the line that names it. The port needs the debug-port flag, so --tty is given.
    function(expect_exit file code regex)
      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${file}" --tty --frames 10
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE out)
      if(NOT rc STREQUAL code OR NOT out MATCHES "${regex}")
        message(FATAL_ERROR "schwaystation-run --exe ${file}: expected exit ${code} and output matching\n"
          "  ${regex}\ngot exit ${rc} and output\n${out}")
      endif()
    endfunction()
    expect_exit("${OK}" 0 "^$")
    expect_exit("${FAIL}" 6 "(^|\n)exit code=0x2a\n")
  elseif(CASE STREQUAL "array")
    # Writes the assembled stub kernel as src/stub_kernel.c: 12 bytes to a line, the
    # array and its size, with the command that regenerates it.
    #   cmake -DCASE=array -DFILE=<build>/fixtures/stub.bin -DOUT=src/stub_kernel.c -P tests/fixtures/tests.cmake
    file(READ "${FILE}" hex HEX)
    string(REGEX MATCHALL ".." bytes "${hex}")
    set(body "")
    set(count 0)
    foreach(byte IN LISTS bytes)
      math(EXPR column "${count} % 12")
      if(column EQUAL 0)
        string(APPEND body "   ")
      endif()
      string(APPEND body " 0x${byte},")
      math(EXPR count "${count} + 1")
      math(EXPR column "${count} % 12")
      if(column EQUAL 0)
        string(APPEND body "\n")
      endif()
    endforeach()
    if(NOT body MATCHES "\n$")
      string(APPEND body "\n")
    endif()
    file(CONFIGURE OUTPUT "${OUT}" NEWLINE_STYLE UNIX @ONLY CONTENT
"/* The stub kernel: the BIOS image the core maps at BFC00000h when the host gives none.
   Generated from tests/fixtures/src/stub/stub.asm; do not edit. To regenerate, assemble
   the fixtures, then
     cmake -DCASE=array -DFILE=<build>/fixtures/stub.bin -DOUT=src/stub_kernel.c \\
       -P tests/fixtures/tests.cmake
   and update the digests in tests/fixtures/manifest.txt and PROVENANCE.md.
   fixtures.stub_drift fails while the two disagree. */
#include \"internal.h\"

const uint8_t schway__stub_kernel_image[] = {
${body}};

const uint32_t schway__stub_kernel_size = (uint32_t)sizeof schway__stub_kernel_image;
")
  else()
    message(FATAL_ERROR "unknown CASE '${CASE}'")
  endif()
  return()
endif()

include(${PROJECT_SOURCE_DIR}/cmake/Armips.cmake)

# schway__fixture(<name> <source.asm> [armips options...]): assembles
# tests/fixtures/src/<source> into ${SCHWAYSTATION_FIXTURES_DIR}/<name> with
# the pinned armips; the output path reaches the source as IMAGE.
set(SCHWAYSTATION_FIXTURES_DIR ${PROJECT_BINARY_DIR}/fixtures)
set(schway__fixture_src ${CMAKE_CURRENT_LIST_DIR}/src)
function(schway__fixture name source)
  set(out ${SCHWAYSTATION_FIXTURES_DIR}/${name})
  add_custom_command(OUTPUT ${out}
    COMMAND ${CMAKE_COMMAND} -E make_directory ${SCHWAYSTATION_FIXTURES_DIR}
    COMMAND ${SCHWAYSTATION_ARMIPS} -strequ IMAGE ${out} ${ARGN} ${source}
    WORKING_DIRECTORY ${schway__fixture_src}
    DEPENDS schwaystation-armips ${schway__fixture_src}/${source} ${schway__fixture_src}/header.inc
      ${schway__fixture_src}/mailbox.inc ${schway__fixture_extra}
    COMMENT "armips ${source}"
    VERBATIM)
  set_property(GLOBAL APPEND PROPERTY SCHWAY__FIXTURE_OUTPUTS ${out})
endfunction()

schway__fixture(hello.exe hello.asm)
schway__fixture(exc_default.exe exc_default.asm)
schway__fixture(exc_handler.exe exc_default.asm -definelabel USE_HANDLER 1)
schway__fixture(exit_port.exe exit_port.asm -equ CODE 0)
schway__fixture(exit_port_fail.exe exit_port.asm -equ CODE 0x2A)
schway__fixture(exc_matrix.exe exc_matrix.asm)
schway__fixture(hang.exe hang.asm)
schway__fixture(mailbox_fault.exe mailbox_fail.asm -equ MODE 0)
schway__fixture(mailbox_crc.exe mailbox_fail.asm -equ MODE 1)
schway__fixture(unbuilt.exe unbuilt.asm -equ MODE 0)
schway__fixture(gap_write.exe unbuilt.asm -equ MODE 1)
set(schway__fixture_extra ${schway__fixture_src}/gte_cases.inc) # the include only gte_vectors.asm reads
schway__fixture(gte_vectors.exe gte_vectors.asm)
set(schway__fixture_extra "")
schway__fixture(dma_chain.exe dma_chain.asm)
schway__fixture(timers_lines.exe timers_lines.asm)
schway__fixture(gpu_motion.exe gpu_motion.asm)
schway__fixture(pad_counter.exe pad_counter.asm)
schway__fixture(memcard_roundtrip.exe memcard_roundtrip.asm)
schway__fixture(pocketstation_storage.exe pocketstation_storage.asm)
set(schway__fixture_extra ${schway__fixture_src}/spu_blocks.inc)
schway__fixture(spu_tone.exe spu_tone.asm)
schway__fixture(playable.exe playable.asm)
set(schway__fixture_extra "")
foreach(row IN ITEMS
    "10|0|10" "8|1|8" "7|64|7" "5|2|5" "4|3|4" "10|0|5" "8|1|2" "4|3|1")
  string(REPLACE "|" ";" fields "${row}")
  list(GET fields 0 divisor)
  list(GET fields 1 display_mode)
  list(GET fields 2 window)
  schway__fixture(timers_lines_d${divisor}_w${window}.exe timers_lines.asm
    -definelabel TIMING 1 -definelabel DIVISOR ${divisor}
    -definelabel DISPLAY_MODE ${display_mode} -definelabel WINDOW ${window})
endforeach()
set(schway__fault_kinds unmapped_read unmapped_write unmapped_fetch misaligned_read misaligned_write
  misaligned_fetch reserved_instruction cop_unusable exception_loop)
set(schway__fault_index 1)
foreach(kind IN LISTS schway__fault_kinds)
  schway__fixture(fault_${kind}.exe fault.asm -equ KIND ${schway__fault_index})
  math(EXPR schway__fault_index "${schway__fault_index} + 1")
endforeach()
schway__fixture(stub.bin stub/stub.asm)

get_property(schway__fixture_outputs GLOBAL PROPERTY SCHWAY__FIXTURE_OUTPUTS)
add_custom_target(schwaystation-fixtures ALL DEPENDS ${schway__fixture_outputs})
include(${PROJECT_SOURCE_DIR}/cmake/DiscFixtures.cmake)
include(${PROJECT_SOURCE_DIR}/cmake/PlayableFixture.cmake)

if(NOT schway__include_fixture_tests)
  return()
endif()

# Fault prevented: an assembled image whose header does not describe it, so
# every fixture built from header.inc loads wrongly.
schway_add_test(NAME fixtures.hello.header
  COMMAND ${CMAKE_COMMAND} -DCASE=header -DFILE=${SCHWAYSTATION_FIXTURES_DIR}/hello.exe
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a probe report that disagrees with the image's own bytes:
# a header field, the size or the achievement-hash MD5 read wrongly.
string(REPLACE ";" "$<SEMICOLON>" schway__probe_emulator "${CMAKE_CROSSCOMPILING_EMULATOR}")
schway__playable_register_tests()
# Fault prevented: the generated playable CUE differs by host line endings or its track layout drifts.
schway_add_test(NAME fixtures.playable.cue_controls
  COMMAND ${CMAKE_COMMAND} -DCASE=controls -DOUT=${PROJECT_BINARY_DIR}/tests/playable-cue-controls
    "-DCUE=${SCHWAYSTATION_FIXTURES_DIR}/playable/playable.cue"
    -P ${PROJECT_SOURCE_DIR}/cmake/CanonicalizePlayableCue.cmake
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.probe.hello
  COMMAND ${CMAKE_COMMAND} -DCASE=probe -DFILE=${SCHWAYSTATION_FIXTURES_DIR}/hello.exe
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a runner that loads an image but loses its text, or prints
# one of the two sources only: hello.exe's lines reach standard output.
schway_add_test(NAME fixtures.hello.tty
  COMMAND ${CMAKE_COMMAND} -DCASE=tty -DFILE=${SCHWAYSTATION_FIXTURES_DIR}/hello.exe
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: input snapshots that do not reach scheduled guest SIO polls, the counter pixels,
# the lag result or the frame-300 image.
schway_add_test(NAME fixtures.pad_counter.press60
  COMMAND ${CMAKE_COMMAND} -DCASE=pad_counter_press60 -DOUT=${PROJECT_BINARY_DIR}/tests
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/pad_counter.exe -DFRAMES=300
    -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 120)

# Fault prevented: card writes that never survive a fresh runner process or are routed to the wrong slot.
schway_add_test(NAME fixtures.memcard_roundtrip.persistence
  COMMAND ${CMAKE_COMMAND} -DCASE=memcard_roundtrip -DOUT=${PROJECT_BINARY_DIR}/tests/memcard-roundtrip
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/memcard_roundtrip.exe
    -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 120)

# Fault prevented: absent or wrong-slot card images that fail to change the guest's visible value.
schway_add_test(NAME fixtures.memcard_roundtrip.controls
  COMMAND ${CMAKE_COMMAND} -DCASE=memcard_controls -DOUT=${PROJECT_BINARY_DIR}/tests/memcard-controls
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/memcard_roundtrip.exe
    -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 180)

# Fault prevented: repeated held snapshots count as extra edges, released presses are missed,
# peeks clear lag, or malformed/conflicting movies reach guest execution.
schway_add_test(NAME fixtures.pad_counter.movies
  COMMAND ${CMAKE_COMMAND} -DCASE=pad_counter_movies -DOUT=${PROJECT_BINARY_DIR}/tests
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/pad_counter.exe -DFRAMES=300
    -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 180)

# Fault prevented: a runner that never reads the fixture's mailbox, or reads it wrongly: the sealed
# mailbox of hello.exe ends the run with exit 0 and prints its records. The second test is the
# command the project's success criterion for this protocol names, with the default frame cap.
foreach(case mailbox criterion4)
  schway_add_test(NAME fixtures.hello.${case}
    COMMAND ${CMAKE_COMMAND} -DCASE=${case} -DFILE=${SCHWAYSTATION_FIXTURES_DIR}/hello.exe
      -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
      -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS fixtures portable TIMEOUT 30)
endforeach()

# Fault prevented: an exit byte that is lost or reported as another value, or a
# zero that fails the run. Byte 00h exits 0 with no report; 2Ah exits 6 and
# the runner prints exit code=0x2a.
schway_add_test(NAME fixtures.exit_port
  COMMAND ${CMAKE_COMMAND} -DCASE=exit_port -DOK=${SCHWAYSTATION_FIXTURES_DIR}/exit_port.exe
    -DFAIL=${SCHWAYSTATION_FIXTURES_DIR}/exit_port_fail.exe
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 30)

# The runner's outcome for a fixture: expect_runner(<test> <exit status> <regex> <runner arguments>)
# runs the runner on a built fixture and passes only for that exit status and a matching output.
function(expect_runner name code regex)
  set(cmd ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-run> ${ARGN})
  string(REPLACE ";" "$<SEMICOLON>" cmd "${cmd}")
  schway_add_test(NAME ${name}
    COMMAND ${CMAKE_COMMAND} "-DCMD=${cmd}" -DCODE=${code} "-DREGEX=${regex}"
      -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
    LABELS fixtures portable TIMEOUT 30)
endfunction()

# Fault prevented: a program that never finishes, a fixture that reports a fault and a mailbox whose
# CRC is wrong, each reported as success or as the wrong outcome. A jump to itself is a hang, status 8,
# naming the frame cap and the program counter; a fault status and a CRC mismatch are status 6.
string(REPEAT "[0-9a-f]" 8 schway__hex8) # CMake regular expressions have no {n} count
expect_runner(fixtures.hang 8 "^hang frames=[0-9]+ pc=0x${schway__hex8}"
  --exe ${SCHWAYSTATION_FIXTURES_DIR}/hang.exe --stop-on mailbox --frames 5)
expect_runner(fixtures.mailbox_fault 6 "mailbox SWMB status=ff records=1"
  --exe ${SCHWAYSTATION_FIXTURES_DIR}/mailbox_fault.exe --stop-on mailbox --frames 30)
expect_runner(fixtures.mailbox_crc 6 "mailbox crc mismatch"
  --exe ${SCHWAYSTATION_FIXTURES_DIR}/mailbox_crc.exe --stop-on mailbox --frames 30)

# Fault prevented: a malformed standard card ID transaction, an unbounded JOY wait, or a lost
# debug exit byte is reported as success rather than status 6 with the 51h success sentinel.
expect_runner(fixtures.pocketstation_storage 6 "exit code=0x51"
  --exe ${SCHWAYSTATION_FIXTURES_DIR}/pocketstation_storage.exe --tty --frames 10)

# Fault prevented: an exception whose CAUSE, EPC or BadVaddr is wrong for its class, taken with or without
# a branch delay slot: exc_matrix.exe records them in its mailbox and tests/diag/expected.csv judges
# each record. Under --no-stop-on-fault the run goes on past the faulting rows and still names the first.
schway_add_test(NAME fixtures.exc_matrix
  COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=exc_matrix
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/exc_matrix.exe -DFRAMES=30 -DFLAGS=--no-stop-on-fault
    -DFAULT_KIND=misaligned_read -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DALLOW=${PROJECT_SOURCE_DIR}/tests/diag/allow.txt
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a GTE whose results are right when called directly but wrong behind the CPU's COP2 moves,
# load delays and busy stall: gte_vectors.exe replays hardware-captured cases with real COP2 instructions and
# records the CRC-32 of the 64 registers read back; tests/diag/expected.csv judges each against the hardware.
schway_add_test(NAME fixtures.gte_vectors
  COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=gte_vectors
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/gte_vectors.exe -DFRAMES=30
    -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures gte portable TIMEOUT 30)

# Fault prevented: a DMA transfer that is right when the engine is called directly but wrong behind the CPU's
# stores to the DMA registers and its reads that wait: dma_chain.exe runs the ordering-table transfer and the
# linked-list cases of the public hardware tests and times the transfer with Timer 2, and
# tests/diag/expected.csv judges each record.
schway_add_test(NAME fixtures.dma_chain
  COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=dma_chain
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/dma_chain.exe -DFRAMES=30
    -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS dma fixtures portable TIMEOUT 30)

# Fault prevented: a timer or vertical-blank interrupt that is right for one machine profile and wrong for
# the other: timers_lines.exe takes the blanks through its own handler on the NTSC and the PAL machine, and
# the rows of tests/diag/expected.csv for that profile (and the rows for every profile) judge its records.
foreach(schway__profile ntsc_u ntsc_j pal)
  string(REPLACE "_" "-" schway__region ${schway__profile})
  schway_add_test(NAME fixtures.timers_lines.${schway__profile}
    COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=timers_lines
      -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/timers_lines.exe -DFRAMES=120
      -DPROFILE=${schway__region} "-DFLAGS=--region ${schway__region}"
      -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
      -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
      -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS fixtures portable timers TIMEOUT 30)

  # Fault prevented: ranges too wide to tell a wrong counter from a right one: the same run judged against
  # the rows moved up by one counter period (10000h) must fail naming both counters' records.
  string(REPLACE ";" "|" schway__judge_emulator "${CMAKE_CROSSCOMPILING_EMULATOR}")
  set(schway__judge ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=timers_lines
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/timers_lines.exe -DFRAMES=120 -DSHIFT=65536
    -DPROFILE=${schway__region} "-DFLAGS=--region ${schway__region}"
    -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
    -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__judge_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE})
  string(REPLACE ";" "$<SEMICOLON>" schway__judge "${schway__judge}")
  schway_add_test(NAME fixtures.timers_lines.${schway__profile}.self_test
    COMMAND ${CMAKE_COMMAND} "-DCMD=${schway__judge}" -DCODE=1
      "-DREGEX=div8_ticks: record 2 is.*sysclk_ticks: record 3 is"
      -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
    LABELS fixtures portable timers TIMEOUT 30)
endforeach()

foreach(schway__profile ntsc_u ntsc_j pal)
  string(REPLACE "_" "-" schway__region ${schway__profile})
  foreach(divisor IN ITEMS 10 8 7 5 4)
    if(schway__profile STREQUAL "pal")
      if(divisor EQUAL 10 OR divisor EQUAL 5)
        set(window 5)
      elseif(divisor EQUAL 8)
        set(window 2)
      elseif(divisor EQUAL 7)
        set(window 7)
      else()
        set(window 1)
      endif()
    else()
      set(window ${divisor})
    endif()
    set(fixture timers_lines_d${divisor}_w${window})
    schway_add_test(NAME fixtures.timers_lines.${schway__profile}.div${divisor}
      COMMAND ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=${fixture}
        -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/${fixture}.exe -DFRAMES=120
        -DPROFILE=${schway__region} "-DFLAGS=--region ${schway__region}"
        -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
        -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
        -P ${CMAKE_CURRENT_LIST_FILE}
      LABELS fixtures portable timers TIMEOUT 60)
  endforeach()
endforeach()

set(schway__timer_shift ${CMAKE_COMMAND} -DCASE=mailbox_judge -DFIXTURE=timers_lines_d10_w10
  -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/timers_lines_d10_w10.exe -DFRAMES=120 -DSHIFT=1
  -DPROFILE=ntsc-u "-DFLAGS=--region ntsc-u" -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
  -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__judge_emulator}" -P ${CMAKE_CURRENT_LIST_FILE})
string(REPLACE ";" "$<SEMICOLON>" schway__timer_shift "${schway__timer_shift}")
schway_add_test(NAME fixtures.timers_lines.ntsc_u.div10.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${schway__timer_shift}" -DCODE=1
    "-DREGEX=dot_ticks: record 2 is.*lines_per_frame: record 3 is"
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS fixtures portable timers TIMEOUT 60)

set(schway__timer_duplicate ${CMAKE_COMMAND} -DCASE=mailbox_judge
  "-DFAKE_OUTPUT=mailbox SWMB status=00 records=2|mailbox 0001=0000000d|mailbox 0001=0000000d"
  -DFIXTURE=timers_lines_d10_w10 -DFRAMES=120 -DPROFILE=ntsc-u
  -DCSV=${PROJECT_SOURCE_DIR}/tests/diag/expected.csv -P ${CMAKE_CURRENT_LIST_FILE})
string(REPLACE ";" "$<SEMICOLON>" schway__timer_duplicate "${schway__timer_duplicate}")
schway_add_test(NAME fixtures.timers_lines.mailbox_duplicate.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${schway__timer_duplicate}" -DCODE=1
    "-DREGEX=duplicate mailbox record ID 1"
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS fixtures portable timers TIMEOUT 30)

# Fault prevented: a first fault that the runner misses, mislabels or reports with a short tail. Each
# fault.exe class runs more than 4,096 trace records of preamble, then faults once: exit 7, the fault line
# and a tail of exactly 4,096 twelve-field lines ending in the fault event.
foreach(kind IN LISTS schway__fault_kinds)
  set(note "")
  if(kind STREQUAL exception_loop)
    set(note 1000)
  endif()
  schway_add_test(NAME fixtures.trace.${kind}
    COMMAND ${CMAKE_COMMAND} -DCASE=trace -DFILE=${SCHWAYSTATION_FIXTURES_DIR}/fault_${kind}.exe
      -DKIND=${kind} -DNOTE=${note} -DRUN=$<TARGET_FILE:schwaystation-run>
      "-DEMULATOR=${schway__probe_emulator}" -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS fixtures portable TIMEOUT 30)
endforeach()

# Fault prevented: the success-criterion command, with no frame count, that no longer ends in a fault
# line and exit 7 (the default cap is 600 frames).
expect_runner(fixtures.trace.criterion5 7 "(^|\n)fault frame="
  --exe ${SCHWAYSTATION_FIXTURES_DIR}/fault_unmapped_read.exe --trace first-fault)

# Fault prevented: accesses to devices that are not built yet that leave no sign of a program stuck on
# one, and a write to a gap that is dropped without a fault. An SIO1 write ends with exit 0 and an
# unbuilt line; a write to 1F801030h is a first fault.
expect_runner(fixtures.unbuilt_footer 0
  "(^|\n)unbuilt dev=sio n=[0-9]+ last_pc=0x${schway__hex8}(\n|$)"
  --exe ${SCHWAYSTATION_FIXTURES_DIR}/unbuilt.exe --stop-on mailbox --frames 30)
expect_runner(fixtures.gap_write 7 "(^|\n)fault frame=[0-9]+ [^\n]* kind=unmapped_write(\n|$)"
  --exe ${SCHWAYSTATION_FIXTURES_DIR}/gap_write.exe --frames 30)

# Fault prevented: a tampered or wrongly pinned assembler accepted. The
# digest check runs on a local file:// URL with an all-zero digest and must
# exit 1 naming the SHA-256 check; no network is used.
string(REPEAT 0 64 schway__zero_digest)
string(REGEX REPLACE "^([^/])" "/\\1" schway__pin_path "${PROJECT_SOURCE_DIR}/pins.txt")
set(schway__pin_cmd ${CMAKE_COMMAND} -DURL=file://${schway__pin_path}
  -DSHA256=${schway__zero_digest} -DOUT=${PROJECT_BINARY_DIR}/tests/armips_pin.txt
  -P ${PROJECT_SOURCE_DIR}/cmake/Armips.cmake)
string(REPLACE ";" "$<SEMICOLON>" schway__pin_cmd "${schway__pin_cmd}")
schway_add_test(NAME fixtures.armips_pin.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${schway__pin_cmd}" -DCODE=1 "-DREGEX=armips:.*SHA-256"
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a wrong build-tool archive digest accepted after a cached download.
string(REPEAT 0 64 schway__bad_disc_digest)
set(schway__disc_pin_cmd ${CMAKE_COMMAND}
  -DINPUT=${PROJECT_BINARY_DIR}/pins/mkpsxiso/mkpsxiso.tar.gz
  -DSHA256=${schway__bad_disc_digest} -P ${PROJECT_SOURCE_DIR}/cmake/Mkpsxiso.cmake)
string(REPLACE ";" "$<SEMICOLON>" schway__disc_pin_cmd "${schway__disc_pin_cmd}")
schway_add_test(NAME fixtures.disc.pin.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${schway__disc_pin_cmd}" -DCODE=1
    "-DREGEX=mkpsxiso: archive SHA-256 mismatch" -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: a corrupted media artifact accepted by a platform build.
set(schway__media_pin_cmd ${CMAKE_COMMAND}
  -DMEDIA_DIR=${schway__disc_media_dir} -DTEST_ROOT=${PROJECT_BINARY_DIR}/tests/disc-media-pin
  -P ${PROJECT_SOURCE_DIR}/cmake/DiscFixtures.cmake)
string(REPLACE ";" "$<SEMICOLON>" schway__media_pin_cmd "${schway__media_pin_cmd}")
schway_add_test(NAME fixtures.disc.media_pin.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${schway__media_pin_cmd}" -DCODE=1
    "-DREGEX=disc fixtures: run artifact digest mismatch for xa[.]xa"
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: stack-dependent coding bytes or uninitialized XA padding/EDC passing by chance.
schway_add_test(NAME fixtures.disc.media_normalize
  COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/tests/fixtures/media_generator.py"
    "${PROJECT_SOURCE_DIR}/tools/gen_disc.py"
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: per-host media generation drifting from the frozen historical bytes.
set(schway__media_parity_runner "$ENV{SCHWAYSTATION_MEDIA_PARITY_RUNNER}")
if(WIN32)
  set(schway__media_encoder_suffix ".exe")
else()
  set(schway__media_encoder_suffix "")
endif()
if(schway__media_parity_runner STREQUAL "ubuntu-26.04")
  schway_add_test(NAME fixtures.disc.media_reproducible
    COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/tests/fixtures/media_generator.py"
      "${PROJECT_SOURCE_DIR}/tools/gen_disc.py" --reproduce
      --encoder "${PROJECT_BINARY_DIR}/phase18-media-tools/bin/psxavenc${schway__media_encoder_suffix}"
      --baseline "${PROJECT_SOURCE_DIR}/tests/built/media-expected.txt"
      --work-root "${PROJECT_SOURCE_DIR}/build/phase18-media-parity"
      --receipt "${PROJECT_SOURCE_DIR}/build/phase18-media-parity/parity.json"
      --parity-runner "${schway__media_parity_runner}"
    LABELS fixtures portable TIMEOUT 1200 COST 300)
else()
  list(APPEND SCHWAYSTATION_OPTIONAL_UNREGISTERED_TESTS fixtures.disc.media_reproducible)
endif()

# Fault prevented: stale architecture objects being reused from a matching-looking FFmpeg source tree.
schway_add_test(NAME fixtures.media_toolchain.identity_cache
  COMMAND ${CMAKE_COMMAND} "-DPROJECT_ROOT=${PROJECT_SOURCE_DIR}"
    "-DTEST_ROOT=${PROJECT_BINARY_DIR}/tests/media-toolchain-identity"
    -P ${CMAKE_CURRENT_LIST_DIR}/media_toolchain_controls.cmake
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: pinned psxavenc table drift or in-place changes to its Windows compatibility copy.
schway_add_test(NAME fixtures.psxavenc.msvc_compatibility
  COMMAND ${CMAKE_COMMAND} "-DPROJECT_ROOT=${PROJECT_SOURCE_DIR}"
    "-DPROJECT_BINARY_DIR=${PROJECT_BINARY_DIR}"
    -P ${CMAKE_CURRENT_LIST_DIR}/psxavenc_msvc_controls.cmake
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: the owned game capture/replay silently losing its digital port-1 device.
schway_add_test(NAME fixtures.retroarch.capture_config
  COMMAND ${CMAKE_COMMAND} "-DPROJECT_ROOT=${PROJECT_SOURCE_DIR}"
    -P ${PROJECT_SOURCE_DIR}/tests/retroarch/config_controls.cmake
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: a generated cue whose data track cannot expose valid ISO boot metadata.
set(schway__disc_probe_cmd ${CMAKE_CROSSCOMPILING_EMULATOR}
  $<TARGET_FILE:schwaystation-run> --probe ${PROJECT_BINARY_DIR}/fixtures/disc_boot.cue)
string(REPLACE ";" "$<SEMICOLON>" schway__disc_probe_cmd "${schway__disc_probe_cmd}")
schway_add_test(NAME fixtures.disc.probe
  COMMAND ${CMAKE_COMMAND} "-DCMD=${schway__disc_probe_cmd}" -DCODE=0 -DREGEX=format=disc
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: full OpenBIOS disc handoff failing before the existing
# disc_boot guest seals its mailbox, or the runner stopping before its named A/V frame.
set(schway__normal_boot_emulator "${CMAKE_CROSSCOMPILING_EMULATOR}")
string(REPLACE ";" "|" schway__normal_boot_emulator "${schway__normal_boot_emulator}")
schway_add_test(NAME fixtures.disc.normal_boot
  COMMAND ${CMAKE_COMMAND} -DCASE=disc_normal_boot
    "-DRUN=$<TARGET_FILE:schwaystation-run>"
    "-DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios.bin"
    "-DEXPECTED_FILE=${PROJECT_SOURCE_DIR}/tests/built/expected.txt"
    "-DDISC=${PROJECT_BINARY_DIR}/fixtures/disc_boot.cue"
    -DBOUND=900 "-DOUT=${PROJECT_BINARY_DIR}/tests/normal-disc-boot"
    "-DEMULATOR=${schway__normal_boot_emulator}"
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable runner TIMEOUT 180)

# Fault prevented: malformed RetroArch screenshots or replay records accepted
# by the counted real-host comparison helpers.
schway_add_test(NAME fixtures.retroarch.parsers
  COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/tests/retroarch/verify.py" self-test
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a neutral or malformed host replay being mistaken for the
# canonical per-frame controller snapshots, or a one-frame shift being accepted.
schway_add_test(NAME fixtures.playable.input_mapping
  COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/tests/retroarch/verify.py"
    input-mapping-self-test "${PROJECT_SOURCE_DIR}/tests/fixtures/playable.inputs"
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: repeated RetroArch game captures or their runner reference drifting in named A/V results.
schway_add_test(NAME fixtures.playable.output_controls
  COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/tests/retroarch/verify.py"
    game-results-self-test "${PROJECT_SOURCE_DIR}/tests/fixtures/playable.inputs"
  LABELS fixtures portable TIMEOUT 30)

# The stub kernel in the core, white-box: the test sees src/ to read the committed array.
add_executable(schwaystation-test-boot ${CMAKE_CURRENT_LIST_DIR}/boot_tests.c)
target_include_directories(schwaystation-test-boot PRIVATE ${PROJECT_SOURCE_DIR}/src)
target_link_libraries(schwaystation-test-boot PRIVATE schwaystation::schwaystation)
set_target_properties(schwaystation-test-boot PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-boot)

# Fault prevented: a BIOS window that maps another image than the stub, reads
# its bytes in the wrong order, or lets a runaway read on past the image.
schway_add_test(NAME fixtures.stub.window
  COMMAND schwaystation-test-boot stub_window
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: a committed stub that no longer matches its source. The
# assembled stub.bin and the array in src/stub_kernel.c are compared byte for
# byte on every lane, and the first differing offset is printed.
schway_add_test(NAME fixtures.stub_drift
  COMMAND schwaystation-test-boot stub_drift ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 10)

# Fault prevented: an image that never starts, or starts with the wrong global
# pointer or stack: hello.exe boots through the stub and seals its mailbox with
# the records the stub set up.
schway_add_test(NAME fixtures.hello.boot
  COMMAND schwaystation-test-boot hello ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a TTY byte that is lost, reordered or reaches the host by
# only one of its two sources, the debug port and the kernel's putchar.
schway_add_test(NAME fixtures.tty.hello
  COMMAND schwaystation-test-boot tty_hello ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a TTY ring that overwrites old bytes or loses its drop count,
# and debug ports decoded on a retail profile.
schway_add_test(NAME fixtures.tty.ring
  COMMAND schwaystation-test-boot tty_ring
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.tty.flag_off
  COMMAND schwaystation-test-boot tty_flag_off ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a default exception handler that records the wrong
# registers, or does not hand the exception to the handler an image registered.
schway_add_test(NAME fixtures.boot.default_handler
  COMMAND schwaystation-test-boot default_handler ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.boot.registered_handler
  COMMAND schwaystation-test-boot registered_handler ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: the pinned clipping program's BIOS critical-section calls
# being treated as unknown exceptions, while SWMB and unsupported selectors
# retain their existing exception behavior.
schway_add_test(NAME fixtures.boot.stub_syscalls
  COMMAND schwaystation-test-boot stub_syscalls
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.boot.stub_irq_hook
  COMMAND schwaystation-test-boot stub_irq_hook
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.boot.stub_irq_context
  COMMAND schwaystation-test-boot stub_irq_context
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.boot.stub_irq_state
  COMMAND schwaystation-test-boot stub_irq_state
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.boot.stub_irq_controls
  COMMAND schwaystation-test-boot stub_irq_controls
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a runaway past the stub's image that slides on as no-operations.
schway_add_test(NAME fixtures.boot.past_stub
  COMMAND schwaystation-test-boot past_stub
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: an exit that is lost, repeated or reported without its code.
schway_add_test(NAME fixtures.boot.exit_port
  COMMAND schwaystation-test-boot exit_port
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a stop on a first fault that comes late or never, and a
# double fault the host is never told about.
schway_add_test(NAME fixtures.boot.stop_on_fault
  COMMAND schwaystation-test-boot stop_on_fault
  LABELS fixtures portable TIMEOUT 30)
schway_add_test(NAME fixtures.boot.double_fault
  COMMAND schwaystation-test-boot double_fault
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a run that never returns for a looping or hostile guest.
schway_add_test(NAME fixtures.boot.bounded
  COMMAND schwaystation-test-boot bounded
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: a run that carries overshoot in the state, or whose stop
# points differ with how the cycles are split.
schway_add_test(NAME fixtures.boot.split_with_exe
  COMMAND schwaystation-test-boot split_with_exe ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 30)

# Fault prevented: state that drops the SPU voice or the frame continuation
# after a save, or a comparison whose warm-up overflowed the shared audio ring.
schway_add_test(NAME fixtures.boot.spu_fork
  COMMAND schwaystation-test-boot spu_fork ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 60)

# Fault prevented: a real GP0/DMA primitive that fails to change visible
# frames, or GPU VRAM and serialized state lost across a frame-150 resume.
schway_add_test(NAME fixtures.gpu_motion
  COMMAND schwaystation-test-boot gpu_motion ${SCHWAYSTATION_FIXTURES_DIR}
  LABELS fixtures portable TIMEOUT 60)

set(schway__motion_hashes
  "60|20c3dcac8ba7b17ac4a6fd611164d1ca2c1aab03419f72c9ef58f04fe6d47042"
  "120|f92191242105428b4345519f237979aaf0b50b33431ce945f209f03b1d47257d"
  "180|29250a8d7c15cd85cd60c5dd5eeba71ed677de9c1dae7255721374f3081e3cc8")
foreach(row IN LISTS schway__motion_hashes)
  string(REPLACE "|" ";" fields "${row}")
  list(GET fields 0 frame)
  list(GET fields 1 hash)
  schway_add_test(NAME fixtures.gpu_motion.hash.${frame}
    COMMAND ${CMAKE_COMMAND} -DCASE=gpu_motion_hash -DFRAMES=${frame} -DFRAME_HASH=${hash}
      -DSTATE_HASH= -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/gpu_motion.exe
      -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
      -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS fixtures portable TIMEOUT 60)
endforeach()
foreach(row IN ITEMS
    # Format 21 adds serialized gun continuation state. State hashes change
    # while rendered frame hashes remain unchanged.
    "150|8b8ad482d710e39fd0b0f296a42a52389be74cd4b7ffa5956e5799a14aff3e60"
    "180|5c53ec895577a2638a22e14261157a22a7dbffcac552af8c449d0bb0d6f40da0")
  string(REPLACE "|" ";" fields "${row}")
  list(GET fields 0 frame)
  list(GET fields 1 hash)
  schway_add_test(NAME fixtures.gpu_motion.state.${frame}
    COMMAND ${CMAKE_COMMAND} -DCASE=gpu_motion_hash -DFRAMES=${frame} -DFRAME_HASH=
      -DSTATE_HASH=${hash} -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/gpu_motion.exe
      -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${schway__probe_emulator}"
      -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS fixtures portable TIMEOUT 60)
endforeach()
schway_add_test(NAME fixtures.gpu_motion.hash.self_test
  COMMAND ${CMAKE_COMMAND} -DCASE=gpu_motion_hash_negative
    -DIMAGE=${SCHWAYSTATION_FIXTURES_DIR}/gpu_motion.exe -DRUN=$<TARGET_FILE:schwaystation-run>
    "-DEMULATOR=${schway__probe_emulator}" -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS fixtures portable TIMEOUT 60)

# Fault prevented: an expected value that drifted from the vector file it claims to come from: every
# gte_vectors row is recomputed from tests/vectors/gte/ps1tests-1150.bin in C and compared with the CSV.
schway_add_test(NAME fixtures.gte_vectors.guard
  COMMAND schwaystation-test-boot gte_vectors_guard
    ${PROJECT_SOURCE_DIR}/tests/vectors/gte/ps1tests-1150.bin ${PROJECT_SOURCE_DIR}/tests/diag/expected.csv
  LABELS fixtures gte portable TIMEOUT 30)
