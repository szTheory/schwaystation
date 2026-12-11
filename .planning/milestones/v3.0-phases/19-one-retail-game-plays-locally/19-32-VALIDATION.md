# Phase 19 Plan 32 Validation

## Runtime and source

- Runtime/model: Codex orchestration; GSD executor `gpt-6-luna/xhigh`; exact root model ID unavailable.
- Source pin: `ba0012756982427b7cf696b29e1e94f34313a005`.
- Tracked `src/` and `runner/` comparisons, scratch identity, offline cache/build, authored controls, CHD route, plan review, and final scratch binding: pass.
- Elevated preflight: `preflight=pass`. The controller's process-group checks for normal exit, SIGTERM, SIGKILL escalation, timeout, child reap, and group disappearance passed.

## One bounded local observation

The only runner invocation used the reviewed controller and generic task-local input links:

```sh
P19_32_ROOT=<owned task root> P19_32_GATES=<seven passing gate statuses> python3 <reviewed controller> --preflight-only
# Only after exit 0:
P19_32_ROOT=<owned task root> P19_32_GATES=<seven passing gate statuses> \
P19_32_LOCAL_BIOS=<owner-authorized PAL BIOS> \
P19_32_LOCAL_DISC=<owner-authorized Europe SOTN disc> \
python3 <reviewed controller> --run-local
```

- Local input lookup occurred only after the successful preflight and used only the two exact owner-authorized inputs. The paths were not retained.
- Runner shape: PAL, full boot, 1,200-frame cap; no capture, trace, or file-stream options.
- Runner invocations: 1.
- Controller status: `uncomparable_window`.
- Runner exit: 0; timeout: no; process group reaped: yes; elapsed: 17,377 ms.
- No valid P32 predicate record was produced. This run does not explain why the post-RFE window was uncomparable and does not establish gameplay, a compatibility result, or a source defect.
- Raw runner output, BIOS/disc paths, hashes, captures, and private media details were not retained.
- Hosted run URL: none; CI and Docker were not used.
- Scratch cleanup: complete. The temporary BIOS/disc links were absent before deletion; the only remaining internal symlink was a snapshot instruction link. The exact owned nonsymlink task root was removed without following internal links. Independent checks confirmed it is absent as a path and as a dangling symlink. The controller recorded the runner group as reaped. OS process enumeration was unavailable in the unprivileged executor sandbox; no controller or runner was started during closeout.

## Acceptance

- RETAIL-01: incomplete; the owner still observes the startup logo without gameplay.
- COMPAT-04: unknown.
- Plan 19-06 remains halted; Plan 19-07 remains gated.
- Requirements completed: none.
