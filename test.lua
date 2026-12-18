-- Copyright (c) 2026 mbh-smb2 contributors
-- Mesen 2: play through the first rescue, then stage additional encounters in 1-1.
local mario, luigi, toad, princess = 0, 3, 2, 1
local letters = {[mario]="M", [luigi]="L", [toad]="T", [princess]="P"}
local discovered = {[mario]=true}
local titleSky
local function ram(address)
    return emu.read(address, emu.memType.nesDebug)
end
local function put(address, value)
    emu.write(address, value, emu.memType.nesMemory)
end
local function prg(offset)
    return emu.read(offset, emu.memType.nesPrgRom)
end
local function oam(offset)
    return emu.read(offset, emu.memType.nesSpriteRam)
end

local function play(frames, buttons)
    for _ = 1, frames do coroutine.yield(buttons or {}) end
end

local function uninterrupted(frames, buttons)
    local start = ram(0x10)
    play(frames, buttons)
    assert((ram(0x10) - start) % 256 == frames, "Unexpected team-change pause")
end

local function playChange(frames, buttons)
    local active, size = ram(0x8F), ram(0x6F6)
    play(1, buttons)
    local tick, x, y = ram(0x10), ram(0x428), ram(0x42B)
    local enemyX, enemyY = ram(0x2C), ram(0x36)
    for age = 0, 7 do
        assert(ram(0x10) == tick and ram(0x428) == x and ram(0x42B) == y
            and ram(0x2C) == enemyX and ram(0x36) == enemyY, "Gameplay moved during the puff")
        assert(ram(0x8F) == active and ram(0x6F6) == size, "Player changed before the puff finished")
        -- inputPolled runs before sprite DMA. Inspect the displayed frame at the next poll.
        play(1, frames > 1 and buttons)
        for part = 0, 3 do
            local o = 0x20 + part*4
            assert(oam(o) == y + (part//2)*16 and oam(o+3) == x + (part%2)*8,
                "Switch smoke is not over the player")
            assert(oam(o+1) == 0x34 + (age//2)*2 and oam(o+2) == 1 + (part%2)*0x40,
                "Expected the animated potion-door puff instead of the player")
        end
        for o = 0, 0xFC, 4 do
            if oam(o) < 240 and (oam(o+3) == x or oam(o+3) == x+8) then
                local tile = oam(o+1)
                assert(tile ~= 0xD5 and tile ~= 0xD7 and tile ~= 0xD9, "Player eyes visible through smoke")
            end
        end
    end
    assert((ram(0x10) - tick) % 256 == 1, "Gameplay did not resume after eight frames")
    if frames > 2 then uninterrupted(frames-2, buttons) end
end

local function waitFor(address, value)
    for _ = 1, 500 do
        if ram(address) == value then return end
        play(1)
    end
    error(("Timed out waiting for $%04X = %02X"):format(address, value))
end

local function checkCharacter(id)
    assert(ram(0x8F) == id, ("Expected character %d, got %d"):format(id, ram(0x8F)))
    local stats = 0x143CD + prg(0x143C9 + id)
    for i = 0, 22 do
        assert(ram(0x546 + i) == prg(stats + i), "Wrong active character stats")
    end

    -- Check the PPU's mapped tiles and visible colors, not just their CPU mirrors.
    local bank = prg(0x1FE0E + 2 * id + ram(0x6F6))
    assert(emu.convertAddress(0, emu.memType.nesPpuMemory).address == bank * 1024, "Wrong sprite bank")
    for i = 1, 3 do
        local color = emu.read(0x10 + i, emu.memType.nesPaletteRam)
        assert(color == prg(0x14429 + 4 * id + i), "Wrong sprite palette")
    end
end

local function sprite(tile, x)
    for o = 0x200, 0x2FC, 4 do
        if ram(o) < 240 and ram(o+1) == tile and ram(o+3) == x then return o end
    end
end

local function portraitAt(x, y)
    for o = 0x200, 0x2F8, 4 do
        if ram(o)+1 == y and ram(o+3) == x and ram(o+4)+1 == y and ram(o+7) == x+8 then return o end
    end
end

local function checkPortrait(o, id, active)
    -- Both halves must match this character's large-form portrait, even
    -- when the player is small or the HUD is using the reserve palette.
    local source = prg(0x1FE0E + 2*id) * 1024 + 0x3C0
    for side = 0, 1 do
        local tile = ram(o + 1 + side*4)
        local addr = (tile & 1)*0x1000 + (tile & 0xFE)*16
        assert(ram(o + 2 + side*4) == (active and 0 or 2), "Wrong team palette for " .. letters[id])
        for i = 0, 31 do
            local expected = emu.read(source + side*32 + i, emu.memType.nesChrRom)
            if not active and (i & 8) ~= 0 then
                -- Swapping colors 1 and 3 toggles plane 1 wherever plane 0 is set.
                expected = expected ~ emu.read(source + side*32 + i-8, emu.memType.nesChrRom)
            end
            assert(emu.read(addr+i, emu.memType.nesPpuDebug) == expected, "Wrong portrait for " .. letters[id])
        end
    end
end

local function checkTeam(...)
    local team = {...}
    if #team > 0 then
        checkCharacter(team[1])
        assert(ram(0x6F6) == (#team == 1 and 1 or 0), "Wrong player size")
    end
    assert(ram(0x4C2) == math.max(0, 16 * #team - 1), "Wrong number of hits left")
    local alive = {}
    for _, id in ipairs(team) do alive[id] = true end
    local x, y = 16, 16
    for _, id in ipairs({mario, luigi, toad, princess}) do
        local o = portraitAt(x, y)
        if #team == 0 or not discovered[id] then
            assert(not o, "Unexpected HUD slot for " .. letters[id])
        elseif alive[id] then
            assert(o, "Missing portrait for " .. letters[id])
            checkPortrait(o, id, id == team[1])
        else
            assert(o and ram(o+1) == 0x5E and ram(o+5) == 0x5E and ram(o+2) == 2 and ram(o+6) == 0x42,
                "Expected a recoverable teammate's ring for " .. letters[id])
        end
        y = y + 18
    end
    assert(not portraitAt(x, y), "Unexpected extra portrait")
    assert(not sprite(0xDF, 9), "Unexpected selection arrow beside the portraits")
end

local function titlePalette(column, row)
    local attribute = emu.read(0x23C0 + (row//4)*8 + column//4, emu.memType.nesPpuMemory)
    return (attribute >> (((row & 2) << 1) + (column & 2))) & 3
end

local function checkTitle()
    local outline = emu.getPixel(92, 206)
    local skin = emu.getPixel(87, 208)
    local creditRow = 22
    local white = emu.getPixel(67, creditRow*8)
    assert(outline ~= skin and white ~= skin and white ~= outline, "Wrong title face colors")
    for i, color in ipairs({0x22, 0x17, 0x06, 0x0F}) do
        assert(emu.read(0x08 + i - 1, emu.memType.nesPaletteRam) == color, "Wrong title Mario palette")
    end
    for row = 24, 28, 2 do
        assert(titlePalette(10, row) == 2, "Title Mario should use palette 2")
        assert(titlePalette(15, row) == 3 and titlePalette(16, row) == 3,
            "Both halves of the title door should use palette 3 down to the base")
    end
    for _, x in ipairs({89, 91}) do
        for y = 207, 208 do
            assert(emu.getPixel(x, y) == outline, "Missing Mario's title-screen eye")
        end
    end
    for y = 206, 208 do
        assert(emu.getPixel(88, y) == white, "Missing Mario's title-screen eye white")
        assert(emu.getPixel(90, y) == skin, "Missing skin-colored strip between Mario's eyes")
    end
    for _, x in ipairs({89, 91}) do
        assert(emu.getPixel(x, 206) == white, "Eye-white shape does not match the gameplay reference")
    end
    assert(emu.read(0x208B, emu.memType.nesPpuMemory) == 0, "Logo was not shifted up 16 pixels")
    assert(emu.read(0x2268, emu.memType.nesPpuMemory) == 0x51, "Subtitle was not shifted up 16 pixels")
    local copyright = 0x2000 + creditRow*32 + 7
    assert(emu.read(copyright, emu.memType.nesPpuMemory) == 0xF8, "Missing title copyright symbol")
    local notice = "2026 MATT HUGHSON"
    for i = 1, #notice do
        local char = notice:byte(i)
        local tile
        if char == 32 then
            tile = 0xFB
        elseif char >= 48 and char <= 57 then
            tile = 0xD0 + char - 48
        else
            tile = 0xDA + char - 65
        end
        assert(emu.read(copyright+i, emu.memType.nesPpuMemory) == tile, "Wrong title copyright notice")
    end
    for _, column in ipairs({7, 24}) do
        local palette = titlePalette(column, creditRow)
        assert(emu.read(palette*4+1, emu.memType.nesPaletteRam) == 0x30, "Copyright notice should be white")
    end
    for _, column in ipairs({6, 24}) do
        for _, row in ipairs({18, 20}) do
            local palette = titlePalette(column, row)
            assert(emu.read(palette*4+2, emu.memType.nesPaletteRam) == 0x16, "Title heart should be red in both halves")
        end
    end
    for _, trunk in ipairs({{238, 120, 56}, {222, 168, 40}}) do
        for y = trunk[2], trunk[2]+trunk[3]-1 do
            for x = trunk[1], trunk[1]+3 do
                assert(emu.getPixel(x, y) == outline, "Gap in a right-side palm trunk")
            end
        end
    end
    for _, face in ipairs({{148, 218}, {168, 221}, {188, 219}}) do
        for y = face[2], face[2]+1 do
            for x = face[1], face[1]+7 do
                assert(emu.getPixel(x, y) == outline, "Title sleeper face should be black")
            end
        end
    end
    local positions = {{184, 24}, {64, 24}, {216, 72}}
    local visible, bursts, shapes, seen = 0, 0, {}, {}
    local previous, lastPosition
    for _ = 1, 768 do
        local pixels, position = 0, nil
        for i, spot in ipairs(positions) do
            local count = 0
            for y = spot[2], spot[2]+7 do
                for x = spot[1], spot[1]+7 do
                    if emu.getPixel(x, y) == white then count = count + 1 end
                end
            end
            if count > 0 then
                assert(not position, "More than one title star is twinkling")
                pixels, position = count, i
            end
        end
        shapes[pixels] = true
        if position then
            visible = visible + 1
            seen[position] = true
            if previous then
                assert(position == previous, "Title star moved during a twinkle")
            else
                assert(position ~= lastPosition, "Title star repeated its previous position")
                lastPosition = position
                bursts = bursts + 1
            end
        end
        previous = position
        play(1)
    end
    assert(visible == 60 and bursts == 3 and seen[1] and seen[2] and seen[3] and
        shapes[0] and shapes[5] and shapes[9] and shapes[17],
        "Expected unchanged twinkle timing and animation at three different positions")
end

local function checkStoryPages()
    local function page(first, last)
        for _ = 1, 1200 do
            if ram(0x18) >= first and ram(0x18) <= last then
                play(2)
                return
            end
            play(1)
        end
        error("Timed out waiting for title story page " .. first)
    end
    for _, indices in ipairs({{1, 8}, {10, 17}}) do
        page(indices[1], indices[2])
        assert(emu.read(0x208B, emu.memType.nesPpuMemory) == 0xFB, "Shifted logo was not cleared for the story")
        local heading = "STORY"
        for i = 1, #heading do
            assert(emu.read(0x20AD+i, emu.memType.nesPpuMemory) == 0xDA + heading:byte(i) - 65,
                "Story heading was erased")
        end
    end
    page(0, 0)
    play(99)
    assert(emu.read(0x208B, emu.memType.nesPpuMemory) == 0, "Shifted title did not return after the story")
end

local function reachPotion()
    play(99)
    titleSky = emu.read(0, emu.memType.nesPaletteRam)
    checkTitle()
    checkStoryPages()
    play(1, {start=true})
    -- Never press A at a character picker.
    waitFor(0x4AE, 1)
    waitFor(0x41B, 0)
    play(5)
    uninterrupted(5, {select=true})
    checkTeam(mario)
    waitFor(0x99, 0)
    play(10)

    -- Wrap left down the shaft, step off the last ledge, and enter the door.
    play(115, {left=true})
    play(130)
    play(60, {right=true})
    play(30)
    -- The fall can clip the last platform. Release left within braking distance.
    for _ = 1, 70 do
        local x = ram(0x28)
        if x >= 224 and x <= 230 then break end
        play(1, {left=true})
    end
    play(12)
    play(1, {up=true})
    play(150)
    assert(ram(0xEC) ~= 0, "Did not reach the horizontal area")
    play(45, {right=true})
    play(14)
    play(1, {b=true})
    play(35)
    play(28, {b=true, right=true})
    play(40, {a=true, b=true, right=true})
    play(21, {b=true, right=true})
    play(40, {a=true, b=true, right=true})
    play(68, {b=true, right=true})
    play(10)
    play(35, {up=true})
    play(220) -- Wait for the pink Shy Guy to turn around.
    play(95, {up=true})
    play(20, {left=true})
    play(14)
end

local function visit(expectSleeper, marker, teammate)
    if marker then
        -- Replant the potion and a mushroom marker instead of replaying another level.
        put(0x614A, marker)
        put(0x614E, 0x49)
        play(14, {right=true})
        play(1, {left=true})
        play(10)
    end
    local worldBank = ram(0x6FC)
    play(1, {b=true})
    if teammate then
        play(2)
        assert(ram(0x50) == 2, "Did not start lifting")
        playChange(1, {select=true})
        play(40)
        checkTeam(teammate, mario)
        local itemY = 0x33 + ram(0x42D)
        local carryY = ram(itemY)
        playChange(1, {select=true})
        play(4)
        checkTeam(mario, teammate)
        assert(ram(itemY) ~= carryY, "Carried item did not follow the new character")
    else
        play(marker and 40 or 29)
    end
    assert(ram(0x9C) == 1 and ram(0x90 + ram(0x42D)) == 0x3E, "Missed the potion")
    play(1, {b=true})
    play(30)
    play(marker and 14 or 12, {left=true})
    play(14)
    play(1, {up=true})
    play(108)
    assert(ram(0x628) == 2, "Missed Subspace")
    assert(emu.read(0, emu.memType.nesPaletteRam) == titleSky, "Title sky does not match Subspace")
    local sleeper, duck
    for id = 0, 3 do
        local o = sprite(0xC0 + 2*id, 176)
        if o then sleeper, duck = id, o end
    end
    if expectSleeper then
        assert(duck and ram(duck+5) == ram(duck+1) and ram(duck+6) == 0x43, "Missing crouched sleeper")
        assert(not discovered[sleeper], "Repeated a character before finding everyone")
        assert(emu.convertAddress(0xC00, emu.memType.nesPpuMemory).address == 0xC400,
            "Closed-eye sprite bank not mapped")
        for i = 1, 3 do
            assert(emu.read(0x1C+i, emu.memType.nesPaletteRam) == prg(0x14429 + 4*sleeper + i),
                "Wrong sleeper colors")
        end
        local z = assert(sprite(0xC8, 184), "Missing Zs")
        local zY = ram(z)
        assert(zY < ram(duck), "Zs should be above the sleeper")
        play(8, {right=true})
        assert(ram(assert(sprite(0xC8, 184))) ~= zY, "Zs did not float")
        play(1, {right=true, a=true})
        play(25, {right=true})
        play(10)
        local before = ram(0x4C2)
        play(1, {b=true})
        uninterrupted(48)
        assert(ram(0x4C2) == before + 16 and ram(0x9C) == 0, "Lift failed to recruit")
        discovered[sleeper] = true
        if not marker then
            checkTeam(mario, sleeper)
            playChange(9, {select=true})
            checkTeam(sleeper, mario)
        end
        play(34, {left=true})
        play(10)
    else
        assert(not duck and ram(0x51) == 0, "Unexpected duplicate sleeper")
    end
    play(1, {up=true})
    play(125)
    assert(ram(0x628) == 0 and ram(0x6FC) == worldBank, "World sprites not restored on exit")
    return sleeper
end

-- Move an existing enemy into contact for one frame. Let the game handle the hit.
local function hit()
    waitFor(0x85, 0)
    local original = {}
    for _, addr in ipairs({0x2C, 0x18, 0x36, 0x22}) do original[addr] = ram(addr) end
    put(0x2C, ram(0x28))
    put(0x18, ram(0x14))
    put(0x36, ram(0x32) + 16)
    put(0x22, ram(0x1E))
    playChange(1)
    for addr, value in pairs(original) do put(addr, value) end
    play(3)
end

local function heart(wasted)
    -- Place a heart in object slot 0. Neither HP nor the roster is written by the test.
    put(0x51, 1)
    put(0x90, 0)
    put(0x29, ram(0x28))
    put(0x15, ram(0x14))
    put(0x33, ram(0x32) + 13)
    put(0x1F, ram(0x1E))
    put(0x65, 1)
    put(0x46E, 7)
    put(0x489, 0)
    put(0x441, 255)
    if wasted then uninterrupted(6) else playChange(6) end
    assert(ram(0x51) == 0, "Heart did not collide")
end

local function spikes(fatal)
    local floor = 0x6000 + ram(0x14)*240 + math.floor((ram(0x32)+32)/16)*16 + math.floor(ram(0x28)/16)
    local left, right = ram(floor), ram(floor+1)
    put(floor, 0x1A)
    put(floor+1, 0x1A)
    if fatal then uninterrupted(6) else playChange(6) end
    put(floor, left)
    put(floor+1, right)
end

local function test()
    reachPotion()
    local first = visit(true)
    checkTeam(first, mario)
    hit()
    uninterrupted(12, {select=true})
    checkTeam(mario)
    play(30)
    heart()
    checkTeam(mario, first)
    heart(true)
    checkTeam(mario, first)

    visit(false, 0x41) -- The first mushroom spot was already consumed.
    local second = visit(true, 0x42, first)
    checkTeam(mario, first, second)
    put(0x4FB, 0) -- Simulate a fresh stage's first pickup.
    local third = visit(true, 0x41)
    print("Rescue order: " .. letters[first] .. letters[second] .. letters[third])
    checkTeam(mario, luigi, toad, princess)
    put(0x4FC, 0)
    visit(false, 0x42)
    playChange(8, {select=true})
    checkTeam(luigi, toad, princess, mario)

    hit()
    checkTeam(toad, princess, mario)
    waitFor(0x85, 0)
    playChange(1, {select=true})
    play(3)
    checkTeam(princess, mario, toad)
    hit()
    checkTeam(mario, toad)
    waitFor(0x85, 0)
    hit()
    checkTeam(toad)
    waitFor(0x85, 0)
    heart()
    checkTeam(toad, luigi)
    heart()
    checkTeam(toad, princess, luigi)
    heart()
    checkTeam(toad, princess, mario, luigi)

    -- Take the normal end-of-stage and end-of-world paths, without playing the boss.
    for _ = 1, 3 do
        playChange(2, {select=true})
        play(5)
    end
    for page = 0, 9 do
        put(0x51D + page*2, 1)
        put(0x51E + page*2, 0)
    end
    put(0x4EC, 3)
    play(530)
    assert(ram(0x531) == 1, "Did not reach 1-2")
    checkTeam(luigi, toad, princess, mario)
    play(1, {start=true})
    waitFor(0x100, 0x41)
    play(3, {select=true})
    play(4)
    play(1, {start=true})
    play(95)
    checkTeam(luigi, toad, princess, mario)

    play(66, {down=true})
    assert(ram(0x4CA) == 60, "Jump was not charged")
    playChange(25, {select=true, a=true})
    checkTeam(toad, princess, mario, luigi)
    play(3, {a=true})
    playChange(10, {select=true, a=true})
    checkTeam(princess, mario, luigi, toad)
    assert(ram(0x4C9) > 0, "Princess could not float")
    play(2, {a=true})
    playChange(1, {select=true, a=true})
    play(64)
    assert(ram(0x4C9) == 0, "Mario inherited Princess's float")
    checkTeam(mario, luigi, toad, princess)
    spikes()
    checkTeam(luigi, toad, princess)
    play(123)

    put(0x531, 2)
    put(0x4EC, 3)
    play(450)
    assert(ram(0x635) == 1, "Did not reach World 2")
    discovered = {[mario]=true}
    checkTeam(mario)
    local lives = ram(0x4ED)
    spikes(true)
    assert(ram(0x50) == 7 and ram(0x4C2) == 0, "Last hit did not end the life")
    checkTeam()
    play(440)
    assert(ram(0x4ED) == lives - 1, "Expected to lose exactly one life")
    checkTeam(mario)
end

local run = coroutine.create(test)
emu.addEventCallback(function()
    local ok, buttons = coroutine.resume(run)
    if not ok then
        print("FAIL: " .. buttons)
        emu.stop(1)
    elseif coroutine.status(run) == "dead" then
        print("PASS: Subcon Rescue - title layout, eye whites, twinkle, hearts, palms, story, copyright, sky, sleepers, portraits, palettes, roster, sizes, switch smoke, Select, damage, hearts and world starts")
        emu.stop(0)
    else
        emu.setInput(buttons, 0)
    end
end, emu.eventType.inputPolled)
