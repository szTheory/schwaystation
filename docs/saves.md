# Memory card filenames and persistence

The host card path helper builds one filename for a one-based physical port and socket coordinate. It appends one
of these suffixes to the already selected content basename, serial or validated media identity:

| Physical port | Socket A | Socket B | Socket C | Socket D |
|---|---|---|---|---|
| 1 | `.srm` | `.p1b.mcr` | `.p1c.mcr` | `.p1d.mcr` |
| 2 | `.1.mcr` | `.p2b.mcr` | `.p2c.mcr` | `.p2d.mcr` |

For example, basename `game` produces `game.srm` for port 1/socket A, `game.1.mcr` for port 2/socket A, and
`game.p2c.mcr` for port 2/socket C. The physical port numbers and socket letters are stable whether a multitap is
enabled or disabled. The legacy A paths stay unchanged, and the host does not add a sharing option. Controller
and multitap socket selection is described in [controllers.md](controllers.md).

Runner naming may use the content basename or its existing serial identity policy. Libretro continues to use the
content basename; the frontend owns port 1/socket A through `RETRO_MEMORY_SAVE_RAM`, and the adapter owns the
port 2/socket A sidecar. The B–D suffixes define stable names for additional persisted sockets; their loading and
flushing remains the responsibility of the corresponding adapter.

Card images and generation counters are persistent data, not ordinary save-state fields. Loading a save state
restores in-flight card protocol progress but does not roll back the receiving instance's card bytes or generation.
A completed guest Write changes the addressed card sector and generation. A host save replaces a complete image
through an exclusive sibling temporary and atomic rename; a failed flush or replacement preserves the previous
file. The core itself never opens card files.

## Save states

State format 22 includes machine-owned light-gun state: the selected device, latched aim and button flags,
Justifier enable state, the last sampled coordinates, and any pending GPU beam-sensor deadline. This lets a load
resume an in-flight serial poll or scheduled sensor event at the same point. Input waiting for the next frame is
host-owned and is not saved; the host supplies it again through the normal input API. Memory-card image bytes and
generations remain outside ordinary save states. States from earlier formats are rejected instead of partially
restored.

Ordinary states still exclude card bytes and generations. The explicit `SCHWAY_STATE_INCLUDE_CARDS` mode includes
the two primary cards' 131,072-byte images and their fresh bits; it bumps both primary cards' generations on load
so a host that persists cards writes the restored image. Multitap sockets B-D and every generation counter itself
stay outside. A cards state and an ordinary state refuse each other with `SCHWAY_STATUS_ERR_STATE_VERSION` before
any byte applies. Loading an ordinary state does not roll back the receiving instance's card bytes, which is the
documented rollback hazard; a cards state is the way to restore them.

The runner continues a session through the same ordinary state. `--state-at-frame N:FILE` writes one state
after frame N, and `--load-state FILE --frames M --save-dir DIR` resumes at the saved frame plus one. Card bytes
stay outside the state and keep persisting through the save directory's two files, `<basename>.srm` and
`<basename>.1.mcr`. With the same content and cards, the continued run reaches the same visible frame hash and
state hash as an uninterrupted run; [runner.md](runner.md#saving-and-continuing-a-session) gives the commands.

A movie records a run from power-on and is not started from a saved state in version 1; unlike a continuation, it
carries its own input schedule and final hashes.
