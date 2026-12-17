-- Mesen 2: run once while controlling a character in Subcon Rescue.
local ram = emu.memType.nesMemory
local id = emu.read(0x008F, ram)
assert(emu.read(0x04AE, ram) ~= 0 and emu.read(0x0050, ram) < 3
    and emu.read(0x04C2, ram) ~= 0 and id < 4, "Run this in a playable level.")

-- The first four zeroes mean alive; the fifth clears the revival queue count.
for addr = 0x7E80, 0x7E84 do emu.write(addr, 0, ram) end
emu.write(0x04C2, 0x3F, ram)
emu.write(0x06F6, 0, ram)
emu.write(0x06F9, emu.read(0x1FE0E + 2 * id, emu.memType.nesPrgRom), ram)
emu.log("Full team restored. Press Select to switch.")
