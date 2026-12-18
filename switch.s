; Copyright (c) 2026 mbh-smb2 contributors
; Super Mario Bros. 2 (USA), PRG0. Build the IPS with build.ps1 and cc65.

.setcpu "6502"

.ifndef USE_GAME_HEADS
    USE_GAME_HEADS = 1
.endif
.assert (USE_GAME_HEADS = 0) .or (USE_GAME_HEADS = 1), error, "USE_GAME_HEADS must be 0 or 1"

FrameCounter     = $10
PlayerState      = $50
Character        = $8F
InAir            = $99
Pose             = $C7
Pressed          = $F5
Held             = $F7
OAM              = $0200
PlayerOAM        = OAM+$20
PlayerScreenX    = $0428
ObjectScreenX    = $0429
PlayerScreenYHi  = $042A
PlayerScreenY    = $042B
ObjectScreenY    = $042C
AreaReady        = $04AE
Health           = $04C2
SkyFlashTimer    = $04C6
FloatTimer       = $04C9
GameMode         = $04EC
PickedUp         = $04FB
Stats            = $0546
FloatLength      = $0553
RandomValue      = $05AE
AreaTransition   = $0627
Palette          = $0637
MappedBank       = $06F2
PlayerSize       = $06F6
WorldSprites     = $06FC

; Cartridge work RAM. Each slot is 0 (alive), $FF (not found), or its
; position in the revival queue, with 1 being the next to get a heart.
Team             = $7E80
FallenCount      = $7E84
Sleeper          = $7E85
SavedSprites     = $7E86
Candidates       = $7E87    ; Up to three undiscovered teammates
SwitchTarget     = $7E8C    ; Character ID + 1, or zero when not switching
PendingHearts    = $7E8D
PlayerEyeSlot    = $7E8E
CarryHeight      = $7F00

SelectButton     = $20
Lifting          = $02
PlayerBank       = $00
ObjectBank       = $01
LevelBank        = $03
StatsBank        = $05
FixedBank        = $07
SleepSprites     = $31
CarryTable       = $8000     ; ObjectBank
StatOffsets      = $83C9     ; StatsBank
StatTable        = $83CD
ColorTable       = $8429
WaitForNMI       = $EAAB
LoadCharacterCHR = $FE33
MapBank          = $FF85

; IPS uses big-endian file offsets, including the 16-byte iNES header.
.macro ips offset, count
    .byte .bankbyte(offset)
    .dbyt .loword(offset), count
.endmacro

.macro record bank, address, count
    ips $10 + bank * $4000 + (address & $3FFF), count
    .org address
.endmacro

.byte "PATCH"

; Leave the title-card setup intact, but skip drawing, playing music for
; and waiting for input on the character picker.
record FixedBank, $E2B5, 3
    jmp $E2D9
record FixedBank, $E2E5, 3
    jmp $E3F3
record FixedBank, $E425, 3
    jsr StartWorld
record FixedBank, $E79A, 3
    jmp $E425               ; Warp to a new world
record FixedBank, $F218, 3
    jmp ResetTeam           ; Checkpoint restart after losing a life
record FixedBank, $E262, 3
    jsr CountTeam           ; Level cards must not heal or replace the party

; Size is synchronized with the team, not the delayed shrink/grow animation.
record PlayerBank, $8A02, 6
    jsr CheckSelect
    jmp $8A26

; A charged jump clears Held, which would otherwise retrigger a held Select.
record PlayerBank, $8CBF, 4
    jsr ClearJumpInput
    nop

; Only the horizontal, vertical and Subspace/jar gameplay loops wait for a switch.
record FixedBank, $E491, 3
    jsr WaitForGameplay
record FixedBank, $E4E5, 3
    jsr WaitForGameplay
record FixedBank, $E609, 3
    jsr WaitForGameplay
record FixedBank, $F39D, 3
    jsr PlacePlayerEyes

; Both damage paths already checked invulnerability and branched to the
; normal death sequence on the last hit. Replace the surviving HP store.
record PlayerBank, $BACB, 3
    jsr LoseCharacter
record ObjectBank, $BA06, 3
    jsr LoseCharacter
record FixedBank, $F71A, 3
    jsr LoseCharacter

; Keep the original pickup animation, one-visit flags, sound and heart drops.
record ObjectBank, $90A1, 3
    jmp Recruit
record ObjectBank, $B7F8, 3
    jmp QueueHeart
record ObjectBank, $9BB0, 3
    jmp DrawObject
record ObjectBank, $BE55, 3
    jmp DrawTeam

record FixedBank, $E5D4, 3
    jsr EnterSubspace
record FixedBank, $E632, 3
    jsr LeaveSubarea
record LevelBank, $949D, 3
    jsr SpawnSleeper

; Stay in the fixed bank while mapping the character and object tables.
record FixedBank, $FB36, FixedEnd - StartWorld
.proc StartWorld
    jsr ResetTeam
    jmp $E288
.endproc

.proc ResetTeam
    lda #$FF
    sta Team+1
    sta Team+2
    sta Team+3
    lda #0
    sta FallenCount
    sta SwitchTarget
    sta PendingHearts
    sta Character
    sta Team
    sta PickedUp
    sta PickedUp+1
    lda #$0F
    sta Health
    rts
.endproc

.proc CountTeam
    ; Original damage routines expect $0F, $1F, $2F or $3F.
    lda #$FF
    ldx #3
count:
    ldy Team,x
    bne skip
    clc
    adc #$10
skip:
    dex
    bpl count
    sta Health
    jmp RefreshPlayer
.endproc

.proc RefreshPlayer
    lda #0
    ldy #$10
    cpy Health
    rol                     ; One live member ($0F) uses the small sprite bank.
    sta PlayerSize
    jmp LoadCharacterCHR
.endproc

.proc SleepPalette
    ; Subspace has no regular enemies. Use sprite palette 3 for the sleeper
    ; so switching the playable character doesn't recolor the sleeping one.
    lda #StatsBank
    jsr MapBank
    lda Sleeper
    asl
    asl
    tax
    .repeat 3, color
        lda ColorTable+1+color,x
        sta $0321+color
    .endrepeat
    lda #LevelBank
    jmp MapBank
.endproc

.proc LoseCharacter
    sta Health
    txa
    pha
    tya
    pha
    inc FallenCount
    lda FallenCount
    ldx Character
    sta Team,x
    lda Health
    bne survivor
    sta SwitchTarget        ; A fatal hit or pit overrides a simultaneous switch.
    sta PendingHearts
    beq done
survivor:
    jsr QueueNextCharacter
done:
    pla
    tay
    pla
    tax
    lda Health
    rts
.endproc

.proc CheckSelect
    lda Pressed
    and #SelectButton
    beq resume
    lda AreaReady
    beq resume
    lda PlayerState
    cmp #Lifting + 1
    bcs resume
    jmp QueueNextCharacter
resume:
    rts
.endproc

.proc ClearJumpInput
    lda Held
    and #SelectButton
    sta Held
    lda #0                  ; The jump index also needs the incoming carry.
    rts
.endproc

.proc QueueNextCharacter
    ; IDs run backwards in menu order: Mario 0, Luigi 3, Toad 2, Princess 1.
    ldx Character
search:
    dex
    bpl check
    ldx #3
check:
    cpx Character
    beq alone
    lda Team,x
    bne search
    inx
    stx SwitchTarget
alone:
    rts
.endproc

.proc PlacePlayerEyes
    sta OAM,y               ; The eye whites use a different free slot each frame.
    sty PlayerEyeSlot
    rts
.endproc

.proc WaitForGameplay
    lda SwitchTarget
    ora PendingHearts
    bne smoke
    jmp WaitForNMI
smoke:
    ; Hold the completed scene. NMIs still transfer sprites, poll input and play audio.
    ldy #0
frame:
    tya
    and #$FE
    clc
    adc #$34                ; Potion-door tiles $34/$36/$38/$3A, two frames each.
    sta PlayerOAM+1
    sta PlayerOAM+5
    sta PlayerOAM+9
    sta PlayerOAM+13
    jsr WaitForNMI
    iny
    cpy #8
    beq FinishTeamChange
    dec FrameCounter        ; All eight waits share a single gameplay tick.
    jmp frame
.endproc

.proc FinishTeamChange
    ldx SwitchTarget
    beq hearts
    lda #0
    sta SwitchTarget
    dex
    jsr ActivateCharacter
hearts:
    lda PendingHearts
    beq done
    dec PendingHearts
    jsr Revive
    jmp hearts
done:
    rts
.endproc

.proc ActivateCharacter
    stx Character
    lda MappedBank
    pha

    ; The full menu loader would also overwrite live objects' collision data.
    lda #StatsBank
    jsr MapBank
    ldy Character
    ldx StatOffsets,y
    ldy #0
copyStats:
    lda StatTable,x
    sta Stats,y
    inx
    iny
    cpy #23
    bne copyStats

    lda Character
    asl
    asl
    tax
    ldy #0
copyColors:
    lda ColorTable,x
    sta Palette,y
    inx
    iny
    cpy #4
    bne copyColors

    ; Only the final carry heights depend on the character. Keep the lift in progress.
    lda #ObjectBank
    jsr MapBank
    ldx Character
    lda CarryTable,x
    sta CarryHeight
    lda CarryTable+8,x
    sta CarryHeight+7
    lda CarryTable+4,x
    sta CarryHeight+14
    lda CarryTable+12,x
    sta CarryHeight+21
    pla                     ; Enemy damage runs in ObjectBank, not PlayerBank.
    jsr MapBank

    ; The last tick queues the normal sprite palette without flashing the sky.
    lda SkyFlashTimer
    bne updateJump
    inc SkyFlashTimer

updateJump:
    lda InAir
    beq setFloat
    lda Pose
    cmp #4                  ; Don't leave Luigi's walking pose on another jumper.
    bcs airborne
    lda #6
    sta Pose
airborne:
    lda FloatLength
setFloat:
    sta FloatTimer
    jmp RefreshPlayer
.endproc

.proc Revive
    lda Health
    beq done
    lda FallenCount
    beq done
    txa
    pha
    ldx #3
shift:
    lda Team,x
    bmi skip
    beq skip
    dec Team,x
skip:
    dex
    bpl shift
    dec FallenCount
    jsr CountTeam
    pla
    tax
done:
    rts
.endproc
FixedEnd:
.assert FixedEnd <= $FE00, error, "Fixed bank overflow"

record LevelBank, $9957, LevelEnd - EnterSubspace
.proc EnterSubspace
    lda #$FF
    sta Sleeper
    jsr $941D
    lda Sleeper
    bmi empty
    ; Borrow the world-enemy slot for closed-eye versions of the duck poses.
    lda WorldSprites
    sta SavedSprites
    lda #SleepSprites
    sta WorldSprites
    jmp SleepPalette
empty:
    rts
.endproc

.proc LeaveSubarea
    lda WorldSprites
    cmp #SleepSprites
    bne loadPalette         ; Jars and empty Subspace visits keep the world bank.
    lda SavedSprites
    sta WorldSprites
loadPalette:
    jmp $93A4
.endproc

.proc SpawnSleeper
    tya
    pha                     ; Preserve which of the stage's two spots this is.
    ldy #0
    ldx #3
unseen:
    lda Team,x
    bpl skip
    txa
    sta Candidates,y
    iny
skip:
    dex
    bne unseen
    cpy #0
    bne choose

    ; Once everyone has been discovered, rescue the earliest casualty.
    ldx #3
fallen:
    lda Team,x
    cmp #1
    beq found
    dex
    bpl fallen
    pla
    rts

choose:
    ; Scale a byte to the candidate count using the high byte of the
    ; product. Sample the game's RNG without advancing enemy behavior.
    lda RandomValue
    eor FrameCounter
    sta Sleeper
    ldx #0
    txa
    clc
multiply:
    adc Sleeper
    bcc noCarry
    inx
    clc
noCarry:
    dey
    bne multiply
    lda Candidates,x
    tax
found:
    stx Sleeper
    pla
    tay
    ldx $07
    jmp $98F7
.endproc
LevelEnd:
.assert LevelEnd <= $A000, error, "Level bank overflow"

record ObjectBank, $BEB0, ObjectEnd - Recruit
.proc Recruit
    ldx Sleeper
    lda Team,x
    bpl returning
    lda #0
    sta Team,x
    jsr CountTeam
    jmp jingle
returning:
    jsr Revive              ; Subspace rescues already have a pickup animation.
jingle:
    ldx $12
    jmp $90A7
.endproc

.proc QueueHeart
    lda Health
    beq done
    lda PendingHearts
    cmp FallenCount
    bcs done
    inc PendingHearts
done:
    rts
.endproc

.proc PrepareSmoke
    ; Level exits bypass the gameplay wait. Don't carry a pending change across them.
    lda GameMode
    ora AreaTransition
    beq draw
    jmp FinishTeamChange
draw:
    lda PlayerOAM
    cmp #$F8                ; No eyes were drawn during a damage blink.
    beq position
    ldy PlayerEyeSlot
    lda #$F8
    sta OAM,y
position:
    lda PlayerScreenX
    sta PlayerOAM+3
    sta PlayerOAM+11
    clc
    adc #8
    sta PlayerOAM+7
    sta PlayerOAM+15
    lda #1
    sta PlayerOAM+2
    sta PlayerOAM+10
    ora #$40
    sta PlayerOAM+6
    sta PlayerOAM+14

    ldx PlayerScreenYHi
    lda PlayerScreenY
    jsr clip
    sta PlayerOAM
    sta PlayerOAM+4
    lda PlayerScreenY
    clc
    adc #16
    bcc lower
    inx
lower:
    jsr clip
    sta PlayerOAM+8
    sta PlayerOAM+12
    rts
clip:
    cpx #0
    bne hidden
    cmp #$F0
    bcc visible
hidden:
    lda #$F0                ; Offscreen, but not a free ($F8) slot for DrawTeam.
visible:
    rts
.endproc

ObjectEnd:
.assert ObjectEnd <= $C000, error, "Object bank overflow"

record ObjectBank, $9EC0, DrawEnd - ReservePortrait
ReservePortrait: .byte $B8, $48, $44, $40  ; Mario, Princess, Toad, Luigi
ActivePortrait = $3C                       ; Follows the current player CHR bank.
EmptySlot = $5E

.proc DrawTeam
    Inset = 16
    lda SwitchTarget
    ora PendingHearts
    beq roster
    jsr PrepareSmoke        ; Reserve the player slots before allocating HUD sprites.
roster:
    lda Health
    beq done                ; Hearts cannot revive anyone after the last hit.
    lda #(Inset - 1)        ; NES sprites appear one scanline below their OAM Y.
    sta $00
    ldy #0
    ldx #0                  ; Always start at Mario, independent of selection.
member:
    lda Team,x
    bmi next                ; Leave the slot blank until this character is rescued.
    ; Allocate two adjacent unused sprites after the objects have rendered.
    ; Large bosses also use the tail of OAM, so it cannot be reserved.
seek:
    lda OAM,y
    cmp #$F8
    bne advance
    lda OAM+4,y
    cmp #$F8
    beq draw
advance:
    tya
    clc
    adc #8
    tay
    bne seek
    jmp done
draw:
    lda #2
    sta OAM+2,y
    sta OAM+6,y
    lda Team,x
    bne empty
    cpx Character
    bne reserve
    lda #0
    sta OAM+2,y
    sta OAM+6,y
    lda #ActivePortrait
    bne pair
reserve:
    lda ReservePortrait,x
pair:
    sta OAM+1,y
    clc
    adc #2
    bne right
empty:
    lda #$42                ; Mirror the ring's left half in palette 2.
    sta OAM+6,y
    lda #EmptySlot
    sta OAM+1,y
right:
    sta OAM+5,y
    lda #Inset
    sta OAM+3,y
    clc
    adc #8
    sta OAM+7,y
    lda $00
    sta OAM,y
    sta OAM+4,y
next:
    lda $00
    clc
    adc #18
    sta $00
    txa
    sec
    sbc #1
    and #3
    tax
    bne member
done:
    jmp $BE94               ; Keep the original POW effects.
.endproc

.proc DrawObject
    cpy #$3F
    beq sleeping
    lda $9A6E,y
    jmp $9BB3
sleeping:
    lda $EF
    bne exit
    lda ObjectScreenX
    sta $01
    lda ObjectScreenY
    sta $00
    ldy $F4
    lda Sleeper
    asl
    ora #$C0
    sta OAM+1,y
    sta OAM+5,y
    lda #3
    sta $03
    lda #0
    jsr $9D2D               ; Use the normal clipping and positioning code.
    lda #$43
    sta OAM-2,y             ; Y now points just past the two halves.
    ldx $12
    lda $EE
    ora $A8,x               ; Stop snoring as soon as the lift starts.
    bne exit
    lda ObjectScreenY
    cmp #16
    bcc exit
    lda FrameCounter
    lsr
    lsr
    lsr
    and #3
    sta $00
    lda ObjectScreenY
    sec
    sbc #13
    sbc $00
    sta OAM,y
    lda #$C8
    sta OAM+1,y
    lda #1
    sta OAM+2,y
    lda ObjectScreenX
    clc
    adc #8
    sta OAM+3,y
exit:
    rts
.endproc
DrawEnd:
.assert DrawEnd <= $A000, error, "Drawing code exceeds free space"

.include "sprites.inc"

; Subspace title. The 8x8 overlays share its background CHR bank.
TitleTimer = $7E8A
TitleStarPosition = $7E8B
TitleEyeTile = $B2
TitleStarTile = $B3
record PlayerBank, $9608, 3
    jmp AnimateTitle
record PlayerBank, $9A3D, 4
    jsr ResetTitleStarPosition
    nop
record PlayerBank, $9A5F, 3
    jsr InitTitleScene
record PlayerBank, $9A88, 1
    .byte $98
record PlayerBank, $9C4F, 1
    .byte $18
; Clear the shifted logo without erasing the story header on later pages.
record PlayerBank, $9AAD, 1
    .byte $87
record PlayerBank, $9ADF, 4
    jsr NextTitleClearLine
    nop
record PlayerBank, $9602, 2
    .word TitleLayout
; $3F10 mirrors $3F00, so the first sprite entry also sets the sky color.
record PlayerBank, $9882, 17
    .byte $01,$30,$11,$0F, $01,$30,$27,$0F
    .byte $22,$17,$06,$0F, $01,$30,$16,$0F
    .byte $01

record PlayerBank, $AE60, TitleEnd - TitleLayout
TitleLayout:
    ; The last two rows contain the nametable's 64 attribute bytes.
    .repeat 32, row
        .dbyt $2000 + row*32
        .byte 32
        .incbin "title.nam", row*32, 32
    .endrepeat
    .byte 0

.proc ResetTitleStarPosition
    lda #$FF
    sta TitleStarPosition
    ldy #7                 ; Replay the title entry's displaced initialization.
    sty $01
    rts
.endproc

.proc InitTitleScene
    jsr $EC8A               ; ClearNametablesAndSprites
    lda #0
    sta TitleTimer
    sta OAM+2
    sta OAM+6
    lda #205
    sta OAM
    lda #TitleEyeTile
    sta OAM+1
    lda #88
    sta OAM+3
    jsr NextTitleStarPosition
    rts
.endproc

.proc AnimateTitle
    inc TitleTimer
    bne frame
    jsr NextTitleStarPosition
frame:
    lda #$F8
    sta OAM+4
    lda TitleTimer
    cmp #20
    bcs wait
    lsr
    lsr
    tax
    lda TitleStarFrames,x
    sta OAM+5
    ldx TitleStarPosition
    lda TitleStarY,x
    sta OAM+4
wait:
    lda $11                ; Replay the title NMI helper's displaced instructions.
    asl
    jmp $960B
.endproc
TitleStarFrames:
    .byte TitleStarTile, TitleStarTile+1, TitleStarTile+2, TitleStarTile+1, TitleStarTile
TitleStarX:
    .byte 184,64,216
TitleStarY:
    .byte 23,23,71
TitleStarPositionCount = TitleStarY - TitleStarX
.assert * - TitleStarY = TitleStarPositionCount, error, "Title star coordinate counts differ"

.proc NextTitleStarPosition
    ldx TitleStarPosition
    inx
    cpx #TitleStarPositionCount
    bcc selected
    ldx #0
selected:
    stx TitleStarPosition
    lda TitleStarX,x
    sta OAM+7
    rts
.endproc

.proc NextTitleClearLine
    lda $18                ; TitleScreenStoryTextIndex
    bne story
    lda #$A6
    bne store
story:
    lda #$E6
store:
    sta $15                ; TitleScreenPPUAddrLo
    rts
.endproc
TitleEnd:
.assert TitleEnd <= $B900, error, "Title data exceeds unused bank space"

; The logo uses $76/$77 between the two runs of new background tiles.
ips CHR + $A220, $540
    .incbin "title.chr", 0, $540
ips CHR + $A780, TitleChrEnd - TitleChrStart
TitleChrStart:
    .incbin "title.chr", $540
TitleChrEnd:
.assert TitleChrEnd - TitleChrStart >= $3E0, error, "Missing title overlay tiles"
.assert TitleChrEnd - TitleChrStart <= $560, error, "Title art overlaps the story font"

; The title font has no exclamation mark. Use the blank tile beside its ellipsis dot.
StoryBang = $CE
ips CHR + $A000 + StoryBang*16, 8
    .byte $38,$38,$38,$38,$10,$00,$38,$00

.pushcharmap
.repeat 26, letter
    .charmap $41 + letter, $DA + letter
    .charmap $61 + letter, $DA + letter
.endrepeat
.repeat 10, digit
    .charmap $30 + digit, $D0 + digit
.endrepeat
.charmap ' ', $FB
.charmap '.', $CF
.charmap ',', $F7
.charmap '!', StoryBang
.charmap '?', $F5
.charmap '-', $F4

.macro storyLine text
    .if .strlen(text) > 20
        .error .sprintf("Story line exceeds 20 characters: %s", text)
    .else
        .byte text
        .res 20 - .strlen(text), $FB
    .endif
.endmacro

record PlayerBank, $98C9, 16*20
    .include "story.inc"
.assert * = $9A09, error, "Story page 2 must have eight lines"
.popcharmap

.byte "EOF"
