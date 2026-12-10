# Phase 19 Plan 33 Scratch Review

**Verdict: PASS for Task 1 only.** The scratch observer, controls, controller and exact runner executable are reviewed and hash-bound. This does not authorize or record a local-input lookup or runner launch.

## Safe Gate Statuses

| Gate | Status |
| --- | --- |
| Independent plan review | PASS |
| Pinned source and natural-boundary comparison | PASS |
| HEAD/worktree `src/` and `runner/` comparison | PASS |
| Offline libchdr archive and fail-closed configure | PASS |
| CMake options and effective warnings-as-errors | PASS |
| Synthetic observer controls | PASS |
| Controller parser, route, output and process-group self-tests | PASS |
| Runner and control builds | PASS |
| Scratch diff and executable binding | PASS |
| Controller preflight | NOT RUN - parent-owned Task 2 gate |
| Local input lookup | NOT RUN |
| Runner launch | NOT RUN |

Generic scratch root template: `/private/tmp/schwaystation-phase19-33-window-gate.XXXXXXXX`.

## Exact Scratch and Executable Bindings

- `snapshot/CMakeLists.txt`: `d04d2d66cefb24ad63dc75262cc998249673c2a714e2b62edfd11ddd98fc51fa`
- `snapshot/cmake/Libchdr.cmake`: `46b54c0f8ef95aa18cf49a0a01fc9679dd825f565407fc6f4ee1c911e92c6190`
- `snapshot/runner/main.c`: `b0aee4f9c9893258c8e027ff0796d7635fca390e93db3ec852447a3aa7d8e689`
- `snapshot/src/bus.c`: `a3da82e2cf8b038f12df0abfed33584dbc1e1c6d2dedf8f6af853e114e77eaeb`
- `snapshot/src/cdrom.c`: `e412f2bcd58542e848cf939b85352703e9c84569dd1e686d0f881aedb7f8f262`
- `snapshot/src/cdrom_state.c`: `e3d12a7dbf0eb0e60c5e1a75f73a5b00755fd5f877665bdaac21283d0e302206`
- `snapshot/src/cpu.c`: `a128867024d83d1fda5dd147b19c6ee70e3a7ef39937d0235434638fb059e074`
- `snapshot/src/cpu_exec.inc`: `70eec798613b7b72ef30618346d4e2fb6b1858f3567da6120a77d7475f4cbc88`
- `snapshot/src/internal.h`: `15de74f7a3439a92c50116663414fe64a2ad163889d766016651fbfa378e86d9`
- `snapshot/src/irq.c`: `cf7275b51f44b6a3ed092e2b6a1fc6eff7bae991012881ffd2e2aeed85d79fc1`
- `snapshot/src/p33_observer.c`: `209ad5131944205387a480b848a8cec829ff199460b5664c73906ba5ec4ffa9c`
- `snapshot/src/p33_observer.h`: `fa39a73f5417be850d6be503561085377b951c0ec002a14d3f1b4652f0cadbe6`
- `snapshot/tests/p33_controls.c`: `ea2e32901ad100c5a7c7e7dc9e6973d5cd170ce8f7deec7b76da88996ea73ea4`
- `cache/source.tar.gz`: `d2f1756ba5dced374ea1288943fecee92fcab2351ea99add5c726e42d3561957`
- `build/pins/libchdr/source.tar.gz`: `d2f1756ba5dced374ea1288943fecee92fcab2351ea99add5c726e42d3561957`
- `build/CMakeCache.txt`: `74245f3104458b4bf9a8dedfc7498454e4c3132ba0342c187c605beaf20f3c1a`
- `build/CMakeFiles/schwaystation-p33-controls.dir/flags.make`: `504778e9bbe4a7ea5c9b2dfd69a70874e298e8677f36af2b99e032543473b634`
- `build/runner/CMakeFiles/schwaystation-run.dir/flags.make`: `1b200bce8704c3e7e8a929228e2bb5fd8fb3efcdbc4874bc7b3f086284ddddb3`
- `build/schwaystation-p33-controls`: `dcf3c31765425a72f621547c5050b6637da24b9875e43a163c439330faaa92e3`
- `build/schwaystation-run`: `7e2e88816665ee1940e34c053fe474c8802083781a6ef60a0b4eeb761eb3d1a1`
- `controller.py`: `a36cd2dcc8c56d8bed99b50725e5afcb44a56da2b6d4b0664e8d66069bdfd4f5`
