; playable.exe: a small authored game driven by Cross edges and one moving marker.
; Controller bytes follow docs/hardware/sio.md; display and flat rectangles follow
; docs/hardware/gpu.md; the authored BRR voice follows docs/hardware/spu.md.
.include "header.inc"
.include "mailbox.inc"

.definelabel IO, 0xBF801000
.definelabel SPU, 0xBF801C00
.definelabel SNAPSHOT_100, 0x80012000
.definelabel SNAPSHOT_200, 0x80012004
.definelabel SCORE_ADDR, 0x80012008
.definelabel GAME_FRAMES, 900

.org MB_BASE
mailbox_header 16, 0

.org PC0
playable_entry:
  mtc0 zero, sr
  nop
  nop
  mtc0 zero, cause
  li s0, IO
  li s1, SPU
  li s2, 0                              ; completed vertical blanks
  li s3, 0                              ; Cross rising-edge count
  li s4, 0                              ; previous Cross state
  li s5, 128                            ; player x coordinate
  li s6, 0                              ; player direction: 0 right, 1 left
  li s7, 160                            ; moving marker x coordinate
  li t0, SNAPSHOT_100
  sw zero, 0(t0)
  li t0, SNAPSHOT_200
  sw zero, 0(t0)
  li t0, SCORE_ADDR
  sw zero, 0(t0)

  ; SIO0 polls one digital controller through a fresh select on every frame.
  li t0, 0x000C
  sh t0, 0x048(s0)                     ; JOY_MODE: eight data bits, MUL1
  li t0, 0x0088
  sh t0, 0x04E(s0)                     ; JOY_BAUD
  li t0, 0x0003
  sh t0, 0x04A(s0)                     ; enable TX and select controller port 1

  ; A 256x240 display with an explicit visible range so OpenBIOS state cannot suppress VBlank.
  li t0, 0x05000000                     ; GP1(05h): display begins at VRAM origin (docs/hardware/gpu.md)
  sw t0, 0x814(s0)
  li t0, 0x06C60260                     ; GP1(06h): X1=260h, X2=C60h yields 256 pixels at divider 10 (PSX-GPU-AND-GTE.md, 4.5)
  sw t0, 0x814(s0)
  li t0, 0x07040010                     ; GP1(07h): NTSC Y1=16, Y2=256; 240 lines and a valid VBlank edge (PSX-GPU-AND-GTE.md, 4.5)
  sw t0, 0x814(s0)
  li t0, 0x04000002                     ; GP1(04h): CPU/DMA writes target GP0
  sw t0, 0x814(s0)
  li t0, 0xE3000000                     ; GP0(E3h): drawing-area top-left
  sw t0, 0x810(s0)
  li t0, 0xE403BCFF                     ; GP0(E4h): drawing-area bottom-right
  sw t0, 0x810(s0)
  li t0, 0x08000000                     ; GP1(08h): 256x240, dot divider 10
  sw t0, 0x814(s0)
  li t0, 0x03000000                     ; GP1(03h): display on
  sw t0, 0x814(s0)

  ; Upload two authored 16-byte BRR blocks to SPU RAM at address 1000h.
playable_sound:
  sh zero, 0x1AA(s1)                   ; transfer stop
  li t0, 4
  sh t0, 0x1AC(s1)                     ; one bank, capture rings enabled
  li t0, 0x0200
  sh t0, 0x1A6(s1)                     ; transfer address 1000h
  li t0, 0xC000
  sh t0, 0x1AA(s1)                     ; SPU enabled and unmuted
  li t2, spu_brr_blocks
  li t3, 16                            ; two authored blocks, through the IO FIFO
upload_sample:
  lhu t4, 0(t2)
  nop
  sh t4, 0x1A8(s1)
  addiu t2, t2, 2
  addiu t3, t3, -1
  bne t3, zero, upload_sample
  nop
  li t0, 0xC010
  sh t0, 0x1AA(s1)                     ; ManualWrite
  li t3, 256                            ; register writes take effect on a sample tick
wait_sample_tick:
  addiu t3, t3, -1
  bne t3, zero, wait_sample_tick
  nop
wait_sample_fifo:
  lhu t0, 0x1AE(s1)
  nop
  andi t0, t0, 0x0400
  bne t0, zero, wait_sample_fifo
  nop
  li t0, 0xC000
  sh t0, 0x1AA(s1)                     ; stop transfer before voice setup

  sh zero, 0x184(s1)                   ; reverb output volume left
  sh zero, 0x186(s1)                   ; reverb output volume right
  sh zero, 0x198(s1)                   ; disable reverb send for voices 1-16
  sh zero, 0x19A(s1)                   ; disable reverb send for voices 17-24
  li t0, 0x3FFF
  sh t0, 0x000(s1)                     ; voice 1 left volume
  sh t0, 0x002(s1)                     ; voice 1 right volume
  li t0, 0x1000
  sh t0, 0x004(s1)                     ; one decoded sample per SPU tick
  li t0, 0x0200
  sh t0, 0x006(s1)                     ; voice 1 starts at RAM 1000h
  sh t0, 0x00E(s1)                     ; voice 1 loops to the same authored BRR block
  li t0, 0x000F
  sh t0, 0x008(s1)                     ; fast attack and full sustain level
  sh zero, 0x00A(s1)                   ; linear sustain
  li t0, 0x3FFF
  sh t0, 0x180(s1)                     ; main left volume
  sh t0, 0x182(s1)                     ; main right volume
  li t0, 1
  sh t0, 0x188(s1)                     ; key on voice 1

  sw zero, 0x070(s0)                   ; start the game from a clean VBlank status
frame_wait:
playable_frame:
  lw t0, 0x070(s0)
  nop
  andi t0, t0, 1
  beq t0, zero, frame_wait
  nop
  sw zero, 0x070(s0)                   ; acknowledge the completed vertical blank
  addiu s2, s2, 1

  ; The green marker advances independently of controller input.
  move t6, s7
  addiu s7, s7, 1
  slti t0, s7, 221
  bne t0, zero, marker_ready
  nop
  li s7, 160
marker_ready:
  li t0, 100
  bne s2, t0, marker_later_snapshot
  nop
  li t0, SNAPSHOT_100
  sw s7, 0(t0)
marker_later_snapshot:
  li t0, 200
  bne s2, t0, poll_controller
  nop
  li t0, SNAPSHOT_200
  sw s7, 0(t0)

poll_controller:
playable_poll:
  li a0, 0x01
  li a1, 1
  jal sio_exchange
  nop
  beq v1, zero, controller_missing
  nop
  li a0, 0x42
  li a1, 1
  jal sio_exchange
  nop
  beq v1, zero, controller_missing
  nop
  move a0, zero
  li a1, 1
  jal sio_exchange
  nop
  beq v1, zero, controller_missing
  nop
  move a0, zero
  li a1, 1
  jal sio_exchange
  nop
  beq v1, zero, controller_missing
  nop
  move a0, zero
  move a1, zero
  jal sio_exchange
  nop
  beq v1, zero, controller_missing
  nop
  andi t0, v0, 0x40                    ; Cross is active-low bit 6 of the high button byte
  beq t0, zero, cross_pressed
  nop
  move s4, zero
  b draw_frame
  nop
cross_pressed:
  bne s4, zero, draw_frame             ; holding Cross cannot score again
  nop
  li s4, 1
  addiu s3, s3, 1
  li t0, SCORE_ADDR
  lw t2, 0(t0)
  nop
  addiu t2, t2, 1
  sw t2, 0(t0)
  bne s6, zero, turn_right
  nop
  li s6, 1
  addiu s5, s5, -8
  b update_pitch
  nop
turn_right:
  move s6, zero
  addiu s5, s5, 8
update_pitch:
  sll t0, t2, 7
  li t1, 0x1000
  addu t0, t0, t1
  sh t0, 0x004(s1)                     ; each score raises the authored tone pitch
  b draw_frame
  nop

controller_missing:
  move s4, zero                         ; a later connected poll may observe a fresh button edge

draw_frame:
playable_draw:
  ; The red player, green moving marker and yellow score bar use only flat geometry.
  li a0, 0x60000000
  move a1, t6
  li a2, 140
  li a3, 0x00050005
  jal draw_rect
  nop
  li a0, 0x600000FF
  move a1, s5
  li a2, 100
  li a3, 0x00080008
  jal draw_rect
  nop
  li a0, 0x6000FF00
  move a1, s7
  li a2, 140
  li a3, 0x00050005
  jal draw_rect
  nop
  li a0, 0x6000FFFF
  li t0, SCORE_ADDR
  lw a1, 0(t0)
  nop
  addiu a1, a1, 16
  li a2, 20
  li a3, 0x00020008
  jal draw_rect
  nop
  li t0, GAME_FRAMES
  beq s2, t0, publish_mailbox
  nop
  b frame_wait
  nop

publish_mailbox:
playable_mailbox:
  li t0, MB_BASE
  li t1, 0x00010001                     ; record 1: valid game-entry signature
  sw t1, MB_RECORDS(t0)
  li t1, 0x504C4159                     ; record 1 value: "PLAY"
  sw t1, MB_RECORDS + 4(t0)
  li t1, 0x00010002                     ; record 2: completed game-frame count
  sw t1, MB_RECORDS + 8(t0)
  sw s2, MB_RECORDS + 12(t0)
  li t1, 0x00010003                     ; record 3: Cross rising edges
  sw t1, MB_RECORDS + 16(t0)
  sw s3, MB_RECORDS + 20(t0)
  li t1, 0x00010004                     ; record 4: score, separate from observed edges
  sw t1, MB_RECORDS + 24(t0)
  li t2, SCORE_ADDR
  lw t3, 0(t2)
  nop
  sw t3, MB_RECORDS + 28(t0)
  li t1, 0x00010005                     ; record 5: player x coordinate
  sw t1, MB_RECORDS + 32(t0)
  sw s5, MB_RECORDS + 36(t0)
  li t1, 0x00010006                     ; record 6: player direction, 0 right or 1 left
  sw t1, MB_RECORDS + 40(t0)
  sw s6, MB_RECORDS + 44(t0)
  li t1, 0x00010007                     ; record 7: marker x at game frame 100
  sw t1, MB_RECORDS + 48(t0)
  li t2, SNAPSHOT_100
  lw t3, 0(t2)
  nop
  sw t3, MB_RECORDS + 52(t0)
  li t1, 0x00010008                     ; record 8: marker x at game frame 200
  sw t1, MB_RECORDS + 56(t0)
  li t2, SNAPSHOT_200
  lw t3, 0(t2)
  nop
  sw t3, MB_RECORDS + 60(t0)
  li t1, 0x00010009                     ; record 9: marker x at the final game frame
  sw t1, MB_RECORDS + 64(t0)
  sw s7, MB_RECORDS + 68(t0)
  li t1, 0x0001000A                     ; record 10: final voice pitch
  sw t1, MB_RECORDS + 72(t0)
  lhu t2, 0x004(s1)
  nop
  sw t2, MB_RECORDS + 76(t0)
  li t1, 10
  sb t1, MB_COUNT(t0)
  mailbox_seal
hang:
  b hang
  nop

; a0=color, a1=x, a2=y, a3=height:width; writes one GP0 flat rectangle.
draw_rect:
  sll t0, a2, 16
  or t0, t0, a1
  sw a0, 0x810(s0)
  sw t0, 0x810(s0)
  sw a3, 0x810(s0)
  jr ra
  nop

; a0 = byte to transmit, a1 = nonzero to require ACK; v0 = byte, v1 = 1 on success or 0 on timeout.
sio_exchange:
  sb a0, 0x040(s0)
  li t5, 8192
sio_rx_wait:
  lhu t0, 0x044(s0)
  nop
  andi t0, t0, 2
  bne t0, zero, sio_rx_ready
  nop
  addiu t5, t5, -1
  bne t5, zero, sio_rx_wait
  nop
  b sio_missing
  nop
sio_rx_ready:
  lbu v0, 0x040(s0)
  beq a1, zero, sio_done
  nop
  li t5, 8192
sio_ack_wait:
  lhu t0, 0x044(s0)
  nop
  andi t0, t0, 0x80
  bne t0, zero, sio_ack_ready
  nop
  addiu t5, t5, -1
  bne t5, zero, sio_ack_wait
  nop
  b sio_missing
  nop
sio_ack_ready:
  li t5, 8192
sio_release_wait:
  lhu t0, 0x044(s0)
  nop
  andi t0, t0, 0x80
  beq t0, zero, sio_done
  nop
  addiu t5, t5, -1
  bne t5, zero, sio_release_wait
  nop
  b sio_missing
  nop
sio_done:
  li v1, 1
  jr ra
  nop
sio_missing:
  li v0, 0xFF
  move v1, zero
  jr ra
  nop

.include "spu_blocks.inc"

.align 0x800
SW_END:
.close
