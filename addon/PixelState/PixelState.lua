-- Encodes player and target state into a grid of solid-color blocks at the
-- bottom-left of the screen so an external program can read it by sampling
-- pixel colors. The top-left corner is left to other addons' strips, such as
-- WoW AI's, which would cover the grid there.
--
-- Each block is one physical pixel (BLOCK_SIZE). The grid is GRID_COLUMNS
-- blocks wide and GRID_ROWS tall, its bottom row on the screen's bottom edge:
-- block N is the pixel at x = N % 64, y = floor(N / 64), counted from the
-- grid's top-left, which is GRID_ROWS pixels above the screen's bottom-left
-- corner. Block 0 is always on, as the anchor a reader finds the rest from.
--
-- Blocks 1-5 are color bytes: every channel is one byte (0-255) and 16-bit
-- values are split high byte, low byte. They need the exact color to reach the
-- reader and were seen to read wrong on some displays (level 18 read as 12).
-- Blocks 0 and 6 and the bit blocks from 7 on use only full-off and full-on
-- channels, which read true under any gamma, HDR or color filter.
--
--   Block 0: 255, 0, 255                  anchor, always on
--   Block 1: x high, x low, facing        x is map position 0-1 scaled to 0-65535
--   Block 2: y high, y low, flags         facing is 0-2pi scaled to 0-255
--   Block 3: map id high, map id low, player health %
--   Block 4: player power %, target health %, checksum
--   Block 5: player level, target level, flags2
--            target level is 0 with no target and 255 for a skull (??) target
--            flags2: 1 = target within melee reach (CheckInteractDistance, ~10 yd),
--                    2 = target can be attacked, 4 = player is moving
--                    (GetUnitSpeed)
--   Block 6: 255, 255, 255 while a text box has keyboard focus (chat or any
--            edit box), 0, 0, 0 otherwise. Only full-on and full-off, so it
--            reads true under any gamma, brightness or contrast setting.
--
-- Flags: 1 = in combat, 2 = has target, 4 = target dead, 8 = player dead,
-- 16 = target in range of RANGE_SPELL, 32 = the game said "facing the wrong
-- way" within the last FACING_ERROR_SECONDS, 64 = auto-attacking or wanding,
-- 128 = casting or channelling.
-- Percentages are scaled to 0-255. Position and facing read 0 where the game
-- hides them, such as inside instances.
-- Checksum is the sum of every other channel in blocks 1-5, modulo 256. Reject
-- a frame when it does not match, since it means a sample caught a partial redraw
-- or the colors were shifted by gamma, HDR, or color filters.
--
-- Bit blocks: a channel is a bit, 1 when above half. A block's value is
-- red * 4 + green * 2 + blue (0-7). A number wider than 3 bits spans
-- consecutive blocks, highest bits first.
--
--   Block 7:      GRID_VERSION. Never 0, so a black screen is not a valid grid.
--   Block 8-9:    player class ID (third return of UnitClass), 6 bits
--   Block 10:     red = in a party or raid, green = in a raid, blue = has target
--   Block 11:     red = target dead, green = target can be attacked,
--                 blue = target casting or channelling
--   Block 12:     red = target is a player, green = target is elite, rare
--                 elite or boss, blue = target is targeting you
--   Block 13:     red = target tapped by someone else, green = target health
--                 known, blue = debuffs known
--   Block 14:     target health band 0-7: floor(health / max * 8), 7 when full.
--                 Band N is N/8 up to (N+1)/8 of full health. Valid only while
--                 "health known" is set: it is clear, and the band 0, with no
--                 target or when the game withholds the health.
--   Block 15:     target distance: red = within ~10 yd, green = within ~28 yd
--                 (CheckInteractDistance), blue = in range of RANGE_SPELL.
--                 Red and green read no in combat on clients that block
--                 that call there.
--   Block 16-17:  number of debuffs on the target, 0-40, 6 bits. Valid only
--                 while "debuffs known" is set: it is clear, the count 0 and
--                 no slot drawn, with no target or while the game withholds
--                 the target's auras, as clients with secret values do in
--                 combat. A count of 0 then means unknown, not "no debuffs".
--   Block 18-21:  state checksum, 12 bits
--   Block 22-29:  debuff checksum, 24 bits
--   Block 30:     white while blocks 31-37 hold the health thermometer, black
--                 otherwise
--   Block 31-37:  target health thermometer, drawn only while there is a
--                 target whose health the game withholds ("health known"
--                 clear) on a client that can draw it. Block 30 + N is white
--                 while the target has at least N/8 of its health and black
--                 below that, so the health band is the number of white
--                 blocks, which are always the first ones. The client paints
--                 them from the hidden health, so they are in no checksum:
--                 reject a sample with a white block after a black one.
--   Block 38:     red = has a focus, green = focus is a player
--   Block 39-63:  unused, not drawn. Block 38 held a "player is seated" flag
--                 in grid version 2. It was dropped: this client (1.12-era)
--                 exposes no signal that changes across /sit, so the flag read
--                 "not seated" always, and anti-AFK now sends /stand
--                 unconditionally instead of waiting for a yes that never comes.
--                 The probe behind that: seventeen candidates (IsResting,
--                 GetRestState, HasFullControl, UnitOnTaxi, IsPlayerMoving,
--                 IsFlying, IsSwimming, UnitIsDead, UnitIsDeadOrGhost,
--                 UnitAffectingCombat, GetShapeshiftForm, UnitHealth, GetTime,
--                 InCombatLockdown, IsMounted, UnitExists("target")) encoded
--                 into blocks 39-54 and diffed across /sit: none changed.
--   Block 64-383: 40 debuff slots of 8 blocks: slot S (0-39) is blocks
--                 64 + S * 8 to 71 + S * 8, the debuff's spell ID as 24 bits.
--                 Slots fill from 0 in the game's debuff order. A slot past
--                 the debuff count is not drawn, so the game shows through:
--                 do not sample it, it counts as 0. A debuff whose ID the
--                 game withholds reads 0.
--
-- All target bits read 0 with no target. A withheld yes/no reads no.
-- A checksum is the sum of index * value over the blocks it covers: the state
-- checksum covers blocks 7-17 and 38, the debuff checksum blocks 16-17 and 64-383.
-- Neither can overflow its field. Weighting by index catches a block that
-- changed and debuffs that shifted slots between two samples, which a plain
-- sum or parity would miss. Two checksums so a reader wanting only class or
-- target state reads blocks 7-21 and 38 and skips the 320 debuff blocks.
--
-- Text panel: clients with secret values (WoW Forever) withhold some values
-- from addons, such as another player's class in a battleground. The addon
-- cannot compare, count or encode a withheld value, but a FontString can
-- display it, so those values are drawn as text for the reader to OCR. The
-- panel is TEXT_WIDTH x 3 * TEXT_ROW pixels, its bottom edge 2 pixels above
-- the grid's top row: one row per TEXT_UNITS entry from the top, the target,
-- the focus and the unit under the mouse. Each row
-- has four cells starting at the x offsets in TEXT_COLUMNS: class token
-- (WARRIOR, WARLOCK), creature type (Humanoid, Totem), cast or channel
-- spell ID, and name, last because NPC names hold spaces. A cell reads NONE
-- when there is no such value (no unit, not casting) and ? when the game
-- refused the read itself.

local BLOCK_SIZE = 1
local GRID_COLUMNS = 64
local GRID_ROWS = 6
local GRID_VERSION = 3
local DEBUFF_SLOTS = 40
-- the block that says the health thermometer is drawn; its 7 blocks follow
local THERMOMETER = 30
-- the spell whose range decides "in range": the external reader stops walking
-- and starts casting once the target is inside it
local RANGE_SPELL = "Shadow Bolt"
-- newer clients moved the global into C_Spell and return a boolean instead of 1
local isSpellInRange = C_Spell and C_Spell.IsSpellInRange or IsSpellInRange
-- the API has no "is the target in front of me", so the game's own error is
-- the signal; it is held long enough for a reader polling every ~100 ms
local FACING_ERROR_SECONDS = 1
local FACING_ERRORS = {
    [ERR_BADATTACKFACING] = true,
    [SPELL_FAILED_UNIT_NOT_INFRONT] = true,
}
local facingErrorAt = 0
-- The strip is redrawn this often rather than every frame, so all the squares
-- hold the same values while a reader samples them one pixel at a time.
local UPDATE_SECONDS = 0.05
-- Attack and Shoot are toggles, so the reader must know whether one is on
-- before pressing it, or the press switches it off
local ATTACK_SPELL_ID = 6603
local WAND_SPELL = "Shoot"
local isCurrentSpell = C_Spell and C_Spell.IsCurrentSpell or IsCurrentSpell
local isAutoRepeatSpell = C_Spell and C_Spell.IsAutoRepeatSpell or IsAutoRepeatSpell
-- newer clients return a table per debuff; older ones only have UnitDebuff
local getDebuffData = C_UnitAuras and C_UnitAuras.GetDebuffDataByIndex
-- Clients with secret values refuse the debuff read outright while auras are
-- secret: the call raises, so there is no result to check and it has to be
-- skipped. Clients without them have no C_Secrets and always allow the read.
local aurasAreSecret = C_Secrets and C_Secrets.ShouldAurasBeSecret or function() return false end
-- The same clients protect CheckInteractDistance in combat: the call is
-- blocked and reported as an addon error, so it is not made then and the
-- target counts as not within reach, like any withheld yes/no.
local function withinInteractDistance(tier)
    if C_Secrets and InCombatLockdown() then
        return false
    end
    return CheckInteractDistance("target", tier)
end
local ELITE = { elite = true, rareelite = true, worldboss = true }
-- 10 pixels is the smallest size that read true: at 8 the OCR merged cells and
-- misread letters. The number font is the client's narrow face.
local TEXT_SIZE = 10
local TEXT_FONT = NumberFontNormal and NumberFontNormal:GetFont() or STANDARD_TEXT_FONT
local TEXT_ROW = 12
local TEXT_WIDTH = 330
local TEXT_COLUMNS = { 2, 92, 180, 233 }
local TEXT_UNITS = { "target", "focus", "mouseover" }

local frame = CreateFrame("Frame", "PixelStateFrame", UIParent)
frame:SetIgnoreParentScale(true)
frame:SetFrameStrata("TOOLTIP")
frame:SetPoint("BOTTOMLEFT")
frame:SetSize(BLOCK_SIZE * GRID_COLUMNS, BLOCK_SIZE * GRID_ROWS)

local blocks = {}
for i = 0, GRID_COLUMNS * GRID_ROWS - 1 do
    local texture = frame:CreateTexture(nil, "OVERLAY")
    texture:SetSize(BLOCK_SIZE, BLOCK_SIZE)
    local column, row = i % GRID_COLUMNS, math.floor(i / GRID_COLUMNS)
    texture:SetPoint("TOPLEFT", column * BLOCK_SIZE, -row * BLOCK_SIZE)
    blocks[i] = texture
end

-- Clients with secret values hide the target's health from addon code but
-- let it drive a widget: a colour curve turns the hidden health into a colour
-- for a texture. One step curve per thermometer block, black below its eighth
-- of full health and white from it up, puts the health band on screen without
-- the addon ever holding the number. nil on clients without colour curves,
-- which do not hide the health either.
local healthCurves = nil
if C_CurveUtil and C_CurveUtil.CreateColorCurve then
    healthCurves = {}
    for step = 1, 7 do
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0, CreateColor(0, 0, 0, 1))
        curve:AddPoint(step / 8, CreateColor(1, 1, 1, 1))
        healthCurves[step] = curve
        -- white, for the curve's colour to tint
        blocks[THERMOMETER + step]:SetColorTexture(1, 1, 1)
    end
end

local function setBlock(index, red, green, blue)
    blocks[index]:SetColorTexture(red / 255, green / 255, blue / 255)
end

-- The value each bit block shows. Checksums are summed from it, and a block is
-- repainted only when its value changes: nearly all of the ~380 hold still
-- between updates.
local grid = {}

-- Writes a number across `count` bit blocks starting at `index`, 3 bits per
-- block, highest bits first.
local function setBits(index, count, value)
    for i = index + count - 1, index, -1 do
        local bits = value % 8
        value = math.floor(value / 8)
        if grid[i] ~= bits then
            grid[i] = bits
            blocks[i]:SetColorTexture(math.floor(bits / 4), math.floor(bits / 2) % 2, bits % 2)
        end
    end
end

local function gridChecksum(first, last)
    local sum = 0
    for i = first, last do
        sum = sum + i * grid[i]
    end
    return sum
end

-- Clients with secret values (such as WoW Forever) withhold some numbers from
-- addons in combat or always, and arithmetic on one raises an error that would
-- stop the whole strip. A withheld number reads 0.
local isSecret = issecretvalue or function() return false end
local function plain(value)
    if isSecret(value) then
        return 0
    end
    return value
end

-- A withheld yes/no reads no: testing one raises just like arithmetic does.
local function flag(answer, weight)
    if isSecret(answer) or not answer then
        return 0
    end
    return weight
end

local function splitBytes(value)
    return math.floor(value / 256), value % 256
end

local function percentByte(current, maximum)
    current, maximum = plain(current), plain(maximum)
    if maximum == 0 then
        return 0
    end
    return math.floor(current / maximum * 255)
end

local function readPosition()
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then
        return 0, 0, 0
    end
    local position = C_Map.GetPlayerMapPosition(mapID, "player")
    if not position then
        return mapID, 0, 0
    end
    return mapID, math.floor(plain(position.x) * 65535), math.floor(plain(position.y) * 65535)
end

local function targetInRange()
    local inRange = isSpellInRange(RANGE_SPELL, "target")
    return inRange == true or inRange == 1
end

local function readFlags()
    local flags = 0
    if UnitAffectingCombat("player") then
        flags = flags + 1
    end
    if UnitExists("target") then
        flags = flags + 2
        if UnitIsDead("target") then
            flags = flags + 4
        end
        if targetInRange() then
            flags = flags + 16
        end
        if GetTime() - facingErrorAt < FACING_ERROR_SECONDS then
            flags = flags + 32
        end
    end
    if UnitIsDeadOrGhost("player") then
        flags = flags + 8
    end
    if isCurrentSpell(ATTACK_SPELL_ID) or isAutoRepeatSpell(WAND_SPELL) then
        flags = flags + 64
    end
    if UnitCastingInfo("player") or UnitChannelInfo("player") then
        flags = flags + 128
    end
    return flags
end

-- 1 UI unit equals 1 physical pixel when the frame scale is 768 / screen height,
-- because the UI coordinate space is always 768 units tall.
local function matchPhysicalPixels()
    local _, screenHeight = GetPhysicalScreenSize()
    frame:SetScale(768 / screenHeight)
end

local function update()
    local mapID, x, y = readPosition()
    local facing = math.floor(plain(GetPlayerFacing() or 0) / (2 * math.pi) * 255)
    local flags = readFlags()
    local health = percentByte(UnitHealth("player"), UnitHealthMax("player"))
    local power = percentByte(UnitPower("player"), UnitPowerMax("player"))
    local targetHealth = percentByte(UnitHealth("target"), UnitHealthMax("target"))
    local level = plain(UnitLevel("player"))
    local targetLevel = 0
    local flags2 = 0
    if plain(GetUnitSpeed("player")) > 0 then
        flags2 = flags2 + 4
    end
    if UnitExists("target") then
        targetLevel = plain(UnitLevel("target"))
        if targetLevel < 1 then
            targetLevel = 255
        end
        if withinInteractDistance(3) then
            flags2 = flags2 + 1
        end
        if UnitCanAttack("player", "target") then
            flags2 = flags2 + 2
        end
    end

    local xHigh, xLow = splitBytes(x)
    local yHigh, yLow = splitBytes(y)
    local mapHigh, mapLow = splitBytes(mapID)
    local checksum = (xHigh + xLow + facing + yHigh + yLow + flags + mapHigh + mapLow
        + health + power + targetHealth + level + targetLevel + flags2) % 256

    setBlock(1, xHigh, xLow, facing)
    setBlock(2, yHigh, yLow, flags)
    setBlock(3, mapHigh, mapLow, health)
    setBlock(4, power, targetHealth, checksum)
    setBlock(5, level, targetLevel, flags2)
    if GetCurrentKeyBoardFocus() then
        setBlock(6, 255, 255, 255)
    else
        setBlock(6, 0, 0, 0)
    end
end

-- nil when not casting or channelling
local function castSpellID(unit)
    local spellID = select(9, UnitCastingInfo(unit))
    if isSecret(spellID) or spellID then
        return spellID
    end
    return (select(8, UnitChannelInfo(unit)))
end

-- What each text cell shows, in TEXT_COLUMNS order. Each may return a value
-- the game withholds; the FontString displays it all the same.
local TEXT_FIELDS = {
    function(unit) return (select(2, UnitClass(unit))) end,
    UnitCreatureType,
    castSpellID,
    function(unit) return (UnitName(unit)) end,
}

local textPanel = CreateFrame("Frame", nil, frame)
textPanel:SetPoint("BOTTOMLEFT", 0, GRID_ROWS + 2)
textPanel:SetSize(TEXT_WIDTH, TEXT_ROW * #TEXT_UNITS)
local textBackground = textPanel:CreateTexture(nil, "BACKGROUND")
textBackground:SetAllPoints()
textBackground:SetColorTexture(0, 0, 0)
local textCells = {}
for row = 1, #TEXT_UNITS do
    textCells[row] = {}
    for column, x in ipairs(TEXT_COLUMNS) do
        local cell = textPanel:CreateFontString(nil, "OVERLAY")
        cell:SetFont(TEXT_FONT, TEXT_SIZE, "")
        cell:SetTextColor(1, 1, 1)
        cell:SetPoint("TOPLEFT", x, -(row - 1) * TEXT_ROW - 1)
        textCells[row][column] = cell
    end
end

-- A withheld value raises when tested, so it is checked with isSecret before
-- the nil test. pcall catches a read the game refuses and a SetText that
-- refuses the value.
local function showText(cell, read, unit)
    local ok, value = pcall(read, unit)
    if not ok then
        cell:SetText("?")
    elseif not isSecret(value) and value == nil then
        cell:SetText("NONE")
    elseif not pcall(cell.SetText, cell, value) then
        cell:SetText("?")
    end
end

local function updateText()
    for row, unit in ipairs(TEXT_UNITS) do
        for column, read in ipairs(TEXT_FIELDS) do
            showText(textCells[row][column], read, unit)
        end
    end
end

-- nil for an empty slot
local function debuffSpellID(slot)
    if getDebuffData then
        local data = getDebuffData("target", slot)
        return data and data.spellId
    end
    return (select(10, UnitDebuff("target", slot)))
end

-- how many debuff slots are drawn now
local debuffsShown = nil

local function updateGrid()
    local _, _, classID = UnitClass("player")
    local hasTarget = UnitExists("target")
    local targetBits, healthBand, distance = 0, 0, 0
    local healthKnown, debuffsKnown = false, false
    if hasTarget then
        -- blocks 11-13 as one 9-bit number: 256 is block 11 red, 1 is block 13
        -- blue. The two cast checks are not joined with `or`, which would
        -- raise on a withheld one.
        targetBits = flag(UnitIsDead("target"), 256)
            + flag(UnitCanAttack("player", "target"), 128)
            + math.max(flag(UnitCastingInfo("target"), 64), flag(UnitChannelInfo("target"), 64))
            + flag(UnitIsPlayer("target"), 32)
            + flag(ELITE[plain(UnitClassification("target"))], 16)
            + flag(UnitIsUnit("targettarget", "player"), 8)
            + flag(UnitIsTapDenied("target"), 4)
        local health, healthMax = UnitHealth("target"), UnitHealthMax("target")
        if not isSecret(health) and not isSecret(healthMax) and healthMax > 0 then
            healthKnown = true
            targetBits = targetBits + 2
            healthBand = math.min(7, math.floor(health / healthMax * 8))
        end
        debuffsKnown = not aurasAreSecret()
        if debuffsKnown then
            targetBits = targetBits + 1
        end
        distance = flag(withinInteractDistance(3), 4)
            + flag(withinInteractDistance(4), 2)
            + flag(targetInRange(), 1)
    end

    local debuffCount = 0
    while debuffsKnown and debuffCount < DEBUFF_SLOTS do
        local spellID = plain(debuffSpellID(debuffCount + 1))
        if not spellID then
            break
        end
        setBits(GRID_COLUMNS + debuffCount * 8, 8, spellID)
        debuffCount = debuffCount + 1
    end
    setBits(GRID_COLUMNS + debuffCount * 8, (DEBUFF_SLOTS - debuffCount) * 8, 0)
    -- Only the filled slots are drawn: forty empty ones are a black bar across
    -- the corner of the game. A reader takes a slot past the count as 0.
    if debuffCount ~= debuffsShown then
        debuffsShown = debuffCount
        for i = GRID_COLUMNS, GRID_COLUMNS * GRID_ROWS - 1 do
            blocks[i]:SetShown(i < GRID_COLUMNS + debuffCount * 8)
        end
    end

    setBits(8, 2, classID)
    setBits(10, 1, flag(IsInGroup(), 4) + flag(IsInRaid(), 2) + flag(hasTarget, 1))
    setBits(11, 3, targetBits)
    setBits(14, 1, healthBand)
    setBits(15, 1, distance)
    setBits(16, 2, debuffCount)
    setBits(38, 1, flag(UnitExists("focus"), 4) + flag(UnitIsPlayer("focus"), 2))
    setBits(18, 4, gridChecksum(7, 17) + gridChecksum(38, 38))
    setBits(22, 8, gridChecksum(16, 17) + gridChecksum(GRID_COLUMNS, GRID_COLUMNS * GRID_ROWS - 1))

    -- The thermometer stands in for the health band while the game withholds
    -- the health. The client works its colours out, so they are set on every
    -- update and are in no checksum.
    local thermometer = healthCurves ~= nil and hasTarget and not healthKnown
    setBits(THERMOMETER, 1, thermometer and 7 or 0)
    if healthCurves then
        for step = 1, 7 do
            local block = blocks[THERMOMETER + step]
            block:SetShown(thermometer)
            if thermometer then
                block:SetVertexColor(UnitHealthPercent("target", true, healthCurves[step]):GetRGBA())
            end
        end
    end
end

local sinceUpdate = UPDATE_SECONDS
local function onUpdate(_, elapsed)
    sinceUpdate = sinceUpdate + elapsed
    if sinceUpdate >= UPDATE_SECONDS then
        sinceUpdate = 0
        update()
        updateGrid()
        updateText()
    end
end

local function onEvent(_, event, _, message)
    if event == "UI_ERROR_MESSAGE" then
        if FACING_ERRORS[message] then
            facingErrorAt = GetTime()
        end
        return
    end
    matchPhysicalPixels()
end

setBlock(0, 255, 0, 255)
setBits(7, 1, GRID_VERSION)
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:RegisterEvent("UI_ERROR_MESSAGE")
frame:SetScript("OnEvent", onEvent)
frame:SetScript("OnUpdate", onUpdate)
