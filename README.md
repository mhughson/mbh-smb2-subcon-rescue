# SMB2: Subcon Rescue

Your team is your health. Each world starts with **Small Mario** and no character-select screen. The team carries over between stages of the same world.

The **SUBCON RESCUE** title screen shows Mario at a potion door under a moonlit Subspace sky, with an occasional twinkling star that cycles through different positions. Wait to read the story, or press **Start** to skip it.

- **Rescue:** Use a potion to enter Subspace near a former mushroom spot. Jump onto the sleeping character and press **B** to lift them. The game randomly chooses from teammates you haven't found yet. Once everyone has been found, an unused spot can bring back the first teammate lost. No duplicates appear when the team is full.
- **Switch:** Tap **Select** on controller 1 to cycle through living teammates. Holding Select switches only once. A switch, a nonfatal hit or a heart revival pauses gameplay for eight frames while the potion-door smoke covers the player. Subspace rescues keep their normal pickup animation without the pause.
- **Team HUD:** The portraits start 16 pixels from the top and left edges, in fixed positions for Mario, Luigi, Toad and Princess Peach. The active portrait uses the player's colors. Rescued teammates use the level's second enemy palette (usually gray). A slot stays blank until you rescue that character. An empty ring means a heart can bring a fallen teammate back.
- **Damage:** A hit removes the active character and switches to the next survivor. With one survivor you're **Small**; with two or more you're **Big**. A heart restores one fallen teammate in the order they were lost, without changing the active character. It can't unlock a new character.
- **Restart:** Losing the last character or falling into a pit costs a life. You restart at the checkpoint as Small Mario, with the stage's rescue spots available again. Extra-life mushrooms are unchanged.

## Play

Use the headered **Super Mario Bros. 2 (USA), PRG0** ROM (262,160 bytes). Both iNES and NES 2.0 headers are supported. The script checks the PRG+CHR game data, excluding the 16-byte header (SHA-256 `cba920f9394733c82253685d7783f26a3033ba58a94623e9abf7892329b969b9`). The original iNES file has SHA-256 `47ba60fad332fdea5ae44b7979fe1ee78de1d316ee027fea2ad5fe3c0d86f25a`. The IPS offsets are not for Rev A or the Japanese Famicom Disk System game.

Place `Super Mario Bros. 2 (USA).nes` beside `smb2-subcon-rescue.ips` and run `.\apply.ps1` in PowerShell. It writes `Super Mario Bros. 2 Subcon Rescue.nes` next to it, preserving the header and leaving the original unchanged. A checksum mismatch produces a warning but still applies the patch; the result may not work. Incompatible ROM headers and sizes are still rejected. Open the generated copy in an NES emulator and start a new game rather than loading an older save state. Alternatively, apply the IPS to a clean copy of the matching ROM. Share the IPS, not the ROM.

## Replay

Open the patched ROM in Mesen CE 2.2.1, then choose **Tools > Movies > Play** and select [playthrough.mmo](./playthrough.mmo). The movie starts from power-on and contains controller inputs, not a ROM or save state. Use the patch from the same revision as the movie; gameplay timing changes can throw it out of sync.

If a change breaks playback, see [Repairing or recording a playthrough](./REPLAY.md) for how to find the first desync, reuse working inputs, or plan and verify a new run.

## Build and test

To edit the opening, change the quoted lines in [story.inc](./story.inc) and rebuild. Each page has eight lines of up to 20 characters, including spaces. The blank line and Start prompt count as the last two lines of page 2.

The title art uses a standard 1 KiB NES nametable with attributes ([title.nam](./title.nam)). Mario uses background palette 2 (`$22 $17 $06 $0F`); the entire potion door, including its base, shares palette 3 with the hearts. [title.chr](./title.chr) holds the new 8x8 tiles for slots `$22-$75` and `$78` onward, including the eye-white overlay, twinkle frames and repaired palm composites. The game's logo and story font are retained.

The IPS is generated from [switch.s](./switch.s), its includes and the artwork, not edited by hand. Keep the original ROM in this directory with the filename above. With cc65 on PATH, or unpacked at `.tools\cc65` so that `.tools\cc65\bin\cl65.exe` exists, run [build.ps1](./build.ps1), then apply the result:

```powershell
.\build.ps1
.\apply.ps1
```

In VS Code, press **Ctrl+Shift+B** to run **Build, Patch and Run** from [.vscode/tasks.json](./.vscode/tasks.json). It runs [build-and-run.ps1](./build-and-run.ps1), which regenerates the IPS, patches the ROM and opens the result in the Windows default app associated with `.nes`. A build or patch error stops the pipeline. Associate `.nes` files with your emulator in Windows first; no emulator path is hardcoded.

The project-local cc65 copy is preferred when present and is ignored by Git. It does not change the system PATH. Outside VS Code, `.\build-and-run.ps1` runs the same workflow; add `-CustomHeads` to use the alternate icons.

[hud-heads.chr](./hud-heads.chr) is an editable 4 KiB NES 2bpp CHR bank. Open it at the standard width of 16 tiles (128 pixels). Its leftmost 16-pixel column contains the default Mario, Luigi, Toad, Princess Peach and empty-ring icons, stacked vertically as in the HUD. The next 16-pixel column contains the alternate icons in the same order. Each icon is 16x16 pixels; the rest of the bank is unused.

For the heads, color indices are 0 transparent, 1 outline, 2 character color and 3 skin. The build automatically generates the reserve-palette versions and patches every player-size copy. The ring uses the reserve palette directly, and must remain horizontally symmetric because the game mirrors its left half. Edit the artwork, run `.\build.ps1`, then `.\apply.ps1`; no manual IPS editing is needed.

The default heads are 16x16 crops of the characters' standing sprites, using skin tones in place of the game's separate eye-white sprites. To use the alternate column instead, run `.\build.ps1 -CustomHeads`. Each column's ring is used with that style. Playable characters and Subspace sleepers are unchanged by HUD artwork edits.

With Mesen 2 on PATH, run the game test:

```powershell
Mesen.exe --testRunner --enableStdout --timeout=60 .\test.lua '.\Super Mario Bros. 2 Subcon Rescue.nes' | Out-Host
```

The Mesen test checks the shifted title layout, eye whites, intermittent twinkle, red hearts, connected palm trunks, copyright and story-page transitions. It compares the title sky to Subspace and plays through the first rescue with controller inputs alone, then stages extra pickups, collisions, hazards and level exits in RAM to check the remaining characters, eight-frame smoke transitions, revival order, form changes and restarts. Look for `PASS: Subcon Rescue`.

The [US disassembly](https://github.com/Xkeeper0/smb2/tree/b73415e1953d7fdffd4957d5fb43fa7a13844c1c) was the address reference. The patch uses the cartridge's original character tables and graphics.
