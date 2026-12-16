; Copyright (c) 2026 mbh-smb2 contributors
.org 0
CHR = $20010

; . transparent, # outline, w face, r character color
.feature line_continuations +
.if USE_GAME_HEADS
; Right-facing 16x16 crops from the large standing poses ($00/$02 above
; $08/$0A), starting at rows 3, 1, 4 and 0. Use skin where the game overlays eye whites.
.define MarioFace .concat(\
    "................",\
    "................",\
    "......#####.....",\
    ".....#rrrrr#....",\
    "....#rrrrrr#....",\
    "...#rrrr######..",\
    "..#rrr#########.",\
    "..#rr##wwwww##..",\
    ".#rr##www#w#....",\
    ".#ww##www#w###..",\
    ".#ww###wwwwwww#.",\
    ".#www#ww#wwwww#.",\
    ".##wwww####ww###",\
    "...##wwww#####..",\
    "..####wwwww#....",\
    ".#rrr#######....")

.define LuigiFace .concat(\
    "......####......",\
    ".....#rrrr#.....",\
    "....#rrrrr#.....",\
    "...#rrrr#####...",\
    "..#rrr########..",\
    "..#rr##wwww##...",\
    ".#rr##ww#w#.....",\
    ".#ww##ww#w###...",\
    ".#ww###wwwwww#..",\
    ".#www#ww#wwww#..",\
    ".##wwww###ww###.",\
    "..##wwwww####...",\
    "..##wwwwwww#....",\
    "....#wwwww#.....",\
    "...###www#......",\
    "..#rr######.....")

.define ToadFace .concat(\
    "................",\
    ".....#######....",\
    "...####rrrr###..",\
    "..#r####rrr####.",\
    ".#rr####rrrr####",\
    ".#rrr##rrr##rrr#",\
    "#rr#rrrrr####rr#",\
    "#r####rrr####r##",\
    "#r####rrrr##rr##",\
    "#r####rrrrrrrr##",\
    "#rr##rrr######r#",\
    "##rrrr##w#w#w##.",\
    ".##rr#www#w#w#..",\
    "..###wwwwwwww#..",\
    "....##wwwwww#...",\
    "...####ww####...")

.define PeachFace .concat(\
    ".......#.#.#....",\
    ".......w#w#w....",\
    ".......#www#....",\
    "......########..",\
    ".....##########.",\
    "....############",\
    "....######ww#w##",\
    "....######wwww##",\
    "....###w#w##w##.",\
    "...####w#ww#ww#.",\
    "..#####rwwwwww#.",\
    "..######w#wwrw#.",\
    "..######ww#ww#..",\
    "..####rrr####...",\
    "..###rrrrr#r#...",\
    "...##rrrrr##r#..")
.else
.define MarioFace .concat(\
    "......#######...",\
    ".....#rrrrrrr#..",\
    "...##rrrrrwwrr..",\
    ".##r#rrrrwwwrr..",\
    "#rr#rrrrrwww##..",\
    "#rrrrrrrrrrrr##.",\
    "#rrrrrrrrrrrrrr.",\
    ".#rr###w#w#####.",\
    ".##ww#ww#wwwwr..",\
    "..#wr#wwwwwwwr..",\
    "..#wrrw##wwww##.",\
    "...###w###ww###.",\
    "....##rr######..",\
    "...#rr##rr##....",\
    "...rrr#######...",\
    "..#rr#ww###w##..")

.define LuigiFace .concat(\
    "......#####.....",\
    "....##rrrrr##...",\
    "..###rrrwwrr#...",\
    ".###rrrrwwwrr...",\
    "#rr#rrrrwww####.",\
    "#rrrrrrrrrrrrr#.",\
    "##rrrrrr######..",\
    "######r#rr#r....",\
    ".#rw##r#wwwwr...",\
    ".#wr#wwwwwwwr...",\
    ".#wrrw#wwwww#...",\
    "..#w#w##www##...",\
    "...##r#######...",\
    "....#rrrrr#.....",\
    "...###rrr##.....",\
    "..#r########....")

.define ToadFace .concat(\
    ".....##rrr......",\
    "...##wwwwwrr....",\
    "..#wwwwwwwwwr...",\
    ".#wwwwwrrrrwwr..",\
    "#wwrrwwrrrrrwwr.",\
    "#wrrrwwrrrrrrwwr",\
    "#wrrwwwwrrrrwwwr",\
    "#wwwwwwwwwwwwwwr",\
    "#wrrr#wrwrwrwww#",\
    "#rr#rrwwwwwrrw#.",\
    ".#r#rww#ww#w##..",\
    "..##rwwwwwwwr...",\
    "...#www#ww#w#...",\
    "....#www##wr....",\
    "....###rrr##....",\
    "...#w########...")

.define PeachFace .concat(\
    ".......##.#.#...",\
    ".....###w#w##...",\
    "....##w#wrwwrr..",\
    "...rwwww#rw#w#..",\
    ".##rrwwwwrrrwr##",\
    ".#wwwwwrwwwwwrr#",\
    ".#wwwwwrrwwwrrr#",\
    ".##wwwr##rw##r#.",\
    ".###rr#w#wr#w##.",\
    "..r#rrww#ww#w#..",\
    "..#wwrrrwwwwrr..",\
    "###ww#rr#ww#rr##",\
    "#wr###www##ww#w#",\
    "#www###rwwww##r.",\
    "www#rr######r##.",\
    "ww#rrrr####rrr#.")
.endif
.feature line_continuations -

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
    .byte $07,$18,$20,$40,$40,$80,$80,$80
    .byte $07,$1F,$38,$60,$60,$C0,$C0,$C0
    .byte $80,$80,$80,$40,$40,$20,$18,$07
    .byte $C0,$C0,$C0,$60,$60,$38,$1F,$07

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
