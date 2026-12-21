# schwaystation-run: frame hashes, PNG output, bench report, usage and exit statuses, build revision.
#
# Run as a script (cmake -DCASE=<case> ... -P tests.cmake), this file is one
# runner check; include()d by tests/tests.cmake, it registers the tests.
if(CMAKE_SCRIPT_MODE_FILE)
  string(REPLACE "|" ";" EMULATOR "${EMULATOR}")
  # Runs the runner with ARGN and fails unless it exits with code and its
  # merged output matches regex.
  function(expect_exit code regex)
    execute_process(COMMAND ${EMULATOR} ${RUN} ${ARGN} RESULT_VARIABLE rc
      OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc STREQUAL code OR NOT out MATCHES "${regex}")
      message(FATAL_ERROR "schwaystation-run ${ARGN}: expected exit ${code} and output matching\n"
        "  ${regex}\ngot exit ${rc} and output\n${out}")
    endif()
  endfunction()

  # Runs the runner with ARGN through expect_fail.cmake, which passes only
  # for exit 2 and a usage message.
  function(refuse)
    set(CMD ${EMULATOR} ${RUN} ${ARGN})
    set(CODE 2)
    set(REGEX "usage")
    include(${CMAKE_CURRENT_LIST_DIR}/../cmake/expect_fail.cmake)
  endfunction()

  # Runs one case of the bench unit test and fails unless it exits 0.
  function(unit case)
    execute_process(COMMAND ${EMULATOR} ${UNIT} ${case} RESULT_VARIABLE rc
      OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "schwaystation-test-bench ${case}: exit ${rc}\n${out}")
    endif()
  endfunction()

  if(CASE STREQUAL "cheats_cli")
    foreach(var PYTHON3 OUT)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner cheat CLI case requires ${var}")
      endif()
    endforeach()
    file(MAKE_DIRECTORY "${OUT}")
    set(cheat_exe "${OUT}/runner-cheat-boundary.exe")
    set(program [=[
import struct, sys

def lui(rt, immediate): return (0x0f << 26) | (rt << 16) | immediate
def ori(rt, rs, immediate): return (0x0d << 26) | (rs << 21) | (rt << 16) | immediate
def lbu(rt, offset, rs): return (0x24 << 26) | (rs << 21) | (rt << 16) | offset
def lhu(rt, offset, rs): return (0x25 << 26) | (rs << 21) | (rt << 16) | offset
def addiu(rt, rs, immediate): return (0x09 << 26) | (rs << 21) | (rt << 16) | (immediate & 0xffff)
def bne(rs, rt, offset): return (0x05 << 26) | (rs << 21) | (rt << 16) | (offset & 0xffff)
def sb(rt, offset, rs): return (0x28 << 26) | (rs << 21) | (rt << 16) | offset
def jump(address): return (0x02 << 26) | ((address >> 2) & 0x03ffffff)

instructions = [
    lui(11, 0xbf80),
    ori(11, 11, 0x2080),            # debug port in t3
    lui(8, 0x8000),                 # RAM base in t0
    lbu(9, 0x100, 8),               # expected byte cheat in t1
    addiu(10, 0, 0x5a),
    bne(9, 10, 9), 0,               # branch to fail
    lhu(9, 0x102, 8),               # expected halfword cheat in t1
    addiu(10, 0, 0x1234),
    bne(9, 10, 5), 0,               # branch to fail
    addiu(9, 0, ord('Y')),
    sb(9, 0, 11),
    jump(0x80010134), 0,            # stay after success output
    addiu(9, 0, ord('N')),
    sb(9, 0, 11),
    jump(0x80010144), 0,            # stay after failure output
]
header = bytearray(0x800)
header[:8] = b"PS-X EXE"
struct.pack_into("<I", header, 0x10, 0x80010100)
struct.pack_into("<I", header, 0x14, 0)
struct.pack_into("<I", header, 0x18, 0x80010000)
struct.pack_into("<I", header, 0x1c, 0x800)
struct.pack_into("<I", header, 0x30, 0x801ff000)
struct.pack_into("<I", header, 0x34, 0x1000)
header[0x4c:0x4c + 55] = b"Sony Computer Entertainment Inc. for North America area"
image = bytearray(0x800)
struct.pack_into("<%dI" % len(instructions), image, 0x100, *instructions)
with open(sys.argv[1], "wb") as output:
    output.write(header)
    output.write(image)
]=])
    execute_process(COMMAND "${PYTHON3}" -c "${program}" "${cheat_exe}"
      RESULT_VARIABLE fixture_rc OUTPUT_VARIABLE fixture_out ERROR_VARIABLE fixture_err)
    if(NOT fixture_rc STREQUAL "0")
      message(FATAL_ERROR "could not generate the self-authored runner cheat executable: ${fixture_rc}\n"
        "${fixture_out}${fixture_err}")
    endif()
    execute_process(COMMAND ${EMULATOR} "${RUN}" --exe "${cheat_exe}" --frames 1 --tty
      RESULT_VARIABLE baseline_rc OUTPUT_VARIABLE baseline_out ERROR_VARIABLE baseline_err)
    set(baseline_output "${baseline_out}${baseline_err}")
    if(NOT baseline_rc STREQUAL "0" OR NOT baseline_output MATCHES "tty N")
      message(FATAL_ERROR "self-authored runner cheat executable did not report its expected no-cheat value:\\n"
        "exit ${baseline_rc}\\n${baseline_output}")
    endif()
    execute_process(COMMAND ${EMULATOR} "${RUN}" --exe "${cheat_exe}" --frames 1 --tty
        --cheat "30000100 00A5" --cheat "80000102 1234" --cheat "30000100 005A"
      RESULT_VARIABLE valid_rc OUTPUT_VARIABLE valid_out ERROR_VARIABLE valid_err)
    set(valid_output "${valid_out}${valid_err}")
    if(NOT valid_rc STREQUAL "0" OR NOT valid_output MATCHES "tty Y" OR
       valid_output MATCHES "tty N")
      message(FATAL_ERROR "runner did not apply repeatable byte/halfword cheats in option order before the first frame:\n"
        "exit ${valid_rc}\n${valid_output}")
    endif()

    set(rejected_png "${OUT}/runner-cheat-invalid.png")
    file(REMOVE "${rejected_png}")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --exe "${cheat_exe}" --frames 1 --tty
        --png "1:${rejected_png}" --cheat "D0000100 00A5"
      RESULT_VARIABLE invalid_rc OUTPUT_VARIABLE invalid_out ERROR_VARIABLE invalid_err)
    string(TOLOWER "${invalid_out}${invalid_err}" invalid_output_lower)
    if(NOT invalid_rc STREQUAL "2" OR
       NOT invalid_output_lower MATCHES "(cheat|unsupported|unknown option)" OR
       "${invalid_out}${invalid_err}" MATCHES "(tty [YN]|frame [0-9])" OR EXISTS "${rejected_png}")
      message(FATAL_ERROR "runner did not reject invalid cheat text before execution or output mutation:\n"
        "exit ${invalid_rc}\n${invalid_out}${invalid_err}")
    endif()

    set(excess_args "")
    foreach(index RANGE 1 33)
      list(APPEND excess_args --cheat "30000100 00A5")
    endforeach()
    set(excess_png "${OUT}/runner-cheat-too-many.png")
    file(REMOVE "${excess_png}")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --exe "${cheat_exe}" --frames 1 --tty
        --png "1:${excess_png}" ${excess_args}
      RESULT_VARIABLE excess_rc OUTPUT_VARIABLE excess_out ERROR_VARIABLE excess_err)
    string(TOLOWER "${excess_out}${excess_err}" excess_output_lower)
    if(NOT excess_rc STREQUAL "2" OR NOT excess_output_lower MATCHES "too many --cheat entries" OR
       "${excess_out}${excess_err}" MATCHES "(tty [YN]|frame [0-9])" OR EXISTS "${excess_png}")
      message(FATAL_ERROR "runner did not reject an over-cap cheat list before execution or output mutation:\n"
        "exit ${excess_rc}\n${excess_out}${excess_err}")
    endif()
  elseif(CASE STREQUAL "cheats_hash")
    if(NOT DEFINED OUT OR "${OUT}" STREQUAL "")
      message(FATAL_ERROR "runner cheat hash case requires OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    string(REPEAT "[0-9a-f]" 64 digits)
    function(cheat_state result_name)
      execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash-state ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "^state sha256 ${digits}\n$")
        message(FATAL_ERROR "runner cheat hash ${ARGN}: expected exit 0 and one state hash, got ${rc}\n${out}${err}")
      endif()
      string(REGEX MATCH "state sha256 ([0-9a-f]+)" state_line "${out}")
      set(${result_name} "${CMAKE_MATCH_1}" PARENT_SCOPE)
    endfunction()

    cheat_state(no_cheat)
    cheat_state(no_cheat_repeat)
    cheat_state(normalized_upper --cheat "30000100 00A5")
    cheat_state(normalized_lower --cheat "30000100+00a5")
    cheat_state(single_entry --cheat "30000100 00A5")
    cheat_state(duplicate_entry --cheat "30000100 00A5" --cheat "30000100 00A5")
    cheat_state(order_ab --cheat "30000100 00A5" --cheat "30000101 00B6")
    cheat_state(order_ba --cheat "30000101 00B6" --cheat "30000100 00A5")
    if(no_cheat STREQUAL normalized_upper OR
       NOT no_cheat STREQUAL no_cheat_repeat OR
       NOT normalized_upper STREQUAL normalized_lower OR
       NOT single_entry STREQUAL normalized_upper OR
       single_entry STREQUAL duplicate_entry OR
       order_ab STREQUAL order_ba)
      message(FATAL_ERROR "runner state hashes did not preserve no-cheat and normalized configuration identity:\n"
        "no-cheat=${no_cheat} repeat=${no_cheat_repeat}\n"
        "upper=${normalized_upper} lower=${normalized_lower} single=${single_entry} duplicate=${duplicate_entry}\n"
        "A+B=${order_ab} B+A=${order_ba}")
    endif()

    set(rejected_png "${OUT}/runner-cheat-invalid-hash.png")
    file(REMOVE "${rejected_png}")
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash-state --png "1:${rejected_png}"
        --cheat "D0000100 00A5"
      RESULT_VARIABLE invalid_rc OUTPUT_VARIABLE invalid_out ERROR_VARIABLE invalid_err)
    string(TOLOWER "${invalid_out}${invalid_err}" invalid_output_lower)
    if(NOT invalid_rc STREQUAL "2" OR invalid_out MATCHES "state sha256" OR
       NOT invalid_output_lower MATCHES "(cheat|unsupported|unknown option)" OR EXISTS "${rejected_png}")
      message(FATAL_ERROR "invalid cheat input produced state output or a file: exit ${invalid_rc}\n${invalid_out}${invalid_err}")
    endif()

    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${OUT}/unused.bin"
        --disc "${OUT}/unused.cue" --hash-state
      RESULT_VARIABLE disc_rc OUTPUT_VARIABLE disc_out ERROR_VARIABLE disc_err)
    if(NOT disc_rc STREQUAL "2" OR
       NOT "${disc_out}${disc_err}" MATCHES "--hash-state is unavailable with --disc")
      message(FATAL_ERROR "runner accepted --hash-state with --disc: exit ${disc_rc}\n${disc_out}${disc_err}")
    endif()
  elseif(CASE STREQUAL "patch_cli")
    foreach(var IN ITEMS RUN RUN_HOOKED OUT PYTHON3)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner patch CLI case requires ${var}")
      endif()
    endforeach()
    file(MAKE_DIRECTORY "${OUT}")
    set(program [=[
import hashlib, os, struct, subprocess, sys, tempfile, zlib
runner, hooked_runner, work_root, *emulator = sys.argv[1:]
os.makedirs(work_root, exist_ok=True)

def write(path, data):
    with open(path, "wb") as stream:
        stream.write(data)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def digest_file(path):
    with open(path, "rb") as stream:
        return hashlib.sha256(stream.read()).hexdigest()

def ppf1(raw, value, malformed_tail=False):
    patch = bytearray(b"PPF10\x00" + b" " * 50)
    patch.extend(struct.pack("<IBB", 24, 1, value))
    if malformed_tail:
        patch.extend(struct.pack("<I", len(raw) + 20) + b"\x02\xaa")
    return bytes(patch)

def ppf2(raw, value):
    patch = bytearray(b"PPF20\x01" + b" " * 50)
    patch.extend(struct.pack("<I", len(raw)))
    patch.extend(raw[0x9320:0x9320 + 1024])
    patch.extend(struct.pack("<IBB", 24, 1, value))
    return bytes(patch)

def ppf3(raw, value):
    patch = bytearray(b"PPF30\x02" + b" " * 50 + b"\x00\x01\x00\x00")
    patch.extend(raw[0x9320:0x9320 + 1024])
    patch.extend(struct.pack("<QBB", 24, 1, value))
    return bytes(patch)

def bps_number(value):
    out = bytearray()
    while True:
        part = value & 0x7f
        value >>= 7
        if value == 0:
            out.append(part | 0x80)
            return out
        out.append(part)
        value -= 1

def bps_patch(source, value):
    target = bytearray(source)
    target[24] = value
    patch = bytearray(b"BPS1")
    patch.extend(bps_number(len(source)))
    patch.extend(bps_number(len(target)))
    patch.extend(bps_number(0))
    patch.extend(bps_number(((24 - 1) << 2) | 0))
    patch.extend(bps_number(1))
    patch.append(value)
    patch.extend(bps_number(((len(source) - 25 - 1) << 2) | 0))
    patch.extend(struct.pack("<II", zlib.crc32(source), zlib.crc32(target)))
    patch.extend(struct.pack("<I", zlib.crc32(patch)))
    return bytes(patch)

def ecm_number(count):
    value = count - 1
    out = bytearray()
    part = (value & 0x1f) << 2
    value >>= 5
    if value:
        part |= 0x80
    out.append(part)
    while value:
        part = value & 0x7f
        value >>= 7
        if value:
            part |= 0x80
        out.append(part)
    return out

def ecm_edc(data):
    value = 0
    for byte in data:
        value ^= byte
        for _ in range(8):
            value = (value >> 1) ^ (0xd8018001 if value & 1 else 0)
    return value

def invoke(executable, bios, disc, patch, source_sha=None, hooked=False,
           extra=(), output_png=None):
    args = ["--bios", bios, "--disc", disc, "--patch", patch]
    if source_sha is not None:
        args.extend(["--patch-source-sha256", source_sha])
    args.extend(["--frames", "1", "--hash"])
    if output_png is not None:
        args.extend(["--png", "1:" + output_png])
    if hooked:
        args.append("--test-patch-sector-zero")
    args.extend(extra)
    return run(executable, args)

def run(executable, args):
    return subprocess.run([*emulator, executable, *args], stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True, check=False)

def valid(name, executable, bios, cue, patch, fmt, source_sha,
          checks, value, with_sha=True, hooked=True):
    report_sha = source_sha if with_sha else "not-supplied"
    result = invoke(executable, bios, cue, patch,
                    source_sha if with_sha else None, hooked=hooked)
    expected = "patch format=%s source-sha256=%s checks=%s" % (fmt, report_sha, checks)
    sector = "patch test sector0 byte24=%02X" % value
    if result.returncode != 0 or expected not in result.stdout or \
       "records=" not in result.stdout or (hooked and sector not in result.stdout):
        raise AssertionError("%s did not report its validated provider byte: exit %s\\n%s" %
                             (name, result.returncode, result.stdout))
    if os.path.dirname(patch) in result.stdout:
        raise AssertionError("%s leaked a private patch path" % name)

def printed_frame(result):
    return any(line.startswith("frame ") for line in result.stdout.splitlines())

with tempfile.TemporaryDirectory(prefix="runner-patch-cli-", dir=work_root) as root:
    source = os.path.join(root, "source.bin")
    cue = os.path.join(root, "source.cue")
    bios = os.path.join(root, "inert-bios.bin")
    raw = bytearray((index * 13 + 7) & 0xff for index in range(32 * 2352))
    raw = bytes(raw)
    source_sha = digest(raw)
    write(source, raw)
    write(cue, b'FILE "source.bin" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n')
    write(bios, bytes(524288))
    ppf1_path = os.path.join(root, "patch.ppf1")
    ppf2_path = os.path.join(root, "patch.ppf2")
    ppf3_path = os.path.join(root, "patch.ppf3")
    bps_path = os.path.join(root, "patch.bps")
    write(ppf1_path, ppf1(raw, 0xa5))
    write(ppf2_path, ppf2(raw, 0xa6))
    write(ppf3_path, ppf3(raw, 0xa7))
    write(bps_path, bps_patch(raw, 0xb1))
    baseline_sha = digest_file(source)

    valid("production PPF1", runner, bios, cue, ppf1_path,
          "PPF1", source_sha, "source-sha256", 0xa5, hooked=False)
    valid("PPF1 provider callback", hooked_runner, bios, cue, ppf1_path,
          "PPF1", source_sha, "source-sha256", 0xa5)
    valid("PPF2 native checks", hooked_runner, bios, cue, ppf2_path,
          "PPF2", source_sha,
          "source-sha256,ppf2-source-size,ppf2-block", 0xa6)
    valid("PPF3 native checks", hooked_runner, bios, cue, ppf3_path,
          "PPF3", source_sha, "source-sha256,ppf3-block", 0xa7)
    valid("BPS optional digest", hooked_runner, bios, cue, bps_path,
          "BPS", source_sha,
          "bps-source-crc,bps-target-crc,bps-patch-crc", 0xb1, with_sha=False)
    valid("BPS explicit digest", hooked_runner, bios, cue, bps_path,
          "BPS", source_sha,
          "source-sha256,bps-source-crc,bps-target-crc,bps-patch-crc", 0xb1)

    def rejected(name, expected, disc, patch, source_digest=None, extra=(),
                 executable=runner):
        png = os.path.join(root, name + ".png")
        result = invoke(executable, bios, disc, patch, source_digest,
                        extra=extra, output_png=png)
        if result.returncode != expected or "patch:" not in result.stdout or \
           printed_frame(result) or os.path.exists(png):
            raise AssertionError("%s refusal failed: exit %s\\n%s" %
                                 (name, result.returncode, result.stdout))
        if digest_file(source) != baseline_sha:
            raise AssertionError("%s changed the raw source" % name)

    wrong_sha = "0" * 64
    if wrong_sha == source_sha:
        raise AssertionError("generated source accidentally has the all-zero digest")
    rejected("wrong-digest", 1, cue, ppf1_path, wrong_sha)
    missing_sha = invoke(runner, bios, cue, ppf1_path, hooked=False,
                         output_png=os.path.join(root, "missing-digest.png"))
    if missing_sha.returncode != 2 or "requires --patch-source-sha256" not in missing_sha.stdout or \
       "frame " in missing_sha.stdout or os.path.exists(os.path.join(root, "missing-digest.png")):
        raise AssertionError("PPF without a digest was not rejected before output")

    malformed_path = os.path.join(root, "late-record.ppf")
    write(malformed_path, ppf1(raw, 0xc1, malformed_tail=True))
    rejected("malformed-late-record", 1, cue, malformed_path, source_sha)
    bad_bps_path = os.path.join(root, "bad-crc.bps")
    bad_bps = bytearray(bps_patch(raw, 0xb1))
    bad_bps[-1] ^= 1
    write(bad_bps_path, bad_bps)
    rejected("bad-bps-crc", 1, cue, bad_bps_path)

    def usage(name, arguments, contains):
        png = os.path.join(root, name + ".png")
        result = run(runner, arguments + ["--png", "1:" + png, "--hash"])
        if result.returncode != 2 or contains not in result.stdout or \
           printed_frame(result) or os.path.exists(png):
            raise AssertionError("%s failed: exit=%s contains=%s frame=%s png=%s\\n%s" %
                                 (name, result.returncode, contains in result.stdout,
                                  printed_frame(result), os.path.exists(png), result.stdout))

    usage("patch-without-disc", ["--bios", bios, "--patch", ppf1_path,
          "--patch-source-sha256", source_sha], "--patch needs --disc")
    usage("duplicate-patch", ["--bios", bios, "--disc", cue, "--patch", ppf1_path,
          "--patch", ppf1_path, "--patch-source-sha256", source_sha], "give --patch once")
    usage("duplicate-source-sha", ["--bios", bios, "--disc", cue, "--patch", ppf1_path,
          "--patch-source-sha256", source_sha, "--patch-source-sha256", source_sha],
          "64 hexadecimal digits once")
    usage("malformed-sha", ["--bios", bios, "--disc", cue, "--patch", ppf1_path,
          "--patch-source-sha256", "abcd"], "64 hexadecimal digits")
    usage("sha-without-patch", ["--bios", bios, "--disc", cue,
          "--patch-source-sha256", source_sha], "needs --patch")
    usage("patch-bench", ["--bios", bios, "--disc", cue, "--patch", ppf1_path,
          "--patch-source-sha256", source_sha, "--bench", "1"], "unavailable with --bench")
    usage("patch-probe", ["--probe", cue, "--disc", cue, "--bios", bios,
          "--patch", ppf1_path, "--patch-source-sha256", source_sha], "--probe takes no other option")

    unsupported = []
    iso = os.path.join(root, "cooked.iso")
    write(iso, bytes(16 * 2048))
    unsupported.append(("iso", iso))
    ecm = os.path.join(root, "compressed.ecm")
    write(ecm, b"ECM\0" + ecm_number(len(raw)) + raw +
          b"\xfc\xff\xff\xff\x3f" + struct.pack("<I", ecm_edc(raw)))
    unsupported.append(("compressed-ecm", ecm))
    playlist = os.path.join(root, "source.m3u")
    write(playlist, b"source.cue\n")
    unsupported.append(("playlist", playlist))
    multi = os.path.join(root, "multi.cue")
    write(multi, b'FILE "source.bin" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n'
          b'  TRACK 02 MODE2/2352\n    INDEX 01 00:00:16\n')
    unsupported.append(("multitrack", multi))
    for name, disc in unsupported:
        result = invoke(runner, bios, disc, ppf1_path, source_sha,
                        output_png=os.path.join(root, name + ".png"))
        if result.returncode != 77 or "patch:" not in result.stdout or \
           printed_frame(result) or os.path.exists(os.path.join(root, name + ".png")):
            raise AssertionError("unsupported %s layout was not refused before execution: exit %s\\n%s" %
                                 (name, result.returncode, result.stdout))
    if digest_file(source) != baseline_sha:
        raise AssertionError("patch CLI cases changed the original raw source")
print("PASS runner.patch.cli: PPF/BPS loading, provider reads and refusal boundaries")
]=])
    execute_process(COMMAND "${PYTHON3}" -c "${program}" "${RUN}" "${RUN_HOOKED}" "${OUT}" ${EMULATOR}
      RESULT_VARIABLE fixture_rc OUTPUT_VARIABLE fixture_out ERROR_VARIABLE fixture_err)
    if(NOT fixture_rc STREQUAL "0")
      message(FATAL_ERROR "runner patch CLI integration failed: ${fixture_rc}\n${fixture_out}${fixture_err}")
    endif()
  elseif(CASE STREQUAL "disc_trace")
    foreach(var RUN BIOS FIXTURES FAULT_EXE)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner BIOS-disc trace case requires ${var}")
      endif()
    endforeach()
    set(disc "${FIXTURES}/disc_boot.cue")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 3 --hash --hash-audio
      RESULT_VARIABLE plain_rc OUTPUT_VARIABLE plain_out ERROR_VARIABLE plain_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 3 --trace first-fault --hash --hash-audio
      RESULT_VARIABLE trace_rc OUTPUT_VARIABLE trace_out ERROR_VARIABLE trace_err)
    set(plain_output "${plain_out}${plain_err}")
    set(trace_output "${trace_out}${trace_err}")
    string(REPLACE "\r\n" "\n" plain_output "${plain_output}")
    string(REPLACE "\r\n" "\n" trace_output "${trace_output}")
    string(REGEX MATCH "frame [0-9]+ sha256 [0-9a-f]+" plain_frame "${plain_output}")
    string(REGEX MATCH "frame [0-9]+ sha256 [0-9a-f]+" trace_frame "${trace_output}")
    string(REGEX MATCH "audio sha256 [0-9a-f]+" plain_audio "${plain_output}")
    string(REGEX MATCH "audio sha256 [0-9a-f]+" trace_audio "${trace_output}")
    string(ASCII 9 tab)
    string(REPLACE "\n" ";" trace_lines "${trace_output}")
    set(trace_count 0)
    set(trace_without_records "")
    foreach(line IN LISTS trace_lines)
      string(FIND "${line}" "${tab}" tab_pos)
      if(NOT tab_pos EQUAL -1)
        math(EXPR trace_count "${trace_count} + 1")
        string(REPLACE "${tab}" ";" trace_fields "${line}")
        list(LENGTH trace_fields field_count)
        if(NOT field_count EQUAL 12)
          message(FATAL_ERROR "BIOS-disc trace record has ${field_count} fields, expected 12")
        endif()
      elseif(NOT line STREQUAL "")
        string(APPEND trace_without_records "${line}\n")
      endif()
    endforeach()
    if(NOT plain_rc STREQUAL "0" OR NOT trace_rc STREQUAL "0" OR
       plain_frame STREQUAL "" OR trace_frame STREQUAL "" OR
       plain_audio STREQUAL "" OR trace_audio STREQUAL "" OR
       NOT plain_frame STREQUAL trace_frame OR NOT plain_audio STREQUAL trace_audio OR
       NOT plain_output STREQUAL trace_without_records OR
       trace_count LESS 1 OR trace_count GREATER 4096)
      message(FATAL_ERROR "bounded BIOS-disc tracing changed frame/audio output or emitted an invalid tail:\n"
        "plain (${plain_rc}): ${plain_output}\ntrace (${trace_rc}): ${trace_output}")
    endif()
    refuse(--bios "${BIOS}" --trace first-fault)
    refuse(--bios "${BIOS}" --disc "${disc}" --trace first-fault)
    refuse(--bios "${BIOS}" --disc "${disc}" --bench 3 --trace first-fault)
    refuse(--bios "${BIOS}" --disc "${disc}" --frames 3 --trace first-fault --trace first-fault)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 1200 --stop-on mailbox --trace first-fault
      RESULT_VARIABLE mailbox_rc OUTPUT_VARIABLE mailbox_out ERROR_VARIABLE mailbox_err)
    set(mailbox_output "${mailbox_out}${mailbox_err}")
    if(NOT mailbox_rc STREQUAL "0" OR
       NOT mailbox_output MATCHES "mailbox SWMB status=00" OR
       mailbox_output MATCHES "\t")
      message(FATAL_ERROR "completed BIOS-disc mailbox run emitted a trace tail or failed:\n${mailbox_output}")
    endif()

    execute_process(COMMAND ${EMULATOR} "${RUN}" --exe "${FAULT_EXE}" --frames 1
        --no-stop-on-fault --stop-on mailbox --trace first-fault
      RESULT_VARIABLE fault_hang_rc OUTPUT_VARIABLE fault_hang_out ERROR_VARIABLE fault_hang_err)
    set(fault_hang_output "${fault_hang_out}${fault_hang_err}")
    string(REPLACE "\n" ";" fault_hang_lines "${fault_hang_output}")
    set(fault_hang_trace_count 0)
    foreach(line IN LISTS fault_hang_lines)
      string(FIND "${line}" "${tab}" tab_pos)
      if(NOT tab_pos EQUAL -1)
        math(EXPR fault_hang_trace_count "${fault_hang_trace_count} + 1")
      endif()
    endforeach()
    if(NOT fault_hang_rc STREQUAL "8" OR
       NOT fault_hang_output MATCHES "fault frame=" OR
       NOT fault_hang_output MATCHES "hang frames=1" OR
       NOT fault_hang_trace_count EQUAL 4096)
      message(FATAL_ERROR "EXE fault plus mailbox hang changed status or duplicated its trace tail:
"
        "exit ${fault_hang_rc}, records ${fault_hang_trace_count}")
    endif()
  elseif(CASE STREQUAL "race_trace")
    foreach(var RUN_HOOKED BIOS FIXTURES)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner race trace case requires ${var}")
      endif()
    endforeach()
    execute_process(COMMAND ${EMULATOR} "${RUN_HOOKED}" --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot_runner.m3u" --frames 130 --test-race-trace
      RESULT_VARIABLE rt_rc OUTPUT_VARIABLE rt_out ERROR_VARIABLE rt_err)
    if(NOT rt_rc STREQUAL "0" OR
       NOT rt_out MATCHES "race_trace call=60 frame=60 ticks=[0-9]+ istat=[0-9a-f]+ imask=[0-9a-f]+ beam=[0-9]+ disp=[01] vrange=[0-9a-f]+ disp_start=[0-9a-f]+ disp_start_changes=[0-9]+ gpustat_reads=[0-9]+ poll_reads=[0-9]+ poll_ticks=[0-9]+ poll_pc=[0-9a-f]+ gp1_05=[0-9]+ gp1_05_changes=[0-9]+ io=irq=[0-9]+/[0-9]+,dma=[0-9]+/[0-9]+,timer=[0-9]+/[0-9]+,cdrom=[0-9]+/[0-9]+,gpu=[0-9]+/[0-9]+,spu=[0-9]+/[0-9]+,sio=[0-9]+/[0-9]+,mdec=[0-9]+/[0-9]+" OR
       NOT rt_out MATCHES "race_loop pc=[0-9a-f]+ reads=[0-9]+ value=[0-9a-f]+ b26=[0-9]+ b27=[0-9]+ b28=[0-9]+ changes=[0-9]+ field_toggles=[0-9]+ exits=[0-9]+")
      message(FATAL_ERROR "runner race trace: expected the race_trace and race_loop lines, got exit ${rt_rc}\n${rt_out}${rt_err}")
    endif()
    if(rt_out MATCHES "branch_taken=")
      message(FATAL_ERROR "runner race trace: the loop line still carries the summed branch fields:
${rt_out}")
    endif()
    # A per-branch line carries the most recent taken commit's operands, raw
    # Timer 1 count and destination, so the exit transition is not hidden by a
    # later fall-through. The fixture run need not reach a watched branch, so
    # every line that does appear must use the full shape.
    string(REPLACE "\n" ";" rt_lines "${rt_out}")
    foreach(line IN LISTS rt_lines)
      if(line MATCHES "^race_branch pc=")
        if(NOT line MATCHES "^race_branch pc=[0-9a-f]+ taken=[0-9]+ fallthrough=[0-9]+ taken_transitions=[0-9]+ a=[0-9a-f]+ b=[0-9a-f]+ to=[0-9a-f]+ ta=[0-9a-f]+ tb=[0-9a-f]+ t1=[0-9a-f]+ tto=[0-9a-f]+ period_mean=[0-9]+ period_min=[0-9]+ period_max=[0-9]+$")
          message(FATAL_ERROR "runner race trace: the branch line lacks the taken-commit fields:
${line}")
        endif()
      endif()
    endforeach()
  elseif(CASE STREQUAL "disc_iohist")
    foreach(var RUN BIOS FIXTURES)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner BIOS-disc iohist case requires ${var}")
      endif()
    endforeach()
    set(disc "${FIXTURES}/disc_boot.cue")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 3 --hash --hash-audio
      RESULT_VARIABLE plain_rc OUTPUT_VARIABLE plain_out ERROR_VARIABLE plain_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 3 --trace iohist --hash --hash-audio
      RESULT_VARIABLE hist_rc OUTPUT_VARIABLE hist_out ERROR_VARIABLE hist_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 3 --trace iohist --hash --hash-audio
      RESULT_VARIABLE hist_repeat_rc OUTPUT_VARIABLE hist_repeat_out ERROR_VARIABLE hist_repeat_err)
    set(plain_output "${plain_out}${plain_err}")
    set(hist_output "${hist_out}${hist_err}")
    set(hist_repeat_output "${hist_repeat_out}${hist_repeat_err}")
    string(REPLACE "\r\n" "\n" plain_output "${plain_output}")
    string(REPLACE "\r\n" "\n" hist_output "${hist_output}")
    string(REPLACE "\r\n" "\n" hist_repeat_output "${hist_repeat_output}")
    string(REPLACE "\n" ";" hist_lines "${hist_output}")
    set(hist_device_lines 0)
    set(hist_records "")
    set(hist_without_histogram "")
    foreach(line IN LISTS hist_lines)
      if(line STREQUAL "")
        continue()
      endif()
      if(line MATCHES "^iohist dev=[a-z0-9]+ reg=0x[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f] rd=[0-9]+ wr=[0-9]+$")
        math(EXPR hist_device_lines "${hist_device_lines} + 1")
      elseif(line MATCHES "^iohist records=([0-9]+)$")
        set(hist_records "${CMAKE_MATCH_1}")
      else()
        string(APPEND hist_without_histogram "${line}\n")
      endif()
    endforeach()
    if(NOT plain_rc STREQUAL "0" OR NOT hist_rc STREQUAL "0" OR
       NOT hist_repeat_rc STREQUAL "0" OR
       hist_device_lines LESS 1 OR hist_records STREQUAL "" OR
       hist_records LESS 1 OR hist_records GREATER 4096 OR
       NOT hist_output STREQUAL hist_repeat_output OR
       NOT plain_output STREQUAL hist_without_histogram OR
       hist_output MATCHES "opcode=|pc=|value=")
      message(FATAL_ERROR "bounded BIOS-disc iohist output changed frame/audio output, is not deterministic, "
        "or violates its aggregate-only grammar:\n"
        "plain (${plain_rc}): ${plain_output}\niohist (${hist_rc}): ${hist_output}\n"
        "repeat (${hist_repeat_rc}): ${hist_repeat_output}")
    endif()
    refuse(--bios "${BIOS}" --trace iohist)
    refuse(--bios "${BIOS}" --disc "${disc}" --trace iohist)
    refuse(--bios "${BIOS}" --disc "${disc}" --bench 3 --trace iohist)
    refuse(--bios "${BIOS}" --disc "${disc}" --frames 3 --trace iohist --trace iohist)
    refuse(--exe "${BIOS}" --frames 3 --trace iohist)
  elseif(CASE STREQUAL "disc_iohist_cumulative")
    foreach(var RUN BIOS FIXTURES)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner BIOS-disc cumulative iohist case requires ${var}")
      endif()
    endforeach()
    set(disc "${FIXTURES}/disc_boot.cue")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 1200 --hash --hash-audio
      RESULT_VARIABLE plain_rc OUTPUT_VARIABLE plain_out ERROR_VARIABLE plain_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 1200 --trace iohist-cumulative --hash --hash-audio
      RESULT_VARIABLE cum_rc OUTPUT_VARIABLE cum_out ERROR_VARIABLE cum_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 1200 --trace iohist-cumulative --hash --hash-audio
      RESULT_VARIABLE cum_repeat_rc OUTPUT_VARIABLE cum_repeat_out ERROR_VARIABLE cum_repeat_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 1200 --trace iohist --hash --hash-audio
      RESULT_VARIABLE ring_rc OUTPUT_VARIABLE ring_out ERROR_VARIABLE ring_err)
    set(plain_output "${plain_out}${plain_err}")
    set(cum_output "${cum_out}${cum_err}")
    set(cum_repeat_output "${cum_repeat_out}${cum_repeat_err}")
    set(ring_output "${ring_out}${ring_err}")
    string(REPLACE "\r\n" "\n" plain_output "${plain_output}")
    string(REPLACE "\r\n" "\n" cum_output "${cum_output}")
    string(REPLACE "\r\n" "\n" cum_repeat_output "${cum_repeat_output}")
    string(REPLACE "\r\n" "\n" ring_output "${ring_output}")
    set(hex8 "[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]")
    string(REPLACE "\n" ";" cum_lines "${cum_output}")
    set(cum_device_lines 0)
    set(cum_records "")
    set(cum_irq "")
    set(cum_gpuval_lines 0)
    set(cum_gpuval_overflow_lines 0)
    set(cum_without_probe "")
    foreach(line IN LISTS cum_lines)
      if(line STREQUAL "")
        continue()
      endif()
      if(line MATCHES "^iohist dev=[a-z0-9]+ reg=0x${hex8} rd=[0-9]+ wr=[0-9]+$")
        math(EXPR cum_device_lines "${cum_device_lines} + 1")
      elseif(line MATCHES "^iohist irq=([0-9]+)$")
        set(cum_irq "${CMAKE_MATCH_1}")
      elseif(line MATCHES "^iohist records=([0-9]+)$")
        set(cum_records "${CMAKE_MATCH_1}")
      elseif(line MATCHES "^iohist overflow=([0-9]+)$")
        set(cum_overflow "${CMAKE_MATCH_1}")
      elseif(line MATCHES "^gpuval kind=(rd|wr) reg=0x1f801814 value=0x${hex8} n=[0-9]+$")
        math(EXPR cum_gpuval_lines "${cum_gpuval_lines} + 1")
      elseif(line MATCHES "^gpuval kind=(rd|wr) overflow=[0-9]+$")
        math(EXPR cum_gpuval_overflow_lines "${cum_gpuval_overflow_lines} + 1")
      else()
        string(APPEND cum_without_probe "${line}\n")
      endif()
    endforeach()
    string(REPLACE "\n" ";" ring_lines "${ring_output}")
    set(ring_records "")
    foreach(line IN LISTS ring_lines)
      if(line MATCHES "^iohist records=([0-9]+)$")
        set(ring_records "${CMAKE_MATCH_1}")
      endif()
    endforeach()
    # This fixture programs its KSEG1 GP1 display setup immediately before a 32 KiB CRC loop in the
    # same frame, so that frame produces more than the ring's 4096 records and the GP1 writes are its
    # acknowledged earliest-record loss. The GPU value table's grammar is therefore validated when a
    # line is present, but its KSEG1 folding is exercised by the retail run the plan classifies next.
    if(NOT plain_rc STREQUAL "0" OR NOT cum_rc STREQUAL "0" OR
       NOT cum_repeat_rc STREQUAL "0" OR NOT ring_rc STREQUAL "0" OR
       cum_device_lines LESS 1 OR cum_records STREQUAL "" OR cum_irq STREQUAL "" OR
       cum_records LESS_EQUAL 4096 OR ring_records STREQUAL "" OR ring_records GREATER 4096 OR
       NOT cum_output STREQUAL cum_repeat_output OR
       NOT plain_output STREQUAL cum_without_probe OR
       cum_gpuval_lines GREATER 512 OR cum_gpuval_overflow_lines GREATER 2 OR
       cum_output MATCHES "opcode=|pc=|line=|width=")
      message(FATAL_ERROR "whole-run cumulative iohist changed frame/audio output, is not "
        "deterministic, is not larger than the 4096-record ring, or violates its aggregate-only "
        "grammar (the ring holds at most 4096 records while the cumulative trailer must exceed it):\n"
        "plain (${plain_rc}): ${plain_output}\ncumulative (${cum_rc}): ${cum_output}\n"
        "repeat (${cum_repeat_rc}): ${cum_repeat_output}\nring (${ring_rc}): ${ring_output}")
    endif()
    refuse(--bios "${BIOS}" --trace iohist-cumulative)
    refuse(--bios "${BIOS}" --disc "${disc}" --trace iohist-cumulative)
    refuse(--bios "${BIOS}" --disc "${disc}" --bench 3 --trace iohist-cumulative)
    refuse(--bios "${BIOS}" --disc "${disc}" --frames 3 --trace iohist-cumulative --trace iohist-cumulative)
    refuse(--bios "${BIOS}" --disc "${disc}" --frames 3 --trace iohist --trace iohist-cumulative)
    refuse(--exe "${BIOS}" --frames 3 --trace iohist-cumulative)
  elseif(CASE STREQUAL "boot_full")
    foreach(var RUN BIOS FIXTURES)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner full-boot case requires ${var}")
      endif()
    endforeach()
    set(disc "${FIXTURES}/disc_boot.cue")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 1200 --stop-on mailbox --hash
      RESULT_VARIABLE default_rc OUTPUT_VARIABLE default_out ERROR_VARIABLE default_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --boot full --frames 1200 --stop-on mailbox --hash
      RESULT_VARIABLE full_rc OUTPUT_VARIABLE full_out ERROR_VARIABLE full_err)
    set(default_output "${default_out}${default_err}")
    set(full_output "${full_out}${full_err}")
    if(NOT default_rc STREQUAL "0" OR NOT full_rc STREQUAL "0" OR
       NOT default_output MATCHES "mailbox SWMB status=00" OR
       NOT full_output MATCHES "mailbox SWMB status=00" OR
       NOT default_output MATCHES "mailbox 0001=424f4f54" OR
       NOT full_output MATCHES "mailbox 0001=424f4f54" OR
       NOT default_output MATCHES "frame [0-9]+ sha256 [0-9a-f]+" OR
       NOT full_output MATCHES "frame [0-9]+ sha256 [0-9a-f]+" OR
       NOT default_output STREQUAL full_output)
      message(FATAL_ERROR "full BIOS boot differs from the default runner path:\n"
        "default (${default_rc}): ${default_output}\nfull (${full_rc}): ${full_output}")
    endif()
  elseif(CASE STREQUAL "boot_fast")
    foreach(var RUN BIOS FIXTURES)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner fast-boot case requires ${var}")
      endif()
    endforeach()
    set(disc "${FIXTURES}/disc_boot.cue")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --frames 1200 --stop-on mailbox --hash
      RESULT_VARIABLE full_rc OUTPUT_VARIABLE full_out ERROR_VARIABLE full_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --bios "${BIOS}" --disc "${disc}"
        --boot fast --frames 1200 --stop-on mailbox --hash
      RESULT_VARIABLE fast_rc OUTPUT_VARIABLE fast_out ERROR_VARIABLE fast_err)
    set(full_output "${full_out}${full_err}")
    set(fast_output "${fast_out}${fast_err}")
    string(REGEX MATCHALL "mailbox [0-9a-f]+=[0-9a-f]+" full_records "${full_output}")
    string(REGEX MATCHALL "mailbox [0-9a-f]+=[0-9a-f]+" fast_records "${fast_output}")
    string(REGEX MATCH "frame [0-9]+ sha256 [0-9a-f]+" full_frame_line "${full_output}")
    string(REGEX MATCH "frame [0-9]+ sha256 [0-9a-f]+" fast_frame_line "${fast_output}")
    if(NOT full_rc STREQUAL "0" OR NOT fast_rc STREQUAL "0" OR
       NOT full_output MATCHES "mailbox SWMB status=00" OR
       NOT fast_output MATCHES "mailbox SWMB status=00" OR
       NOT full_output MATCHES "mailbox 0001=424f4f54" OR
       NOT fast_output MATCHES "mailbox 0001=424f4f54" OR
       NOT full_records STREQUAL fast_records OR
       full_frame_line STREQUAL "" OR fast_frame_line STREQUAL "" OR
       NOT full_frame_line STREQUAL fast_frame_line)
      message(FATAL_ERROR "fast boot did not preserve the eligible disc guest result:\n"
        "full (${full_rc}): ${full_output}\nfast (${fast_rc}): ${fast_output}")
    endif()
  elseif(CASE STREQUAL "boot_invalid")
    foreach(var RUN BIOS FIXTURES OUT HELLO_EXE)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner fast-boot controls require ${var}")
      endif()
    endforeach()
    execute_process(COMMAND ${EMULATOR} "${RUN}" --boot fast --disc "${FIXTURES}/disc_boot.cue"
        --frames 1
      RESULT_VARIABLE no_bios_rc OUTPUT_VARIABLE no_bios_out ERROR_VARIABLE no_bios_err)
    execute_process(COMMAND ${EMULATOR} "${RUN}" --boot fast --bios "${BIOS}" --frames 1
      RESULT_VARIABLE no_disc_rc OUTPUT_VARIABLE no_disc_out ERROR_VARIABLE no_disc_err)
    file(MAKE_DIRECTORY "${OUT}")
    string(REPEAT "S" 32768 ineligible_iso)
    set(ineligible_path "${OUT}/runner-boot-ineligible.iso")
    file(WRITE "${ineligible_path}" "${ineligible_iso}")
    execute_process(COMMAND ${EMULATOR} "${RUN}" --boot fast --bios "${BIOS}"
        --disc "${ineligible_path}" --frames 1
      RESULT_VARIABLE ineligible_rc OUTPUT_VARIABLE ineligible_out ERROR_VARIABLE ineligible_err)
    if(NOT no_bios_rc STREQUAL "2" OR NOT no_bios_err MATCHES "--disc needs --bios" OR
       no_bios_out MATCHES "frame [0-9]+ sha256" OR
       NOT no_disc_rc STREQUAL "2" OR NOT no_disc_err MATCHES "--boot needs --bios and --disc" OR
       no_disc_out MATCHES "frame [0-9]+ sha256" OR
       NOT ineligible_rc STREQUAL "2" OR
       NOT ineligible_err MATCHES "--boot fast needs an eligible disc boot executable" OR
       ineligible_out MATCHES "frame [0-9]+ sha256")
      message(FATAL_ERROR "fast boot accepted a missing BIOS, missing disc, or ineligible disc:\n"
        "no BIOS (${no_bios_rc}): ${no_bios_out}${no_bios_err}\n"
        "no disc (${no_disc_rc}): ${no_disc_out}${no_disc_err}\n"
        "ineligible (${ineligible_rc}): ${ineligible_out}${ineligible_err}")
    endif()
    execute_process(COMMAND ${EMULATOR} "${RUN}" --exe "${HELLO_EXE}" --tty --frames 10
      RESULT_VARIABLE exe_rc OUTPUT_VARIABLE exe_out ERROR_VARIABLE exe_err)
    set(exe_output "${exe_out}${exe_err}")
    if(NOT exe_rc STREQUAL "0" OR NOT exe_output MATCHES "tty hello port")
      message(FATAL_ERROR "standalone BIOS-free --exe stub path regressed: ${exe_rc}: ${exe_output}")
    endif()
  elseif(CASE STREQUAL "disc_load")
    string(REPEAT "[0-9a-f]" 64 digits)
    if(NOT DEFINED HOOKED)
      message(FATAL_ERROR "runner disc identity test runner was not provided")
    endif()
    set(NORMAL_RUN ${RUN})
    set(RUN ${HOOKED})
    function(run_disc_identity image save_dir result_name)
      file(REMOVE_RECURSE "${save_dir}")
      file(MAKE_DIRECTORY "${save_dir}")
      set(input_args)
      if(ARGC GREATER 3)
        set(input_args --inputs "${ARGV3}")
      endif()
      foreach(slot IN ITEMS slot1 slot2)
        execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${image}"
            --frames 1 ${input_args} --save-dir "${save_dir}" --memcard-names serial
            --test-card-write "${slot}"
          RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
        if(NOT rc STREQUAL "0")
          message(FATAL_ERROR "disc identity failed for ${image} slot ${slot}: exit ${rc}\n${out}${err}")
        endif()
      endforeach()
      file(GLOB cards LIST_DIRECTORIES FALSE "${save_dir}/*.srm" "${save_dir}/*.mcr")
      list(LENGTH cards card_count)
      if(NOT card_count EQUAL 2)
        message(FATAL_ERROR "disc identity should use one shared basename for both slots: ${cards}")
      endif()
      set(slot1_name "")
      set(slot2_name "")
      foreach(card IN LISTS cards)
        get_filename_component(card "${card}" NAME)
        if(card MATCHES "[.]srm$")
          set(slot1_name "${card}")
        elseif(card MATCHES "[.]1[.]mcr$")
          set(slot2_name "${card}")
        endif()
      endforeach()
      string(REGEX REPLACE "[.]srm$" "" slot1_stem "${slot1_name}")
      string(REGEX REPLACE "[.]1[.]mcr$" "" slot2_stem "${slot2_name}")
      if(slot1_name STREQUAL "" OR NOT slot1_stem STREQUAL slot2_stem)
        message(FATAL_ERROR "the two card slots did not share an identity: ${cards}")
      endif()
      set(${result_name} "${slot1_name}" PARENT_SCOPE)
    endfunction()
    run_disc_identity("${FIXTURES}/disc_boot.cue" "${OUT}/runner-disc-identities" base_card)
    if(NOT base_card MATCHES "^sgi2-${digits}[.]srm$")
      message(FATAL_ERROR "missing/invalid first-disc serial should use the v2 full-content digest: ${base_card}")
    endif()
    if(CHD_ONLY)
      if(CHD_ENABLED)
        execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${FIXTURES}/disc_boot.cue"
          RESULT_VARIABLE cue_probe_rc OUTPUT_VARIABLE cue_probe_out ERROR_VARIABLE cue_probe_err)
        execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${FIXTURES}/disc_boot.chd"
          RESULT_VARIABLE chd_probe_rc OUTPUT_VARIABLE chd_probe_out ERROR_VARIABLE chd_probe_err)
        if(NOT cue_probe_rc STREQUAL "0" OR NOT chd_probe_rc STREQUAL "0" OR
           NOT cue_probe_out STREQUAL chd_probe_out)
          message(FATAL_ERROR "CUE and CHD probe identity differs:\n"
            "CUE ${cue_probe_rc}\n${cue_probe_out}${cue_probe_err}\n"
            "CHD ${chd_probe_rc}\n${chd_probe_out}${chd_probe_err}")
        endif()
        foreach(format IN ITEMS cue chd)
          execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
              --disc "${FIXTURES}/disc_boot.${format}" --frames 1200 --stop-on mailbox --hash
            RESULT_VARIABLE ${format}_rc OUTPUT_VARIABLE ${format}_out ERROR_VARIABLE ${format}_err)
          if(NOT ${format}_rc STREQUAL "0" OR NOT ${format}_out MATCHES "mailbox SWMB status=00" OR
             NOT ${format}_out MATCHES "frame [0-9]+ sha256 ${digits}")
            message(FATAL_ERROR "${format} disc run failed: exit ${${format}_rc}\n"
              "${${format}_out}${${format}_err}")
          endif()
        endforeach()
        if(NOT cue_out STREQUAL chd_out)
          message(FATAL_ERROR "CUE and CHD guest output or state hash differs:\nCUE ${cue_out}\nCHD ${chd_out}")
        endif()
        run_disc_identity("${FIXTURES}/disc_boot.chd" "${OUT}/runner-disc-identities-chd" chd_card)
        if(NOT chd_card STREQUAL base_card)
          message(FATAL_ERROR "equivalent CUE and CHD content produced different memory-card identities: ${base_card} vs ${chd_card}")
        endif()
      else()
        expect_exit(77 "unsupported: CHD [(]SCHWAYSTATION_CHD=OFF[)]"
          --probe "${FIXTURES}/disc_boot.chd")
        expect_exit(77 "unsupported: CHD [(]SCHWAYSTATION_CHD=OFF[)]"
          --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.chd" --frames 1)
      endif()
      return()
    endif()

    set(moved_dir "${OUT}/runner-disc-identity-moved")
    file(REMOVE_RECURSE "${moved_dir}")
    file(MAKE_DIRECTORY "${moved_dir}")
    file(COPY_FILE "${FIXTURES}/disc_boot.bin" "${moved_dir}/renamed-data.bin")
    file(COPY_FILE "${FIXTURES}/disc_boot_track02.bin" "${moved_dir}/renamed-audio.bin")
    file(WRITE "${moved_dir}/renamed.cue"
      "FILE \"renamed-data.bin\" BINARY\nTRACK 01 MODE2/2352\nINDEX 01 00:00:00\n"
      "FILE \"renamed-audio.bin\" BINARY\nTRACK 02 AUDIO\nINDEX 00 00:00:00\nINDEX 01 00:02:00\n")
    run_disc_identity("${moved_dir}/renamed.cue" "${OUT}/runner-disc-identity-moved-cards" moved_card)
    if(NOT moved_card STREQUAL base_card)
      message(FATAL_ERROR "moving and renaming equivalent disc files changed identity: ${base_card} vs ${moved_card}")
    endif()

    set(playlist_dir "${OUT}/runner-disc-identity-playlist")
    file(REMOVE_RECURSE "${playlist_dir}")
    file(MAKE_DIRECTORY "${playlist_dir}")
    foreach(file IN ITEMS disc_boot.cue disc_boot.bin disc_boot_track02.bin
        disc_boot_playlist.cue disc_boot_playlist.bin disc_boot_playlist_track02.bin)
      file(COPY_FILE "${FIXTURES}/${file}" "${playlist_dir}/${file}")
    endforeach()
    file(WRITE "${playlist_dir}/identity.m3u" "disc_boot.cue\ndisc_boot_playlist.cue\n")
    run_disc_identity("${playlist_dir}/identity.m3u" "${OUT}/runner-disc-identity-playlist-cards" playlist_card)
    if(NOT playlist_card MATCHES "^sgi2-${digits}[.]srm$")
      message(FATAL_ERROR "later valid serial replaced the missing first serial instead of hashing the playlist: ${playlist_card}")
    endif()
    file(WRITE "${playlist_dir}/spaced.m3u" "  disc_boot.cue  \n\tdisc_boot_playlist.cue  \n")
    run_disc_identity("${playlist_dir}/spaced.m3u" "${OUT}/runner-disc-identity-spaced-cards" spaced_card)
    if(NOT spaced_card STREQUAL playlist_card)
      message(FATAL_ERROR "M3U whitespace changed the content identity: ${playlist_card} vs ${spaced_card}")
    endif()
    file(WRITE "${playlist_dir}/identity-swap.inputs" "1 lid=open\n1 disc=1\n1 lid=closed\n")
    run_disc_identity("${playlist_dir}/identity.m3u" "${OUT}/runner-disc-identity-swap-cards"
      swapped_card "${playlist_dir}/identity-swap.inputs")
    if(NOT swapped_card STREQUAL playlist_card)
      message(FATAL_ERROR "swapping discs changed the frozen card identity: ${playlist_card} vs ${swapped_card}")
    endif()
    file(WRITE "${playlist_dir}/one-member.m3u" "disc_boot.cue\n")
    run_disc_identity("${playlist_dir}/one-member.m3u" "${OUT}/runner-disc-identity-one-member-cards" one_member_card)
    if(one_member_card STREQUAL base_card OR one_member_card STREQUAL playlist_card)
      message(FATAL_ERROR "standalone, one-member playlist and two-member playlist domains collided")
    endif()
    file(WRITE "${playlist_dir}/serial-first.m3u" "disc_boot_playlist.cue\ndisc_boot.cue\n")
    run_disc_identity("${playlist_dir}/serial-first.m3u" "${OUT}/runner-disc-identity-serial-cards" serial_card)
    if(NOT serial_card STREQUAL "SLES-12346.srm")
      message(FATAL_ERROR "the valid first-member serial did not win over later members: ${serial_card}")
    endif()
    file(COPY_FILE "${playlist_dir}/disc_boot_playlist_track02.bin"
      "${playlist_dir}/changed-audio.bin")
    if(NOT DEFINED PYTHON3 OR PYTHON3 STREQUAL "")
      message(FATAL_ERROR "runner disc identity test needs the configured Python 3 executable")
    endif()
    execute_process(COMMAND "${PYTHON3}" -c
        "from pathlib import Path; import sys; p=Path(sys.argv[1]); b=bytearray(p.read_bytes()); b[-1] ^= 1; p.write_bytes(b)"
        "${playlist_dir}/changed-audio.bin"
      RESULT_VARIABLE patch_audio_rc OUTPUT_VARIABLE patch_audio_out ERROR_VARIABLE patch_audio_err)
    if(NOT patch_audio_rc STREQUAL "0")
      message(FATAL_ERROR "could not alter the late audio sector for the identity test: ${patch_audio_out}${patch_audio_err}")
    endif()
    file(COPY_FILE "${playlist_dir}/changed-audio.bin" "${playlist_dir}/disc_boot_playlist_track02.bin")
    run_disc_identity("${playlist_dir}/identity.m3u" "${OUT}/runner-disc-identity-changed-cards" changed_card)
    if(changed_card STREQUAL playlist_card)
      message(FATAL_ERROR "changing the late audio sector did not change playlist identity")
    endif()

    set(failed_identity_dir "${OUT}/runner-disc-identities-failed")
    file(REMOVE_RECURSE "${failed_identity_dir}")
    file(MAKE_DIRECTORY "${failed_identity_dir}")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.cue"
        --frames 1 --save-dir "${failed_identity_dir}" --memcard-names serial
        --test-disc-identity-read-failure
      RESULT_VARIABLE failed_identity_rc OUTPUT_VARIABLE failed_identity_out
      ERROR_VARIABLE failed_identity_err)
    file(GLOB failed_identity_cards LIST_DIRECTORIES FALSE
      "${failed_identity_dir}/*.srm" "${failed_identity_dir}/*.mcr")
    if(NOT failed_identity_rc STREQUAL "1" OR
       NOT failed_identity_err MATCHES "cannot read disc for card identity" OR
       failed_identity_cards)
      message(FATAL_ERROR "disc identity sector failure published card paths: ${failed_identity_rc}\n"
        "${failed_identity_cards}\n${failed_identity_out}${failed_identity_err}")
    endif()
    set(RUN ${NORMAL_RUN})
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.cue"
        --frames 1 --hash-state
      RESULT_VARIABLE state_rc OUTPUT_VARIABLE state_out ERROR_VARIABLE state_err)
    string(FIND "${state_err}" "--hash-state is unavailable with --disc" state_message)
    if(NOT state_rc STREQUAL "2" OR state_message EQUAL -1 OR
       state_out MATCHES "frame [0-9]+ sha256")
      message(FATAL_ERROR "disc --hash-state must be rejected before running, got exit ${state_rc}\n"
        "${state_out}${state_err}")
    endif()
    function(run_disc path result_name)
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${path}"
          --frames 1200 --stop-on mailbox --hash
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "mailbox SWMB status=00" OR
         NOT out MATCHES "frame [0-9]+ sha256 ${digits}")
        message(FATAL_ERROR "BIOS disc run ${path}: expected a sealed guest mailbox and hashes, "
          "got exit ${rc}\n${out}${err}")
      endif()
      set(${result_name} "${out}" PARENT_SCOPE)
    endfunction()
    run_disc("${FIXTURES}/disc_boot.cue" cue_output)
    run_disc("${FIXTURES}/disc_boot_runner.m3u" playlist_output)
    string(REPEAT "S" 32768 cooked_iso)
    file(WRITE "${OUT}/runner-disc-valid.iso" "${cooked_iso}")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${OUT}/runner-disc-valid.iso"
        --frames 1 --hash
      RESULT_VARIABLE iso_rc OUTPUT_VARIABLE iso_out ERROR_VARIABLE iso_err)
    if(NOT iso_rc STREQUAL "0" OR NOT iso_out MATCHES "frame 1 sha256 ${digits}")
      message(FATAL_ERROR "BIOS cooked ISO attach failed: exit ${iso_rc}\n${iso_out}${iso_err}")
    endif()
    file(WRITE "${OUT}/runner-disc-missing-bios.bin" "missing")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${OUT}/runner-disc-no-bios.bin"
        --disc "${FIXTURES}/disc_boot.cue" --frames 1
      RESULT_VARIABLE missing_rc OUTPUT_VARIABLE missing_out ERROR_VARIABLE missing_err)
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${OUT}/runner-disc-missing-bios.bin"
        --disc "${FIXTURES}/disc_boot.cue" --frames 1
      RESULT_VARIABLE short_rc OUTPUT_VARIABLE short_out ERROR_VARIABLE short_err)
    if(NOT missing_rc STREQUAL "1" OR NOT missing_err MATCHES "cannot open" OR
       NOT short_rc STREQUAL "1" OR NOT short_err MATCHES "BIOS must be exactly 524288 bytes" OR
       missing_out MATCHES "frame [0-9]+ sha256" OR short_out MATCHES "frame [0-9]+ sha256")
      message(FATAL_ERROR "missing/short BIOS was not refused before the first frame:\n"
        "missing: ${missing_rc}\n${missing_out}${missing_err}\nshort: ${short_rc}\n${short_out}${short_err}")
    endif()
  elseif(CASE STREQUAL "disc_pbp")
    if(NOT DEFINED PYTHON3 OR PYTHON3 STREQUAL "")
      message(FATAL_ERROR "PBP runner controls need the configured Python 3 executable")
    endif()
    if(NOT DEFINED HOOKED OR NOT DEFINED BIOS OR NOT EXISTS "${BIOS}")
      message(FATAL_ERROR "PBP runner controls need the test runner and owned BIOS")
    endif()
    set(root "${OUT}/runner-disc-pbp")
    file(MAKE_DIRECTORY "${root}")
    set(python_code [=[
import pathlib
import struct
import sys

source = bytearray(pathlib.Path(sys.argv[1]).read_bytes())
root = pathlib.Path(sys.argv[2])
psar = 0x10000
toc = 0x10800
index = 0x14000
data = 0x110000

def save(name, image):
    (root / name).write_bytes(image)

image = bytearray(source)
image[psar:psar + 12] = b"PGD" + b"\0" * 9
save("pgd.pbp", image)

image = bytearray(source)
image[psar:psar + 12] = b"UNKNOWN!!!!!"
save("unknown.pbp", image)

image = bytearray(source)
struct.pack_into("<H", image, index + 4, 0)
save("corrupt-table.pbp", image)

image = bytearray(source)
first_size = struct.unpack_from("<H", image, index + 4)[0]
if first_size < 2:
    raise SystemExit("first PBP block is too short to truncate")
del image[data + first_size - 1]
struct.pack_into("<H", image, index + 4, first_size - 1)
for block in range(1, 4):
    entry = index + block * 32
    offset = struct.unpack_from("<I", image, entry)[0]
    struct.pack_into("<I", image, entry, offset - 1)
size = len(image)
struct.pack_into("<I", image, psar + 12, size - psar)
struct.pack_into("<I", image, psar + 16, size - 0x6420)
struct.pack_into("<I", image, psar + 0x1220, size - 0xD2CF)
save("truncated-block.pbp", image)
]=])
    execute_process(COMMAND "${PYTHON3}" -c "${python_code}"
      "${FIXTURES}/schwaystation-disc_boot.pbp" "${root}"
      RESULT_VARIABLE mutate_rc OUTPUT_VARIABLE mutate_out ERROR_VARIABLE mutate_err)
    if(NOT mutate_rc STREQUAL "0")
      message(FATAL_ERROR "could not create bounded PBP runner controls: ${mutate_out}${mutate_err}")
    endif()

    execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${FIXTURES}/schwaystation-disc_boot.pbp"
      RESULT_VARIABLE pbp_probe_rc OUTPUT_VARIABLE pbp_probe_out ERROR_VARIABLE pbp_probe_err)
    execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${FIXTURES}/disc_boot_pbp.cue"
      RESULT_VARIABLE cue_probe_rc OUTPUT_VARIABLE cue_probe_out ERROR_VARIABLE cue_probe_err)
    if(NOT pbp_probe_rc STREQUAL "0" OR NOT cue_probe_rc STREQUAL "0" OR
       NOT pbp_probe_out STREQUAL cue_probe_out OR NOT pbp_probe_out MATCHES "format=disc")
      message(FATAL_ERROR "PBP and single-track CUE probe identity differs:\n"
        "PBP ${pbp_probe_rc}\n${pbp_probe_out}${pbp_probe_err}\n"
        "CUE ${cue_probe_rc}\n${cue_probe_out}${cue_probe_err}")
    endif()

    foreach(format IN ITEMS pbp cue)
      if(format STREQUAL "pbp")
        set(image "${FIXTURES}/schwaystation-disc_boot.pbp")
      else()
        set(image "${FIXTURES}/disc_boot_pbp.cue")
      endif()
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${image}"
          --frames 1200 --hash
        RESULT_VARIABLE ${format}_run_rc OUTPUT_VARIABLE ${format}_run_out ERROR_VARIABLE ${format}_run_err)
      if(NOT ${format}_run_rc STREQUAL "0" OR
         NOT ${format}_run_out MATCHES "frame 1200 sha256 [0-9a-f]+")
        message(FATAL_ERROR "${format} bounded PBP guest run failed: exit ${${format}_run_rc}\n"
          "${${format}_run_out}${${format}_run_err}")
      endif()
    endforeach()
    if(NOT pbp_run_out STREQUAL cue_run_out)
      message(FATAL_ERROR "PBP and single-track CUE guest output/state hash differs:\n"
        "PBP ${pbp_run_out}\nCUE ${cue_run_out}")
    endif()

    function(pbp_identity image save_dir result_name)
      file(REMOVE_RECURSE "${save_dir}")
      file(MAKE_DIRECTORY "${save_dir}")
      foreach(slot IN ITEMS slot1 slot2)
        execute_process(COMMAND ${EMULATOR} "${HOOKED}" --bios "${BIOS}" --disc "${image}"
            --frames 1 --save-dir "${save_dir}" --memcard-names serial --test-card-write "${slot}"
          RESULT_VARIABLE identity_rc OUTPUT_VARIABLE identity_out ERROR_VARIABLE identity_err)
        if(NOT identity_rc STREQUAL "0")
          message(FATAL_ERROR "PBP content identity failed for ${image} ${slot}: exit ${identity_rc}\n"
            "${identity_out}${identity_err}")
        endif()
      endforeach()
      file(GLOB cards LIST_DIRECTORIES FALSE "${save_dir}/*.srm" "${save_dir}/*.mcr")
      list(LENGTH cards card_count)
      if(NOT card_count EQUAL 2)
        message(FATAL_ERROR "PBP content identity expected two isolated card files: ${cards}")
      endif()
      set(stem "")
      foreach(card IN LISTS cards)
        get_filename_component(card "${card}" NAME)
        if(card MATCHES "[.]srm$")
          string(REGEX REPLACE "[.]srm$" "" stem "${card}")
        elseif(card MATCHES "[.]1[.]mcr$")
          string(REGEX REPLACE "[.]1[.]mcr$" "" other_stem "${card}")
          if(NOT stem STREQUAL "" AND NOT stem STREQUAL other_stem)
            message(FATAL_ERROR "PBP slots produced different identity stems: ${cards}")
          endif()
          set(stem "${other_stem}")
        endif()
      endforeach()
      set(${result_name} "${stem}" PARENT_SCOPE)
    endfunction()
    pbp_identity("${FIXTURES}/schwaystation-disc_boot.pbp" "${root}/cards-pbp" pbp_card)
    pbp_identity("${FIXTURES}/disc_boot_pbp.cue" "${root}/cards-cue" cue_card)
    if(pbp_card STREQUAL "" OR NOT pbp_card STREQUAL cue_card)
      message(FATAL_ERROR "PBP and single-track CUE produced different save identities: ${pbp_card} vs ${cue_card}")
    endif()

    function(expect_pbp_failure image code pattern)
      execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${image}"
        RESULT_VARIABLE probe_rc OUTPUT_VARIABLE probe_out ERROR_VARIABLE probe_err)
      if(NOT probe_rc STREQUAL "${code}" OR NOT probe_err MATCHES "${pattern}" OR
         probe_out MATCHES "frame [0-9]+ sha256")
        message(FATAL_ERROR "PBP probe ${image} expected exit ${code} and ${pattern}, got ${probe_rc}\n"
          "${probe_out}${probe_err}")
      endif()
      execute_process(COMMAND ${EMULATOR} "${HOOKED}" --bios "${BIOS}" --disc "${image}" --frames 1
        RESULT_VARIABLE run_rc OUTPUT_VARIABLE run_out ERROR_VARIABLE run_err)
      if(NOT run_rc STREQUAL "${code}" OR NOT run_err MATCHES "${pattern}" OR
         run_out MATCHES "frame [0-9]+ sha256")
        message(FATAL_ERROR "PBP runner ${image} expected pre-frame exit ${code} and ${pattern}, got ${run_rc}\n"
          "${run_out}${run_err}")
      endif()
    endfunction()
    expect_pbp_failure("${root}/pgd.pbp" 77 "PBP layout is unsupported")
    expect_pbp_failure("${root}/unknown.pbp" 77 "PBP layout is unsupported")
    expect_pbp_failure("${root}/corrupt-table.pbp" 1 "PBP metadata is invalid")
    expect_pbp_failure("${root}/truncated-block.pbp" 1 "PBP data block is truncated or invalid")
  elseif(CASE STREQUAL "disc_probe")
    execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${FIXTURES}/disc_boot.cue"
      RESULT_VARIABLE cue_rc OUTPUT_VARIABLE cue_out ERROR_VARIABLE cue_err)
    execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${FIXTURES}/disc_boot_runner.m3u"
      RESULT_VARIABLE playlist_rc OUTPUT_VARIABLE playlist_out ERROR_VARIABLE playlist_err)
    if(NOT cue_rc STREQUAL "0" OR NOT cue_out MATCHES "format=disc" OR
       NOT cue_out MATCHES "serial=redacted" OR
       NOT cue_out MATCHES "rcheevos_md5=redacted" OR
       NOT cue_out MATCHES "track1_sha1=redacted" OR
       NOT playlist_rc STREQUAL "0" OR NOT playlist_out MATCHES "format=disc" OR
       NOT playlist_out MATCHES "playlist_count=2")
      message(FATAL_ERROR "disc probe failed:\nCUE ${cue_rc}\n${cue_out}${cue_err}\n"
        "playlist ${playlist_rc}\n${playlist_out}${playlist_err}")
    endif()
    if(NOT DEFINED PYTHON3 OR PYTHON3 STREQUAL "")
      message(FATAL_ERROR "sector-4 region probe needs the configured Python 3 executable")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(patch_sector4 [==[
from pathlib import Path
import sys
image = bytearray(Path(sys.argv[1]).read_bytes())
start = 4 * 2352 + 24
if start + 2048 > len(image):
    raise SystemExit("disc fixture is too short for sector 4")
sector = bytearray(2048)
marker = b"          Licensed  by          Sony Computer Entertainment Euro pe   "
sector[:len(marker)] = marker
image[start:start + 2048] = sector
Path(sys.argv[2]).write_bytes(image)
]==])
    execute_process(COMMAND "${PYTHON3}" -c "${patch_sector4}"
        "${FIXTURES}/disc_boot.bin" "${OUT}/disc_boot_region.bin"
      RESULT_VARIABLE patch_rc OUTPUT_VARIABLE patch_out ERROR_VARIABLE patch_err)
    if(NOT patch_rc STREQUAL "0")
      message(FATAL_ERROR "could not create the sector-4 probe image: ${patch_out}${patch_err}")
    endif()
    file(COPY_FILE "${FIXTURES}/disc_boot_track02.bin" "${OUT}/disc_boot_region_track02.bin")
    file(WRITE "${OUT}/disc_boot_region.cue"
      "FILE \"disc_boot_region.bin\" BINARY\n"
      "  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n"
      "FILE \"disc_boot_region_track02.bin\" BINARY\n"
      "  TRACK 02 AUDIO\n    INDEX 00 00:00:00\n    INDEX 01 00:02:00\n")
    execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${OUT}/disc_boot_region.cue"
      RESULT_VARIABLE region_rc OUTPUT_VARIABLE region_out ERROR_VARIABLE region_err)
    if(NOT region_rc STREQUAL "0" OR
       NOT region_out MATCHES "disc_licence_area=europe" OR
       NOT region_out MATCHES "region_guess=pal" OR
       NOT region_out MATCHES "region_conflicts=0x00000004")
      message(FATAL_ERROR "sector-4 licence area was not extracted before the EXE marker:\n"
        "exit ${region_rc}\n${region_out}${region_err}")
    endif()
  elseif(CASE STREQUAL "disc_legacy")
    if(NOT DEFINED HOOKED OR NOT EXISTS "${BIOS}")
      message(FATAL_ERROR "legacy runner checks need the hooked runner and owned BIOS")
    endif()
    file(SIZE "${FIXTURES}/disc_boot_pbp_source.bin" ecm_source_bytes)
    file(SIZE "${FIXTURES}/disc_boot.bin" ccd_track1_bytes)
    file(SIZE "${FIXTURES}/disc_boot_track02.bin" ccd_track2_bytes)
    math(EXPR ecm_remainder "${ecm_source_bytes} % 2352")
    math(EXPR ecm_sectors "${ecm_source_bytes} / 2352")
    math(EXPR ccd_source_bytes "${ccd_track1_bytes} + ${ccd_track2_bytes}")
    math(EXPR ccd_remainder "${ccd_source_bytes} % 2352")
    math(EXPR ccd_sectors "${ccd_source_bytes} / 2352")
    if(NOT ecm_remainder EQUAL 0 OR NOT ecm_sectors EQUAL 64 OR
       NOT ccd_remainder EQUAL 0 OR NOT ccd_sectors EQUAL 222)
      message(FATAL_ERROR "legacy source extent changed before the runner guest check: ECM=${ecm_source_bytes}, CCD=${ccd_source_bytes}")
    endif()
    function(assert_legacy_counts manifest expected)
      if(NOT EXISTS "${manifest}")
        message(FATAL_ERROR "legacy source-count manifest is missing: ${manifest}")
      endif()
      file(STRINGS "${manifest}" rows REGEX "^(source_sectors|guest_reads|guest_outputs)=")
      list(LENGTH rows row_count)
      if(NOT row_count EQUAL 3)
        message(FATAL_ERROR "legacy manifest must have source, requested and produced sector counts: ${manifest}")
      endif()
      foreach(row IN LISTS rows)
        string(REPLACE "=" ";" fields "${row}")
        list(GET fields 0 field)
        list(GET fields 1 value)
        if(NOT value STREQUAL expected)
          message(FATAL_ERROR "${manifest}: ${field}=${value}, expected ${expected} before guest execution")
        endif()
      endforeach()
    endfunction()
    assert_legacy_counts("${FIXTURES}/disc_boot_legacy_ecm.manifest" "${ecm_sectors}")
    assert_legacy_counts("${FIXTURES}/disc_boot_legacy_ccd.manifest" "${ccd_sectors}")

    set(root "${OUT}/runner-disc-legacy")
    file(REMOVE_RECURSE "${root}")
    file(MAKE_DIRECTORY "${root}")
    foreach(name IN ITEMS disc_boot_legacy_literal.ecm disc_boot_legacy_modeled.ecm
        disc_boot_legacy_literal.cue disc_boot_legacy_modeled.cue)
      file(COPY_FILE "${FIXTURES}/${name}" "${root}/${name}")
    endforeach()
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy_literal.ecm" "${root}/uppercase.ECM")
    file(WRITE "${root}/uppercase.cue"
      "FILE \"uppercase.ECM\" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.ccd" "${root}/mixed.CCD")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.img" "${root}/mixed.img")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.sub" "${root}/mixed.sub")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.ccd" "${root}/mixed-nosub.ccd")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.img" "${root}/mixed-nosub.img")
    file(WRITE "${root}/legacy.m3u"
      "disc_boot_legacy_literal.cue\ndisc_boot_legacy_modeled.cue\n")

    function(run_legacy_probe image result_name)
      execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${image}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "format=disc")
        message(FATAL_ERROR "legacy probe failed for ${image}: exit ${rc}\n${out}${err}")
      endif()
      set(${result_name} "${out}" PARENT_SCOPE)
    endfunction()
    function(expect_legacy_probe image expected label)
      run_legacy_probe("${image}" actual)
      if(NOT actual STREQUAL expected)
        message(FATAL_ERROR "${label} probe identity differs from the owned raw source CUE:\n"
          "expected:\n${expected}\nactual:\n${actual}")
      endif()
    endfunction()
    run_legacy_probe("${FIXTURES}/disc_boot_legacy_source.cue" ecm_source_probe)
    expect_legacy_probe("${FIXTURES}/disc_boot_legacy_literal.cue" "${ecm_source_probe}" "literal ECM CUE")
    expect_legacy_probe("${FIXTURES}/disc_boot_legacy_modeled.cue" "${ecm_source_probe}" "modeled ECM CUE")
    expect_legacy_probe("${FIXTURES}/disc_boot_legacy_literal.ecm" "${ecm_source_probe}" "direct ECM")
    expect_legacy_probe("${root}/uppercase.cue" "${ecm_source_probe}" "uppercase ECM CUE child")
    expect_legacy_probe("${root}/uppercase.ECM" "${ecm_source_probe}" "uppercase ECM extension")

    execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${root}/legacy.m3u"
      RESULT_VARIABLE m3u_rc OUTPUT_VARIABLE m3u_out ERROR_VARIABLE m3u_err)
    if(NOT m3u_rc STREQUAL "0" OR NOT m3u_out MATCHES "playlist_count=2" OR
       NOT m3u_out MATCHES "serial=redacted")
      message(FATAL_ERROR "legacy ECM CUE playlist probe did not retain M3U policy: ${m3u_rc}\n${m3u_out}${m3u_err}")
    endif()

    run_legacy_probe("${FIXTURES}/disc_boot.cue" ccd_source_probe)
    expect_legacy_probe("${FIXTURES}/disc_boot_legacy.ccd" "${ccd_source_probe}" "direct CCD")
    expect_legacy_probe("${root}/mixed.CCD" "${ccd_source_probe}" "uppercase CCD extension")
    expect_legacy_probe("${root}/mixed-nosub.ccd" "${ccd_source_probe}" "CCD without optional SUB")

    string(REPEAT "[0-9a-f]" 64 digest)
    function(run_legacy_guest image result_name)
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${image}"
          --frames 1200 --hash
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "frame 1200 sha256 ${digest}")
        message(FATAL_ERROR "bounded legacy guest failed for ${image}: exit ${rc}\n${out}${err}")
      endif()
      set(${result_name} "${out}" PARENT_SCOPE)
    endfunction()
    run_legacy_guest("${FIXTURES}/disc_boot_legacy_source.cue" ecm_source_guest)
    run_legacy_guest("${FIXTURES}/disc_boot_legacy_literal.cue" ecm_literal_guest)
    run_legacy_guest("${FIXTURES}/disc_boot_legacy_modeled.cue" ecm_modeled_guest)
    run_legacy_guest("${FIXTURES}/disc_boot_legacy_literal.ecm" ecm_direct_guest)
    run_legacy_guest("${root}/legacy.m3u" ecm_m3u_guest)
    if(NOT ecm_source_guest STREQUAL ecm_literal_guest OR
       NOT ecm_source_guest STREQUAL ecm_modeled_guest OR
       NOT ecm_source_guest STREQUAL ecm_direct_guest OR
       NOT ecm_literal_guest STREQUAL ecm_m3u_guest)
      message(FATAL_ERROR "ECM/CUE/M3U bounded guest output differs from the owned source CUE")
    endif()
    run_legacy_guest("${FIXTURES}/disc_boot.cue" ccd_source_guest)
    run_legacy_guest("${FIXTURES}/disc_boot_legacy.ccd" ccd_guest)
    run_legacy_guest("${root}/mixed.CCD" ccd_upper_guest)
    run_legacy_guest("${root}/mixed-nosub.ccd" ccd_nosub_guest)
    if(NOT ccd_source_guest STREQUAL ccd_guest OR NOT ccd_guest STREQUAL ccd_upper_guest OR
       NOT ccd_guest STREQUAL ccd_nosub_guest)
      message(FATAL_ERROR "CCD bounded guest output differs from its owned source CUE")
    endif()

    function(legacy_save_identity image save_dir result_name)
      file(REMOVE_RECURSE "${save_dir}")
      file(MAKE_DIRECTORY "${save_dir}")
      foreach(slot IN ITEMS slot1 slot2)
        execute_process(COMMAND ${EMULATOR} "${HOOKED}" --bios "${BIOS}" --disc "${image}"
            --frames 1 --save-dir "${save_dir}" --memcard-names serial --test-card-write "${slot}"
          RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
        if(NOT rc STREQUAL "0")
          message(FATAL_ERROR "legacy save identity failed for ${image} ${slot}: exit ${rc}\n${out}${err}")
        endif()
      endforeach()
      file(GLOB cards LIST_DIRECTORIES FALSE "${save_dir}/*.srm" "${save_dir}/*.1.mcr")
      list(LENGTH cards card_count)
      if(NOT card_count EQUAL 2)
        message(FATAL_ERROR "legacy save identity expected both memory-card files: ${cards}")
      endif()
      set(stem "")
      foreach(card IN LISTS cards)
        get_filename_component(card_name "${card}" NAME)
        if(card_name MATCHES "[.]srm$")
          string(REGEX REPLACE "[.]srm$" "" card_stem "${card_name}")
        elseif(card_name MATCHES "[.]1[.]mcr$")
          string(REGEX REPLACE "[.]1[.]mcr$" "" card_stem "${card_name}")
        else()
          message(FATAL_ERROR "unexpected legacy memory-card path: ${card}")
        endif()
        if(stem STREQUAL "")
          set(stem "${card_stem}")
        elseif(NOT stem STREQUAL card_stem)
          message(FATAL_ERROR "legacy memory-card slots have different identities: ${cards}")
        endif()
      endforeach()
      set(${result_name} "${stem}" PARENT_SCOPE)
    endfunction()
    legacy_save_identity("${FIXTURES}/disc_boot_legacy_source.cue" "${root}/save-ecm-source" ecm_source_save)
    legacy_save_identity("${FIXTURES}/disc_boot_legacy_literal.cue" "${root}/save-ecm-reader" ecm_reader_save)
    legacy_save_identity("${FIXTURES}/disc_boot_legacy_image.cue" "${root}/save-ccd-source" ccd_source_save)
    legacy_save_identity("${root}/mixed-nosub.ccd" "${root}/save-ccd-reader" ccd_reader_save)
    if(NOT ecm_source_save STREQUAL ecm_reader_save OR NOT ccd_source_save STREQUAL ccd_reader_save)
      message(FATAL_ERROR "legacy source/read save identities differ: ECM ${ecm_source_save} vs ${ecm_reader_save}, CCD ${ccd_source_save} vs ${ccd_reader_save}")
    endif()
  elseif(CASE STREQUAL "disc_unsupported")
    file(MAKE_DIRECTORY "${OUT}/runner-disc-unsupported")
    set(root "${OUT}/runner-disc-unsupported")
    if(NOT DEFINED PYTHON3 OR PYTHON3 STREQUAL "")
      message(FATAL_ERROR "legacy malformed-media checks need the configured Python 3 executable")
    endif()
    set(ecm_mutation [==[
from pathlib import Path
import sys
data = bytearray(Path(sys.argv[1]).read_bytes())
if sys.argv[3] == "truncate":
    data = data[:-1]
elif sys.argv[3] == "edc":
    data[-1] ^= 1
else:
    raise SystemExit("unknown ECM mutation")
Path(sys.argv[2]).write_bytes(data)
]==])
    foreach(variant IN ITEMS truncated invalid-edc)
      if(variant STREQUAL "truncated")
        set(mutation truncate)
      else()
        set(mutation edc)
      endif()
      execute_process(COMMAND "${PYTHON3}" -c "${ecm_mutation}"
          "${FIXTURES}/disc_boot_legacy_literal.ecm" "${root}/${variant}.ecm" "${mutation}"
        RESULT_VARIABLE mutation_rc OUTPUT_VARIABLE mutation_out ERROR_VARIABLE mutation_err)
      if(NOT mutation_rc STREQUAL "0")
        message(FATAL_ERROR "could not create ${variant} ECM test input: ${mutation_out}${mutation_err}")
      endif()
    endforeach()
    file(WRITE "${root}/nested-edc.cue"
      "FILE \"invalid-edc.ecm\" BINARY\nTRACK 01 MODE2/2352\nINDEX 01 00:00:00\n")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy_modeled.ecm" "${root}/modeled.ecm")
    file(WRITE "${root}/nested-2336.cue"
      "FILE \"modeled.ecm\" BINARY\nTRACK 01 MODE2/2336\nINDEX 01 00:00:00\n")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.ccd" "${root}/missing-companion.ccd")
    file(READ "${FIXTURES}/disc_boot_legacy.ccd" ccd_descriptor)
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.img" "${root}/unsupported-version.img")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.img" "${root}/unsupported-session.img")
    set(ccd_version "${ccd_descriptor}")
    string(REPLACE "Version=3" "Version=4" ccd_version "${ccd_version}")
    if("${ccd_version}" STREQUAL "${ccd_descriptor}")
      message(FATAL_ERROR "could not mutate CCD version test input")
    endif()
    file(WRITE "${root}/unsupported-version.ccd" "${ccd_version}")
    set(ccd_session "${ccd_descriptor}")
    string(REPLACE "Sessions=1" "Sessions=2" ccd_session "${ccd_session}")
    if("${ccd_session}" STREQUAL "${ccd_descriptor}")
      message(FATAL_ERROR "could not mutate CCD session test input")
    endif()
    file(WRITE "${root}/unsupported-session.ccd" "${ccd_session}")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.ccd" "${root}/nested-ccd.ccd")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy.img" "${root}/nested-ccd.img")
    file(WRITE "${root}/nested-ccd.cue"
      "FILE \"nested-ccd.ccd\" BINARY\nTRACK 01 MODE2/2352\nINDEX 01 00:00:00\n")
    file(COPY_FILE "${FIXTURES}/disc_boot_legacy_literal.ecm" "${OUT}/legacy-outside.ecm")
    file(WRITE "${root}/nested-escape.cue"
      "FILE \"../legacy-outside.ecm\" BINARY\nTRACK 01 MODE2/2352\nINDEX 01 00:00:00\n")
    file(WRITE "${root}/nested-chd.m3u" "unsupported.chd\n")
    file(WRITE "${root}/nested-pbp.m3u" "unsupported.pbp\n")
    function(expect_disc_run_failure image expected_rc pattern label)
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${image}" --frames 1 --hash
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT "${rc}" STREQUAL "${expected_rc}" OR NOT err MATCHES "${pattern}" OR
         out MATCHES "frame [0-9]+ sha256")
        message(FATAL_ERROR "${label} should fail before guest output with exit ${expected_rc} / ${pattern}; got ${rc}\n${out}${err}")
      endif()
    endfunction()
    function(expect_disc_probe_failure image expected_rc pattern label)
      execute_process(COMMAND ${EMULATOR} ${RUN} --probe "${image}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT "${rc}" STREQUAL "${expected_rc}" OR NOT err MATCHES "${pattern}")
        message(FATAL_ERROR "${label} probe should fail with exit ${expected_rc} / ${pattern}; got ${rc}\n${out}${err}")
      endif()
    endfunction()

    expect_disc_run_failure("${root}/truncated.ecm" 1 "ECM stream is malformed" "truncated ECM")
    expect_disc_probe_failure("${root}/truncated.ecm" 1 "ECM stream is malformed" "truncated ECM")
    expect_disc_run_failure("${root}/invalid-edc.ecm" 1 "ECM stream is malformed" "invalid ECM EDC")
    expect_disc_probe_failure("${root}/invalid-edc.ecm" 1 "ECM stream is malformed" "invalid ECM EDC")
    expect_disc_run_failure("${root}/missing-companion.ccd" 1 "CCD IMG companion is missing" "missing CCD IMG")
    expect_disc_probe_failure("${root}/missing-companion.ccd" 1 "CCD IMG companion is missing" "missing CCD IMG")
    foreach(variant IN ITEMS version session)
      expect_disc_run_failure("${root}/unsupported-${variant}.ccd" 77
        "CCD metadata is outside the supported subset" "unsupported CCD ${variant}")
      expect_disc_probe_failure("${root}/unsupported-${variant}.ccd" 77
        "CCD metadata is outside the supported subset" "unsupported CCD ${variant}")
    endforeach()
    expect_disc_run_failure("${root}/nested-edc.cue" 1 "ECM stream is malformed" "nested invalid ECM EDC")
    expect_disc_run_failure("${root}/nested-escape.cue" 1 "unsafe FILE child path" "canonical CUE child escape")
    expect_disc_run_failure("${root}/nested-2336.cue" 1 "unsupported cue track mode" "unproven ECM 2336-byte mapping")
    expect_disc_run_failure("${root}/nested-ccd.cue" 77 "unsupported: CCD cannot be a CUE track source" "CCD CUE-child policy")
    expect_disc_run_failure("${root}/nested-pbp.m3u" 77
      "unsupported: PBP playlist entries are not supported" "PBP playlist refusal")
    if(NOT CHD_ENABLED)
      expect_disc_run_failure("${root}/unsupported.chd" 77 "unsupported: CHD" "CHD-off direct refusal")
      expect_disc_probe_failure("${root}/unsupported.chd" 77 "unsupported: CHD" "CHD-off direct refusal")
      expect_disc_run_failure("${root}/nested-chd.m3u" 77 "unsupported: CHD" "CHD-off playlist refusal")
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${root}/missing.iso" --frames 1
      RESULT_VARIABLE io_rc OUTPUT_VARIABLE io_out ERROR_VARIABLE io_err)
    if(NOT io_rc STREQUAL "1" OR io_err MATCHES "unsupported:")
      message(FATAL_ERROR "missing ISO must stay an infrastructure error, got ${io_rc}\n${io_out}${io_err}")
    endif()
  elseif(CASE STREQUAL "inputs_disc_controls")
    string(REPEAT "[0-9a-f]" 64 digits)
    function(run_control_movie movie result_name)
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${FIXTURES}/disc_boot_runner.m3u"
          --frames 360 --hash --inputs "${movie}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "frame 360 sha256 ${digits}" OR
         NOT out MATCHES "lag frames=360")
        message(FATAL_ERROR "disc control movie ${movie} failed: exit ${rc}\n${out}${err}")
      endif()
      set(${result_name} "${out}" PARENT_SCOPE)
    endfunction()
    run_control_movie("${INPUTS}" pressed)
    run_control_movie("${INPUTS}" repeated)
    if(NOT pressed STREQUAL repeated)
      message(FATAL_ERROR "frame-300 pad edge and ordered disc controls changed the repeated run output")
    endif()
    file(WRITE "${OUT}/runner-disc-closed-swap.inputs" "1 disc=1\n")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${FIXTURES}/disc_boot_runner.m3u"
        --frames 1 --inputs "${OUT}/runner-disc-closed-swap.inputs"
      RESULT_VARIABLE closed_rc OUTPUT_VARIABLE closed_out ERROR_VARIABLE closed_err)
    file(WRITE "${OUT}/runner-disc-range.inputs" "1 lid=open\n1 disc=2\n")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${FIXTURES}/disc_boot_runner.m3u"
        --frames 1 --inputs "${OUT}/runner-disc-range.inputs"
      RESULT_VARIABLE range_rc OUTPUT_VARIABLE range_out ERROR_VARIABLE range_err)
    if(NOT closed_rc STREQUAL "2" OR NOT closed_out STREQUAL "" OR
       NOT closed_err MATCHES "disc swap requires lid=open" OR
       NOT range_rc STREQUAL "2" OR NOT range_out STREQUAL "" OR
       NOT range_err MATCHES "outside the installed playlist")
      message(FATAL_ERROR "invalid disc controls were not rejected before execution:\n"
        "closed: ${closed_rc}\n${closed_out}${closed_err}\nrange: ${range_rc}\n${range_out}${range_err}")
    endif()
  elseif(CASE STREQUAL "bench_format")
    # The report's text from fixed samples, then the runner's own report:
    # every line present, in order, as a whole number. Times are never
    # compared, as they vary from run to run.
    unit(format)
    unit(timing)
    set(num "[0-9]+")
    set(report "frames 30\np50_us ${num}\np90_us ${num}\np99_us ${num}\np99[.]9_us ${num}\n"
      "p99[.]99_us ${num}\np99[.]999_us ${num}\nmax_us ${num}\nmax_rss_kib ${num}\n")
    string(CONCAT report ${report})
    expect_exit(0 "^${report}$" --bench 30)
    # --timing appends exactly four lines after the same nine.
    set(timed "${report}ticks_total ${num}\nticks_per_frame 56620[34]\n"
      "emulated_us_per_frame 16718\nspeed_permille ${num}\n")
    string(CONCAT timed ${timed})
    expect_exit(0 "^${timed}$" --bench 30 --timing)
    # The PAL frame time comes from the core's rational, not a nominal 50 Hz.
    expect_exit(0 "emulated_us_per_frame 20102\n" --region pal --bench 30 --timing)
    # The modifier is refused without --bench and runs no frame.
    refuse(--timing)
    refuse(--frames 1 --timing)
    # One frame: every percentile is the one sample, so all seven times are
    # equal.
    execute_process(COMMAND ${EMULATOR} ${RUN} --bench 1 RESULT_VARIABLE rc OUTPUT_VARIABLE out)
    string(REGEX MATCHALL "_us [0-9]+" times "${out}")
    list(REMOVE_DUPLICATES times)
    list(LENGTH times n)
    if(NOT rc STREQUAL "0" OR NOT out MATCHES "^frames 1\n" OR NOT n EQUAL 1)
      message(FATAL_ERROR "--bench 1: expected exit 0 and seven equal times, got exit ${rc}\n${out}")
    endif()
    # A BIOS-disc run reports the same block from the same derivation path.
    foreach(var BIOS FIXTURES SCRIPT)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner bench_format case requires ${var}")
      endif()
    endforeach()
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot_runner.m3u" --bench 1 --timing
      RESULT_VARIABLE disc_rc OUTPUT_VARIABLE disc_out ERROR_VARIABLE disc_out)
    if(NOT disc_rc STREQUAL "0" OR NOT disc_out MATCHES "frames 1" OR
       NOT disc_out MATCHES "emulated_us_per_frame 16718" OR
       NOT disc_out MATCHES "speed_permille [0-9]+")
      message(FATAL_ERROR "BIOS-disc --bench 1 --timing: expected exit 0 and the timing block, got exit ${disc_rc}\n${disc_out}")
    endif()
    # A run with a non-frame stop prints the stop-reason histogram on stderr, so
    # a budget stop is distinguishable from a completed frame. The boot path
    # stops a few times before the first completed frame; the count is tolerant
    # because the fixture's exact boot length is not the contract.
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot_runner.m3u" --bench 30 --timing
      RESULT_VARIABLE hist_rc OUTPUT_VARIABLE hist_out ERROR_VARIABLE hist_err)
    if(NOT hist_rc STREQUAL "0" OR NOT hist_out MATCHES "frames 30" OR
       NOT hist_err MATCHES "bench stops frame=[0-9]+ budget=[0-9]+ hook=[0-9]+ fault=[0-9]+")
      message(FATAL_ERROR "BIOS-disc --bench 30: expected the stop-reason histogram, got exit ${hist_rc}\n${hist_out}\n${hist_err}")
    endif()
    # The committed race-entry script exercises --bench, --timing and --inputs
    # together: the lag line, the nine-line report and the four timing lines.
    # expect_exit merges stderr, and a boot run prints the stop histogram there,
    # so the pattern stops after the timing block instead of anchoring the end.
    expect_exit(0 "^lag frames=[0-9]+\n${timed}" --bench 30 --timing --inputs "${SCRIPT}")
  elseif(CASE STREQUAL "bench_bytes")
    # The sample buffer is sized exactly up to the cap; a count that is zero,
    # negative, missing or above the command line's limit is refused before
    # anything runs, never a wrapped allocation.
    unit(bytes)
    refuse(--bench 0)
    refuse(--bench -1)
    refuse(--bench)
    refuse(--bench 1000001)
    refuse(--bench 1073741824)
    refuse(--bench 4294967295)
  elseif(CASE STREQUAL "stop")
    # The flag, then a runner built to raise SIGTERM inside frame 5: the run
    # ends after that frame, still prints what was asked, and exits 0.
    unit(stop)
    set(RUN ${HOOKED})
    expect_exit(0 "^frame 5 sha256 ${EXPECTED}\n$" --frames 60 --hash)
    expect_exit(0 "^frames 5\n.*max_rss_kib [0-9]+\n$" --bench 60)
  elseif(CASE STREQUAL "cards_multitap")
    set(RUN ${HOOKED})
    string(REPEAT "[0-9a-f]" 64 digits)
    execute_process(COMMAND ${EMULATOR} ${RUN} --help RESULT_VARIABLE help_rc
      OUTPUT_VARIABLE help_out ERROR_VARIABLE help_err)
    if(NOT help_rc STREQUAL "0" OR NOT help_out MATCHES "--multitap-port1 enabled" OR
       NOT help_out MATCHES "--multitap-port2 enabled")
      message(FATAL_ERROR "runner help does not document both multitap options: ${help_out}${help_err}")
    endif()
    set(card_dir "${OUT}/runner-cards-multitap")
    file(REMOVE_RECURSE "${card_dir}")
    file(MAKE_DIRECTORY "${card_dir}")
    set(card_selectors port1a port1b port1c port1d port2a port2b port2c port2d)
    foreach(selector IN LISTS card_selectors)
      expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${card_dir}"
        --test-card-write "${selector}")
    endforeach()
    set(endpoint_card_files
      "${card_dir}/schwaystation.srm"
      "${card_dir}/schwaystation.p1b.mcr"
      "${card_dir}/schwaystation.p1c.mcr"
      "${card_dir}/schwaystation.p1d.mcr"
      "${card_dir}/schwaystation.1.mcr"
      "${card_dir}/schwaystation.p2b.mcr"
      "${card_dir}/schwaystation.p2c.mcr"
      "${card_dir}/schwaystation.p2d.mcr")
    set(expected_card_files
      "${card_dir}/schwaystation.srm"
      "${card_dir}/schwaystation.p1b.mcr"
      "${card_dir}/schwaystation.p1c.mcr"
      "${card_dir}/schwaystation.p1d.mcr"
      "${card_dir}/schwaystation.1.mcr"
      "${card_dir}/schwaystation.p2b.mcr"
      "${card_dir}/schwaystation.p2c.mcr"
      "${card_dir}/schwaystation.p2d.mcr")
    list(SORT expected_card_files)
    file(GLOB actual_card_files LIST_DIRECTORIES FALSE "${card_dir}/*.srm" "${card_dir}/*.mcr")
    list(SORT actual_card_files)
    if(NOT actual_card_files STREQUAL expected_card_files)
      message(FATAL_ERROR "runner did not persist exactly eight stable card socket files: ${actual_card_files}")
    endif()
    set(sector_values)
    foreach(card_file IN LISTS expected_card_files)
      if(NOT EXISTS "${card_file}")
        message(FATAL_ERROR "runner did not persist all eight card sockets; missing ${card_file}")
      endif()
      file(SIZE "${card_file}" card_size)
      file(READ "${card_file}" sector_value HEX OFFSET 896 LIMIT 8)
      if(NOT card_size EQUAL 131072 OR sector_value STREQUAL "0000000000000000")
        message(FATAL_ERROR "runner card has an invalid image size or empty written sector: ${card_file}")
      endif()
      list(APPEND sector_values "${sector_value}")
    endforeach()
    list(REMOVE_DUPLICATES sector_values)
    list(LENGTH sector_values unique_sector_count)
    if(NOT unique_sector_count EQUAL 8)
      message(FATAL_ERROR "card sockets did not retain eight unique sector payloads: ${sector_values}")
    endif()

    function(hash_card_set result_name)
      set(values)
      foreach(path IN LISTS expected_card_files)
        file(SHA256 "${path}" value)
        list(APPEND values "${value}")
      endforeach()
      set(${result_name} "${values}" PARENT_SCOPE)
    endfunction()
    hash_card_set(initial_hashes)
    set(reloaded_hashes "${initial_hashes}")
    foreach(index RANGE 0 7)
      list(GET card_selectors ${index} selector)
      list(GET endpoint_card_files ${index} endpoint_file)
      string(REPLACE "port" "reload-port" reload_mode "${selector}")
      expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${card_dir}"
        --test-card-write "${reload_mode}")
      hash_card_set(next_hashes)
      list(FIND expected_card_files "${endpoint_file}" selected_index)
      foreach(card_index RANGE 0 7)
        list(GET reloaded_hashes ${card_index} before)
        list(GET next_hashes ${card_index} after)
        if(card_index EQUAL selected_index)
          if(before STREQUAL after)
            message(FATAL_ERROR "fresh-process reload did not update ${selector}")
          endif()
        elseif(NOT before STREQUAL after)
          message(FATAL_ERROR "fresh-process update of ${selector} changed another card")
        endif()
      endforeach()
      set(reloaded_hashes "${next_hashes}")
    endforeach()

    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${card_dir}")
    hash_card_set(clean_hashes)
    if(NOT clean_hashes STREQUAL reloaded_hashes)
      message(FATAL_ERROR "a clean exit rewrote an unchanged card image")
    endif()
    foreach(mode partial-port1b bad-port1b)
      expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${card_dir}"
        --test-card-write "${mode}")
      hash_card_set(aborted_hashes)
      if(NOT aborted_hashes STREQUAL clean_hashes)
        message(FATAL_ERROR "${mode} changed card bytes without a successful completed write")
      endif()
    endforeach()
    expect_exit(1 "cannot save card file" --frames 1 --save-dir "${card_dir}"
      --test-card-write port1b --test-save-failure rename)
    hash_card_set(failed_save_hashes)
    file(GLOB temporary_files "${card_dir}/*.schwaystation.tmp.*")
    if(NOT failed_save_hashes STREQUAL clean_hashes OR temporary_files)
      message(FATAL_ERROR "failed atomic replacement changed a stored card or left a temporary")
    endif()

    function(multitap_state result_name)
      execute_process(COMMAND ${EMULATOR} ${RUN} --frames 2 --hash-state ${ARGN}
        RESULT_VARIABLE state_rc OUTPUT_VARIABLE state_out ERROR_VARIABLE state_err)
      if(NOT state_rc STREQUAL "0" OR NOT state_out MATCHES "state sha256 ${digits}")
        message(FATAL_ERROR "multitap state run failed (${state_rc}): ${state_out}${state_err}")
      endif()
      string(REGEX MATCH "state sha256 ([0-9a-f]+)" state_match "${state_out}")
      set(${result_name} "${CMAKE_MATCH_1}" PARENT_SCOPE)
    endfunction()
    multitap_state(default_state)
    multitap_state(disabled_state --multitap-port1 disabled --multitap-port2 disabled)
    multitap_state(port1_state --multitap-port1 enabled)
    multitap_state(port2_state --multitap-port2 enabled)
    multitap_state(both_state --multitap-port1 enabled --multitap-port2 enabled)
    if(NOT default_state STREQUAL disabled_state OR default_state STREQUAL port1_state OR
       default_state STREQUAL port2_state OR port1_state STREQUAL port2_state OR
       port1_state STREQUAL both_state OR port2_state STREQUAL both_state)
      message(FATAL_ERROR "multitap options are not independent or default-disabled")
    endif()
    set(movie "${OUT}/runner-multitap.inputs")
    file(WRITE "${movie}" "2 p1=dualshock:X:128,128,128,128 p2=.\n")
    multitap_state(movie_disabled --inputs "${movie}")
    multitap_state(movie_port1 --inputs "${movie}" --multitap-port1 enabled)
    if(movie_disabled STREQUAL movie_port1)
      message(FATAL_ERROR "an input movie update discarded the selected multitap option")
    endif()
    refuse(--frames 1 --multitap-port1 invalid)
    refuse(--frames 1 --multitap-port1 enabled --multitap-port1 disabled)
    refuse(--frames 1 --multitap-port1)
  elseif(CASE STREQUAL "cards_persistence")
    set(NORMAL_RUN ${RUN})
    set(RUN ${HOOKED})
    string(REPEAT "[0-9a-f]" 64 digits)
    set(card_dir "${OUT}/runner-cards-persistence")
    file(MAKE_DIRECTORY "${card_dir}")
    file(WRITE "${card_dir}/schwaystation.srm" "old-slot-one")
    file(WRITE "${card_dir}/schwaystation.1.mcr" "old-slot-two")
    file(SHA256 "${card_dir}/schwaystation.1.mcr" old_slot_two)
    expect_exit(0 "frame 3 sha256 ${digits}" --frames 3 --hash --save-dir "${card_dir}"
      --test-card-write slot1)
    file(SIZE "${card_dir}/schwaystation.srm" slot_one_size)
    file(READ "${card_dir}/schwaystation.srm" slot_one_sector HEX OFFSET 896 LIMIT 8)
    file(SHA256 "${card_dir}/schwaystation.1.mcr" new_slot_two)
    if(NOT slot_one_size EQUAL 131072 OR NOT slot_one_sector STREQUAL "314e6b88a5c2dffc" OR
       NOT old_slot_two STREQUAL new_slot_two)
      message(FATAL_ERROR "normal exit did not save only slot 1's completed card generation")
    endif()

    # The same two-slot guest has independent normalized serial identities.
    if(NOT DEFINED FIXTURES)
      message(FATAL_ERROR "runner card fixture path was not provided")
    endif()
    set(identity_dir "${OUT}/runner-cards-identities")
    file(REMOVE_RECURSE "${identity_dir}")
    file(MAKE_DIRECTORY "${identity_dir}")
    set(identity_a_exe "${OUT}/sLuS_123.45.exe")
    set(identity_b_exe "${OUT}/SLUS_123.46.exe")
    file(COPY_FILE "${FIXTURES}/memcard_roundtrip.exe" "${identity_a_exe}")
    file(COPY_FILE "${FIXTURES}/memcard_roundtrip.exe" "${identity_b_exe}")
    function(run_identity_guest image label)
      execute_process(COMMAND ${EMULATOR} ${NORMAL_RUN} --exe "${image}" --frames 120 --stop-on mailbox
          --save-dir "${identity_dir}" --memcard-names serial
        RESULT_VARIABLE identity_rc OUTPUT_VARIABLE identity_out ERROR_VARIABLE identity_err)
      if(NOT identity_rc STREQUAL "0" OR NOT identity_out MATCHES "mailbox SWMB status=00")
        message(FATAL_ERROR "${label} automatic identity guest failed (${identity_rc}): ${identity_out}${identity_err}")
      endif()
    endfunction()
    function(check_identity_card path value label)
      if(NOT EXISTS "${path}")
        message(FATAL_ERROR "${label} card was not persisted: ${path}")
      endif()
      file(SIZE "${path}" card_size)
      file(READ "${path}" card_value HEX OFFSET 128 LIMIT 1)
      string(TOLOWER "${card_value}" card_value)
      file(READ "${path}" frame_checksum HEX OFFSET 255 LIMIT 1)
      string(TOLOWER "${frame_checksum}" frame_checksum)
      if(NOT card_size EQUAL 131072 OR NOT card_value STREQUAL value OR
         NOT frame_checksum STREQUAL value)
        message(FATAL_ERROR "${label} card has size/value/checksum ${card_size}/${card_value}/${frame_checksum}")
      endif()
    endfunction()
    run_identity_guest("${identity_a_exe}" "identity A first process")
    run_identity_guest("${identity_b_exe}" "identity B first process")
    set(identity_a_slot1 "${identity_dir}/SLUS-12345.srm")
    set(identity_a_slot2 "${identity_dir}/SLUS-12345.1.mcr")
    set(identity_b_slot1 "${identity_dir}/SLUS-12346.srm")
    set(identity_b_slot2 "${identity_dir}/SLUS-12346.1.mcr")
    check_identity_card("${identity_a_slot1}" "01" "first-process identity A slot 1")
    check_identity_card("${identity_a_slot2}" "02" "first-process identity A slot 2")
    check_identity_card("${identity_b_slot1}" "01" "first-process identity B slot 1")
    check_identity_card("${identity_b_slot2}" "02" "first-process identity B slot 2")
    file(GLOB identity_files LIST_DIRECTORIES FALSE "${identity_dir}/*.srm" "${identity_dir}/*.mcr")
    set(expected_identity_files "${identity_a_slot1}" "${identity_a_slot2}" "${identity_b_slot1}" "${identity_b_slot2}")
    list(SORT identity_files)
    list(SORT expected_identity_files)
    if(NOT identity_files STREQUAL expected_identity_files)
      message(FATAL_ERROR "two identities did not produce exactly four card files: ${identity_files}")
    endif()
    file(SHA256 "${identity_b_slot1}" identity_b_slot1_before)
    file(SHA256 "${identity_b_slot2}" identity_b_slot2_before)
    run_identity_guest("${identity_a_exe}" "identity A second process")
    check_identity_card("${identity_a_slot1}" "02" "second-process identity A slot 1")
    check_identity_card("${identity_a_slot2}" "03" "second-process identity A slot 2")
    file(SHA256 "${identity_b_slot1}" identity_b_slot1_after)
    file(SHA256 "${identity_b_slot2}" identity_b_slot2_after)
    if(NOT identity_b_slot1_before STREQUAL identity_b_slot1_after OR
       NOT identity_b_slot2_before STREQUAL identity_b_slot2_after)
      message(FATAL_ERROR "running identity A changed identity B's cards")
    endif()

    # A rejected second-slot import cannot change the first complete file.
    file(COPY_FILE "${identity_a_slot2}" "${identity_dir}/identity-a-slot2.backup")
    file(WRITE "${identity_a_slot2}" "")
    file(SHA256 "${identity_a_slot1}" identity_a_slot1_before_refusal)
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${identity_a_exe}" --frames 120 --stop-on mailbox
        --save-dir "${identity_dir}" --memcard-names serial
      RESULT_VARIABLE refused_rc OUTPUT_VARIABLE refused_out ERROR_VARIABLE refused_err)
    file(SHA256 "${identity_a_slot1}" identity_a_slot1_after_refusal)
    if(NOT refused_rc STREQUAL "1" OR NOT refused_err MATCHES "cannot import card file" OR
       NOT identity_a_slot1_before_refusal STREQUAL identity_a_slot1_after_refusal)
      message(FATAL_ERROR "refused automatic identity import changed an existing complete file: ${refused_out}${refused_err}")
    endif()
    file(COPY_FILE "${identity_dir}/identity-a-slot2.backup" "${identity_a_slot2}")
    file(REMOVE "${identity_dir}/identity-a-slot2.backup")

    # A forced rename failure on the selected identity preserves both stored slots.
    file(SHA256 "${identity_a_slot1}" identity_a_slot1_before_failure)
    file(SHA256 "${identity_a_slot2}" identity_a_slot2_before_failure)
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${identity_a_exe}" --frames 1 --save-dir "${identity_dir}"
        --memcard-names serial --test-card-write slot1 --test-save-failure rename
      RESULT_VARIABLE failed_rc OUTPUT_VARIABLE failed_out ERROR_VARIABLE failed_err)
    file(SHA256 "${identity_a_slot1}" identity_a_slot1_after_failure)
    file(SHA256 "${identity_a_slot2}" identity_a_slot2_after_failure)
    if(NOT failed_rc STREQUAL "1" OR NOT failed_err MATCHES "cannot save card file" OR
       NOT identity_a_slot1_before_failure STREQUAL identity_a_slot1_after_failure OR
       NOT identity_a_slot2_before_failure STREQUAL identity_a_slot2_after_failure)
      message(FATAL_ERROR "failed automatic identity publication changed an existing card: ${failed_out}${failed_err}")
    endif()

    file(SHA256 "${identity_a_slot1}" identity_a_slot1_before_b)
    run_identity_guest("${identity_b_exe}" "identity B second process")
    check_identity_card("${identity_b_slot1}" "02" "second-process identity B slot 1")
    check_identity_card("${identity_b_slot2}" "03" "second-process identity B slot 2")
    file(SHA256 "${identity_a_slot1}" identity_a_slot1_after_b)
    if(NOT identity_a_slot1_before_b STREQUAL identity_a_slot1_after_b)
      message(FATAL_ERROR "running identity B changed identity A's cards")
    endif()
  elseif(CASE STREQUAL "cards_sigterm")
    set(RUN ${HOOKED})
    string(REPEAT "[0-9a-f]" 64 digits)
    set(card_dir "${OUT}/runner-cards-sigterm")
    file(MAKE_DIRECTORY "${card_dir}")
    file(WRITE "${card_dir}/schwaystation.srm" "unchanged-slot-one")
    file(SHA256 "${card_dir}/schwaystation.srm" old_slot_one)
    expect_exit(0 "frame 5 sha256 ${EXPECTED}" --frames 60 --hash --save-dir "${card_dir}"
      --test-card-write slot2)
    file(SIZE "${card_dir}/schwaystation.1.mcr" slot_two_size)
    file(READ "${card_dir}/schwaystation.1.mcr" slot_two_sector HEX OFFSET 896 LIMIT 8)
    file(SHA256 "${card_dir}/schwaystation.srm" new_slot_one)
    if(NOT slot_two_size EQUAL 131072 OR NOT slot_two_sector STREQUAL "627f9cb9d6f3102d" OR
       NOT old_slot_one STREQUAL new_slot_one)
      message(FATAL_ERROR "SIGTERM did not flush only slot 2 after frame 5")
    endif()
  elseif(CASE STREQUAL "cards_controls")
    set(RUN ${HOOKED})
    string(REPEAT "[0-9a-f]" 64 digits)

    # Missing cards begin as formatted blanks and stay absent until a game writes them.
    set(missing_dir "${OUT}/runner-cards-missing")
    file(MAKE_DIRECTORY "${missing_dir}")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${missing_dir}")
    if(EXISTS "${missing_dir}/schwaystation.srm" OR EXISTS "${missing_dir}/schwaystation.1.mcr")
      message(FATAL_ERROR "an unchanged blank card was written")
    endif()

    # An imported short raw image is preserved byte-for-byte when its generation is unchanged.
    set(unchanged_dir "${OUT}/runner-cards-unchanged")
    file(MAKE_DIRECTORY "${unchanged_dir}")
    file(WRITE "${unchanged_dir}/schwaystation.srm" "unchanged-short-card")
    file(SHA256 "${unchanged_dir}/schwaystation.srm" old_unchanged)
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${unchanged_dir}")
    file(SHA256 "${unchanged_dir}/schwaystation.srm" new_unchanged)
    if(NOT old_unchanged STREQUAL new_unchanged OR EXISTS "${unchanged_dir}/schwaystation.1.mcr")
      message(FATAL_ERROR "an unchanged short card was replaced or an absent slot was created")
    endif()

    # Empty imports fail before the first frame and leave the source untouched.
    set(invalid_dir "${OUT}/runner-cards-invalid-import")
    file(MAKE_DIRECTORY "${invalid_dir}")
    file(WRITE "${invalid_dir}/schwaystation.srm" "")
    file(SHA256 "${invalid_dir}/schwaystation.srm" old_invalid)
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash --save-dir "${invalid_dir}"
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    file(SHA256 "${invalid_dir}/schwaystation.srm" new_invalid)
    if(NOT rc STREQUAL "1" OR NOT err MATCHES "cannot import card file" OR
       out MATCHES "frame 1 sha256" OR NOT old_invalid STREQUAL new_invalid)
      message(FATAL_ERROR "an invalid card did not fail before execution and preserve its source\n${out}${err}")
    endif()

    # Half-transactions and rejected checksums cannot dirty a durable generation.
    foreach(mode partial1 bad1)
      set(preserve_dir "${OUT}/runner-cards-${mode}")
      file(MAKE_DIRECTORY "${preserve_dir}")
      file(WRITE "${preserve_dir}/schwaystation.srm" "durable-${mode}")
      file(SHA256 "${preserve_dir}/schwaystation.srm" old_preserved)
      expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${preserve_dir}"
        --test-card-write "${mode}")
      file(SHA256 "${preserve_dir}/schwaystation.srm" new_preserved)
      if(NOT old_preserved STREQUAL new_preserved)
        message(FATAL_ERROR "${mode} changed a card without a completed successful write")
      endif()
    endforeach()

    # A successful slot 1 write followed by a rejected write flushes only the completed data.
    set(rejected_after_success_dir "${OUT}/runner-cards-rejected-after-success")
    file(MAKE_DIRECTORY "${rejected_after_success_dir}")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${rejected_after_success_dir}"
      --test-card-write slot1_then_bad)
    file(SIZE "${rejected_after_success_dir}/schwaystation.srm" slot_one_size)
    file(READ "${rejected_after_success_dir}/schwaystation.srm" slot_one_sector HEX OFFSET 896 LIMIT 8)
    if(NOT slot_one_size EQUAL 131072 OR NOT slot_one_sector STREQUAL "314e6b88a5c2dffc" OR
       EXISTS "${rejected_after_success_dir}/schwaystation.1.mcr")
      message(FATAL_ERROR "a rejected write replaced completed data or dirtied the other slot")
    endif()

    # A slot 2 write must preserve slot 1 and create only slot 2.
    set(slot_two_dir "${OUT}/runner-cards-slot-two")
    file(MAKE_DIRECTORY "${slot_two_dir}")
    file(WRITE "${slot_two_dir}/schwaystation.srm" "keep-slot-one")
    file(SHA256 "${slot_two_dir}/schwaystation.srm" old_slot_one)
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${slot_two_dir}"
      --test-card-write slot2)
    file(SHA256 "${slot_two_dir}/schwaystation.srm" new_slot_one)
    file(SIZE "${slot_two_dir}/schwaystation.1.mcr" slot_two_size)
    file(READ "${slot_two_dir}/schwaystation.1.mcr" slot_two_sector HEX OFFSET 896 LIMIT 8)
    if(NOT old_slot_one STREQUAL new_slot_one OR NOT slot_two_size EQUAL 131072 OR
       NOT slot_two_sector STREQUAL "627f9cb9d6f3102d")
      message(FATAL_ERROR "slot 2 persistence changed the wrong slot or saved incorrect data")
    endif()

    # Explicit serial naming creates only the serial card paths.
    set(serial_dir "${OUT}/runner-cards-serial")
    file(MAKE_DIRECTORY "${serial_dir}")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${serial_dir}"
      --memcard-names serial --serial SLUS_123.45 --test-card-write slot1)
    if(NOT EXISTS "${serial_dir}/SLUS_123.45.srm" OR
       EXISTS "${serial_dir}/schwaystation.srm")
      message(FATAL_ERROR "serial card naming did not use the validated serial basename")
    endif()

    # A validated PS-EXE with a complete serial-shaped source stem selects its
    # normalized identity automatically when serial naming is opted in.
    set(exe_serial_dir "${OUT}/runner-cards-exe-serial")
    file(MAKE_DIRECTORY "${exe_serial_dir}")
    set(serial_exe "${OUT}/sLuS_123.45.EXE")
    file(COPY_FILE "${FIXTURES}/memcard_roundtrip.exe" "${serial_exe}")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${exe_serial_dir}"
      --memcard-names serial --exe "${serial_exe}" --test-card-write slot1)
    if(NOT EXISTS "${exe_serial_dir}/SLUS-12345.srm" OR
       EXISTS "${exe_serial_dir}/sLuS_123.45.srm" OR
       EXISTS "${exe_serial_dir}/schwaystation.srm")
      message(FATAL_ERROR "PS-EXE serial naming did not normalize the complete source stem")
    endif()

    # The documented three-letter LSP prefix keeps the same serial grammar.
    set(lsp_serial_dir "${OUT}/runner-cards-lsp-serial")
    file(REMOVE_RECURSE "${lsp_serial_dir}")
    file(MAKE_DIRECTORY "${lsp_serial_dir}")
    set(lsp_exe "${OUT}/LSP_123.45.exe")
    file(COPY_FILE "${FIXTURES}/memcard_roundtrip.exe" "${lsp_exe}")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${lsp_serial_dir}"
      --memcard-names serial --exe "${lsp_exe}" --test-card-write slot1)
    if(NOT EXISTS "${lsp_serial_dir}/LSP-12345.srm")
      message(FATAL_ERROR "three-letter LSP serial prefix was not normalized")
    endif()

    # An explicit override remains literal even when its prefix is reserved for
    # automatic digest identities.
    set(literal_identity_dir "${OUT}/runner-cards-literal-identity")
    file(MAKE_DIRECTORY "${literal_identity_dir}")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${literal_identity_dir}"
      --memcard-names serial --serial sGi1-literal --exe "${serial_exe}" --test-card-write slot1)
    file(GLOB literal_identity_files LIST_DIRECTORIES FALSE "${literal_identity_dir}/*.srm")
    set(expected_literal_identity_files "${literal_identity_dir}/sGi1-literal.srm")
    if(NOT literal_identity_files STREQUAL expected_literal_identity_files)
      message(FATAL_ERROR "literal serial override was normalized or treated as an automatic digest")
    endif()

    # A serial-shaped-but-invalid source stem falls back to a framed digest of
    # all executable bytes; moving the same bytes cannot change that identity.
    set(digest_dir "${OUT}/runner-cards-exe-digest")
    file(REMOVE_RECURSE "${digest_dir}")
    file(MAKE_DIRECTORY "${digest_dir}" "${OUT}/renamed")
    set(homebrew_exe "${OUT}/homebrew.exe")
    set(invalid_serial_exe "${OUT}/renamed/slus_123.4.exe")
    file(COPY_FILE "${FIXTURES}/memcard_roundtrip.exe" "${homebrew_exe}")
    file(COPY_FILE "${FIXTURES}/memcard_roundtrip.exe" "${invalid_serial_exe}")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${digest_dir}"
      --memcard-names serial --exe "${homebrew_exe}" --test-card-write slot1)
    set(exe_digest "sgi1-115696bfa2b40f832c731a520fe237039582ad768916dfaaa207737f285378cd")
    if(NOT EXISTS "${digest_dir}/${exe_digest}.srm")
      message(FATAL_ERROR "missing complete framed executable digest card path")
    endif()
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${digest_dir}"
      --memcard-names serial --exe "${invalid_serial_exe}" --test-card-write slot1)
    file(GLOB digest_card_files LIST_DIRECTORIES FALSE "${digest_dir}/*.srm" "${digest_dir}/*.mcr")
    set(expected_digest_card_files "${digest_dir}/${exe_digest}.srm")
    if(NOT digest_card_files STREQUAL expected_digest_card_files OR
       EXISTS "${digest_dir}/homebrew.srm" OR EXISTS "${digest_dir}/slus_123.4.srm")
      message(FATAL_ERROR "executable paths changed the automatic digest identity: ${digest_card_files}")
    endif()

    # Accepted trailing bytes participate in the same full-file digest frame.
    set(tail_exe "${OUT}/homebrew-tail.exe")
    file(COPY_FILE "${homebrew_exe}" "${tail_exe}")
    file(APPEND "${tail_exe}" "tail-change")
    expect_exit(0 "frame 1 sha256 ${digits}" --frames 1 --hash --save-dir "${digest_dir}"
      --memcard-names serial --exe "${tail_exe}" --test-card-write slot2)
    set(tail_digest "sgi1-1cbe12ac81973779678ada3e9839e44d792f84d8359c48c7b83ffd7ce898d314")
    if(NOT EXISTS "${digest_dir}/${tail_digest}.1.mcr" OR
       EXISTS "${digest_dir}/${tail_digest}.srm")
      message(FATAL_ERROR "accepted executable tail bytes did not change the full content identity")
    endif()

    # A forced atomic replacement failure returns status 1, preserves the old card, and cleans its temp.
    set(failed_save_dir "${OUT}/runner-cards-failed-save")
    file(MAKE_DIRECTORY "${failed_save_dir}")
    file(WRITE "${failed_save_dir}/schwaystation.srm" "durable-before-failure")
    file(SHA256 "${failed_save_dir}/schwaystation.srm" old_save)
    expect_exit(1 "cannot save card file" --frames 1 --save-dir "${failed_save_dir}"
      --test-card-write slot1 --test-save-failure rename)
    file(SHA256 "${failed_save_dir}/schwaystation.srm" new_save)
    file(GLOB temporary_files "${failed_save_dir}/*.schwaystation.tmp.*")
    if(NOT old_save STREQUAL new_save OR temporary_files)
      message(FATAL_ERROR "a failed atomic replacement damaged the old card or left a temporary file")
    endif()

    # A missing save directory is not created and cannot produce a successful dirty-card exit.
    set(no_directory "${OUT}/runner-cards-no-directory")
    file(REMOVE_RECURSE "${no_directory}")
    expect_exit(1 "cannot save card file" --frames 1 --save-dir "${no_directory}"
      --test-card-write slot1)
    if(EXISTS "${no_directory}")
      message(FATAL_ERROR "the runner created a save directory that the caller did not provide")
    endif()

    # Invalid naming options are refused as usage errors before any run.
    refuse(--serial SLUS_123.45)
    refuse(--save-dir "${serial_dir}" --memcard-names serial --serial ../escape)
    refuse(--save-dir "${serial_dir}" --memcard-names serial)
  elseif(CASE STREQUAL "audio_failures")
    set(RUN ${HOOKED})
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash-audio --test-audio-failure
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "1" OR NOT err MATCHES "schway_get_audio failed")
      message(FATAL_ERROR "audio drain failure: expected exit 1 and its error, got ${rc}\n${out}${err}")
    endif()
    refuse(--frames 1 --hash-audio --hash-audio)
    if(DEFINED FIXTURES)
      refuse(--probe "${FIXTURES}/spu_tone.exe" --hash-audio)
    endif()

    string(REPEAT "[0-9a-f]" 64 digits)
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash --hash-audio --hash-state --hash-vram
      RESULT_VARIABLE combined_rc OUTPUT_VARIABLE combined_out ERROR_VARIABLE combined_err)
    string(REGEX MATCH "frame 1 sha256 ${digits}" frame_line "${combined_out}")
    string(REGEX MATCH "audio sha256 ${digits}" audio_line "${combined_out}")
    string(REGEX MATCH "state sha256 ${digits}" state_line "${combined_out}")
    string(REGEX MATCH "vram sha256 ${digits}" vram_line "${combined_out}")
    string(FIND "${combined_out}" "${frame_line}" frame_position)
    string(FIND "${combined_out}" "${audio_line}" audio_position)
    string(FIND "${combined_out}" "${state_line}" state_position)
    string(FIND "${combined_out}" "${vram_line}" vram_position)
    if(NOT combined_rc STREQUAL "0" OR frame_line STREQUAL "" OR audio_line STREQUAL "" OR
       state_line STREQUAL "" OR vram_line STREQUAL "" OR audio_position LESS_EQUAL frame_position OR
       state_position LESS_EQUAL audio_position OR vram_position LESS_EQUAL state_position)
      message(FATAL_ERROR "combined hashes: expected four ordered digests and exit 0, got ${combined_rc}\n${combined_out}${combined_err}")
    endif()
  elseif(CASE STREQUAL "audio_hash")
    unit(audio_hash)
    set(silent_one_frame_hash 2b8443142803ae42226c9b3c4a1092587cb5edfa61308925ff5f55ff02bedc57)
    expect_exit(0 "^audio sha256 ${silent_one_frame_hash}\n$" --frames 1 --hash-audio)

    if(DEFINED FIXTURES)
      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/spu_tone.exe"
        --bench 620 --stop-on mailbox --hash-audio RESULT_VARIABLE partial_rc OUTPUT_VARIABLE partial_out
        ERROR_VARIABLE partial_err)
      string(REGEX MATCH "audio sha256 ([0-9a-f]+)" partial_line "${partial_out}")
      set(partial_hash "${CMAKE_MATCH_1}")
      string(REGEX MATCH "frames ([0-9]+)" partial_frames_line "${partial_out}")
      set(partial_frames "${CMAKE_MATCH_1}")
      if(NOT partial_rc STREQUAL "0" OR partial_line STREQUAL "" OR partial_frames STREQUAL "")
        message(FATAL_ERROR "partial tone stream: expected exit 0 and an audio hash, got ${partial_rc}\n${partial_out}${partial_err}")
      endif()

      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/spu_tone.exe"
        --frames "${partial_frames}" --hash-audio RESULT_VARIABLE tone_rc OUTPUT_VARIABLE tone_out
        ERROR_VARIABLE tone_err)
      string(REGEX MATCH "audio sha256 ([0-9a-f]+)" tone_line "${tone_out}")
      set(tone_hash "${CMAKE_MATCH_1}")
      set(tone_golden c07146eb20b62452e0dc86bac5bb26490cc130097e4a814ce24a28f3a34349f9)
      if(NOT tone_rc STREQUAL "0" OR tone_line STREQUAL "" OR NOT tone_hash STREQUAL tone_golden)
        message(FATAL_ERROR "tone stream: expected exit 0 and the pinned PCM hash, got ${tone_rc}\n${tone_out}${tone_err}")
      endif()
      if(NOT partial_hash STREQUAL tone_hash)
        message(FATAL_ERROR "mailbox stop changed the PCM prefix hash (${partial_hash} != ${tone_hash})")
      endif()

      execute_process(COMMAND ${EMULATOR} ${RUN} --frames "${partial_frames}" --hash-audio
        RESULT_VARIABLE silent_rc OUTPUT_VARIABLE silent_out ERROR_VARIABLE silent_err)
      string(REGEX MATCH "audio sha256 ([0-9a-f]+)" silent_line "${silent_out}")
      set(silent_hash "${CMAKE_MATCH_1}")
      if(NOT silent_rc STREQUAL "0" OR silent_line STREQUAL "")
        message(FATAL_ERROR "silent stream: expected exit 0 and an audio hash, got ${silent_rc}\n${silent_out}${silent_err}")
      endif()
      if(silent_hash STREQUAL tone_hash)
        message(FATAL_ERROR "tone and silent runs produced the same PCM hash (${tone_hash})")
      endif()
    endif()
  elseif(CASE STREQUAL "hash_state")
    # One well-formed line, the same twice, and a different one a frame later. CMake regexes have no
    # {64}, so the sixty-four digits are repeated.
    string(REPEAT "[0-9a-f]" 64 digits)
    foreach(frames 5 5 6)
      execute_process(COMMAND ${EMULATOR} ${RUN} --frames ${frames} --hash-state RESULT_VARIABLE rc
        OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "^state sha256 ${digits}\n$")
        message(FATAL_ERROR "--frames ${frames} --hash-state: expected exit 0 and one 64-digit line, "
          "got exit ${rc}\n${out}${err}")
      endif()
      list(APPEND states "${out}")
    endforeach()
    list(GET states 0 first)
    list(GET states 1 second)
    list(GET states 2 third)
    if(NOT first STREQUAL second OR first STREQUAL third)
      message(FATAL_ERROR "the state hash is not stable for the same run or not different for another:\n"
        "${first}${second}${third}")
    endif()
  elseif(CASE STREQUAL "continue")
    foreach(var FIXTURES BIOS OUT PYTHON3)
      if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        message(FATAL_ERROR "runner continuation case requires ${var}")
      endif()
    endforeach()
    file(REMOVE_RECURSE "${OUT}")
    set(card_dir_a "${OUT}/card-a")
    set(card_dir_b "${OUT}/card-b")
    file(MAKE_DIRECTORY "${card_dir_a}" "${card_dir_b}")

    function(run_ok label)
      execute_process(COMMAND ${EMULATOR} ${RUN} ${ARGN} RESULT_VARIABLE rc
        OUTPUT_VARIABLE out ERROR_VARIABLE out)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "${label}: expected exit 0, got ${rc}\n${out}")
      endif()
      set(last_output "${out}" PARENT_SCOPE)
    endfunction()
    function(run_fails label expected regex)
      execute_process(COMMAND ${EMULATOR} ${RUN} ${ARGN} RESULT_VARIABLE rc
        OUTPUT_VARIABLE out ERROR_VARIABLE out)
      if(NOT rc STREQUAL expected OR NOT out MATCHES "${regex}")
        message(FATAL_ERROR "${label}: expected exit ${expected} matching '${regex}', got exit ${rc}\n${out}")
      endif()
    endfunction()

    # Seed each save directory with the roundtrip guest so the continued content's card
    # paths exist, then copy the two card files to the continued content's basename.
    foreach(card_dir "${card_dir_a}" "${card_dir_b}")
      run_ok("seed ${card_dir}" --exe "${FIXTURES}/memcard_roundtrip.exe" --frames 120
        --stop-on mailbox --save-dir "${card_dir}")
      if(NOT last_output MATCHES "mailbox SWMB status=00")
        message(FATAL_ERROR "seed run in ${card_dir} did not report mailbox done:\n${last_output}")
      endif()
      foreach(suffix srm 1.mcr)
        set(seed_file "${card_dir}/memcard_roundtrip.${suffix}")
        if(NOT EXISTS "${seed_file}")
          message(FATAL_ERROR "seed run wrote no ${seed_file}")
        endif()
        file(SIZE "${seed_file}" seed_size)
        if(NOT seed_size EQUAL 131072)
          message(FATAL_ERROR "seed card ${seed_file} is ${seed_size} bytes, not 131072")
        endif()
        file(COPY_FILE "${seed_file}" "${card_dir}/gpu_motion.${suffix}")
        file(SIZE "${card_dir}/gpu_motion.${suffix}" copied_size)
        if(NOT copied_size EQUAL 131072)
          message(FATAL_ERROR "${card_dir}/gpu_motion.${suffix} is ${copied_size} bytes, not 131072")
        endif()
      endforeach()
    endforeach()

    # The uninterrupted baseline: the frame-120 and state hashes a continuation must reach.
    run_ok("card baseline" --exe "${FIXTURES}/gpu_motion.exe" --frames 120 --hash --hash-state
      --save-dir "${card_dir_a}")
    if(NOT last_output MATCHES "frame 120 sha256 ([0-9a-f]+)")
      message(FATAL_ERROR "card baseline printed no frame-120 hash:\n${last_output}")
    endif()
    set(baseline_frame "${CMAKE_MATCH_1}")
    if(NOT last_output MATCHES "state sha256 ([0-9a-f]+)")
      message(FATAL_ERROR "card baseline printed no state hash:\n${last_output}")
    endif()
    set(baseline_state "${CMAKE_MATCH_1}")

    set(state_a "${OUT}/STATE_A")
    set(state_b "${OUT}/STATE_B")
    run_ok("card segment A" --exe "${FIXTURES}/gpu_motion.exe" --frames 60
      --state-at-frame "60:${state_a}" --hash --save-dir "${card_dir_a}")
    if(NOT EXISTS "${state_a}")
      message(FATAL_ERROR "the initial segment wrote no ${state_a}")
    endif()
    run_ok("card segment B" --exe "${FIXTURES}/gpu_motion.exe" --frames 60
      --state-at-frame "60:${state_b}" --hash --save-dir "${card_dir_b}")
    if(NOT EXISTS "${state_b}")
      message(FATAL_ERROR "the initial segment wrote no ${state_b}")
    endif()

    # The state-frame bound is checked after the --exe 600-frame default, so a run with
    # no --frames still accepts frame 60 and writes one state.
    set(state_default "${OUT}/STATE_DEFAULT")
    run_ok("default-frame control" --exe "${FIXTURES}/gpu_motion.exe"
      --state-at-frame "60:${state_default}" --save-dir "${card_dir_a}")
    if(NOT EXISTS "${state_default}")
      message(FATAL_ERROR "the default-frame control wrote no ${state_default}")
    endif()

    run_ok("card continuation" --exe "${FIXTURES}/gpu_motion.exe" --frames 120
      --load-state "${state_a}" --hash --hash-state --save-dir "${card_dir_a}")
    if(NOT last_output MATCHES "frame 120 sha256 ([0-9a-f]+)")
      message(FATAL_ERROR "the card continuation printed no frame-120 hash:\n${last_output}")
    endif()
    set(continued_frame "${CMAKE_MATCH_1}")
    if(NOT continued_frame STREQUAL baseline_frame)
      message(FATAL_ERROR "the card continuation did not reach the baseline frame-120 hash (expected ${baseline_frame}, got ${continued_frame}):\n${last_output}")
    endif()
    if(NOT last_output MATCHES "state sha256 ([0-9a-f]+)")
      message(FATAL_ERROR "the card continuation printed no state hash:\n${last_output}")
    endif()
    set(continued_state "${CMAKE_MATCH_1}")
    if(NOT continued_state STREQUAL baseline_state)
      message(FATAL_ERROR "the card continuation did not reach the baseline state hash (expected ${baseline_state}, got ${continued_state}):\n${last_output}")
    endif()

    file(SHA256 "${state_a}" state_a_digest)
    file(SHA256 "${state_b}" state_b_digest)
    if(NOT state_a_digest STREQUAL state_b_digest)
      message(FATAL_ERROR "the two card directories wrote different states (${state_a_digest} vs ${state_b_digest})")
    endif()
    foreach(suffix srm 1.mcr)
      if(NOT EXISTS "${card_dir_a}/gpu_motion.${suffix}")
        message(FATAL_ERROR "the continuation left no ${card_dir_a}/gpu_motion.${suffix}")
      endif()
      file(SIZE "${card_dir_a}/gpu_motion.${suffix}" final_size)
      if(NOT final_size EQUAL 131072)
        message(FATAL_ERROR "${card_dir_a}/gpu_motion.${suffix} is ${final_size} bytes after the continuation")
      endif()
    endforeach()

    # Negative controls, each isolating the rule it names.
    set(truncated "${OUT}/STATE_TRUNCATED")
    execute_process(COMMAND "${PYTHON3}" -c
      "import sys; d=open(sys.argv[1],'rb').read(); open(sys.argv[2],'wb').write(d[:-1])"
      "${state_a}" "${truncated}" RESULT_VARIABLE truncate_rc)
    if(NOT truncate_rc STREQUAL "0")
      message(FATAL_ERROR "could not build the truncated state (${truncate_rc})")
    endif()
    run_fails("truncated state" 5 "state" --exe "${FIXTURES}/gpu_motion.exe" --frames 120
      --load-state "${truncated}" --save-dir "${card_dir_a}")
    run_fails("missing state" 1 "state" --exe "${FIXTURES}/gpu_motion.exe" --frames 120
      --load-state "${OUT}/STATE_MISSING" --save-dir "${card_dir_a}")
    run_fails("saved frame equal to the cap" 2 "usage" --exe "${FIXTURES}/gpu_motion.exe"
      --frames 60 --load-state "${state_a}" --save-dir "${card_dir_a}")
    run_fails("both state options" 2 "usage" --exe "${FIXTURES}/gpu_motion.exe" --frames 120
      --state-at-frame "60:${OUT}/STATE_BOTH" --load-state "${state_a}" --save-dir "${card_dir_a}")
    run_fails("load without save directory" 2 "usage" --exe "${FIXTURES}/gpu_motion.exe"
      --frames 120 --load-state "${state_a}")
    run_fails("write without save directory" 2 "usage" --exe "${FIXTURES}/gpu_motion.exe"
      --frames 60 --state-at-frame "60:${OUT}/STATE_NODIR")
    run_fails("state frame above the cap" 2 "usage" --exe "${FIXTURES}/gpu_motion.exe"
      --frames 60 --state-at-frame "61:${OUT}/STATE_ABOVE" --save-dir "${card_dir_a}")
    run_fails("load with bench" 2 "usage" --exe "${FIXTURES}/gpu_motion.exe"
      --load-state "${state_a}" --bench 120 --save-dir "${card_dir_a}")
    run_fails("load without explicit frames" 2 "usage" --exe "${FIXTURES}/gpu_motion.exe"
      --load-state "${state_a}" --save-dir "${card_dir_a}")
    set(oversize "${OUT}/STATE_OVERSIZE")
    execute_process(COMMAND "${PYTHON3}" -c
      "import sys; open(sys.argv[1],'wb').write(b'\\0' * 4194305)"
      "${oversize}" RESULT_VARIABLE oversize_rc)
    if(NOT oversize_rc STREQUAL "0")
      message(FATAL_ERROR "could not build the oversize state (${oversize_rc})")
    endif()
    run_fails("oversize state" 5 "state" --exe "${FIXTURES}/gpu_motion.exe" --frames 120
      --load-state "${oversize}" --save-dir "${card_dir_a}")
    run_fails("unwritable state" 1 "state" --exe "${FIXTURES}/gpu_motion.exe" --frames 60
      --state-at-frame "60:${OUT}/missing-dir/STATE" --save-dir "${OUT}/missing-dir")

    # A run that ends before the state frame writes nothing and is not an error.
    run_ok("completion frame" --exe "${FIXTURES}/memcard_roundtrip.exe" --frames 600
      --stop-on mailbox --hash --save-dir "${card_dir_a}")
    if(NOT last_output MATCHES "frame ([0-9]+) sha256")
      message(FATAL_ERROR "the completion-frame run printed no frame line:\n${last_output}")
    endif()
    math(EXPR state_after "${CMAKE_MATCH_1} + 1")
    set(early_state "${OUT}/STATE_EARLY")
    run_ok("early stop" --exe "${FIXTURES}/memcard_roundtrip.exe" --frames 600
      --stop-on mailbox --state-at-frame "${state_after}:${early_state}" --save-dir "${card_dir_a}")
    if(EXISTS "${early_state}")
      message(FATAL_ERROR "a run that ended before frame ${state_after} wrote ${early_state}")
    endif()

    # The Playstead-shaped disc path: --hash only, because --hash-state is refused with --disc.
    set(disc_dir "${OUT}/disc")
    file(MAKE_DIRECTORY "${disc_dir}")
    run_ok("disc baseline" --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.cue" --frames 120
      --hash --save-dir "${disc_dir}")
    if(NOT last_output MATCHES "frame 120 sha256 ([0-9a-f]+)")
      message(FATAL_ERROR "the disc baseline printed no frame-120 hash:\n${last_output}")
    endif()
    set(disc_baseline_frame "${CMAKE_MATCH_1}")
    set(state_disc "${OUT}/STATE_DISC")
    run_ok("disc segment" --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.cue" --frames 60
      --state-at-frame "60:${state_disc}" --save-dir "${disc_dir}")
    if(NOT EXISTS "${state_disc}")
      message(FATAL_ERROR "the disc segment wrote no ${state_disc}")
    endif()
    run_ok("disc continuation" --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.cue" --frames 120
      --load-state "${state_disc}" --hash --save-dir "${disc_dir}")
    if(NOT last_output MATCHES "frame 120 sha256 ([0-9a-f]+)")
      message(FATAL_ERROR "the disc continuation printed no frame-120 hash:\n${last_output}")
    endif()
    set(disc_continued_frame "${CMAKE_MATCH_1}")
    if(NOT disc_continued_frame STREQUAL disc_baseline_frame)
      message(FATAL_ERROR "the disc continuation did not reach the baseline frame-120 hash (expected ${disc_baseline_frame}, got ${disc_continued_frame}):\n${last_output}")
    endif()
  elseif(CASE STREQUAL "inputs_script")
    file(WRITE "${OUT}/runner-empty.inputs" "")
    file(WRITE "${OUT}/runner-button.inputs" "2 p1=dualshock:X:128,128,128,128 p2=.\n")
    string(REPEAT "[0-9a-f]" 64 digits)
    function(run_movie frames movie result_name)
      set(movie_arg)
      if(NOT movie STREQUAL "none")
        set(movie_arg --inputs "${movie}")
      endif()
      execute_process(COMMAND ${EMULATOR} ${RUN} --frames ${frames} --hash --hash-state
        ${movie_arg} ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "frame ${frames} sha256 ${digits}" OR
         NOT out MATCHES "state sha256 ${digits}")
        message(FATAL_ERROR "--frames ${frames} input '${movie}': expected exit 0 and frame/state hashes, "
          "got exit ${rc}\\n${out}${err}")
      endif()
      string(REGEX MATCH "frame ${frames} sha256 ([0-9a-f]+)" frame_line "${out}")
      set(frame_hash "${CMAKE_MATCH_1}")
      string(REGEX MATCH "state sha256 ([0-9a-f]+)" state_line "${out}")
      set(state_hash "${CMAKE_MATCH_1}")
      set(${result_name}_frame "${frame_hash}" PARENT_SCOPE)
      set(${result_name}_state "${state_hash}" PARENT_SCOPE)
      set(${result_name}_output "${out}" PARENT_SCOPE)
    endfunction()
    run_movie(1 none no_movie_before)
    run_movie(1 "${OUT}/runner-button.inputs" event_before)
    run_movie(2 none no_movie_after)
    run_movie(2 "${OUT}/runner-empty.inputs" empty_movie)
    run_movie(2 "${OUT}/runner-button.inputs" event_after)
    run_movie(2 "${OUT}/runner-button.inputs" event_repeat)
    run_movie(2 "${OUT}/runner-empty.inputs" multitap_empty --multitap-port1 enabled)
    run_movie(2 "${OUT}/runner-button.inputs" multitap_button --multitap-port1 enabled)
    if(NOT no_movie_before_frame STREQUAL event_before_frame OR
       NOT no_movie_before_state STREQUAL event_before_state)
      message(FATAL_ERROR "an input scheduled for frame 2 changed the frame-1 state")
    endif()
    if(NOT no_movie_after_frame STREQUAL empty_movie_frame OR
       NOT no_movie_after_state STREQUAL empty_movie_state)
      message(FATAL_ERROR "an empty input movie changed the no-input run")
    endif()
    if(NOT no_movie_after_frame STREQUAL event_after_frame)
      message(FATAL_ERROR "input changed the content-free frame hash")
    endif()
    if(no_movie_after_state STREQUAL event_after_state)
      message(FATAL_ERROR "the event-frame input did not change the saved latched state")
    endif()
    if(multitap_empty_state STREQUAL multitap_button_state)
      message(FATAL_ERROR "legacy p1 movie input did not change socket A state with port 1 multitap")
    endif()
    if(NOT event_after_output STREQUAL event_repeat_output)
      message(FATAL_ERROR "replaying the same input movie changed its hashes")
    endif()
  elseif(CASE STREQUAL "import_pjm")
    if(NOT DEFINED FIXTURES OR NOT DEFINED INPUTS OR NOT DEFINED OUT OR
       NOT DEFINED PYTHON3 OR NOT DEFINED RUN OR NOT DEFINED EMULATOR)
      message(FATAL_ERROR "runner import pjm case requires RUN, EMULATOR, FIXTURES, INPUTS, OUT and PYTHON3")
    endif()
    if(NOT EXISTS "${FIXTURES}/playable.exe" OR NOT EXISTS "${INPUTS}")
      message(FATAL_ERROR "runner import pjm case needs the built playable fixture")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    # Every generated file is written here; the imported schedule must reach the same frame,
    # audio and state digests as the native --inputs run, then record and replay unchanged.
    set(import_job [=[
import pathlib, struct, subprocess, sys

runner = sys.argv[1]
emulator = [part for part in sys.argv[2].split(";") if part]
out = pathlib.Path(sys.argv[3])
exe = sys.argv[4]
inputs = sys.argv[5]
out.mkdir(parents=True, exist_ok=True)

GLYPHS = {"U": 1 << 4, "D": 1 << 6, "L": 1 << 7, "R": 1 << 5, "S": 1 << 3, "s": 1 << 0,
          "T": 1 << 12, "O": 1 << 13, "X": 1 << 14, "Q": 1 << 15, "1": 1 << 10,
          "2": 1 << 11, "3": 1 << 8, "4": 1 << 9, "<": 1 << 1, ">": 1 << 2}


def run(args, expect=0):
    command = emulator + [runner] + [str(argument) for argument in args]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != expect:
        raise SystemExit(" ".join(command) + ": expected exit %d, got %d\n%s%s" %
                         (expect, result.returncode, result.stdout, result.stderr))
    return result


def digests(output):
    found = {}
    for line in output.splitlines():
        fields = line.split()
        if len(fields) >= 3 and fields[0] in ("frame", "audio", "state") and "sha256" in fields:
            found[fields[0]] = fields[-1]
    if set(found) != {"frame", "audio", "state"}:
        raise SystemExit("missing a frame, audio or state digest in:\n" + output)
    return found


def playable_masks(path):
    records = {}
    for raw in pathlib.Path(path).read_text().splitlines():
        line = raw.split("#")[0].strip()
        if not line:
            continue
        fields = line.split()
        port = fields[1]
        if not port.startswith("p1="):
            raise SystemExit("the reference script is not p1-first: " + line)
        _, buttons, _ = port[3:].split(":")
        mask = 0
        if buttons != ".":
            for glyph in buttons:
                mask |= GLYPHS[glyph]
        records[int(fields[0])] = mask
    return records


def pjm_bytes(total, port1, port2, records):
    header = bytearray(0x34)
    header[0:4] = b"PJM "
    struct.pack_into("<I", header, 4, 2)
    struct.pack_into("<H", header, 0x0C, 0)
    header[0x0E] = port1
    header[0x0F] = port2
    struct.pack_into("<I", header, 0x10, total)
    struct.pack_into("<I", header, 0x2C, 0x38)
    struct.pack_into("<I", header, 0x30, 4)
    body = bytearray(header) + b"test"
    for mask1, axes1, mask2, axes2, control in records:
        for port_type, mask, axes in ((port1, mask1, axes1), (port2, mask2, axes2)):
            if port_type == 8:
                continue
            body += struct.pack("<H", mask)
            if port_type == 7:
                body += bytes(axes)
        body += bytes([control])
    return bytes(body)


masks = playable_masks(inputs)
ordered = sorted(masks)
records = []
snapshot = 0
for index in range(1501):
    for frame in ordered:
        if frame <= index + 1:
            snapshot = masks[frame]
    records.append((snapshot, (), 0, (), 0))
pjm = out / "playable.pjm"
pjm.write_bytes(pjm_bytes(1501, 4, 8, records))


def hashed(args):
    return digests(run(args).stdout)


native = hashed(["--exe", exe, "--frames", 1501, "--inputs", inputs,
                 "--hash", "--hash-audio", "--hash-state"])
imported = hashed(["--exe", exe, "--frames", 1501, "--import-pjm", pjm,
                   "--hash", "--hash-audio", "--hash-state"])
if native != imported:
    raise SystemExit("the imported schedule diverged from the native script:\n%s\n%s" %
                     (native, imported))

movie = out / "playable.movie"
recorded = hashed(["--exe", exe, "--frames", 1501, "--import-pjm", pjm, "--record-movie", movie,
                   "--hash", "--hash-audio", "--hash-state"])
if recorded != native:
    raise SystemExit("the recorded import diverged: %s vs %s" % (recorded, native))
first_line = movie.read_text().splitlines()[0]
if first_line != "schway-movie 1":
    raise SystemExit("the import recording is not schway-movie 1: " + first_line)
replayed = hashed(["--exe", exe, "--replay-movie", movie,
                   "--hash", "--hash-audio", "--hash-state"])
if replayed != native:
    raise SystemExit("the replay of the import diverged: %s vs %s" % (replayed, native))

run(["--exe", exe, "--frames", 1, "--import-pjm", pjm, "--inputs", inputs], expect=2)
run(["--exe", exe, "--import-pjm", pjm, "--replay-movie", movie], expect=2)


def state_hash(args):
    output = run(args).stdout
    for line in output.splitlines():
        fields = line.split()
        if fields[:1] == ["state"] and "sha256" in fields:
            return fields[-1]
    raise SystemExit("missing a state digest in:\n" + output)


# An analog movie's lx,ly,rx,ry values must land in the struct's RX,RY,LX,LY order, proven against
# the equivalent native dualshock script at every frame, not only at the end.
analog_axes = [(0, 255, 128, 64), (128, 128, 128, 128), (255, 0, 1, 254)]
analog_records = [(0x0000, axes, 0x0000, (), 0) for axes in analog_axes]
analog_pjm = out / "analog.pjm"
analog_pjm.write_bytes(pjm_bytes(3, 7, 8, analog_records))
analog_script = out / "analog.inputs"
analog_script.write_text("".join(
    "%d p1=dualshock:.:%d,%d,%d,%d p2=.\n" % ((index + 1,) + axes)
    for index, axes in enumerate(analog_axes)))
for frames in (1, 2, 3):
    native_state = state_hash(["--exe", exe, "--frames", frames, "--inputs", analog_script,
                               "--hash-state"])
    imported_state = state_hash(["--exe", exe, "--frames", frames, "--import-pjm", analog_pjm,
                                 "--hash-state"])
    if native_state != imported_state:
        raise SystemExit("analog axes diverged at frame %d: %s vs %s" %
                         (frames, native_state, imported_state))

# A three-record neutral, Cross, neutral movie is the native frame 1, 2, 3 script: the first button
# edge must arrive at the same frame, not one before or after.
edge_records = [(0x0000, (), 0x0000, (), 0), (0x4000, (), 0x0000, (), 0),
                (0x0000, (), 0x0000, (), 0)]
edge_pjm = out / "edge.pjm"
edge_pjm.write_bytes(pjm_bytes(3, 4, 8, edge_records))
edge_script = out / "edge.inputs"
edge_script.write_text("1 p1=digital:.:128,128,128,128 p2=.\n"
                       "2 p1=digital:X:128,128,128,128 p2=.\n"
                       "3 p1=digital:.:128,128,128,128 p2=.\n")
for frames in (1, 2):
    native_state = state_hash(["--exe", exe, "--frames", frames, "--inputs", edge_script,
                               "--hash-state"])
    imported_state = state_hash(["--exe", exe, "--frames", frames, "--import-pjm", edge_pjm,
                                 "--hash-state"])
    if native_state != imported_state:
        raise SystemExit("the first button edge diverged at frame %d: %s vs %s" %
                         (frames, native_state, imported_state))

# Moving Cross from source record 1 to record 2 (our frame 3) must change the frame-2 state, so a
# mapping that applies record i at frame i or i+2 cannot pass.
shifted_records = [(0x0000, (), 0x0000, (), 0), (0x0000, (), 0x0000, (), 0),
                   (0x4000, (), 0x0000, (), 0)]
shifted_pjm = out / "shifted.pjm"
shifted_pjm.write_bytes(pjm_bytes(3, 4, 8, shifted_records))
native_frame2 = state_hash(["--exe", exe, "--frames", 2, "--inputs", edge_script, "--hash-state"])
shifted_frame2 = state_hash(["--exe", exe, "--frames", 2, "--import-pjm", shifted_pjm,
                             "--hash-state"])
if shifted_frame2 == native_frame2:
    raise SystemExit("a two-frame record shift still matched the frame-2 state")

# A file whose record area is short of its frame count refuses before frame one: exit 9, no frame
# line, and a message naming the truncated record.
truncated_pjm = out / "truncated.pjm"
truncated_pjm.write_bytes(pjm_bytes(3, 4, 8, edge_records)[:-1])
truncated = run(["--exe", exe, "--frames", 1, "--import-pjm", truncated_pjm, "--hash"], expect=9)
if any(line.startswith("frame ") for line in truncated.stdout.splitlines()):
    raise SystemExit("a truncated movie printed a frame line:\n" + truncated.stdout)
if "truncat" not in truncated.stderr.lower():
    raise SystemExit("a truncated movie did not name the record:\n" + truncated.stderr)
]=])
    execute_process(COMMAND "${PYTHON3}" -c "${import_job}"
        "${RUN}" "${EMULATOR}" "${OUT}" "${FIXTURES}/playable.exe" "${INPUTS}"
      RESULT_VARIABLE import_rc OUTPUT_VARIABLE import_out ERROR_VARIABLE import_err)
    if(NOT import_rc STREQUAL "0")
      message(FATAL_ERROR "runner import pjm case failed (${import_rc}):\n${import_out}${import_err}")
    endif()
  elseif(CASE STREQUAL "import_bk2")
    if(NOT DEFINED FIXTURES OR NOT DEFINED INPUTS OR NOT DEFINED OUT OR
       NOT DEFINED PYTHON3 OR NOT DEFINED RUN OR NOT DEFINED EMULATOR)
      message(FATAL_ERROR "runner import bk2 case requires RUN, EMULATOR, FIXTURES, INPUTS, OUT and PYTHON3")
    endif()
    if(NOT EXISTS "${FIXTURES}/playable.exe" OR NOT EXISTS "${INPUTS}")
      message(FATAL_ERROR "runner import bk2 case needs the built playable fixture")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    # A stored BizState/-prefixed BK2 is the tracer slice: the older BizHawk standard names drive
    # the same 1501-frame schedule as the native --inputs run, then record and replay identically.
    set(import_job [=[
import pathlib, struct, subprocess, sys, zipfile

runner = sys.argv[1]
emulator = [part for part in sys.argv[2].split(";") if part]
out = pathlib.Path(sys.argv[3])
exe = sys.argv[4]
inputs = sys.argv[5]
out.mkdir(parents=True, exist_ok=True)

GLYPHS = {"U": 1 << 4, "D": 1 << 6, "L": 1 << 7, "R": 1 << 5, "S": 1 << 3, "s": 1 << 0,
          "T": 1 << 12, "O": 1 << 13, "X": 1 << 14, "Q": 1 << 15, "1": 1 << 10,
          "2": 1 << 11, "3": 1 << 8, "4": 1 << 9, "<": 1 << 1, ">": 1 << 2}

OLD_NAMES = ["Up", "Down", "Left", "Right", "Select", "Start", "Square", "Triangle",
             "Circle", "Cross", "L1", "R1", "L2", "R2"]
NAME_BITS = {"Up": 1 << 4, "Down": 1 << 6, "Left": 1 << 7, "Right": 1 << 5,
             "Select": 1 << 0, "Start": 1 << 3, "Square": 1 << 15, "Triangle": 1 << 12,
             "Circle": 1 << 13, "Cross": 1 << 14, "L1": 1 << 10, "R1": 1 << 11,
             "L2": 1 << 8, "R2": 1 << 9}

CURRENT_BUTTONS = ["D-Pad Up", "D-Pad Down", "D-Pad Left", "D-Pad Right", "Start", "Select",
                   "□", "△", "○", "X", "L1", "R1", "L2", "R2",
                   "Left Stick, Button", "Right Stick, Button", "L3", "R3"]
CURRENT_AXES = ["Left Stick Left / Right", "Left Stick Up / Down",
                "Right Stick Left / Right", "Right Stick Up / Down"]
CURRENT_BITS = {"D-Pad Up": 1 << 4, "D-Pad Down": 1 << 6, "D-Pad Left": 1 << 7,
                "D-Pad Right": 1 << 5, "Start": 1 << 3, "Select": 1 << 0,
                "□": 1 << 15, "△": 1 << 12, "○": 1 << 13, "X": 1 << 14,
                "L1": 1 << 10, "R1": 1 << 11, "L2": 1 << 8, "R2": 1 << 9,
                "Left Stick, Button": 1 << 1, "Right Stick, Button": 1 << 2,
                "L3": 1 << 1, "R3": 1 << 2}
GLYPH_ORDER = [(1 << 4, "U"), (1 << 6, "D"), (1 << 7, "L"), (1 << 5, "R"), (1 << 3, "S"),
               (1 << 0, "s"), (1 << 12, "T"), (1 << 13, "O"), (1 << 14, "X"),
               (1 << 15, "Q"), (1 << 10, "1"), (1 << 11, "2"), (1 << 8, "3"),
               (1 << 9, "4"), (1 << 1, "<"), (1 << 2, ">")]


def run(args, expect=0):
    command = emulator + [runner] + [str(argument) for argument in args]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != expect:
        raise SystemExit(" ".join(command) + ": expected exit %d, got %d\n%s%s" %
                         (expect, result.returncode, result.stdout, result.stderr))
    return result


def digests(output):
    found = {}
    for line in output.splitlines():
        fields = line.split()
        if len(fields) >= 3 and fields[0] in ("frame", "audio", "state") and "sha256" in fields:
            found[fields[0]] = fields[-1]
    if set(found) != {"frame", "audio", "state"}:
        raise SystemExit("missing a frame, audio or state digest in:\n" + output)
    return found


def printed_frame(result):
    return any(line.startswith("frame ") for line in result.stdout.splitlines())


def playable_masks(path):
    records = {}
    for raw in pathlib.Path(path).read_text().splitlines():
        line = raw.split("#")[0].strip()
        if not line:
            continue
        fields = line.split()
        port = fields[1]
        if not port.startswith("p1="):
            raise SystemExit("the reference script is not p1-first: " + line)
        _, buttons, _ = port[3:].split(":")
        mask = 0
        if buttons != ".":
            for glyph in buttons:
                mask |= GLYPHS[glyph]
        records[int(fields[0])] = mask
    return records


def header_text(starts="false"):
    return ("MovieVersion 1\nemuVersion 2.9.1\nPlatform PSX\nGameName playable\n"
            "StartsFromSavestate %s\n" % starts)


def logkey(names):
    return "LogKey:#Reset|Open|#" + "|".join(names) + "|#|\n"


def input_log(masks, names):
    lines = ["[Input]\n", logkey(names)]
    for mask in masks:
        p1 = "".join("X" if mask & NAME_BITS[name] else "." for name in names)
        lines.append("|..|" + p1 + "|\n")
    lines.append("[/Input]\n")
    return "".join(lines)


def write_bk2(path, header, log, extra=(), omit_log=False, include_header=True,
              method=zipfile.ZIP_STORED):
    with zipfile.ZipFile(path, "w", compression=method) as archive:
        if include_header:
            archive.writestr("BizState/Header.txt", header)
        if not omit_log:
            archive.writestr("BizState/Input Log.txt", log)
        for name, data in extra:
            archive.writestr(name, data)


masks = playable_masks(inputs)
ordered = sorted(masks)
schedule = []
snapshot = 0
for index in range(1501):
    for frame in ordered:
        if frame <= index + 1:
            snapshot = masks[frame]
    schedule.append(snapshot)

bk2 = out / "playable.bk2"
write_bk2(bk2, header_text(), input_log(schedule, OLD_NAMES))


def hashed(args):
    return digests(run(args).stdout)


native = hashed(["--exe", exe, "--frames", 1501, "--inputs", inputs,
                 "--hash", "--hash-audio", "--hash-state"])
imported = hashed(["--exe", exe, "--frames", 1501, "--import-bk2", bk2,
                   "--hash", "--hash-audio", "--hash-state"])
if native != imported:
    raise SystemExit("the imported BK2 diverged from the native script:\n%s\n%s" %
                     (native, imported))

movie = out / "playable.movie"
recorded = hashed(["--exe", exe, "--frames", 1501, "--import-bk2", bk2,
                   "--record-movie", movie, "--hash", "--hash-audio", "--hash-state"])
if recorded != native:
    raise SystemExit("the recorded BK2 import diverged: %s vs %s" % (recorded, native))
if movie.read_text().splitlines()[0] != "schway-movie 1":
    raise SystemExit("the BK2 import recording is not schway-movie 1")
replayed = hashed(["--exe", exe, "--replay-movie", movie,
                   "--hash", "--hash-audio", "--hash-state"])
if replayed != native:
    raise SystemExit("the replay of the BK2 import diverged: %s vs %s" % (replayed, native))

run(["--exe", exe, "--frames", 1, "--import-bk2", bk2, "--inputs", inputs], expect=2)
run(["--exe", exe, "--frames", 1, "--import-bk2", bk2,
     "--import-pjm", out / "playable.pjm"], expect=2)
run(["--exe", exe, "--import-bk2", bk2, "--replay-movie", movie], expect=2)


def refused(name, path, fragment):
    result = run(["--exe", exe, "--frames", 1, "--import-bk2", path, "--hash"], expect=9)
    if printed_frame(result):
        raise SystemExit("%s refused after a frame:\n%s" % (name, result.stdout))
    # Match the refusal message only: the generated fixture path is part of stderr, and several
    # fixtures are named after their expected token.
    message = result.stderr.replace(str(path), "")
    if fragment.lower() not in message.lower():
        raise SystemExit("%s refusal did not name '%s':\n%s" %
                         (name, fragment, result.stderr))


missing_log = out / "missing-log.bk2"
write_bk2(missing_log, header_text(), "", omit_log=True)
refused("missing-input-log", missing_log, "input log")

unknown = out / "unknown-name.bk2"
write_bk2(unknown, header_text(), input_log(schedule[:1], OLD_NAMES).replace("Cross", "Bogus"))
refused("unknown-token", unknown, "Bogus")

savestate = out / "savestate.bk2"
write_bk2(savestate, header_text(), input_log(schedule[:1], OLD_NAMES),
          extra=(("BizState/Core.bin.zst", b"state"),))
refused("savestate-entry", savestate, "savestate")

# DEFLATE entries and BizState/ paths import to the same schedule as the stored archive.
deflate = out / "playable-deflate.bk2"
write_bk2(deflate, header_text(), input_log(schedule, OLD_NAMES),
          method=zipfile.ZIP_DEFLATED)
deflate_hashes = hashed(["--exe", exe, "--frames", 1501, "--import-bk2", deflate,
                         "--hash", "--hash-audio", "--hash-state"])
if deflate_hashes != native:
    raise SystemExit("the DEFLATE BK2 diverged: %s vs %s" % (deflate_hashes, native))


def current_logkey():
    names = ["P1 " + name for name in CURRENT_BUTTONS]
    axes = ["P1 " + name for name in CURRENT_AXES]
    return ("LogKey:#Reset|Power|Open Tray|Close Tray|Disk Index|#"
            + "|".join(names + axes) + "|#|\n")


def current_input_log(records):
    lines = ["[Input]\n", current_logkey()]
    for mask, axes in records:
        buttons = "".join("X" if mask & CURRENT_BITS[name] else "." for name in CURRENT_BUTTONS)
        axis_text = ",".join(str(value) for value in axes) + ","
        lines.append("|....0,|" + buttons + axis_text + "||\n")
    lines.append("[/Input]\n")
    return "".join(lines)


def glyphs(mask):
    return "".join(glyph for bit, glyph in GLYPH_ORDER if mask & bit) or "."


def current_script(records):
    lines = []
    previous = None
    for index, (mask, axes) in enumerate(records):
        snapshot = (mask, tuple(axes))
        if previous == snapshot:
            continue
        previous = snapshot
        lines.append("%d p1=dualshock:%s:%d,%d,%d,%d p2=.\n" %
                     (index + 1, glyphs(mask), axes[0], axes[1], axes[2], axes[3]))
    return "".join(lines)


def axis_values(frame):
    if frame >= 1000:
        return (255, 0, 1, 254)
    if frame >= 520:
        return (100, 150, 200, 50)
    return (128, 128, 128, 128)


current_records = [(schedule[index], axis_values(index + 1)) for index in range(1501)]
current_bk2 = out / "current.bk2"
write_bk2(current_bk2, header_text(), current_input_log(current_records),
          method=zipfile.ZIP_DEFLATED)
current_native = out / "current.inputs"
current_native.write_text(current_script(current_records))
current_imported = hashed(["--exe", exe, "--frames", 1501, "--import-bk2", current_bk2,
                           "--hash", "--hash-audio", "--hash-state"])
current_reference = hashed(["--exe", exe, "--frames", 1501, "--inputs", current_native,
                            "--hash", "--hash-audio", "--hash-state"])
if current_imported != current_reference:
    raise SystemExit("the current-name dualshock BK2 diverged: %s vs %s" %
                     (current_imported, current_reference))


def state_hash(args):
    output = run(args).stdout
    for line in output.splitlines():
        fields = line.split()
        if fields[:1] == ["state"] and "sha256" in fields:
            return fields[-1]
    raise SystemExit("missing a state digest in:\n" + output)


# A three-record neutral, Cross, neutral movie must match the native script at frames 1 and 2,
# and a one-record shift must change the frame-2 state.
edge_bk2 = out / "edge.bk2"
write_bk2(edge_bk2, header_text(), input_log([0, 0x4000, 0], OLD_NAMES))
edge_script = out / "edge.inputs"
edge_script.write_text("1 p1=digital:.:128,128,128,128 p2=.\n"
                       "2 p1=digital:X:128,128,128,128 p2=.\n")
for frames in (1, 2):
    native_state = state_hash(["--exe", exe, "--frames", frames, "--inputs", edge_script,
                               "--hash-state"])
    imported_state = state_hash(["--exe", exe, "--frames", frames, "--import-bk2", edge_bk2,
                                 "--hash-state"])
    if native_state != imported_state:
        raise SystemExit("the BK2 first-edge state diverged at frame %d: %s vs %s" %
                         (frames, native_state, imported_state))
shifted_bk2 = out / "shifted.bk2"
write_bk2(shifted_bk2, header_text(), input_log([0, 0, 0x4000], OLD_NAMES))
native_frame2 = state_hash(["--exe", exe, "--frames", 2, "--inputs", edge_script, "--hash-state"])
shifted_frame2 = state_hash(["--exe", exe, "--frames", 2, "--import-bk2", shifted_bk2,
                             "--hash-state"])
if shifted_frame2 == native_frame2:
    raise SystemExit("a one-record BK2 shift still matched the frame-2 state")

# Named refusals for hostile or unsupported zip metadata. Each patch edits one central-directory
# field of an otherwise valid archive.
small = out / "small.bk2"
write_bk2(small, header_text(), input_log([0], OLD_NAMES))


def zip_layout(data):
    eocd = data.rfind(b"PK\x05\x06")
    if eocd < 0:
        raise SystemExit("generated BK2 has no end of central directory")
    count = struct.unpack_from("<H", data, eocd + 10)[0]
    at = struct.unpack_from("<I", data, eocd + 16)[0]
    entries = {}
    for _ in range(count):
        name_len = struct.unpack_from("<H", data, at + 28)[0]
        extra_len = struct.unpack_from("<H", data, at + 30)[0]
        comment_len = struct.unpack_from("<H", data, at + 32)[0]
        name = data[at + 46:at + 46 + name_len].decode("utf-8")
        entries[name] = at
        at += 46 + name_len + extra_len + comment_len
    return eocd, entries


def patched(source, target, mutate):
    data = bytearray(pathlib.Path(source).read_bytes())
    eocd, entries = zip_layout(data)
    mutate(data, eocd, entries)
    pathlib.Path(target).write_bytes(data)


def zip64(data, eocd, entries):
    struct.pack_into("<H", data, eocd + 10, 0xFFFF)


def encrypted(data, eocd, entries):
    at = entries["BizState/Input Log.txt"]
    struct.pack_into("<H", data, at + 8, struct.unpack_from("<H", data, at + 8)[0] | 1)


def method12(data, eocd, entries):
    struct.pack_into("<H", data, entries["BizState/Input Log.txt"] + 10, 12)


def oversized_log(data, eocd, entries):
    struct.pack_into("<I", data, entries["BizState/Input Log.txt"] + 24, 0x05000000)


def oversized_header(data, eocd, entries):
    struct.pack_into("<I", data, entries["BizState/Header.txt"] + 24, 0x00020000)


for name, mutation, fragment in (("zip64", zip64, "ZIP64"),
                                 ("encrypted", encrypted, "encrypt"),
                                 ("method", method12, "method"),
                                 ("oversized-log", oversized_log, "MiB"),
                                 ("oversized-header", oversized_header, "64 KiB")):
    target = out / (name + ".bk2")
    patched(small, target, mutation)
    refused(name, target, fragment)

reset_log = "[Input]\n" + logkey(OLD_NAMES) + "|X.|" + "." * len(OLD_NAMES) + "||\n[/Input]\n"
reset_bk2 = out / "reset.bk2"
write_bk2(reset_bk2, header_text(), reset_log)
refused("active-reset", reset_bk2, "Reset")
]=])
    execute_process(COMMAND "${PYTHON3}" -c "${import_job}"
        "${RUN}" "${EMULATOR}" "${OUT}" "${FIXTURES}/playable.exe" "${INPUTS}"
      RESULT_VARIABLE import_rc OUTPUT_VARIABLE import_out ERROR_VARIABLE import_err)
    if(NOT import_rc STREQUAL "0")
      message(FATAL_ERROR "runner import bk2 case failed (${import_rc}):\n${import_out}${import_err}")
    endif()
  elseif(CASE STREQUAL "import_refusals")
    if(NOT DEFINED FIXTURES OR NOT DEFINED OUT OR NOT DEFINED PYTHON3 OR NOT DEFINED RUN OR
       NOT DEFINED EMULATOR)
      message(FATAL_ERROR "runner import refusals case requires FIXTURES, OUT, PYTHON3, RUN and EMULATOR")
    endif()
    if(NOT EXISTS "${FIXTURES}/playable.exe")
      message(FATAL_ERROR "runner import refusals case needs the built playable fixture")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    # Each case refuses before frame one with exit 9 (or 1 for an unreadable path), names the
    # offending token, feature or field, prints no frame line and never reports out of memory.
    set(refusals_job [=[
import pathlib, struct, subprocess, sys, zipfile

runner = sys.argv[1]
emulator = [part for part in sys.argv[2].split(";") if part]
out = pathlib.Path(sys.argv[3])
exe = sys.argv[4]
out.mkdir(parents=True, exist_ok=True)


def run(args, expect):
    command = emulator + [runner] + [str(argument) for argument in args]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != expect:
        raise SystemExit(" ".join(command) + ": expected exit %d, got %d\n%s%s" %
                         (expect, result.returncode, result.stdout, result.stderr))
    return result


def refused(name, args, fragment):
    result = run(args, 9)
    if any(line.startswith("frame ") for line in result.stdout.splitlines()):
        raise SystemExit("%s refused after a frame:\n%s" % (name, result.stdout))
    if "out of memory" in result.stderr:
        raise SystemExit("%s failed with an out-of-memory message:\n%s" % (name, result.stderr))
    # Match the refusal message only: the generated fixture path is part of stderr, and several
    # fixtures are named after their expected token.
    message = result.stderr.replace(str(args[-1]), "")
    if fragment.lower() not in message.lower():
        raise SystemExit("%s refusal did not name '%s':\n%s" % (name, fragment, result.stderr))


def pjm_bytes(frames, port1=4, port2=8, flags=0, savestate=0, records=(), controller=0x38,
              author_length=4):
    header = bytearray(0x34)
    header[0:4] = b"PJM "
    struct.pack_into("<I", header, 4, 2)
    struct.pack_into("<H", header, 0x0C, flags)
    header[0x0E] = port1
    header[0x0F] = port2
    struct.pack_into("<I", header, 0x10, frames)
    struct.pack_into("<I", header, 0x18, savestate)
    struct.pack_into("<I", header, 0x2C, controller)
    struct.pack_into("<I", header, 0x30, author_length)
    body = bytearray(header) + b"test"[:author_length].ljust(author_length, b"x")
    for mask1, mask2, control in records:
        for port, mask in ((port1, mask1), (port2, mask2)):
            if port == 8:
                continue
            body += struct.pack("<H", mask)
        body.append(control)
    return bytes(body)


def pjm(name, data):
    path = out / (name + ".pjm")
    path.write_bytes(data)
    return path


def refuse_pjm(name, data, fragment):
    refused("pjm-" + name, ["--exe", exe, "--frames", 1, "--hash", "--import-pjm",
                            pjm(name, data)], fragment)


one_frame = pjm_bytes(1, records=((0, 0, 0),))
refuse_pjm("savestate-flag", pjm_bytes(1, flags=2, records=((0, 0, 0),)), "savestate")
refuse_pjm("savestate-offset", pjm_bytes(1, savestate=0x100, records=((0, 0, 0),)), "savestate")
refuse_pjm("text-format", pjm_bytes(1, flags=0x40, records=((0, 0, 0),)), "text")
for controller_type in (0x01, 0x02, 0x03, 0x05, 0x06):
    refuse_pjm("controller-%02x" % controller_type,
               pjm_bytes(1, port1=controller_type, records=((0, 0, 0),)),
               "0x%02x" % controller_type)
refuse_pjm("control-reset", pjm_bytes(1, records=((0, 0, 1),)), "Reset")
refuse_pjm("zero-byte", b"", "truncated")
refuse_pjm("short-header", pjm_bytes(1, records=((0, 0, 0),))[:0x20], "truncated")
refuse_pjm("cut-record", one_frame[:-1], "truncated")
unreadable = run(["--exe", exe, "--frames", 1, "--hash", "--import-pjm",
                  out / "missing.pjm"], 1)
if "cannot" not in unreadable.stderr.lower():
    raise SystemExit("an unreadable PJM path was not named as an I/O failure:\n" +
                     unreadable.stderr)

OLD_NAMES = ["Up", "Down", "Left", "Right", "Select", "Start", "Square", "Triangle",
             "Circle", "Cross", "L1", "R1", "L2", "R2"]


def header_text(starts="false", platform="PSX"):
    return ("MovieVersion 1\nemuVersion 2.9.1\nPlatform %s\nGameName playable\n"
            "StartsFromSavestate %s\n" % (platform, starts))


def logkey(names):
    return "LogKey:#Reset|Open|#" + "|".join(names) + "|#|\n"


def input_log(names=OLD_NAMES, buttons=None, console=".."):
    if buttons is None:
        buttons = "." * len(names)
    return ("[Input]\n" + logkey(names) + "|" + console + "|" + buttons + "|\n[/Input]\n")


def write_bk2(path, header, log, extra=(), method=zipfile.ZIP_STORED):
    with zipfile.ZipFile(path, "w", compression=method) as archive:
        archive.writestr("BizState/Header.txt", header)
        archive.writestr("BizState/Input Log.txt", log)
        for name, data in extra:
            archive.writestr(name, data)


def refuse_bk2(name, path, fragment):
    refused("bk2-" + name, ["--exe", exe, "--frames", 1, "--hash", "--import-bk2", path],
            fragment)


savestate_entry = out / "savestate-entry.bk2"
write_bk2(savestate_entry, header_text(), input_log(),
          extra=(("BizState/Core.bin.zst", b"state"),))
refuse_bk2("savestate-entry", savestate_entry, "savestate")

savestate_header = out / "savestate-header.bk2"
write_bk2(savestate_header, header_text(starts="true"), input_log())
refuse_bk2("savestate-header", savestate_header, "savestate")

turbo_names = ["Turbo" if name == "Cross" else name for name in OLD_NAMES]
unknown = out / "unknown-token.bk2"
write_bk2(unknown, header_text(), input_log(names=turbo_names))
refuse_bk2("unknown-token", unknown, "Turbo")

active_reset = out / "active-reset.bk2"
write_bk2(active_reset, header_text(), input_log(console="X."))
refuse_bk2("active-reset", active_reset, "Reset")

platform = out / "platform-gb.bk2"
write_bk2(platform, header_text(platform="GB"), input_log())
refuse_bk2("platform-gb", platform, "GB")

group_mismatch = out / "group-mismatch.bk2"
write_bk2(group_mismatch, header_text(),
          "[Input]\nLogKey:#Reset|#\n|.|||\n[/Input]\n")
refuse_bk2("group-mismatch", group_mismatch, "group count")

bad_axis = out / "bad-axis.bk2"
write_bk2(bad_axis, header_text(),
          "[Input]\nLogKey:#Reset|#P1 Left Stick Left / Right|#|\n|.|12x,||\n[/Input]\n")
refuse_bk2("bad-axis", bad_axis, "axis")

duplicate_header = out / "duplicate-header.bk2"
with zipfile.ZipFile(duplicate_header, "w") as archive:
    archive.writestr("Header.txt", header_text())
    archive.writestr("BizState/Header.txt", header_text())
    archive.writestr("Input Log.txt", input_log())
refuse_bk2("duplicate-header", duplicate_header, "duplicate")

small = out / "small.bk2"
write_bk2(small, header_text(), input_log())


def zip_layout(data):
    eocd = data.rfind(b"PK\x05\x06")
    if eocd < 0:
        raise SystemExit("generated BK2 has no end of central directory")
    count = struct.unpack_from("<H", data, eocd + 10)[0]
    at = struct.unpack_from("<I", data, eocd + 16)[0]
    entries = {}
    for _ in range(count):
        name_len = struct.unpack_from("<H", data, at + 28)[0]
        extra_len = struct.unpack_from("<H", data, at + 30)[0]
        comment_len = struct.unpack_from("<H", data, at + 32)[0]
        name = data[at + 46:at + 46 + name_len].decode("utf-8")
        entries[name] = at
        at += 46 + name_len + extra_len + comment_len
    return eocd, entries


def patched(source, target, mutate):
    data = bytearray(pathlib.Path(source).read_bytes())
    eocd, entries = zip_layout(data)
    mutate(data, eocd, entries)
    pathlib.Path(target).write_bytes(data)


def zip64(data, eocd, entries):
    struct.pack_into("<H", data, eocd + 10, 0xFFFF)


def encrypted(data, eocd, entries):
    at = entries["BizState/Input Log.txt"]
    struct.pack_into("<H", data, at + 8, struct.unpack_from("<H", data, at + 8)[0] | 1)


def method12(data, eocd, entries):
    struct.pack_into("<H", data, entries["BizState/Input Log.txt"] + 10, 12)


def oversized_log(data, eocd, entries):
    struct.pack_into("<I", data, entries["BizState/Input Log.txt"] + 24, 0x05000000)


for name, mutation, fragment in (("zip64", zip64, "ZIP64"),
                                 ("encrypted", encrypted, "encrypt"),
                                 ("method", method12, "method"),
                                 ("oversized-log", oversized_log, "MiB")):
    target = out / (name + ".bk2")
    patched(small, target, mutation)
    refuse_bk2(name, target, fragment)
]=])
    execute_process(COMMAND "${PYTHON3}" -c "${refusals_job}"
        "${RUN}" "${EMULATOR}" "${OUT}" "${FIXTURES}/playable.exe"
      RESULT_VARIABLE refusals_rc OUTPUT_VARIABLE refusals_out ERROR_VARIABLE refusals_err)
    if(NOT refusals_rc STREQUAL "0")
      message(FATAL_ERROR "runner import refusals case failed (${refusals_rc}):\n"
        "${refusals_out}${refusals_err}")
    endif()
  elseif(CASE STREQUAL "import_cli")
    if(NOT DEFINED OUT OR NOT DEFINED PYTHON3 OR NOT DEFINED RUN OR NOT DEFINED EMULATOR)
      message(FATAL_ERROR "runner import cli case requires OUT, PYTHON3, RUN and EMULATOR")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    # One input source at a time; --frames is still required without --exe or --bios; and
    # --record-movie stays an output that an import may accompany.
    set(cli_job [=[
import pathlib, struct, subprocess, sys, zipfile

runner = sys.argv[1]
emulator = [part for part in sys.argv[2].split(";") if part]
out = pathlib.Path(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)


def run(args, expect):
    command = emulator + [runner] + [str(argument) for argument in args]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != expect:
        raise SystemExit(" ".join(command) + ": expected exit %d, got %d\n%s%s" %
                         (expect, result.returncode, result.stdout, result.stderr))
    return result


def usage_refused(name, args):
    result = run(args, 2)
    if "usage" not in result.stderr.lower():
        raise SystemExit("%s was not refused with a usage message:\n%s" % (name, result.stderr))
    if any(line.startswith("frame ") for line in result.stdout.splitlines()):
        raise SystemExit("%s printed a frame line before refusing:\n%s" % (name, result.stdout))


pjm = out / "one.pjm"
header = bytearray(0x34)
header[0:4] = b"PJM "
struct.pack_into("<I", header, 4, 2)
header[0x0E] = 4
header[0x0F] = 8
struct.pack_into("<I", header, 0x10, 1)
struct.pack_into("<I", header, 0x2C, 0x38)
struct.pack_into("<I", header, 0x30, 4)
pjm.write_bytes(bytes(header) + b"test" + struct.pack("<H", 0) + b"\x00")

bk2 = out / "one.bk2"
with zipfile.ZipFile(bk2, "w", compression=zipfile.ZIP_STORED) as archive:
    archive.writestr("Header.txt",
                     "MovieVersion 1\nPlatform PSX\nStartsFromSavestate false\n")
    archive.writestr("Input Log.txt",
                     "[Input]\nLogKey:#Reset|#Up|Down|Left|Right|Select|Start|Square|"
                     "Triangle|Circle|Cross|L1|R1|L2|R2|#|\n|.|..............||\n[/Input]\n")

inputs = out / "one.inputs"
inputs.write_text("1 p1=digital:.:128,128,128,128 p2=.\n")
base = ["--frames", 1]

usage_refused("inputs+pjm", base + ["--inputs", inputs, "--import-pjm", pjm])
usage_refused("inputs+bk2", base + ["--inputs", inputs, "--import-bk2", bk2])
usage_refused("imports-together", base + ["--import-pjm", pjm, "--import-bk2", bk2])
usage_refused("pjm-twice", base + ["--import-pjm", pjm, "--import-pjm", pjm])
usage_refused("bk2-twice", base + ["--import-bk2", bk2, "--import-bk2", bk2])
usage_refused("pjm+replay", base + ["--import-pjm", pjm,
                                    "--replay-movie", out / "missing.movie"])
usage_refused("bk2+replay", base + ["--import-bk2", bk2,
                                    "--replay-movie", out / "missing.movie"])
usage_refused("pjm-no-value", ["--frames", 1, "--import-pjm"])
usage_refused("bk2-no-value", ["--frames", 1, "--import-bk2"])
usage_refused("pjm+probe", ["--probe", out / "missing.exe", "--import-pjm", pjm])
usage_refused("bk2+probe", ["--probe", out / "missing.exe", "--import-bk2", bk2])
usage_refused("pjm-no-frames", ["--import-pjm", pjm])
usage_refused("bk2-no-frames", ["--import-bk2", bk2])

movie = out / "imported.movie"
run(["--frames", 3, "--import-pjm", pjm, "--record-movie", movie], 0)
first_line = movie.read_text().splitlines()[0]
if first_line != "schway-movie 1":
    raise SystemExit("the imported recording is not schway-movie 1: " + first_line)
above = run(["--frames", 3, "--import-pjm", pjm, "--hash"], 0)
if "frame 3 sha256" not in above.stdout:
    raise SystemExit("a --frames above the imported movie's length did not run:\n" + above.stdout)
bk2_above = run(["--frames", 2, "--import-bk2", bk2, "--hash"], 0)
if "frame 2 sha256" not in bk2_above.stdout:
    raise SystemExit("a --frames above the imported BK2's length did not run:\n" + bk2_above.stdout)
]=])
    execute_process(COMMAND "${PYTHON3}" -c "${cli_job}"
        "${RUN}" "${EMULATOR}" "${OUT}"
      RESULT_VARIABLE cli_rc OUTPUT_VARIABLE cli_out ERROR_VARIABLE cli_err)
    if(NOT cli_rc STREQUAL "0")
      message(FATAL_ERROR "runner import cli case failed (${cli_rc}):\n${cli_out}${cli_err}")
    endif()
  elseif(CASE STREQUAL "movie_record")
    if(NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie record case requires FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(changing "${OUT}/movie-record-inputs.txt")
    file(WRITE "${changing}"
      "1 p1=digital:U:128,128,128,128 p2=.\n30 p1=digital:.:128,128,128,128 p2=.\n")
    set(idle_script "${OUT}/movie-record-idle.txt")
    file(WRITE "${idle_script}" "")
    string(REPEAT "[0-9a-f]" 64 digits)
    function(record_run)
      execute_process(COMMAND ${EMULATOR} ${RUN} ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "movie recording '${ARGN}' expected exit 0, got ${rc}\n${out}${err}")
      endif()
    endfunction()
    function(refuse_record label)
      execute_process(COMMAND ${EMULATOR} ${RUN} ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "2" OR NOT err MATCHES "record-movie is unavailable")
        message(FATAL_ERROR "recording refusal '${label}' expected exit 2 and the refusal, got "
          "${rc}\n${out}${err}")
      endif()
    endfunction()
    refuse_record(cheat --exe "${FIXTURES}/pad_counter.exe" --frames 60
      --cheat "30000100 00A5" --record-movie "${OUT}/refused-cheat.movie")
    refuse_record(load-state --exe "${FIXTURES}/pad_counter.exe" --frames 60
      --load-state "${OUT}/missing.state" --save-dir "${OUT}"
      --record-movie "${OUT}/refused-load-state.movie")
    # The patch companion needs --bios and --disc, not --exe, so the record refusal is first.
    refuse_record(patch --bios "${OUT}/missing.bin" --disc "${OUT}/missing.cue"
      --patch "${OUT}/missing.ppf" --record-movie "${OUT}/refused-patch.movie")
    set(first "${OUT}/movie-record-1.movie")
    record_run(--exe "${FIXTURES}/pad_counter.exe" --frames 60 --inputs "${changing}"
      --record-movie "${first}" --hash --hash-audio --hash-state)
    file(READ "${first}" movie)
    foreach(line
        "schway-movie 1"
        "core behaviour=[0-9]+ state-format=[0-9]+"
        "library [0-9]+[.][0-9]+[.][0-9]+"
        "profile board=pu18 region=ntsc-u flags=[0-9a-f]+ disc-flags=[0-9a-f]+"
        "frames 60 stop=frame"
        "bios sha256=none"
        "content sha256=[0-9a-f]+"
        "disc count=0"
        "lag total=[0-9]+"
        "multitap port1=0 port2=0")
      if(NOT movie MATCHES "${line}")
        message(FATAL_ERROR "the recorded movie is missing '${line}':\n${movie}")
      endif()
    endforeach()
    string(FIND "${movie}" "1 p1=digital:U:128,128,128,128 p2=." first_record)
    string(FIND "${movie}" "30 p1=digital:.:128,128,128,128 p2=." second_record)
    if(first_record EQUAL -1 OR second_record EQUAL -1 OR NOT first_record LESS second_record)
      message(FATAL_ERROR "the consumed body records are missing or out of order:\n${movie}")
    endif()
    if(NOT movie MATCHES "hash frame=${digits} audio=${digits} state=${digits}")
      message(FATAL_ERROR "the recorded movie has no complete hash trailer:\n${movie}")
    endif()
    set(second "${OUT}/movie-record-2.movie")
    record_run(--exe "${FIXTURES}/pad_counter.exe" --frames 60 --inputs "${changing}"
      --record-movie "${second}" --hash --hash-audio --hash-state)
    file(READ "${second}" movie_again)
    if(NOT movie STREQUAL movie_again)
      message(FATAL_ERROR "recording the same run twice produced different movies")
    endif()
    # An idle recording carries no input record at all: the body is empty of controller,
    # lid and disc events, and only the lag markers follow the separator.
    set(idle "${OUT}/movie-record-idle.movie")
    record_run(--exe "${FIXTURES}/pad_counter.exe" --frames 60 --inputs "${idle_script}"
      --record-movie "${idle}" --hash --hash-audio --hash-state)
    file(READ "${idle}" idle_text)
    if(NOT idle_text MATCHES "frames 60 stop=frame")
      message(FATAL_ERROR "the idle recording does not report 60 frames:\n${idle_text}")
    endif()
    string(FIND "${idle_text}" "---\n" separator)
    string(FIND "${idle_text}" "hash frame=" trailer)
    if(separator EQUAL -1 OR trailer EQUAL -1 OR NOT separator LESS trailer)
      message(FATAL_ERROR "the idle recording has no separator before its trailer:\n${idle_text}")
    endif()
    math(EXPR body_start "${separator}+4")
    math(EXPR body_length "${trailer}-${body_start}")
    string(SUBSTRING "${idle_text}" ${body_start} ${body_length} idle_body)
    foreach(record "p1=" "p2=" "lid=" "disc=")
      string(FIND "${idle_body}" "${record}" found)
      if(NOT found EQUAL -1)
        message(FATAL_ERROR "the idle recording synthesised a '${record}' record:\n${idle_body}")
      endif()
    endforeach()
    # Without --hash-audio the trailer still carries all three digests, which proves the audio
    # accumulator is initialised for a recording and finalised exactly once.
    set(idle_plain "${OUT}/movie-record-idle-plain.movie")
    record_run(--exe "${FIXTURES}/pad_counter.exe" --frames 60 --record-movie "${idle_plain}")
    file(READ "${idle_plain}" idle_plain_text)
    string(FIND "${idle_plain_text}" "hash frame=" plain_trailer)
    if(plain_trailer EQUAL -1)
      message(FATAL_ERROR "the no-flag recording has no hash trailer:\n${idle_plain_text}")
    endif()
    string(SUBSTRING "${idle_plain_text}" ${plain_trailer} -1 plain_line)
    if(NOT plain_line MATCHES "^hash frame=${digits} audio=${digits} state=${digits}")
      message(FATAL_ERROR "the no-flag recording lacks an audio or state digest:\n${plain_line}")
    endif()
  elseif(CASE STREQUAL "movie_replay")
    if(NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie replay case requires FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(inputs "${OUT}/movie-replay-inputs.txt")
    file(WRITE "${inputs}"
      "1 p1=digital:U:128,128,128,128 p2=.\n30 p1=digital:.:128,128,128,128 p2=.\n")
    set(movie "${OUT}/movie-replay.movie")
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --frames 60 --inputs "${inputs}" --record-movie "${movie}" --hash --hash-audio --hash-state
      RESULT_VARIABLE rc OUTPUT_VARIABLE record_out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "movie replay recording expected exit 0, got ${rc}\n${record_out}${err}")
    endif()
    file(READ "${movie}" movie_text)
    # A successful full-length replay compares the lag total and every marker, so a recorded
    # non-zero total proves the replay accumulated the same count rather than zero.
    if(NOT movie_text MATCHES "lag total=([1-9][0-9]*)")
      message(FATAL_ERROR "the replay fixture recorded no lag frames:\n${movie_text}")
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --replay-movie "${movie}" --hash --hash-audio --hash-state
      RESULT_VARIABLE rc OUTPUT_VARIABLE replay_out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "full replay expected exit 0, got ${rc}\n${replay_out}${err}")
    endif()
    foreach(hash "frame 60" "audio" "state")
      string(REGEX MATCH "${hash} sha256 [0-9a-f]+" record_line "${record_out}")
      string(REGEX MATCH "${hash} sha256 [0-9a-f]+" replay_line "${replay_out}")
      if(record_line STREQUAL "" OR NOT record_line STREQUAL replay_line)
        message(FATAL_ERROR "the replay '${hash}' hash '${replay_line}' differs from the recording "
          "'${record_line}'\n${replay_out}")
      endif()
    endforeach()
    # The trailer accepts uppercase hex but stores the canonical lowercase form a replay compares.
    string(REGEX MATCH "hash frame=[^\n]*" trailer_line "${movie_text}")
    if(trailer_line STREQUAL "")
      message(FATAL_ERROR "the replay fixture has no trailer line")
    endif()
    set(trailer_upper "${trailer_line}")
    foreach(field frame audio state)
      string(REGEX MATCH "${field}=([0-9a-f]+)" field_match "${trailer_line}")
      if(NOT field_match STREQUAL "")
        string(REGEX REPLACE "^${field}=" "" field_hex "${field_match}")
        string(TOUPPER "${field_hex}" field_hex_upper)
        string(REPLACE "${field_match}" "${field}=${field_hex_upper}" trailer_upper
          "${trailer_upper}")
      endif()
    endforeach()
    string(REPLACE "${trailer_line}" "${trailer_upper}" upper_text "${movie_text}")
    set(upper_movie "${OUT}/movie-replay-upper.movie")
    file(WRITE "${upper_movie}" "${upper_text}")
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --replay-movie "${upper_movie}"
      RESULT_VARIABLE rc OUTPUT_VARIABLE upper_out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "an uppercase trailer replay expected exit 0, got ${rc}\n"
        "${upper_out}${err}")
    endif()
    # A smaller --frames replays a prefix and skips the trailer comparison.
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --replay-movie "${movie}" --frames 30 --hash
      RESULT_VARIABLE rc OUTPUT_VARIABLE prefix_out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "0" OR NOT prefix_out MATCHES "frame 30 sha256 [0-9a-f]+")
      message(FATAL_ERROR "prefix replay expected exit 0 and a frame-30 hash, got ${rc}\n"
        "${prefix_out}${err}")
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --replay-movie "${movie}" --frames 61
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "2")
      message(FATAL_ERROR "a --frames above the movie's length expected exit 2, got ${rc}\n"
        "${out}${err}")
    endif()
    if(out MATCHES "movie frames=")
      message(FATAL_ERROR "a refused replay printed a movie summary:\n${out}")
    endif()
    function(refuse_replay label)
      execute_process(COMMAND ${EMULATOR} ${RUN} --replay-movie "${movie}" ${ARGN}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "2" OR NOT err MATCHES "replay-movie is unavailable|at most one of")
        message(FATAL_ERROR "replay refusal '${label}' expected exit 2 and the replay refusal, got "
          "${rc}\n${out}${err}")
      endif()
    endfunction()
    refuse_replay(inputs --exe "${FIXTURES}/pad_counter.exe" --inputs "${inputs}")
    refuse_replay(bench --exe "${FIXTURES}/pad_counter.exe" --bench 60)
    refuse_replay(load-state --exe "${FIXTURES}/pad_counter.exe"
      --load-state "${OUT}/missing.state" --save-dir "${OUT}" --frames 60)
    # The patch and boot refusals need their own companions, not --exe, so the replay refusal is
    # the first check that fires. The paths are never opened: parsing refuses before any load.
    refuse_replay(patch --bios "${OUT}/missing.bin" --disc "${OUT}/missing.cue"
      --patch "${OUT}/missing.ppf")
    refuse_replay(cheat --exe "${FIXTURES}/pad_counter.exe" --cheat "30000100 00A5")
    refuse_replay(boot --bios "${OUT}/missing.bin" --disc "${OUT}/missing.cue" --boot fast)
    refuse_replay(stop-on --exe "${FIXTURES}/pad_counter.exe" --stop-on mailbox)
  elseif(CASE STREQUAL "movie_identity")
    if(NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie identity case requires FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(inputs "${OUT}/movie-identity-inputs.txt")
    file(WRITE "${inputs}"
      "1 p1=digital:U:128,128,128,128 p2=.\n30 p1=digital:.:128,128,128,128 p2=.\n")
    set(movie "${OUT}/movie-identity.movie")
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --frames 60 --inputs "${inputs}" --record-movie "${movie}" --hash --hash-audio --hash-state
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "movie identity recording expected exit 0, got ${rc}\n${out}${err}")
    endif()
    file(READ "${movie}" movie_text)
    string(REPEAT "0" 64 zeros)
    function(expect_identity_fail label path regex)
      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
        --replay-movie "${path}" RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "9" OR NOT err MATCHES "${regex}")
        message(FATAL_ERROR "identity tamper: ${label} expected exit 9 and '${regex}', got ${rc}\n"
          "${out}${err}")
      endif()
      if(out MATCHES "movie frames=")
        message(FATAL_ERROR "identity tamper: ${label} printed a movie summary on a refused "
          "replay:\n${out}")
      endif()
    endfunction()
    function(tamper_identity label id old new regex)
      string(REPLACE "${old}" "${new}" tampered "${movie_text}")
      if(tampered STREQUAL movie_text)
        message(FATAL_ERROR "identity tamper: ${label} did not change the movie")
      endif()
      set(path "${OUT}/movie-identity-${id}.movie")
      file(WRITE "${path}" "${tampered}")
      expect_identity_fail("${label}" "${path}" "${regex}")
    endfunction()
    function(tamper_identity_pattern label id pattern new regex)
      string(REGEX REPLACE "${pattern}" "${new}" tampered "${movie_text}")
      if(tampered STREQUAL movie_text)
        message(FATAL_ERROR "identity tamper: ${label} did not change the movie")
      endif()
      set(path "${OUT}/movie-identity-${id}.movie")
      file(WRITE "${path}" "${tampered}")
      expect_identity_fail("${label}" "${path}" "${regex}")
    endfunction()
    tamper_identity("bios digest" bios "bios sha256=none" "bios sha256=${zeros}"
      "bios sha256 expected [0-9a-f]+ found none")
    # A different standalone executable is content too, refused before any frame even on a prefix.
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/gpu_motion.exe"
      --replay-movie "${movie}" --frames 10
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "9" OR NOT err MATCHES "content sha256 expected [0-9a-f]+ found [0-9a-f]+")
      message(FATAL_ERROR "identity tamper: a different executable expected exit 9 and the content "
        "mismatch, got ${rc}\n${out}${err}")
    endif()
    if(out MATCHES "movie frames=")
      message(FATAL_ERROR "a refused executable replay printed a movie summary:\n${out}")
    endif()
    # A disc count mismatch needs a structurally valid disc movie: add the member and drop the
    # state digest the trailer must not carry for a disc, then the actual run has no disc.
    string(REPLACE "disc count=0\n" "disc count=1\ndisc 0 sha256=${zeros}\n" disc_count_text
      "${movie_text}")
    string(REGEX REPLACE " state=[0-9a-f]+" "" disc_count_text "${disc_count_text}")
    set(disc_count_path "${OUT}/movie-identity-disc_count.movie")
    file(WRITE "${disc_count_path}" "${disc_count_text}")
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --replay-movie "${disc_count_path}" RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "9" OR NOT err MATCHES "disc count expected 1 found 0")
      message(FATAL_ERROR "identity tamper: disc count expected exit 9, got ${rc}\n${out}${err}")
    endif()
    string(REGEX MATCH "core behaviour=[0-9]+" old_behaviour "${movie_text}")
    string(REGEX REPLACE "core behaviour=" "" behaviour_number "${old_behaviour}")
    math(EXPR next_behaviour "${behaviour_number}+1")
    tamper_identity("behaviour revision" behaviour "${old_behaviour}"
      "core behaviour=${next_behaviour}" "core behaviour expected [0-9]+ found [0-9]+")
    string(REGEX MATCH "state-format=[0-9]+" old_state_format "${movie_text}")
    string(REGEX REPLACE "state-format=" "" state_format_number "${old_state_format}")
    math(EXPR next_state_format "${state_format_number}+1")
    tamper_identity("state format" state_format "${old_state_format}"
      "state-format=${next_state_format}" "state format expected [0-9]+ found [0-9]+")
    tamper_identity_pattern("frame digest" frame_digest
      "hash frame=[0-9a-f]+" "hash frame=${zeros}"
      "frame hash expected [0-9a-f]+ found [0-9a-f]+")
    tamper_identity_pattern("audio digest" audio_digest
      "audio=[0-9a-f]+" "audio=${zeros}"
      "audio hash expected [0-9a-f]+ found [0-9a-f]+")
    tamper_identity_pattern("state digest" state_digest
      " state=[0-9a-f]+" " state=${zeros}"
      "state hash expected [0-9a-f]+ found [0-9a-f]+")
    string(REGEX MATCH "lag total=[0-9]+" old_lag_total "${movie_text}")
    string(REGEX REPLACE "lag total=" "" lag_total_number "${old_lag_total}")
    math(EXPR next_lag_total "${lag_total_number}+1")
    tamper_identity("lag total" lag_total "${old_lag_total}"
      "lag total=${next_lag_total}" "lag total expected [0-9]+ found [0-9]+")
    tamper_identity("lag marker" lag_marker "lag 1\n" "lag 0\n" "lag frame expected 1")
    # An explicit machine or region that disagrees with the recorded profile is a usage error,
    # isolated from the exit-9 identity tampers above.
    foreach(disagreement machine region)
      set(extra)
      if(disagreement STREQUAL "machine")
        set(extra --machine pu20)
      else()
        set(extra --region pal)
      endif()
      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
        --replay-movie "${movie}" ${extra}
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "2")
        message(FATAL_ERROR "replay ${disagreement} disagreement expected exit 2, "
          "got ${rc}\n${out}${err}")
      endif()
    endforeach()
    # A disc digest needs a real disc; the case skips it only when the caller supplies no BIOS.
    if(DEFINED BIOS)
      set(disc_movie "${OUT}/movie-identity-disc.movie")
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.cue"
        --frames 1 --record-movie "${disc_movie}" RESULT_VARIABLE rc OUTPUT_VARIABLE out
        ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "disc movie recording expected exit 0, got ${rc}\n${out}${err}")
      endif()
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${FIXTURES}/disc_boot.cue"
        --replay-movie "${disc_movie}" --frames 1 RESULT_VARIABLE rc OUTPUT_VARIABLE out
        ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0")
        message(FATAL_ERROR "disc movie replay expected exit 0, got ${rc}\n${out}${err}")
      endif()
      file(READ "${disc_movie}" disc_text)
      string(REGEX MATCH "disc 0 sha256=[0-9a-f]+" old_disc_line "${disc_text}")
      string(REPLACE "${old_disc_line}" "disc 0 sha256=${zeros}" disc_tampered "${disc_text}")
      if(disc_tampered STREQUAL disc_text)
        message(FATAL_ERROR "identity tamper: disc digest did not change the movie")
      endif()
      set(disc_tampered_path "${OUT}/movie-identity-disc-tampered.movie")
      file(WRITE "${disc_tampered_path}" "${disc_tampered}")
      execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot.cue" --replay-movie "${disc_tampered_path}" --frames 1
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "9" OR
         NOT err MATCHES "disc 0 sha256 expected [0-9a-f]+ found [0-9a-f]+")
        message(FATAL_ERROR "identity tamper: disc digest expected exit 9, got ${rc}\n${out}${err}")
      endif()
    endif()
  elseif(CASE STREQUAL "movie_display")
    if(NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie display case requires FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(inputs "${OUT}/movie-display-inputs.txt")
    file(WRITE "${inputs}"
      "1 p1=digital:U:128,128,128,128 p2=.\n30 p1=digital:.:128,128,128,128 p2=.\n")
    set(summary_regex
      "movie frames=60 time=[0-9][0-9]:[0-9][0-9]:[0-9][0-9][.][0-9][0-9][0-9] lag=[0-9]+")
    # A recorded session prints exactly one summary and no input line without the flag.
    set(movie "${OUT}/movie-display.movie")
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --frames 60 --inputs "${inputs}" --record-movie "${movie}"
      RESULT_VARIABLE record_rc OUTPUT_VARIABLE record_out ERROR_VARIABLE record_err)
    if(NOT record_rc STREQUAL "0")
      message(FATAL_ERROR "movie display recording expected exit 0, got ${record_rc}\n"
        "${record_out}${record_err}")
    endif()
    string(REGEX MATCHALL "${summary_regex}" record_summaries "${record_out}")
    list(LENGTH record_summaries record_count)
    if(NOT record_count EQUAL 1)
      message(FATAL_ERROR "the recording printed ${record_count} movie summary lines:\n${record_out}")
    endif()
    if(record_out MATCHES "input frame=")
      message(FATAL_ERROR "the recording printed input lines without --input-display:\n${record_out}")
    endif()
    if(NOT record_out MATCHES "time=([0-9:]+[.][0-9]+) lag=([0-9]+)")
      message(FATAL_ERROR "the recording summary has no time and lag: ${record_out}")
    endif()
    set(record_time "${CMAKE_MATCH_1}")
    set(record_lag "${CMAKE_MATCH_2}")
    if(record_lag STREQUAL "0")
      message(FATAL_ERROR "the recorded lag total was zero, so the replay check proves nothing")
    endif()
    # The replay prints the same time and its own equal lag count, plus a baseline and one change.
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --replay-movie "${movie}" --input-display
      RESULT_VARIABLE replay_rc OUTPUT_VARIABLE replay_out ERROR_VARIABLE replay_err)
    if(NOT replay_rc STREQUAL "0")
      message(FATAL_ERROR "movie display replay expected exit 0, got ${replay_rc}\n"
        "${replay_out}${replay_err}")
    endif()
    string(REGEX MATCHALL "${summary_regex}" replay_summaries "${replay_out}")
    list(LENGTH replay_summaries replay_count)
    if(NOT replay_count EQUAL 1)
      message(FATAL_ERROR "the replay printed ${replay_count} movie summary lines:\n${replay_out}")
    endif()
    if(NOT replay_out MATCHES "time=([0-9:]+[.][0-9]+) lag=([0-9]+)")
      message(FATAL_ERROR "the replay summary has no time and lag: ${replay_out}")
    endif()
    if(NOT CMAKE_MATCH_1 STREQUAL record_time)
      message(FATAL_ERROR "the replay time ${CMAKE_MATCH_1} differs from the recording's ${record_time}")
    endif()
    if(NOT CMAKE_MATCH_2 STREQUAL record_lag)
      message(FATAL_ERROR "the replay lag ${CMAKE_MATCH_2} differs from the recording's ${record_lag}")
    endif()
    string(REGEX MATCHALL "input frame=[0-9]+" replay_inputs "${replay_out}")
    list(LENGTH replay_inputs replay_input_count)
    if(NOT replay_input_count EQUAL 2)
      message(FATAL_ERROR "the replay printed ${replay_input_count} input lines:\n${replay_out}")
    endif()
    if(NOT replay_out MATCHES
        "input frame=1 time=00:00:00[.]000 p1=digital:U[^ ]* p2=[.] lag=[01]")
      message(FATAL_ERROR "the replay has no frame-1 baseline:\n${replay_out}")
    endif()
    if(NOT replay_out MATCHES "input frame=30 time=00:00:00[.]48[0-9] p1=digital:[.]")
      message(FATAL_ERROR "the replay has no frame-30 change line:\n${replay_out}")
    endif()
    # A content-free run prints neither a summary nor an input line.
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --frames 60 --inputs "${inputs}"
      RESULT_VARIABLE plain_rc OUTPUT_VARIABLE plain_out ERROR_VARIABLE plain_err)
    if(NOT plain_rc STREQUAL "0")
      message(FATAL_ERROR "movie display plain run expected exit 0, got ${plain_rc}\n"
        "${plain_out}${plain_err}")
    endif()
    if(plain_out MATCHES "movie frames=")
      message(FATAL_ERROR "a run with no movie option printed a movie summary:\n${plain_out}")
    endif()
    if(plain_out MATCHES "input frame=")
      message(FATAL_ERROR "a run without --input-display printed input lines:\n${plain_out}")
    endif()
  elseif(CASE STREQUAL "movie_structure")
    if(NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie structure case requires FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(inputs "${OUT}/movie-structure-inputs.txt")
    file(WRITE "${inputs}"
      "1 p1=digital:U:128,128,128,128 p2=.\n30 p1=digital:.:128,128,128,128 p2=.\n")
    set(base "${OUT}/movie-structure.movie")
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --frames 60 --inputs "${inputs}" --record-movie "${base}" --hash --hash-audio --hash-state
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "movie structure recording expected exit 0, got ${rc}\n${out}${err}")
    endif()
    file(READ "${base}" base_text)
    string(REPEAT "0" 64 zeros)
    function(expect_structure_fail id path regex)
      execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
        --replay-movie "${path}" RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "9" OR NOT err MATCHES "at line [0-9]+" OR NOT err MATCHES "${regex}")
        message(FATAL_ERROR "structure case ${id}: expected exit 9 with a line-numbered '${regex}', "
          "got ${rc}\n${out}${err}")
      endif()
      if(out MATCHES "movie frames=")
        message(FATAL_ERROR "structure case ${id}: a refused replay printed a movie summary:\n${out}")
      endif()
    endfunction()
    function(refuse_structure id old new regex)
      string(REPLACE "${old}" "${new}" tampered "${base_text}")
      if(tampered STREQUAL base_text)
        message(FATAL_ERROR "structure case ${id}: substitution did not apply")
      endif()
      set(path "${OUT}/movie-structure-${id}.movie")
      file(WRITE "${path}" "${tampered}")
      expect_structure_fail(${id} "${path}" "${regex}")
    endfunction()
    refuse_structure(version "schway-movie 1" "schway-movie 2" "movie version expected 1")
    refuse_structure(unknown-key "---\n" "bogus key=1\n---\n" "unknown header key")
    refuse_structure(duplicate-key "frames 60 stop=frame\n"
      "frames 60 stop=frame\nframes 60 stop=frame\n" "duplicate header key 'frames'")
    refuse_structure(unknown-body "---\n" "---\nfoo bar\n"
      "frame must be a decimal number")
    refuse_structure(decreasing "1 p1=" "31 p1=" "record frame expected at least")
    refuse_structure(above-cap "30 p1=" "61 p1=" "record frame expected")
    refuse_structure(conflicting "1 p1=digital:U:128,128,128,128 p2=."
      "1 p1=digital:U:128,128,128,128 p2=.\n1 p1=digital:.:128,128,128,128 p2=."
      "input record expected the same snapshot")
    refuse_structure(duplicate-lag "lag 1\n" "lag 1\nlag 1\n" "lag frame expected greater than")
    refuse_structure(out-of-range-lag "lag 1\n" "lag 1000000\n" "lag frame expected 1")
    string(ASCII 255 bad_byte)
    refuse_structure(non-ascii "library " "${bad_byte}library "
      "byte expected printable ASCII")
    refuse_structure(cr-without-lf "---\n" "---\r" "bare CR")
    string(REGEX REPLACE " state=[0-9a-f]+" "" no_state "${base_text}")
    set(no_state_path "${OUT}/movie-structure-no-state.movie")
    file(WRITE "${no_state_path}" "${no_state}")
    expect_structure_fail(no-state "${no_state_path}" "hash state expected 64 hex digits found none")
    string(REPLACE "disc count=0\n" "disc count=1\ndisc 0 sha256=${zeros}\n" disc_text "${base_text}")
    set(disc_state_path "${OUT}/movie-structure-disc-state.movie")
    file(WRITE "${disc_state_path}" "${disc_text}")
    expect_structure_fail(disc-state "${disc_state_path}"
      "hash state expected none for a disc movie")
    set(after_path "${OUT}/movie-structure-after.movie")
    file(WRITE "${after_path}" "${base_text}extra\n")
    expect_structure_fail(after-trailer "${after_path}" "end of file expected after the trailer")
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/pad_counter.exe"
      --replay-movie "${OUT}/no-such-movie.movie"
      RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
    if(NOT rc STREQUAL "1")
      message(FATAL_ERROR "an unreadable movie path expected exit 1, got ${rc}\n${out}${err}")
    endif()
  elseif(CASE STREQUAL "movie_signal")
    if(NOT DEFINED HOOKED OR NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie signal case requires HOOKED, FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    string(REPEAT "[0-9a-f]" 64 digits)
    # A runner built to raise SIGTERM inside frame 5 records the run it actually completed:
    # the header names frame 5 and the signal stop, and the replay must reproduce all three
    # digests. Every movie is generated here; nothing is committed.
    set(movie "${OUT}/signal.movie")
    execute_process(COMMAND ${EMULATOR} ${HOOKED} --exe "${FIXTURES}/gpu_motion.exe"
        --frames 60 --record-movie "${movie}" --hash --hash-audio --hash-state
      RESULT_VARIABLE record_rc OUTPUT_VARIABLE record_out ERROR_VARIABLE record_err)
    if(NOT record_rc STREQUAL "0")
      message(FATAL_ERROR "the cut recording expected exit 0, got ${record_rc}\n"
        "${record_out}${record_err}")
    endif()
    if(NOT EXISTS "${movie}")
      message(FATAL_ERROR "the cut run wrote no movie file")
    endif()
    file(READ "${movie}" movie_text)
    if(NOT movie_text MATCHES "frames 5 stop=signal")
      message(FATAL_ERROR "the cut recording did not stop at frame 5 on the signal:\n${movie_text}")
    endif()
    if(NOT movie_text MATCHES "hash frame=${digits} audio=${digits} state=${digits}")
      message(FATAL_ERROR "the cut recording has no complete hash trailer:\n${movie_text}")
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} --exe "${FIXTURES}/gpu_motion.exe"
        --replay-movie "${movie}" --hash --hash-audio --hash-state
      RESULT_VARIABLE replay_rc OUTPUT_VARIABLE replay_out ERROR_VARIABLE replay_err)
    if(NOT replay_rc STREQUAL "0")
      message(FATAL_ERROR "the cut replay expected exit 0, got ${replay_rc}\n"
        "${replay_out}${replay_err}")
    endif()
    foreach(hash "frame 5 sha256 [0-9a-f]+" "audio sha256 [0-9a-f]+" "state sha256 [0-9a-f]+")
      string(REGEX MATCH "${hash}" record_line "${record_out}")
      string(REGEX MATCH "${hash}" replay_line "${replay_out}")
      if(record_line STREQUAL "" OR NOT record_line STREQUAL replay_line)
        message(FATAL_ERROR "the cut replay '${hash}' line '${replay_line}' differs from the "
          "recording '${record_line}'\n${replay_out}")
      endif()
    endforeach()
  elseif(CASE STREQUAL "movie_disc")
    if(NOT DEFINED BIOS OR NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie disc case requires BIOS, FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    string(REPEAT "[0-9a-f]" 64 digits)
    # The same lid and disc-swap records the disc-control case consumes: the movie records what
    # the run saw, so replay must reproduce the frame and audio digests without a state digest.
    set(inputs "${OUT}/disc-controls.inputs")
    file(WRITE "${inputs}"
      "300 p1=digital:X:128,128,128,128 p2=.\n300 lid=open\n300 disc=1\n300 lid=closed\n")
    set(movie "${OUT}/disc.movie")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot_runner.m3u" --frames 360 --inputs "${inputs}"
        --record-movie "${movie}" --hash --hash-audio
      RESULT_VARIABLE record_rc OUTPUT_VARIABLE record_out ERROR_VARIABLE record_err)
    if(NOT record_rc STREQUAL "0" OR NOT record_out MATCHES "frame 360 sha256 [0-9a-f]+" OR
       NOT record_out MATCHES "audio sha256 [0-9a-f]+")
      message(FATAL_ERROR "the disc recording expected exit 0 and frame-360/audio hashes, got "
        "${record_rc}\n${record_out}${record_err}")
    endif()
    file(READ "${movie}" movie_text)
    if(NOT movie_text MATCHES "disc count=2")
      message(FATAL_ERROR "the disc recording does not carry two playlist members:\n${movie_text}")
    endif()
    if(NOT movie_text MATCHES "content sha256=none")
      message(FATAL_ERROR "a disc recording claimed standalone executable content:\n${movie_text}")
    endif()
    string(REGEX MATCHALL "disc [0-9]+ sha256=[0-9a-f]+" disc_members "${movie_text}")
    list(LENGTH disc_members disc_member_count)
    if(NOT disc_member_count EQUAL 2)
      message(FATAL_ERROR "the disc recording carries ${disc_member_count} member digests, not "
        "two:\n${movie_text}")
    endif()
    if(NOT movie_text MATCHES "lag total=([0-9]+)")
      message(FATAL_ERROR "the disc recording has no lag total:\n${movie_text}")
    endif()
    set(lag_total "${CMAKE_MATCH_1}")
    string(REGEX MATCHALL "lag [0-9]+" lag_markers "${movie_text}")
    list(LENGTH lag_markers lag_marker_count)
    if(lag_marker_count LESS 1 OR NOT lag_total STREQUAL lag_marker_count)
      message(FATAL_ERROR "the disc recording has ${lag_marker_count} lag markers for a total of "
        "${lag_total}:\n${movie_text}")
    endif()
    file(STRINGS "${movie}" disc_trailer REGEX "^hash ")
    list(GET disc_trailer 0 disc_trailer_line)
    if(NOT disc_trailer_line MATCHES "^hash frame=[0-9a-f]+ audio=[0-9a-f]+$")
      message(FATAL_ERROR "the disc trailer is not the two-field shape:\n${disc_trailer_line}")
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot_runner.m3u" --replay-movie "${movie}" --hash --hash-audio
      RESULT_VARIABLE replay_rc OUTPUT_VARIABLE replay_out ERROR_VARIABLE replay_err)
    if(NOT replay_rc STREQUAL "0")
      message(FATAL_ERROR "the disc replay expected exit 0, got ${replay_rc}\n"
        "${replay_out}${replay_err}")
    endif()
    foreach(hash "frame 360 sha256 [0-9a-f]+" "audio sha256 [0-9a-f]+")
      string(REGEX MATCH "${hash}" record_line "${record_out}")
      string(REGEX MATCH "${hash}" replay_line "${replay_out}")
      if(record_line STREQUAL "" OR NOT record_line STREQUAL replay_line)
        message(FATAL_ERROR "the disc replay '${hash}' line '${replay_line}' differs from the "
          "recording '${record_line}'\n${replay_out}")
      endif()
    endforeach()
  elseif(CASE STREQUAL "movie_disc_prefix")
    if(NOT DEFINED BIOS OR NOT DEFINED FIXTURES OR NOT DEFINED OUT)
      message(FATAL_ERROR "runner movie disc prefix case requires BIOS, FIXTURES and OUT")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(movie "${OUT}/disc-prefix.movie")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot_runner.m3u" --frames 360 --record-movie "${movie}"
        --hash --hash-audio
      RESULT_VARIABLE record_rc OUTPUT_VARIABLE record_out ERROR_VARIABLE record_err)
    if(NOT record_rc STREQUAL "0")
      message(FATAL_ERROR "the disc prefix recording expected exit 0, got ${record_rc}\n"
        "${record_out}${record_err}")
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}"
        --disc "${FIXTURES}/disc_boot_runner.m3u" --replay-movie "${movie}" --frames 300 --hash
      RESULT_VARIABLE replay_rc OUTPUT_VARIABLE replay_out ERROR_VARIABLE replay_err)
    if(NOT replay_rc STREQUAL "0" OR NOT replay_out MATCHES "frame 300 sha256 [0-9a-f]+")
      message(FATAL_ERROR "the disc prefix replay expected exit 0 and a frame-300 hash, got "
        "${replay_rc}\n${replay_out}${replay_err}")
    endif()
  elseif(CASE STREQUAL "inputs_controls")
    string(REPEAT "[0-9a-f]" 64 digits)
    function(accept_input_movie name contents frames result_name)
      set(path "${OUT}/runner-input-${name}.txt")
      file(CONFIGURE OUTPUT "${path}" NEWLINE_STYLE UNIX CONTENT "${contents}")
      execute_process(COMMAND ${EMULATOR} ${RUN} --frames ${frames} --hash --hash-state --inputs "${path}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "0" OR NOT out MATCHES "frame ${frames} sha256 ${digits}" OR
         NOT out MATCHES "state sha256 ${digits}")
        message(FATAL_ERROR "valid input '${name}': expected exit 0 and frame/state hashes, "
          "got exit ${rc}\n${out}${err}")
      endif()
      set(${result_name} "${out}" PARENT_SCOPE)
    endfunction()
    function(refuse_input_movie name contents)
      set(path "${OUT}/runner-input-${name}.txt")
      file(CONFIGURE OUTPUT "${path}" NEWLINE_STYLE UNIX CONTENT "${contents}")
      execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash --hash-state --inputs "${path}"
        RESULT_VARIABLE rc OUTPUT_VARIABLE out ERROR_VARIABLE err)
      if(NOT rc STREQUAL "2" OR NOT out STREQUAL "" OR NOT err MATCHES "invalid input movie" OR
         NOT err MATCHES "usage")
        message(FATAL_ERROR "invalid input '${name}': expected bounded usage refusal before output, "
          "got exit ${rc}\n${out}${err}")
      endif()
    endfunction()
    string(CONCAT endpoints "# controller endpoints\r\n"
      "1000000 p1=dualshock:.:0,255,0,255 p2=.\r\n"
      "1 p1=dualshock:UDLRSsTOXQ1234<>M:0,255,0,255 p2=digital:UDLRSsTOXQ1234:128,128,128,128 # frame one\r\n")
    accept_input_movie(endpoints "${endpoints}" 1 endpoints_output)
    string(CONCAT duplicate "2 p1=dualshock:X:128,128,128,128 p2=.\n"
      "2 p1=dualshock:X:128,128,128,128 p2=.\n")
    accept_input_movie(duplicate "${duplicate}" 2 duplicate_output)
    if(NOT duplicate_output MATCHES "frame 2 sha256 ${digits}")
      message(FATAL_ERROR "an identical same-frame record was not accepted")
    endif()
    refuse_input_movie(frame_zero "0 p1=. p2=.\n")
    refuse_input_movie(frame_over "1000001 p1=. p2=.\n")
    refuse_input_movie(frame_overflow "4294967295 p1=. p2=.\n")
    refuse_input_movie(port_zero "1 p0=. p2=.\n")
    refuse_input_movie(port_three "1 p1=. p3=.\n")
    refuse_input_movie(port_order "1 p2=. p1=.\n")
    refuse_input_movie(device "1 p1=analog:.:128,128,128,128 p2=.\n")
    refuse_input_movie(button_symbol "1 p1=digital:Z:128,128,128,128 p2=.\n")
    refuse_input_movie(button_repeat "1 p1=digital:XX:128,128,128,128 p2=.\n")
    string(ASCII 233 non_ascii)
    refuse_input_movie(non_ascii "1 p1=digital:${non_ascii}:128,128,128,128 p2=.\n")
    refuse_input_movie(axis_low "1 p1=dualshock:.:-1,128,128,128 p2=.\n")
    refuse_input_movie(axis_high "1 p1=dualshock:.:256,128,128,128 p2=.\n")
    refuse_input_movie(axis_encoding "1 p1=dualshock:.:1x,128,128,128 p2=.\n")
    refuse_input_movie(missing_axis "1 p1=dualshock:.:128,128,128 p2=.\n")
    string(CONCAT conflicting_frame "2 p1=dualshock:X:128,128,128,128 p2=.\n"
      "2 p1=dualshock:.:128,128,128,128 p2=.\n")
    refuse_input_movie(conflicting_frame "${conflicting_frame}")
    string(CONCAT late_invalid "1 p1=dualshock:X:128,128,128,128 p2=.\n"
      "2 p1=dualshock:.:999,128,128,128 p2=.\n")
    refuse_input_movie(late_invalid "${late_invalid}")
    refuse(--frames 1 --inputs)
    refuse(--frames 1 --inputs "${OUT}/runner-input-endpoints.txt" --inputs "${OUT}/runner-input-endpoints.txt")
    expect_exit(1 "cannot read input movie" --frames 1 --inputs "${OUT}/runner-input-missing.txt")
  elseif(CASE STREQUAL "no_args")
    refuse()
  elseif(CASE STREQUAL "unknown")
    # An option this release does not have, and --help or --version with
    # anything else.
    refuse(--frames 1 --disc x.cue)
    refuse(--frames 1 --help)
    refuse(--version --frames 1)
  elseif(CASE STREQUAL "exe")
    # --exe takes one file, never with --probe, and --tty needs it.
    refuse(--exe)
    refuse(--frames 1 --exe)
    refuse(--exe --hash)
    refuse(--exe a.exe --exe b.exe)
    refuse(--exe a.exe --probe b.exe)
    refuse(--probe b.exe --exe a.exe)
    refuse(--tty)
    refuse(--frames 1 --tty)
    refuse(--bench 1 --tty)
    # --stop-on takes mailbox, once, and needs --exe.
    refuse(--stop-on mailbox)
    refuse(--frames 1 --stop-on mailbox)
    refuse(--exe a.exe --stop-on)
    refuse(--exe a.exe --stop-on exit)
    refuse(--exe a.exe --stop-on mailbox --stop-on mailbox)
    # --trace takes first-fault, once, and needs --exe; --no-stop-on-fault needs --exe.
    refuse(--trace first-fault)
    refuse(--frames 1 --trace first-fault)
    refuse(--exe a.exe --trace)
    refuse(--exe a.exe --trace cpu)
    refuse(--exe a.exe --trace first-fault --trace first-fault)
    refuse(--no-stop-on-fault)
    refuse(--frames 1 --no-stop-on-fault)
  elseif(CASE STREQUAL "exe_missing")
    # A file that is not there, or is not a PS-EXE, exits 1 with a generic
    # reason; private file paths are not echoed and no frame runs.
    expect_exit(1 "schwaystation-run: input: cannot (open|read)" --exe "${OUT}/missing.exe")
    expect_exit(1 "schwaystation-run: input: PS-EXE invalid" --exe "${CMAKE_CURRENT_LIST_FILE}"
      --tty)
  elseif(CASE STREQUAL "positional")
    # This release loads no disc, so a file name is a usage error.
    refuse(--frames 1 game.cue)
    refuse(game.cue)
  elseif(CASE STREQUAL "frame_range")
    refuse(--frames 0)
    refuse(--frames 1000001)
    refuse(--frames 4294967296)
    refuse(--frames -1)
    refuse(--frames 1x)
    refuse(--frames)
    refuse(--hash --frames)
    refuse(--frames 1 --frames 1)
  elseif(CASE STREQUAL "png_syntax")
    # Each malformed or out-of-range --png is refused, whichever order the
    # options come in, and writes nothing.
    file(REMOVE "${OUT}")
    refuse(--frames 5 --png)
    refuse(--frames 5 --png "${OUT}")
    refuse(--frames 5 --png "5:")
    refuse(--frames 5 --png ":${OUT}")
    refuse(--frames 5 --png "0:${OUT}")
    refuse(--frames 5 --png "x:${OUT}")
    refuse(--frames 5 --png "6:${OUT}")
    refuse(--png "6:${OUT}" --frames 5)
    refuse(--frames 5 --png "5:${OUT}" --png "5:${OUT}")
    if(EXISTS "${OUT}")
      message(FATAL_ERROR "a refused --png wrote ${OUT}")
    endif()
  elseif(CASE STREQUAL "region")
    refuse(--frames 1 --region)
    refuse(--frames 1 --region secam)
    refuse(--frames 1 --region NTSC-U)
    refuse(--frames 1 --region ntsc-u --region pal)
  elseif(CASE STREQUAL "machine")
    refuse(--frames 1 --machine)
    refuse(--frames 1 --machine unknown)
    refuse(--frames 1 --machine pu7 --machine pu18)
    foreach(board IN ITEMS pu7 pu8-early pu8-late pu18 pu20 pu22 pu23 pm41 pm41-2)
      execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --region ntsc-u --machine ${board} --hash-state
        RESULT_VARIABLE board_rc OUTPUT_VARIABLE board_out ERROR_VARIABLE board_err)
      if(NOT board_rc STREQUAL "0" OR NOT board_out MATCHES "state sha256 [0-9a-f]+")
        message(FATAL_ERROR "documented machine token ${board} or its GPU pairing was rejected:\n"
          "exit ${board_rc}\n${board_out}${board_err}")
      endif()
    endforeach()
  elseif(CASE STREQUAL "region_auto")
    if(NOT DEFINED BIOS OR NOT EXISTS "${BIOS}" OR
       NOT DEFINED PYTHON3 OR PYTHON3 STREQUAL "")
      message(FATAL_ERROR "auto region test needs the checked BIOS and configured Python 3")
    endif()
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash-state --region auto
      RESULT_VARIABLE auto_fallback_rc OUTPUT_VARIABLE auto_fallback_out ERROR_VARIABLE auto_fallback_err)
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --hash-state --region ntsc-u
      RESULT_VARIABLE ntsc_u_rc OUTPUT_VARIABLE ntsc_u_out ERROR_VARIABLE ntsc_u_err)
    if(NOT auto_fallback_rc STREQUAL "0" OR NOT ntsc_u_rc STREQUAL "0" OR
       NOT auto_fallback_out STREQUAL ntsc_u_out)
      message(FATAL_ERROR "no-hint auto region must retain NTSC-U:\n"
        "auto ${auto_fallback_rc}\n${auto_fallback_out}${auto_fallback_err}\n"
        "NTSC-U ${ntsc_u_rc}\n${ntsc_u_out}${ntsc_u_err}")
    endif()
    file(MAKE_DIRECTORY "${OUT}")
    set(patch_sector4 [==[
from pathlib import Path
import sys
image = bytearray(Path(sys.argv[1]).read_bytes())
start = 4 * 2352 + 24
if start + 2048 > len(image):
    raise SystemExit("disc fixture is too short for sector 4")
sector = bytearray(2048)
marker = b"          Licensed  by          Sony Computer Entertainment Euro pe   "
sector[:len(marker)] = marker
image[start:start + 2048] = sector
Path(sys.argv[2]).write_bytes(image)
]==])
    execute_process(COMMAND "${PYTHON3}" -c "${patch_sector4}"
        "${FIXTURES}/disc_boot.bin" "${OUT}/disc_boot_region.bin"
      RESULT_VARIABLE patch_rc OUTPUT_VARIABLE patch_out ERROR_VARIABLE patch_err)
    if(NOT patch_rc STREQUAL "0")
      message(FATAL_ERROR "could not create the auto-region disc fixture: ${patch_out}${patch_err}")
    endif()
    file(COPY_FILE "${FIXTURES}/disc_boot_track02.bin" "${OUT}/disc_boot_region_track02.bin")
    file(WRITE "${OUT}/disc_boot_region.cue"
      "FILE \"disc_boot_region.bin\" BINARY\n"
      "  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n"
      "FILE \"disc_boot_region_track02.bin\" BINARY\n"
      "  TRACK 02 AUDIO\n    INDEX 00 00:00:00\n    INDEX 01 00:02:00\n")
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${OUT}/disc_boot_region.cue"
        --frames 1 --hash --region auto
      RESULT_VARIABLE auto_rc OUTPUT_VARIABLE auto_out ERROR_VARIABLE auto_err)
    execute_process(COMMAND ${EMULATOR} ${RUN} --bios "${BIOS}" --disc "${OUT}/disc_boot_region.cue"
        --frames 1 --hash --region ntsc-j
      RESULT_VARIABLE override_rc OUTPUT_VARIABLE override_out ERROR_VARIABLE override_err)
    if(NOT auto_rc STREQUAL "0" OR NOT override_rc STREQUAL "0" OR
       NOT auto_err MATCHES "region hint disagreement:.*disc=pal.*exe=ntsc-u; selected=pal" OR
       NOT override_err MATCHES "region hint disagreement:.*disc=pal.*exe=ntsc-u; selected=ntsc-j" OR
       auto_out STREQUAL override_out)
      message(FATAL_ERROR "auto or explicit region selection lost precedence:\n"
        "auto ${auto_rc}\n${auto_out}${auto_err}\n"
        "override ${override_rc}\n${override_out}${override_err}")
    endif()
  elseif(CASE STREQUAL "hash_machine")
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --region ntsc-u --machine pu7 --hash-state
      RESULT_VARIABLE same_a_rc OUTPUT_VARIABLE same_a_out ERROR_VARIABLE same_a_err)
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --region ntsc-u --machine pu7 --hash-state
      RESULT_VARIABLE same_b_rc OUTPUT_VARIABLE same_b_out ERROR_VARIABLE same_b_err)
    execute_process(COMMAND ${EMULATOR} ${RUN} --frames 1 --region ntsc-u --machine pu18 --hash-state
      RESULT_VARIABLE other_rc OUTPUT_VARIABLE other_out ERROR_VARIABLE other_err)
    if(NOT same_a_rc STREQUAL "0" OR NOT same_b_rc STREQUAL "0" OR
       NOT other_rc STREQUAL "0" OR NOT same_a_out STREQUAL same_b_out OR
       same_a_out STREQUAL other_out OR NOT same_a_out MATCHES "state sha256 [0-9a-f]+")
      message(FATAL_ERROR "machine profiles did not hash deterministically and distinctly:\n"
        "pu7 A ${same_a_rc}\n${same_a_out}${same_a_err}\n"
        "pu7 B ${same_b_rc}\n${same_b_out}${same_b_err}\n"
        "pu18 ${other_rc}\n${other_out}${other_err}")
    endif()
  elseif(CASE STREQUAL "png_file")
    # The decode check runs first, so the pinned digest is only ever
    # compared for a file whose IHDR and every pixel are already known good.
    file(REMOVE "${OUT}")
    expect_exit(0 "^$" --frames 5 --png "5:${OUT}")
    execute_process(COMMAND ${EMULATOR} ${DECODE} png_file "${OUT}" RESULT_VARIABLE rc
      OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc STREQUAL "0")
      message(FATAL_ERROR "the PNG does not decode to the card (exit ${rc})\n${out}")
    endif()
    file(SHA256 "${OUT}" sha256)
    if(NOT sha256 STREQUAL EXPECTED)
      message(FATAL_ERROR "PNG SHA-256 mismatch: expected ${EXPECTED} got ${sha256}")
    endif()
  else()
    message(FATAL_ERROR "unknown CASE '${CASE}'")
  endif()
  return()
endif()

# Every command that starts the runner goes through the build's
# CMAKE_CROSSCOMPILING_EMULATOR, so an emulated lane runs its own guest binary.
set(runner_cmd ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-run>)

# Fault prevented: the runner's printed card hash, the line hosts and CI
# compare, drifts from the pinned card or differs on another platform.
schway_add_test(NAME runner.hash
  COMMAND ${runner_cmd} --frames 60 --hash
  PASS_REGEX "frame 60 sha256 ${SCHWAYSTATION_TESTCARD_SHA256}"
  LABELS portable runner TIMEOUT 30)

# Fault prevented: a card that does not move, so the frame hash cannot tell
# frame 5 from frame 60.
schway_add_test(NAME runner.hash.frame5
  COMMAND ${runner_cmd} --frames 5 --hash
  PASS_REGEX "frame 5 sha256 ${SCHWAYSTATION_TESTCARD_SHA256_FRAME5}"
  LABELS portable runner TIMEOUT 30)

# Fault prevented: --region not reaching the frame the host sees.
schway_add_test(NAME runner.hash.ntsc_j
  COMMAND ${runner_cmd} --frames 60 --hash --region ntsc-j
  PASS_REGEX "frame 60 sha256 ${SCHWAYSTATION_TESTCARD_SHA256_NTSC_J}"
  LABELS portable runner TIMEOUT 30)
schway_add_test(NAME runner.hash.pal
  COMMAND ${runner_cmd} --frames 60 --hash --region pal
  PASS_REGEX "frame 60 sha256 ${SCHWAYSTATION_TESTCARD_SHA256_PAL}"
  LABELS portable runner TIMEOUT 30)

# Fault prevented: a lane whose hashes are never compared with the others.
# Writes build/<preset>/hashes.txt, the file CI collects from every lane and
# compares byte for byte.
# run 43671490171: macOS x64 hit 120 s; run 43665013436 passed in 105.81 s. Raise to 240 s.
string(REPLACE ";" "$<SEMICOLON>" runner_emulator "${CMAKE_CROSSCOMPILING_EMULATOR}")
set(runner_hashes ${PROJECT_SOURCE_DIR}/tests/cmake/hashes.cmake)
set(runner_fixtures_arg "")
if(SCHWAYSTATION_FIXTURES)
  set(runner_fixtures_arg -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures)
  cmake_language(DEFER CALL set_property TEST runner.hashes_file APPEND PROPERTY FIXTURES_REQUIRED disc_fmv_predicates)
endif()
schway_add_test(NAME runner.hashes_file
  COMMAND ${CMAKE_COMMAND} -DMODE=write -DRUN=$<TARGET_FILE:schwaystation-run>
    "-DEMULATOR=${runner_emulator}" ${runner_fixtures_arg} -DOUT=${PROJECT_BINARY_DIR}
    -P ${runner_hashes}
  LABELS portable runner TIMEOUT 240)

# Fault prevented: a comparison that passes lanes which differ, or a lane
# that silently drops out. All eight files must match, a missing eighth must
# fail, and a different eighth must fail even when the first seven match.
set(runner_fixture ${PROJECT_BINARY_DIR}/tests/hashes)
set(runner_files "")
foreach(lane linux-x64 linux-arm64 macos-x64 macos-arm64 windows-x64 windows-arm64 be32 wasm32)
  file(WRITE ${runner_fixture}/${lane}.txt "frame 60 sha256 00\n")
  list(APPEND runner_files ${runner_fixture}/${lane}.txt)
endforeach()
string(REPLACE ";" "$<SEMICOLON>" runner_compare_files "${runner_files}")
schway_add_test(NAME runner.hashes_compare.eight
  COMMAND ${CMAKE_COMMAND} "-DFILES=${runner_compare_files}" -DCOUNT=8 -DMODE=compare -P ${runner_hashes}
  LABELS runner TIMEOUT 10)
list(POP_BACK runner_files)
file(WRITE ${runner_fixture}/b.txt "frame 60 sha256 01\n")
# CMake wraps long messages, so the regexes allow a break between words.
foreach(case IN ITEMS "count;;expected 8 files,[^/]*got 7" "byte;b.txt;b.txt[^/]*differs")
  list(GET case 0 name)
  list(GET case 1 eighth)
  list(GET case 2 regex)
  set(files ${runner_files})
  if(eighth)
    list(APPEND files ${runner_fixture}/${eighth})
  endif()
  string(REPLACE ";" "\\;" files "${files}")
  set(cmd ${CMAKE_COMMAND} "-DFILES=${files}" -DCOUNT=8 -DMODE=compare -P ${runner_hashes})
  string(REPLACE ";" "$<SEMICOLON>" cmd "${cmd}")
  schway_add_test(NAME runner.hashes_compare.${name}.self_test
    COMMAND ${CMAKE_COMMAND} "-DCMD=${cmd}" -DCODE=1 "-DREGEX=${regex}"
      -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
    LABELS runner TIMEOUT 10)
endforeach()

# The PNG encoder and its checksums, checked by an independent parse, and the
# shared converter's known answers. The same program decodes the runner's PNG
# for runner.png_file.
add_executable(schwaystation-test-runner
  ${CMAKE_CURRENT_LIST_DIR}/test_png.c
  ${PROJECT_SOURCE_DIR}/runner/png.c
  ${PROJECT_SOURCE_DIR}/runner/crc32.c
  ${PROJECT_SOURCE_DIR}/runner/frame_hash.c
  ${PROJECT_SOURCE_DIR}/runner/sha256.c)
target_include_directories(schwaystation-test-runner PRIVATE ${PROJECT_SOURCE_DIR}/src)
target_link_libraries(schwaystation-test-runner PRIVATE schwaystation::schwaystation
  schwaystation-host)
set_target_properties(schwaystation-test-runner PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-runner)

add_executable(schwaystation-test-cheats ${CMAKE_CURRENT_LIST_DIR}/cheats.c)
target_link_libraries(schwaystation-test-cheats PRIVATE
  schwaystation::schwaystation schwaystation-host)
set_target_properties(schwaystation-test-cheats PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-cheats)

# The region precedence resolver is deliberately host-only and has no runner,
# disc-image or core dependency, so the table test links only this module.
add_executable(schwaystation-test-region-probe
  ${CMAKE_CURRENT_LIST_DIR}/test_region_probe.c
  ${PROJECT_SOURCE_DIR}/runner/region.c)
target_include_directories(schwaystation-test-region-probe PRIVATE
  ${PROJECT_SOURCE_DIR}/include ${PROJECT_BINARY_DIR}/generated ${PROJECT_SOURCE_DIR}/runner)
set_target_properties(schwaystation-test-region-probe PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-region-probe)

# Fault prevented: an encoder whose chunk CRCs, Adler-32 or stored blocks are
# wrong, so a viewer or the RetroArch compare rejects or misreads the file.
schway_add_test(NAME runner.png
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-runner> png
  LABELS portable runner TIMEOUT 10)

# Fault prevented: a wrong 15-bit to XRGB8888 rule. The runner's PNG and the
# libretro core share the converter, so comparing them cannot catch it.
schway_add_test(NAME runner.xrgb8888
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-runner> xrgb8888
  LABELS portable runner TIMEOUT 10)

foreach(case rgb24 video_bounds native_hash)
  schway_add_test(NAME runner.${case}
    COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-runner> ${case}
    LABELS portable runner TIMEOUT 10)
endforeach()

string(REPLACE ";" "|" runner_emulator_bars "${CMAKE_CROSSCOMPILING_EMULATOR}")
set(runner_check ${CMAKE_COMMAND} -DRUN=$<TARGET_FILE:schwaystation-run>
  "-DEMULATOR=${runner_emulator_bars}")

set(runner_disc_playlist ${PROJECT_BINARY_DIR}/fixtures/disc_boot_runner.m3u)
# Fault prevented: board identity is omitted from or destabilizes the saved state hash.
schway_add_test(NAME runner.hash.machine
  COMMAND ${runner_check} -DCASE=hash_machine -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: a platform-native newline changes a generated fixture hash
# between CI lanes even though each lane parses the same playlist entries.
file(CONFIGURE OUTPUT "${runner_disc_playlist}" CONTENT "disc_boot.cue\ndisc_boot_playlist.cue\n"
  NEWLINE_STYLE UNIX)
set(runner_disc_input_script ${PROJECT_BINARY_DIR}/tests/runner-disc-controls.inputs)
file(MAKE_DIRECTORY "${PROJECT_BINARY_DIR}/tests")
file(WRITE "${runner_disc_input_script}"
  "300 p1=digital:X:128,128,128,128 p2=.\n300 lid=open\n300 disc=1\n300 lid=closed\n")
if(TARGET schwaystation-disc-fixtures)
  add_dependencies(schwaystation-test-runner-disc schwaystation-disc-fixtures)
endif()

# The API probe proves a closed-lid rejection leaves the copied host TOC intact,
# and that an open-lid swap installs the second provider descriptor.
schway_add_test(NAME runner.disc.api
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-runner-disc>
    ${runner_disc_playlist}
  LABELS portable runner TIMEOUT 15)

file(MAKE_DIRECTORY ${PROJECT_BINARY_DIR}/tests/runner-disc-chd)
file(WRITE ${PROJECT_BINARY_DIR}/tests/runner-disc-chd/invalid.chd "not a CHD image\n")
# Fault prevented: CHD callbacks or TOC differ from equivalent CUE sectors,
# or a closed-lid / rejected provider operation mutates the selected disc.
schway_add_test(NAME runner.disc.api.chd
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-runner-disc>
    chd ${PROJECT_BINARY_DIR}/fixtures/disc_boot.cue
    ${PROJECT_BINARY_DIR}/fixtures/disc_boot.chd
    ${PROJECT_BINARY_DIR}/tests/runner-disc-chd/invalid.chd
    $<BOOL:${SCHWAYSTATION_CHD}>
  LABELS portable runner TIMEOUT 30)
set_tests_properties(runner.disc.api.chd PROPERTIES
  FIXTURES_REQUIRED "disc_media_preflight;compat_features_preflight")

# Fault prevented: frame-indexed script application that skips the selected boundary or fails to
# apply the controller edge, eject, playlist selection, or final lid close.
schway_add_test(NAME runner.inputs.disc_apply
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-runner-disc>
    ${runner_disc_playlist} ${runner_disc_input_script}
  LABELS portable runner TIMEOUT 15)

schway_add_test(NAME runner.disc.load
  COMMAND ${runner_check} -DCASE=disc_load -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests
    -DHOOKED=$<TARGET_FILE:schwaystation-run-test> -DPYTHON3=${Python3_EXECUTABLE}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)

# Fault prevented: CHD probing or guest sectors disagree with equivalent CUE
# input, card identity aliases, or CHD-off builds accept an image without their
# explicit unsupported result.
schway_add_test(NAME runner.disc.chd
  COMMAND ${runner_check} -DCASE=disc_load -DCHD_ONLY=ON
    -DCHD_ENABLED=$<BOOL:${SCHWAYSTATION_CHD}>
    -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests/runner-disc-chd
    -DHOOKED=$<TARGET_FILE:schwaystation-run-test> -DPYTHON3=${Python3_EXECUTABLE}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)
set_tests_properties(runner.disc.chd PROPERTIES
  FIXTURES_REQUIRED "disc_media_preflight;compat_features_preflight")

# Fault prevented: runner PBP probing, guest sectors and save identity differ from the owned
# single-track CUE source, or malformed/unsupported input reaches guest execution.
schway_add_test(NAME runner.disc.pbp
  COMMAND ${runner_check} -DCASE=disc_pbp -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests
    -DHOOKED=$<TARGET_FILE:schwaystation-run-test> -DPYTHON3=${Python3_EXECUTABLE}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)
set_tests_properties(runner.disc.pbp PROPERTIES FIXTURES_REQUIRED "disc_pbp_preflight")

schway_add_test(NAME runner.disc.probe
  COMMAND ${runner_check} -DCASE=disc_probe -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-disc-probe -DPYTHON3=${Python3_EXECUTABLE}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: the BIOS boot mode silently bypassing normal startup, skipping the
# shell for arbitrary or BIOS-free content, or changing the standalone EXE stub path.
foreach(mode IN ITEMS full fast invalid)
  schway_add_test(NAME runner.boot.${mode}
    COMMAND ${runner_check} -DCASE=boot_${mode}
      -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
      -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests
      -DHELLO_EXE=${PROJECT_BINARY_DIR}/fixtures/hello.exe
      -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS portable runner TIMEOUT 180)
  set_tests_properties(runner.boot.${mode} PROPERTIES
    FIXTURES_REQUIRED "disc_legacy_preflight;disc_legacy_parity")
endforeach()

# Fault prevented: a normal BIOS-disc boot cannot opt into the existing bounded trace API, or its tail
# changes emulated frame/audio output and cap behavior is confused with the test mailbox.
schway_add_test(NAME runner.disc.trace
  COMMAND ${runner_check} -DCASE=disc_trace -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFAULT_EXE=${SCHWAYSTATION_FIXTURES_DIR}/exc_matrix.exe
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)
set_tests_properties(runner.disc.trace PROPERTIES
  FIXTURES_REQUIRED "disc_legacy_preflight;disc_legacy_parity")

# Fault prevented: the test-hook race trace not exposing the guest interrupt state and GPU beam at
# each interval, so a missed vblank edge cannot be told from an unserviced IRQ or a post-vblank stall.
schway_add_test(NAME runner.disc.race_trace
  COMMAND ${runner_check} -DCASE=race_trace -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DRUN_HOOKED=$<TARGET_FILE:schwaystation-run-test>
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)
set_tests_properties(runner.disc.race_trace PROPERTIES
  FIXTURES_REQUIRED "disc_legacy_preflight;disc_legacy_parity")

# Fault prevented: an aggregate-only device-register histogram that prints guest fields or bytes, is
# non-deterministic, is accepted outside a bounded BIOS-disc run, or changes the frame/audio output.
schway_add_test(NAME runner.disc.iohist
  COMMAND ${runner_check} -DCASE=disc_iohist -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)
set_tests_properties(runner.disc.iohist PROPERTIES
  FIXTURES_REQUIRED "disc_legacy_preflight;disc_legacy_parity")

# Fault prevented: a whole-run cumulative histogram that is tail-bounded instead of whole-run, prints
# guest fields or bytes, is non-deterministic, omits the KSEG1 GP1 writes from the GPU value table, or
# is accepted outside a bounded BIOS-disc run.
schway_add_test(NAME runner.disc.iohist_cumulative
  COMMAND ${runner_check} -DCASE=disc_iohist_cumulative -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)
set_tests_properties(runner.disc.iohist_cumulative PROPERTIES
  FIXTURES_REQUIRED "disc_legacy_preflight;disc_legacy_parity")

set(runner_disc_legacy_timeout 120)
if(SCHWAYSTATION_INVENTORY STREQUAL "asan")
  set(runner_disc_legacy_timeout 240)
elseif(SCHWAYSTATION_OS STREQUAL "macos" AND SCHWAYSTATION_ARCH STREQUAL "x64")
  set(runner_disc_legacy_timeout 240)
elseif(CMAKE_SYSTEM_PROCESSOR STREQUAL "powerpc")
  # run 45086798403: QEMU-PPC timed out at the 960 s cap under guest-test contention; scale 8 makes this 32 min.
  set(runner_disc_legacy_timeout 240)
endif()
schway_add_test(NAME runner.disc.legacy
  COMMAND ${runner_check} -DCASE=disc_legacy -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests
    -DHOOKED=$<TARGET_FILE:schwaystation-run-test>
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT ${runner_disc_legacy_timeout})
set_tests_properties(runner.disc.legacy PROPERTIES
  FIXTURES_REQUIRED "disc_legacy_preflight;disc_legacy_parity")

schway_add_test(NAME runner.disc.unsupported
  COMMAND ${runner_check} -DCASE=disc_unsupported
    -DCHD_ENABLED=$<BOOL:${SCHWAYSTATION_CHD}> -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests
    -DPYTHON3=${Python3_EXECUTABLE}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: a state hash that is unstable, malformed or blind to the frames run, so devices
# a test-card frame cannot show are not compared across lanes.
schway_add_test(NAME runner.hash_state
  COMMAND ${runner_check} -DCASE=hash_state -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Released memory reads stay exercised while cheat parsing and ordering are
# added by later phase plans.
schway_add_test(NAME runner.cheats.memory_read
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-cheats> memory-read
  LABELS portable runner TIMEOUT 30)
foreach(case parser bounds order)
  schway_add_test(NAME runner.cheats.${case}
    COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-cheats> ${case}
    LABELS portable runner TIMEOUT 30)
endforeach()

# Fault prevented: runner options or state hashes silently claim unsupported
# patch and cheat behavior.
schway_add_test(NAME runner.cheats.cli
  COMMAND ${runner_check} -DCASE=cheats_cli -DPYTHON3=${Python3_EXECUTABLE}
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-cheats -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)
schway_add_test(NAME runner.cheats.hash
  COMMAND ${runner_check} -DCASE=cheats_hash -DOUT=${PROJECT_BINARY_DIR}/tests/runner-cheats
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)
schway_add_test(NAME runner.patch.cli
  COMMAND ${runner_check} -DCASE=patch_cli -DRUN=$<TARGET_FILE:schwaystation-run>
    -DRUN_HOOKED=$<TARGET_FILE:schwaystation-run-test>
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-patch-cli -DPYTHON3=${Python3_EXECUTABLE}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: a movie applied after the frame latch, rejected after execution starts, or
# changes the content-free frame instead of the serialized latched input state.
schway_add_test(NAME runner.inputs.script
  COMMAND ${runner_check} -DCASE=inputs_script -DOUT=${PROJECT_BINARY_DIR}/tests
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: malformed frame, port, button, axis, ordering, or encoding values reaching the core.
schway_add_test(NAME runner.inputs.controls
  COMMAND ${runner_check} -DCASE=inputs_controls -DOUT=${PROJECT_BINARY_DIR}/tests
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

schway_add_test(NAME runner.inputs.disc_controls
  COMMAND ${runner_check} -DCASE=inputs_disc_controls -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DINPUTS=${runner_disc_input_script}
    -DOUT=${PROJECT_BINARY_DIR}/tests
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 300)

# Fault prevented: the reference PNG the RetroArch screenshot is compared
# with changes bytes (converter, layout or encoder) while the frame hash
# still passes, or no longer shows the card.
schway_add_test(NAME runner.png_file
  COMMAND ${runner_check} -DCASE=png_file -DOUT=${PROJECT_BINARY_DIR}/tests/card.png
    -DDECODE=$<TARGET_FILE:schwaystation-test-runner> -DEXPECTED=${SCHWAYSTATION_TESTCARD_PNG_SHA256}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: a command line that runs something it should refuse, so a
# CI step hashes a frame nobody asked for: no arguments, an option this
# release lacks, a file name, --exe or --tty misused, a frame count out of
# range or missing, a malformed or out-of-range --png, or an unknown region.
foreach(case no_args unknown positional exe frame_range png_syntax region machine)
  schway_add_test(NAME runner.usage.${case}
    COMMAND ${runner_check} -DCASE=${case} -DOUT=${PROJECT_BINARY_DIR}/tests/refused.png
      -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS portable runner TIMEOUT 30)
endforeach()

# Fault prevented: serial, disc licence and executable hints are resolved in
# priority order while every disagreement remains visible to diagnostics.
schway_add_test(NAME runner.region.probe
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-region-probe>
  LABELS portable runner TIMEOUT 10)

# Fault prevented: default auto region or explicit override ignores resolved identity.
schway_add_test(NAME runner.region.auto
  COMMAND ${runner_check} -DCASE=region_auto -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests/runner-region-auto
    -DPYTHON3=${Python3_EXECUTABLE} -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# The bench statistics and the stop flag, tested directly, and a runner built
# with a hook that raises SIGTERM from inside frame 5.
add_executable(schwaystation-test-bench
  ${CMAKE_CURRENT_LIST_DIR}/test_runner.c
  ${PROJECT_SOURCE_DIR}/runner/bench.c
  ${PROJECT_SOURCE_DIR}/runner/sha256.c
  ${PROJECT_SOURCE_DIR}/runner/stop.c)
set_target_properties(schwaystation-test-bench PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-bench)

# Fault prevented: an audio hash that omits PCM samples, depends on drain
# partitioning, or treats a silent run as nonzero.
set(runner_audio_check ${runner_check} -DUNIT=$<TARGET_FILE:schwaystation-test-bench>)
if(SCHWAYSTATION_FIXTURES)
  list(APPEND runner_audio_check -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures)
endif()
# run 43657441300: macOS x64 hit the 60 s bound (1 sample); provisional 120 s.
schway_add_test(NAME runner.audio.hash
  COMMAND ${runner_audio_check} -DCASE=audio_hash -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 120)

add_executable(schwaystation-test-run-stop ${SCHWAYSTATION_RUNNER_SOURCES})
target_include_directories(schwaystation-test-run-stop PRIVATE ${SCHWAYSTATION_RUNNER_INCLUDE}
  ${PROJECT_SOURCE_DIR}/src)
target_link_libraries(schwaystation-test-run-stop PRIVATE schwaystation::schwaystation
  schwaystation-host schwaystation_disc_image schwaystation_pbp_miniz)
target_compile_definitions(schwaystation-test-run-stop PRIVATE _POSIX_C_SOURCE=200809L
  SCHWAY_RUN_RAISE_AT=5 SCHWAY_RUN_TEST_HOOKS=1 SCHWAY_HOST_CARD_TESTING=1)
set_target_properties(schwaystation-test-run-stop PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-run-stop)

# Fault prevented: the audio drain's failure is reported as success or a hash
# mismatch, and invalid CLI combinations are mistaken for run failures.
schway_add_test(NAME runner.audio.failures
  COMMAND ${runner_check} -DHOOKED=$<TARGET_FILE:schwaystation-test-run-stop>
    -DCASE=audio_failures -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

set(bench_check ${runner_check} -DUNIT=$<TARGET_FILE:schwaystation-test-bench>)

# Fault prevented: a percentile that interpolates, picks the wrong rank or
# reads unsorted samples, so the report names a time no frame took.
schway_add_test(NAME runner.bench.percentile
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-bench> percentile
  LABELS bench portable runner TIMEOUT 10)

# Fault prevented: hostile guest terminal control bytes reaching the user's terminal.
schway_add_test(NAME runner.tty_sanitize
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-bench> tty_sanitize
  LABELS portable runner TIMEOUT 10)

# Fault prevented: a bench report missing a line, out of order or not in
# whole units, so a script reading it misreads the times.
schway_add_test(NAME runner.bench.format
  COMMAND ${bench_check} -DCASE=bench_format
    -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DSCRIPT=${PROJECT_SOURCE_DIR}/tests/fixtures/race-entry.inputs
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS bench portable runner TIMEOUT 30)

# Fault prevented: a sample count whose buffer size wraps to a small
# allocation, so the frame loop writes past it.
schway_add_test(NAME runner.bench.bytes
  COMMAND ${bench_check} -DCASE=bench_bytes -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS bench portable runner TIMEOUT 30)

# Fault prevented: SIGINT or SIGTERM killing the run mid-frame or losing the
# output already asked for, so an interrupted CI job reports nothing.
schway_add_test(NAME runner.stop
  COMMAND ${bench_check} -DHOOKED=$<TARGET_FILE:schwaystation-test-run-stop>
    -DEXPECTED=${SCHWAYSTATION_TESTCARD_SHA256_FRAME5} -DCASE=stop -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: completed card generations are not flushed on normal exit or after a clean
# SIGTERM, or an unchanged slot is needlessly replaced.
set(runner_cards_check ${runner_check} -DHOOKED=$<TARGET_FILE:schwaystation-test-run-stop>
  -DEXPECTED=${SCHWAYSTATION_TESTCARD_SHA256_FRAME5} -DOUT=${PROJECT_BINARY_DIR}/tests
  -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures)
foreach(case controls persistence sigterm)
  schway_add_test(NAME runner.cards.${case}
    COMMAND ${runner_cards_check} -DCASE=cards_${case} -P ${CMAKE_CURRENT_LIST_FILE}
    LABELS portable runner TIMEOUT 60)
endforeach()

# Fault prevented: runner card paths or protocol state alias across adapter sockets.
schway_add_test(NAME runner.cards.multitap
  COMMAND ${runner_cards_check} -DOUT=${PROJECT_BINARY_DIR}/tests/runner-cards-multitap
    -DCASE=cards_multitap -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# Fault prevented: saving at frame N and loading that state does not continue
# the run to the same visible frame and state hashes, or the card files drift.
schway_add_test(NAME runner.continue
  COMMAND ${runner_check} -DCASE=continue
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-continue
    -DPYTHON3=${Python3_EXECUTABLE}
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)

# Fault prevented: a runner that exits 0 after failing to write a file, or
# calls a failure a usage error.
set(runner_failure_cmd ${runner_cmd} --frames 1 --png "1:${PROJECT_BINARY_DIR}/tests/missing/x.png")
string(REPLACE ";" "$<SEMICOLON>" runner_failure_cmd "${runner_failure_cmd}")
schway_add_test(NAME runner.exit.failure
  COMMAND ${CMAKE_COMMAND} "-DCMD=${runner_failure_cmd}" -DCODE=1 "-DREGEX=cannot write"
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS portable runner TIMEOUT 30)

# Fault prevented: a missing or invalid --exe file that is run anyway, or that
# is reported as a usage error, so a CI step passes on nothing.
schway_add_test(NAME runner.exe.missing
  COMMAND ${runner_check} -DCASE=exe_missing -DOUT=${PROJECT_BINARY_DIR}/tests
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 30)

# The version-1 movie text module, tested directly: it links the formatter, the strict reader and
# the shared input grammar with no instance.
add_executable(schwaystation-test-movie
  ${CMAKE_CURRENT_LIST_DIR}/test_movie.c
  ${PROJECT_SOURCE_DIR}/runner/movie.c
  ${PROJECT_SOURCE_DIR}/runner/inputs.c)
target_include_directories(schwaystation-test-movie PRIVATE
  ${PROJECT_SOURCE_DIR}/src ${PROJECT_SOURCE_DIR}/runner)
target_link_libraries(schwaystation-test-movie PRIVATE
  schwaystation::schwaystation schwaystation_disc_image)
set_target_properties(schwaystation-test-movie PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-movie)

# The PJM importer, tested directly: it links the reader and the shared input grammar with no core
# instance.
add_executable(schwaystation-test-import
  ${CMAKE_CURRENT_LIST_DIR}/test_import.c
  ${PROJECT_SOURCE_DIR}/runner/import.c
  ${PROJECT_SOURCE_DIR}/runner/inputs.c)
target_include_directories(schwaystation-test-import PRIVATE
  ${PROJECT_SOURCE_DIR}/src ${PROJECT_SOURCE_DIR}/runner)
target_link_libraries(schwaystation-test-import PRIVATE
  schwaystation::schwaystation schwaystation_disc_image schwaystation_pbp_miniz)
set_target_properties(schwaystation-test-import PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-import)

# Fault prevented: a movie whose header, body, lag markers or trailer drift from what the reader
# accepts, or a shared-grammar line that does not parse back to the same snapshot.
schway_add_test(NAME runner.movie.format
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-movie>
  LABELS portable runner TIMEOUT 10)

# Fault prevented: a movie summary whose integer time drifts from the core's own frame rate, prints
# more than once, or reports a replayed lag count as zero, or an input display that floods the log,
# fires without the flag, or prints the struct-order axes.
schway_add_test(NAME runner.movie.display
  COMMAND ${runner_check} -DCASE=movie_display -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie-display -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)

# Fault prevented: a recording whose header key set, consumed body, determinism or trailer drifts
# from the published movie contract, or an idle run that synthesises an input record it never
# consumed.
schway_add_test(NAME runner.movie.record
  COMMAND ${runner_check} -DCASE=movie_record -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)

# Fault prevented: a replay that runs a frame before the movie is validated or its identities match,
# accepts an overlapping input source or state start, replays the wrong length, compares the trailer
# on a prefix, or skips the lag markers and trailer digests.
schway_add_test(NAME runner.movie.replay
  COMMAND ${runner_check} -DCASE=movie_replay -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie-replay -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)

# Fault prevented: a replay that accepts a tampered BIOS, disc, revision, state format, trailer
# digest or lag total instead of returning a named exit 9, or a profile disagreement that overrides
# the recording silently.
schway_add_test(NAME runner.movie.identity
  COMMAND ${runner_check} -DCASE=movie_identity -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie-identity -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 300)
set_tests_properties(runner.movie.identity PROPERTIES
  FIXTURES_REQUIRED "disc_legacy_preflight;disc_legacy_parity")

# Fault prevented: a structurally invalid movie that runs a frame, is reported without a line
# number, or a missing file that is called a rejected movie instead of an I/O failure.
schway_add_test(NAME runner.movie.structure
  COMMAND ${runner_check} -DCASE=movie_structure -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie-structure -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)

# Fault prevented: a SIGTERM cut between whole frames loses the frame it completed or the
# recording it was asked to finalise, so a truncated movie cannot replay to the same hashes.
schway_add_test(NAME runner.movie.signal
  COMMAND ${runner_check} -DCASE=movie_signal -DHOOKED=$<TARGET_FILE:schwaystation-test-run-stop>
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 180)

# Fault prevented: a disc movie that loses a playlist member digest or a lag marker, writes a
# state digest it cannot replay, or a replay of a disc recording that drifts from the recording.
schway_add_test(NAME runner.movie.disc
  COMMAND ${runner_check} -DCASE=movie_disc
    -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 300)

# Fault prevented: a prefix replay that runs past its own length, compares the whole-run trailer,
# or fails to replay a 300-frame prefix of a 360-frame disc movie. A separate case keeps each
# inside the 300 s bound instead of booting the disc three times in one test.
schway_add_test(NAME runner.movie.disc_prefix
  COMMAND ${runner_check} -DCASE=movie_disc_prefix
    -DBIOS=${PROJECT_BINARY_DIR}/openbios/openbios-fast.bin
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures -DOUT=${PROJECT_BINARY_DIR}/tests/runner-movie
    -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 300)

# Fault prevented: a PJM translation that maps a source record to the wrong frame, reorders the
# axes, or stops an imported run from recording and replaying the same frame, audio and state
# hashes, or accepts a second input source beside the import.
# The case runs the 1501-frame schedule four times (native, imported, record, replay). Measured
# 230.68 s on macos-x64 and 1544.45 s on the be32 media shard (runs 49919984839), so 420 s is 1.8x
# the native figure and 2.2x the be32 worst case after the lane's eight-times scale.
schway_add_test(NAME runner.import.pjm
  COMMAND ${runner_check} -DCASE=import_pjm
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DINPUTS=${PROJECT_SOURCE_DIR}/tests/fixtures/playable.inputs
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-import-pjm
    -DPYTHON3=${Python3_EXECUTABLE} -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 420)

# Fault prevented: a BK2 Input Log mapped to the wrong frame, a LogKey name mapped by column
# position instead of by name, a savestate-anchored zip accepted, or an imported run that cannot
# record and replay the same frame, audio and state hashes.
# The heaviest case in the suite. Measured 404.79 s on macos-x64 and 2319.95 s on the be32 media
# shard (run 49919984839); the previous 420 s base left 15 s of headroom on macos-x64 and the lane
# timed out there and on be32 (run 49931325370) when the host pool ran 1.65x slower. 600 s is 1.48x
# the native figure and 4800 s after the lane's eight-times scale is 1.25x the be32 worst case.
schway_add_test(NAME runner.import.bk2
  COMMAND ${runner_check} -DCASE=import_bk2
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DINPUTS=${PROJECT_SOURCE_DIR}/tests/fixtures/playable.inputs
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-import-bk2
    -DPYTHON3=${Python3_EXECUTABLE} -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 600)

# Fault prevented: a savestate-anchored, unsupported, malformed, truncated or oversized PJM or BK2
# that imports instead of refusing by name, or a refusal that runs a frame or reports out of memory.
schway_add_test(NAME runner.import.refusals
  COMMAND ${runner_check} -DCASE=import_refusals
    -DFIXTURES=${PROJECT_BINARY_DIR}/fixtures
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-import-refusals
    -DPYTHON3=${Python3_EXECUTABLE} -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 120)

# Fault prevented: two input sources accepted at once, an import or replay accepted without
# --frames, or --record-movie refused when it accompanies an import.
schway_add_test(NAME runner.import.cli
  COMMAND ${runner_check} -DCASE=import_cli
    -DOUT=${PROJECT_BINARY_DIR}/tests/runner-import-cli
    -DPYTHON3=${Python3_EXECUTABLE} -P ${CMAKE_CURRENT_LIST_FILE}
  LABELS portable runner TIMEOUT 60)

# Fault prevented: a PJM header, flag, controller type, button mask, control byte or record size
# that parses instead of refusing, a record mapped to the wrong frame, or an analog value placed in
# the wrong struct axis slot.
schway_add_test(NAME runner.import.unit
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-import>
  LABELS portable runner TIMEOUT 10)

# The trace record formatter, tested directly: it links the formatter alone, with no instance.
add_executable(schwaystation-test-trace-format
  ${CMAKE_CURRENT_LIST_DIR}/test_trace.c
  ${PROJECT_SOURCE_DIR}/runner/trace.c)
target_link_libraries(schwaystation-test-trace-format PRIVATE schwaystation::schwaystation)
set_target_properties(schwaystation-test-trace-format PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/tests)
schway_warnings(schwaystation-test-trace-format)

# Fault prevented: a trace line whose fields, order, hex width or event and device names drift from
# what docs/runner.md says, so a script that reads the tail misparses it. One golden line per event.
schway_add_test(NAME runner.trace.golden
  COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-trace-format>
  LABELS portable runner TIMEOUT 10)

# Fault prevented: a documented exit status that differs from what the runner returns. --help's
# table and docs/runner.md's must match line for line, in either direction; the self test checks a
# copy of the page without the hang row, which must fail naming that row.
set(runner_doc ${PROJECT_SOURCE_DIR}/docs/runner.md)
set(runner_doc_copy ${PROJECT_BINARY_DIR}/tests/runner_without_hang.md)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${runner_doc})
file(READ ${runner_doc} runner_doc_text)
string(REGEX REPLACE "\n  8  hang[^\n]*" "" runner_doc_text "${runner_doc_text}")
file(WRITE ${runner_doc_copy} "${runner_doc_text}")
schway_add_test(NAME runner.exit_table
  COMMAND ${runner_check} -DDOC=${runner_doc}
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/exit_table.cmake
  LABELS portable runner TIMEOUT 30)
# The emulator's own semicolons would be split a second time inside -DCMD, so it travels with a bar
# between its words and exit_table.cmake turns the bars back.
string(REPLACE ";" "|" runner_emulator_bars "${CMAKE_CROSSCOMPILING_EMULATOR}")
set(runner_table_cmd ${CMAKE_COMMAND} -DRUN=$<TARGET_FILE:schwaystation-run>
  "-DEMULATOR=${runner_emulator_bars}" -DDOC=${runner_doc_copy}
  -P ${PROJECT_SOURCE_DIR}/tests/cmake/exit_table.cmake)
string(REPLACE ";" "$<SEMICOLON>" runner_table_cmd "${runner_table_cmd}")
schway_add_test(NAME runner.exit_table.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${runner_table_cmd}" -DCODE=1
    "-DREGEX=lacks the exit status line[^/]*8[^/]*hang"
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS portable runner TIMEOUT 30)

# Fault prevented: --version printing something a script cannot parse.
schway_add_test(NAME runner.version
  COMMAND ${runner_cmd} --version
  PASS_REGEX "schwaystation-run [0-9]+[.][0-9]+[.][0-9]+ ([0-9a-f]+|unknown)"
  LABELS portable runner TIMEOUT 10)

# Fault prevented: testing a stale configure after a commit, so the results
# describe a tree other than HEAD. The self-test forces a mismatch.
set(runner_revision ${runner_check} -DSOURCE=${PROJECT_SOURCE_DIR}
  -P ${PROJECT_SOURCE_DIR}/tests/cmake/revision.cmake)
schway_add_test(NAME build.revision_matches_head
  COMMAND ${runner_revision}
  LABELS runner TIMEOUT 30)
set(runner_revision_cmd ${CMAKE_COMMAND} -DRUN=$<TARGET_FILE:schwaystation-run>
  -DREVISION=0000000000000000000000000000000000000000 -DSOURCE=${PROJECT_SOURCE_DIR}
  -P ${PROJECT_SOURCE_DIR}/tests/cmake/revision.cmake)
string(REPLACE ";" "$<SEMICOLON>" runner_revision_cmd "${runner_revision_cmd}")
schway_add_test(NAME build.revision_matches_head.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${runner_revision_cmd}" -DCODE=1
    "-DREGEX=configured at[^/]*0000000000000000000000000000000000000000[^/]*HEAD[^/]*is[^/]*[0-9a-f]"
    -P ${PROJECT_SOURCE_DIR}/tests/cmake/expect_fail.cmake
  LABELS runner TIMEOUT 30)
