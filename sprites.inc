; Copyright (c) 2026 mbh-smb2 contributors
.org 0
CHR = $20010

.include "hud-heads.inc"

; Palettes 0 and 2 have opposite light/dark indices. Encode both from the
; same pixels, keeping index 2 for the accent in either palette.
.macro portrait pixels, active
    .local bits, color
    .assert .strlen(pixels) = 256, error, "Expected a 16x16 portrait"
    .repeat 2, side
        .repeat 2, half
            .repeat 2, plane
                .repeat 8, row
                    bits .set 0
                    .repeat 8, col
                        color .set .strat(pixels, half*128 + row*16 + side*8 + col)
                        .if color = '.'
                            color .set 0
                        .elseif color = '#'
                            color .set 3 - 2*active
                        .elseif color = 'w'
                            color .set 1 + 2*active
                        .elseif color = 'r'
                            color .set 2
                        .else
                            .error "Unknown portrait pixel"
                        .endif
                        bits .set (bits << 1) | ((color >> plane) & 1)
                    .endrepeat
                    .byte bits
                .endrepeat
            .endrepeat
        .endrepeat
    .endrepeat
.endmacro

; The original static Albatoss tiles $3C-$4B are unused: the game renders
; the animated bird from $E1/$E3/$E5/$E7 instead. $3C follows the player.
.repeat 2, size
    ips CHR + size*$1000 + $03C0, 64
        portrait MarioFace, 1
    ips CHR + size*$1000 + $07C0, 64
        portrait LuigiFace, 1
    ips CHR + size*$1000 + $0BC0, 64
        portrait PeachFace, 1
    ips CHR + size*$1000 + $0FC0, 64
        portrait ToadFace, 1
.endrepeat

ips CHR + $2000, 192        ; Shared $40-$4B
    portrait LuigiFace, 0
    portrait ToadFace, 0
    portrait PeachFace, 0
ips CHR + $2780, 64         ; Former health diamonds $B8/$BA
    portrait MarioFace, 0

ips CHR + $21E0, 32         ; Empty slot, $5E
    .incbin "hud-ring.chr", 0, 32

; Copy just the normal ducking pose to a spare bank. Replace the vertical
; eye pixels with a horizontal lid, leaving playable poses unchanged.
.macro sleeperPose bank, eye, skin, lid
    .local source
    source = CHR + bank*$400 + $2C0
    .repeat 32, i
        .if i = eye
            .byte skin
        .elseif i = eye+1
            .byte lid
        .elseif bank = 2 .and i = 7
            .byte $7F       ; Princess's eyelash also touches the low plane.
        .else
            .incbin "Super Mario Bros. 2 (USA).nes", source+i, 1
        .endif
    .endrepeat
.endmacro

ips CHR + SleepSprites*$400, 160
    sleeperPose 0, 13, $07, $29 ; Mario
    sleeperPose 2, 14, $0F, $49 ; Princess
    sleeperPose 3, 24, $27, $09 ; Toad
    sleeperPose 1, 13, $07, $29 ; Luigi
    .byte $3E,$04,$08,$10,$3E,$00,$00,$00 ; Floating Zs
    .res 8, 0
    .byte $F0,$20,$40,$F0,$00,$00,$00,$00
    .res 8, 0
