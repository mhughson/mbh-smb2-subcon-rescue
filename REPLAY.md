# Repairing or recording a Subcon Rescue playthrough

[playthrough.mmo](./playthrough.mmo) records buttons, not decisions. One changed jump, spawn or lag frame can spoil the rest of the run. Keep the original movie and matching ROM until the replacement passes [verification](#verify-before-replacing-the-movie).

| Situation | Start here |
| --- | --- |
| The game changed but the movie still finishes | Keep the inputs. Update the target ROM metadata in a [candidate](#export-a-candidate) and verify it. |
| It gets partway through | [Find the first divergence](#find-the-first-divergence), then [repair one encounter](#repair-one-encounter). |
| The route or mechanics changed substantially | [Record a new run](#record-a-new-run). Reuse objectives rather than old timings. |

The original run was tool-assisted: local searches in QuickNES, final playback in Mesen CE. **The temporary solver is not in this checkout.** The PowerShell examples work without it. The planner section explains how to rebuild it.

## Establish the baseline

1. Keep separate local ROMs. Follow [Build and test](./README.md#build-and-test) for the new build. Use clean USA PRG0 data; `apply.ps1` can finish **with a checksum warning**. Note both builds' hashes and options.
2. Open the matching **patched** ROM in Mesen CE 2.2.1. Choose **Tools > Movies > Play**. Check the original movie on the old build first. Do not load a state or run [cheats.lua](./cheats.lua) or [test.lua](./test.lua) alongside it. The regression test deliberately writes RAM after the opening.
3. Match the movie settings: NTSC, two standard NES controllers, zeroed RAM, no random mapper startup or CPU/PPU alignment, no run-ahead or extra scanlines. Use controller 1 only. Count **input polls**, including idle, lag and smoke frames, not game logic ticks or seconds.

Reference for the first complete movie, **not targets to hard-code**:

| 1-based poll | Event |
| ---: | --- |
| 1-99, 100 | Idle, then one Start press. No character picker. |
| 421, 818 | Start moving left down the shaft, then press Up at the door. |
| 1,668 / 1,698 / 1,755 | Lift the potion, drop it, enter Subspace. |
| 1,908 / 1,957 | Lift the first sleeper, then start the first Select press. |
| 126,055-126,066 | Toad holds Left+B+A while retreating from a 6-3 explosion. |
| 158,609 | Last non-neutral input: Up at the door after Wart. |
| 168,839 | **The End** after the rescue and credits. Keep the 10,230 neutral polls after the final input. |

This run took about 46:49. It cleared all 20 stages in order without warps or losing a life. It included 17 Subspace pickups, 10 nonfatal hits and a heart revival. Toad defeated Wart with all four teammates alive. A new run may have different counts.

## Read the movie once

Use Windows PowerShell from the repository root. Run the examples in the **same shell**. They work in a new temporary directory, leaving the original movie alone.

The `.mmo` is a ZIP. `GameSettings.txt` identifies the game and emulator settings, `MovieInfo.txt` describes the run, and `Input.txt` has one line per poll. For this controller layout the line is `|system|player 1|player 2`. `|..|...R..BA|........` holds Right+B+A. Columns are **`UDLRSsBA`**: uppercase `S` is Start, lowercase `s` is Select, `.` is released. Never fold case.

```powershell
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$work = Join-Path ([IO.Path]::GetTempPath()) ('subcon-' + [guid]::NewGuid().ToString('N'))
$dir = Join-Path $work 'movie'
$movie = (Get-Item -LiteralPath '.\playthrough.mmo').FullName
$rom = (Get-Item -LiteralPath '.\Super Mario Bros. 2 Subcon Rescue.nes').FullName
[IO.Compression.ZipFile]::ExtractToDirectory($movie, $dir)
$inputFile = Join-Path $dir 'Input.txt'
$settingsFile = Join-Path $dir 'GameSettings.txt'
$valid = '^[U.][D.][L.][R.][S.][s.][B.][A.]$'
$pads = [Collections.Generic.List[string]]::new()
foreach ($row in [IO.File]::ReadLines($inputFile)) {
    if ($row -cnotmatch '^\|\.\.\|(.{8})\|\.{8}$') { throw "Unexpected row: $row" }
    $pads.Add($Matches[1])
}
function Check-Pads {
    if (!$pads.Count) { throw 'Empty recording' }
    foreach ($pad in $pads) {
        if ($pad -cnotmatch $valid -or $pad -cmatch 'UD|LR') { throw "Bad input: $pad" }
    }
}
Check-Pads
$work
$pads.Count
$pads[99]  # Poll 100, not poll 99
Get-Content -LiteralPath $settingsFile -TotalCount 4
Get-FileHash -LiteralPath $rom -Algorithm SHA1
```

The movie's `SHA1` covers the **whole patched file**, including the header. It is not the source PRG+CHR SHA-256 in `apply.ps1`. Changing the hash does not fix a desync.

## Find the first divergence

Compare both builds every 30 polls, then rerun **from power-on through the first bad sample** with stride 1. Matching samples can hide an earlier transient difference. For example, delaying Start by one poll first changed the trace at 101, but samples 120, 150 and 180 matched again. The first bad 30-poll sample was 210.

This diagnostic needs `Mesen.exe` on PATH. It generates a temporary Lua input driver, **not** a native movie player. It reads RAM without changing it. The test runner can attach after poll 1. Start at the actual poll counter, check that any missed first input was neutral, sample after poll `n`, then submit row `n+1`.

```powershell
function Get-Marks([string]$Image, [int]$Limit = $pads.Count, [int]$Stride = 30) {
    Check-Pads
    if ($Limit -lt 2 -or $Limit -gt $pads.Count -or $Stride -lt 1) { throw 'Bad trace bounds' }
    $lua = @'
local pads, stride = "PADS", STRIDE
local n = assert(emu.getState()["controlManager.pollCounter"])
assert(n == 0 or (n == 1 and pads:sub(1,8) == "........"), "Start from power-on")
local function r(a) return emu.read(a, emu.memType.nesDebug) end
local names = {"up","down","left","right","start","select","b","a"}
local pad = {}
emu.addEventCallback(function()
    if n > #pads//8 then return end
    if n % stride == 0 or n == #pads//8 then
        print("MARK " .. table.concat({n,r(0x531),r(0x532),r(0x628),r(0x4AE),
            r(0x8F),r(0x4C2),r(0x4ED),256*r(0x14)+r(0x28),256*r(0x1E)+r(0x32),
            r(0x50),r(0x10),r(0x7E80),r(0x7E81),r(0x7E82),r(0x7E83)}, ","))
    end
    if n == #pads//8 then n=n+1; emu.stop(0); return end
    for i,name in ipairs(names) do pad[name] = pads:byte(8*n+i) ~= 46 end
    emu.setInput(pad, 0)
    n = n+1
end, emu.eventType.inputPolled)
'@
    $file = Join-Path $work 'trace.lua'
    $lua = $lua.Replace('PADS', ($pads.GetRange(0,$Limit) -join '')).Replace('STRIDE', "$Stride")
    [IO.File]::WriteAllText($file, $lua, [Text.Encoding]::ASCII)
    # Piping makes Windows PowerShell wait for the GUI executable and collect its output.
    $log = @(& Mesen.exe --testRunner --enableStdout --timeout=2400 $file $Image | ForEach-Object { $_ })
    $marks = @($log -clike 'MARK *')
    if ($LASTEXITCODE -ne 0 -or !$marks.Count -or $marks[-1] -cnotlike "MARK $Limit,*") {
        throw "Incomplete trace (exit $LASTEXITCODE): $($log | Select-Object -Last 5)"
    }
    $marks
}
$baseline = @(Get-Marks $rom 5209)
$baseline[-1]
```

For the original run this short check reaches stage index `0`, area `5` with Peach, health `31` and three lives. Fields are poll, stage, area, subarea, ready, character, health, lives, X, Y, player state, tick, then the four roster bytes. Output is decimal. Increase the limit only as needed. To compare two paths on disk:

```powershell
$trial = @(Get-Marks '.\changed.nes' 5209)  # Substitute the new patched ROM
if ($baseline.Count -ne $trial.Count) { throw 'Different sampling intervals or missing marks' }
for ($i = 0; $i -lt $baseline.Count; $i++) {
    if ($baseline[$i] -cne $trial[$i]) { $baseline[$i]; $trial[$i]; break }
}
if ($i -eq $baseline.Count) { "Matched $i samples" }
```

Use the same limit, stride and buttons for both builds, e.g. `Get-Marks $rom 210 1` for a dense check. Cache the baseline. If a field changed intentionally, compare **events** instead: room entered, item held, teammate recruited or boss hit.

## Repair one encounter

1. Replay the good prefix **on the new ROM**. Checkpoint just before the failing action and note the poll. Never import an old ROM's state.
2. Vary braking, jump length or the wait before B or Up. For a missed movement tick, extend the held input rather than inserting idle time. A button pressed during a pause may need releasing and pressing again.
3. Test each candidate through the next stable landing or room. Preserve the old suffix if it works. Otherwise re-plan from the first bad objective, not from power-on. Matching X/Y alone is not enough: check velocity, enemy phase, party, carried object and timers.
4. Keep a checkpoint only after the new prefix replays successfully. Repeat until the ending. If most rooms need repair, switch to a new route.

`$pads` contains eight-character strings, indexed from zero. For example, `$pads[420] = '..L.....'` sets poll 421, `$pads.Insert(420, '........')` inserts a wait **before** it, and `$pads.RemoveAt(420)` removes that row. Save a copy before experimenting; insertions shift every later index.

**Example:** the first export ran one tick late in native Mesen during a bomb explosion in 6-3. The first discrepancy was at poll 126,093, not at the ladder where progress ultimately stopped. Jumping while retreating at polls 126,055-126,066 avoided the timing boundary. That let the same route work in both emulators without redoing World 7.

## Record a new run

**Manual:** Choose **Tools > Movies > Record** in Mesen, a new filename and power-on **without save data**, not the current state. Play through the credits, stop recording and [verify](#verify-before-replacing-the-movie). No repacking required.

**Tool-assisted:** rebuild a local search loop. The original used Node.js, `koffi` and the QuickNES libretro core. Stock SMB2 movies desync because the picker, starting character, lift times and movement differ.

### Minimum useful planner

- Provide `reset`, `step(pad)`, `snapshot`, `restore` and `observe`. For libretro these use a fresh game load, controller callbacks plus `retro_run`, serialization and read-only memory access. Map buttons by name, not raw libretro button IDs. Keep snapshots private to the exact ROM and core. Query the serialized size; never assume a fixed header length.
- Store **every accepted controller poll from power-on** separately from snapshots. Roll back both emulator state and the tentative input history after a failed trial. Save the accepted prefix, ROM hash, core version, goal and result locally at each room or boss hit.
- Start from the old prefix or an empty log. [test.lua](./test.lua)'s `reachPotion` and first `visit` show useful controller actions. Adapt the movement, not the story waits, assertions or RAM writes. The first movie started with 99 idle polls, 1 Start, 320 idle, 115 Left, 130 idle, 60 Right, 30 idle, 50 Left, 12 idle and 1 Up. Recheck positions on the new build.
- Use small goals: land on a platform, take a ladder, carry the potion to the marker, enter the door, catch a projectile, land one hit. Give each a success condition and a budget. The following is **pseudocode**, not a repository command:

```text
start = snapshot(); queue = [(start, empty path)]; seen = {}
while queue has nodes and simulated polls < budget:
    node = pop lowest score
    for action in useful short button sequences from node:
        restore(node.state); path = copy(node.path)
        for pad in action:
            step(pad); append pad to path; observe game
            if dead, unintended damage, dropped cargo or wrong room: reject this action
            if goal reached: replay path from start; verify; accept and append once
        for a surviving action, enqueue its snapshot and path if it improves its state bucket
on failure: restore start, keep accepted log unchanged, report closest attempt
```

Try runs of 6-25 polls, short/long jumps, braking, waiting, and a crouch charge followed by a jump. Release A before jumping again. Rank by distance to the target plus a small cost for time (originally about `0.17 * polls`), favoring low speed for precision stops. Group nearby positions and velocities, but distinguish airborne/climbing, held buttons, cargo, float time and enemy timing. Start around 30,000 **simulated** polls per goal. If stuck, shorten the goal or change tactics before increasing the budget. A near miss is not a success.

For doors, get grounded within 5 pixels horizontally and 2 vertically of the standing position, with `abs(vx) < 6` in raw units. Try short alignment taps, release and press Up. Require the intended destination to load. For a catch, vary wait and jump hold, then tap B. Check the carried slot **after** the lift.

### What to observe

These are CPU addresses for the original patch. Recheck [switch.s](./switch.s), [test.lua](./test.lua) and the [US disassembly](https://github.com/Xkeeper0/smb2/tree/b73415e1953d7fdffd4957d5fb43fa7a13844c1c) if code or RAM layout changes.

| Addresses | Meaning during gameplay |
| --- | --- |
| `$0531`, `$0532`, `$0628` | Absolute stage `0..19`, area, normal/jar/Subspace `0/1/2`. Stage index is `3*(world-1) + stage-1`. |
| `$04AE`, `$04EC`, `$04ED`, `$10` | Area ready, game mode (`0` in game), lives, wrapping gameplay tick. The tick is **not** a poll counter. |
| `$14:$28`, `$1E:$32`, `$3C`, `$46` | X and Y (high:low), signed byte velocities. Interpret wrapped Y above the screen as negative for navigation. |
| `$50`, `$99`, `$9C`, `$042D` | State (`0` normal, `1` climbing, `2` lifting, `7` dying), airborne, carrying, carried slot. |
| `$8F`, `$7E80-$7E83` | Active ID and team indexed by Mario `0`, Peach `1`, Toad `2`, Luigi `3`. `0` alive, `$FF` undiscovered, positive values give revival order. |
| `$04C2`, `$06F6`, `$7E8C-$7E8D` | Health is `16*living-1` for a live team; size `1` small / `0` big. Wait for pending switch and heart counters to clear before asserting consistency. |
| `$7E85`, `$04C9` | Subspace sleeper ID, Peach's remaining float time. |
| `$51+i`, `$90+i`, `$0465+i`, `$045C+i` | Object state, type, HP and flash timer for slot `i=0..8`. Object coordinates use the player's high/low addresses plus `i+1`. |
| `$6000`, `$EC` | Decoded level tiles, 16 columns by 15 rows per page. Nonzero `$EC` means horizontal. Read `base + 240*page + 16*row + column` using page-local coordinates. |

### Tactics worth reusing

- **Team:** tap Select, release and wait for the eight-poll puff. Selection cycles Mario, Luigi, Toad, Peach, skipping unavailable teammates. Nonfatal damage switches automatically; hearts revive without switching. A Subspace lift does not add the pause. Cycling back to Peach in midair refreshes her float in this version.
- **Rescues:** vary a short wait *before* the potion/door sequence and inspect the sleeper after entering. Lift with B and confirm the roster changed. In 5-1 remove the upper mushroom block before dropping down; in 6-1 a sinking sleeper can still be lifted. The 7-2 chain detour leads to an optional potion room.
- **Traversal:** target a stopped position before doors and jars. For sand, repeat lift, settle and realign. For moving platforms, predict the landing relative to the mount, not the screen. Preserve the key while fleeing Phanto. Allow room changes only at intended exits.
- **Bosses:** catch Birdo's eggs (`$1E`) or reuse blocks (`$39`) against fire-only variants. Time Mouser's bombs by their fuse. Return Clawgrip's rocks (`$22`). Check all four small flames after Fryguy splits. For Wart (`$2C`), intercept vegetables from the machine (`$33` in this run), dodge bubbles, vary jump and release timing, and confirm six real HP drops. Track the same boss slot and type; disappearing offscreen is not proof of a kill.

## Export a candidate

For a repaired or generated log, use the extracted template **only for the same Mesen format and controller layout**. To supply a fresh solver result, clear `$pads` and add one eight-character P1 string per poll. Do not append to the old ending. If using the original planner's byte convention, bits 0-7 meant Right, Left, Down, Up, Start, Select, B, A; emit bit indices `3,2,1,0,4,5,6,7` in movie order.

Set `$rom` to the **new** patched ROM path. The example writes LF, UTF-8 without BOM, and a separate ZIP. Use a fresh candidate name for each retry.

```powershell
Check-Pads
$target = Get-Item -LiteralPath $rom
$hash = (Get-FileHash -LiteralPath $target.FullName -Algorithm SHA1).Hash
$settings = [IO.File]::ReadAllLines($settingsFile)
if (($settings -cmatch '^Cheat ') -or ($settings -cnotcontains 'MovieFormatVersion 3')) {
    throw 'Expected a cheat-free Mesen v3 template'
}
$settings = $settings -creplace '^GameFile .*$', "GameFile $($target.Name)"
$settings = $settings -creplace '^SHA1 .*$', "SHA1 $hash"
$utf8 = [Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText($settingsFile, ($settings -join "`n") + "`n", $utf8)
$rows = foreach ($pad in $pads) { "|..|$pad|........" }
[IO.File]::WriteAllText($inputFile, ($rows -join "`n") + "`n", $utf8)
$info = "Author `nDescription`nSubcon Rescue - power-on, $($pads.Count) controller polls.`n"
[IO.File]::WriteAllText((Join-Path $dir 'MovieInfo.txt'), $info, $utf8)
$files = (Get-ChildItem -LiteralPath $dir -Force).Name | Sort-Object
if (($files -join ',') -cne 'GameSettings.txt,Input.txt,MovieInfo.txt') { throw 'Unexpected movie contents' }
$candidate = Join-Path $work 'candidate.mmo'
[IO.Compression.ZipFile]::CreateFromDirectory($dir, $candidate)
$candidate
```

## Verify before replacing the movie

1. Replay the complete input log from a fresh start without loading search checkpoints. Check stage entries `0..19` in order, Small Mario at each new world, team persistence within a world, lives, and the final boss and exit. Check roster invariants only in stable gameplay; the ending reuses player RAM.
2. **Play the actual candidate `.mmo` in Mesen CE** from power-on with no Lua driver overriding input. Confirm the rescue, credits and visible **The End**. Reaching a poll count, observing stage 19, or passing the separate regression suite is not a completion test.
3. If checking flicker, `inputPolled` precedes sprite DMA. Read `emu.memType.nesSpriteRam` at the next poll and inspect rendered frames, not just `$0200`. The original movie had brief portrait dropouts and scanline clipping, especially during Tryclyde in 2-3 and 6-3.
4. Check the archive contains only the intended text files, correct game hash and expected input count. Only then replace `playthrough.mmo` and update the reference milestones here. Never publish ROMs, battery data, save states, cheats or temporary search files.

## Keeping the next run cheap

Run trials, comparisons and retries **locally**. Save input prefixes and milestone summaries outside Git, keyed by ROM and emulator version. Keep reusable planner source separately from generated data. Have the program report only a passed milestone or the first failed one, for example:

```text
6-3 area 2 | first difference: poll 126093 | Toad, 4 alive
expected x=878 y=64 tick=57 | actual x=880 y=64 tick=56 | Left+B
last event: first bomb wall | retry from before the throw
```

Ask for a new tactic only when local retries fail. Include a small map window and nearby objects then, not thousands of frames, whole movies or repeated emulator logs.
