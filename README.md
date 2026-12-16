# SMB2: Subcon Rescue

Your team is your health. Each world starts with **Small Mario** and no character-select screen. The team carries over between stages of the same world.

The **SUBCON RESCUE** title screen shows Mario at a potion door under a moonlit Subspace sky. Wait to read the story, or press **Start** to skip it.

- **Rescue:** Use a potion to enter Subspace near a former mushroom spot. Jump onto the sleeping character and press **B** to lift them. The game randomly chooses from teammates you haven't found yet. Once everyone has been found, an unused spot can bring back the first teammate lost. No duplicates appear when the team is full.
- **Switch:** Tap **Select** on controller 1 to cycle through living teammates. Holding Select switches only once.
- **Team HUD:** The portraits start 16 pixels from the top and left edges, in fixed positions for Mario, Luigi, Toad and Princess Peach. The active portrait uses the player's colors. Rescued teammates use the level's second enemy palette (usually gray). A slot stays blank until you rescue that character. An empty ring means a heart can bring a fallen teammate back.
- **Damage:** A hit removes the active character and switches to the next survivor. With one survivor you're **Small**; with two or more you're **Big**. A heart restores one fallen teammate in the order they were lost. It can't unlock a new character.
- **Restart:** Losing the last character or falling into a pit costs a life. You restart at the checkpoint as Small Mario, with the stage's rescue spots available again. Extra-life mushrooms are unchanged.

## Play

Use the headered **Super Mario Bros. 2 (USA), PRG0** ROM (262,160 bytes, SHA-256 `47ba60fad332fdea5ae44b7979fe1ee78de1d316ee027fea2ad5fe3c0d86f25a`). The IPS offsets are not for Rev A or the Japanese Famicom Disk System game.

Place `Super Mario Bros. 2 (USA).nes` beside `smb2-subcon-rescue.ips` and run `.\apply.ps1` in PowerShell. It verifies the original and writes `Super Mario Bros. 2 (USA) - Select.nes` next to it. Open that copy in an NES emulator and start a new game rather than loading an older save state. Alternatively, apply the IPS to a clean copy of the matching ROM. Share the IPS, not the ROM.

## Build and test

To edit the opening, change the quoted lines in [story.inc](./story.inc) and rebuild. Each page has eight lines of up to 20 characters, including spaces. The blank line and Start prompt count as the last two lines of page 2.

The title art uses a standard 1 KiB NES nametable with attributes ([title.nam](./title.nam)). [title.chr](./title.chr) holds the new 8x8 tiles for slots `$22-$75` and `$78-$B1`. The other slots retain the game's logo and font.

To rebuild, keep the original ROM in this directory with the filename above. With cc65 and Mesen 2 on PATH, run:

```powershell
cl65 -t none -o .\smb2-subcon-rescue.ips .\switch.s
.\apply.ps1
Mesen.exe --testRunner --enableStdout --timeout=60 .\test.lua '.\Super Mario Bros. 2 (USA) - Select.nes' | Out-Host
```

The default build (`USE_GAME_HEADS=1`) uses 16x16 crops of the characters' standing sprites. The portraits use skin tones in place of the game's separate eye-white sprites. To use the previous custom portraits, replace the `cl65` command above with:

```powershell
cl65 -t none --asm-define USE_GAME_HEADS=0 -o .\smb2-subcon-rescue.ips .\switch.s
```

Both styles use the same patch filename. Run `.\apply.ps1` after each build to update the playable ROM. The Subspace sleepers and playable characters are unchanged by this flag.

The Mesen test compares the title sky to Subspace and plays through the first rescue with controller inputs alone. It then stages extra pickups, collisions, hazards and level exits in RAM to check the remaining characters, revival order, form changes and restarts. Look for `PASS: Subcon Rescue`.

The [US disassembly](https://github.com/Xkeeper0/smb2/tree/b73415e1953d7fdffd4957d5fb43fa7a13844c1c) was the address reference. The patch uses the cartridge's original character tables and graphics.
