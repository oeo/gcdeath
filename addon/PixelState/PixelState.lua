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
--   Block 38-39:  the focus: block 38 red = exists, green = is a player,
--                 blue = can be attacked; block 39 red = dead, green = elite,
--                 rare elite or boss, blue = in range of RANGE_SPELL
--   Block 40-41:  the unit under the mouse (mouseover), as blocks 38-39
--   Block 42:     red = you are dead or a ghost (also flag 8 in block 2, but
--                 there an exact colour), green = a Felhunter is out (Spell
--                 Lock known as a pet spell), blue = a Succubus is out
--                 (Seduction known as a pet spell)
--   Block 43:     how many TRACKED_SPELLS casts of yours have finished, mod 8:
--                 a change says one more went off
--   Block 44:     which TRACKED_SPELLS entry that last cast was, from 1; 0
--                 before the first. Your own casts are never withheld. 43 and
--                 44 are outside the checksum: read 43, 44, then 43 again,
--                 and keep the pair only when 43 held still.
--   Block 45:     red = the mouseover is a living enemy, green = the target is
--   Block 46:     target serial: changes, mod 8, each time the target does
--   Block 47:     mouseover serial, likewise. A reader can keep what it read
--                 from the text panel for a unit while its serial holds still;
--                 45-47 are painted in the same pass as the panel's text, so a
--                 serial never stands over another unit's text.
--   Block 48-51:  not enough mana, one bit per main action bar button 1-12 (the
--                 keys 1-9, 0, - and =), on the bar page shown now: button 1
--                 is block 48 red, button 12 block 51 blue. From
--                 IsUsableAction, which this client does not withhold.
--   Block 52-54:  casts of the target, focus and mouseover in turn: red =
--                 casting, green = channelling. Another unit's cast is secret
--                 on clients with secret values, but a secret may still be
--                 truth-tested, so whether there is one is known.
--   Block 55-57:  white while that unit's cast or channel can be interrupted.
--                 Whether it can is secret for others, so the client paints
--                 it from the secret yes/no (SetAlphaFromBoolean).
--   Block 58-60:  your mana percent, 0-100, as 9 bits, highest first. Clients
--                 with secret values hide your own mana even out of combat,
--                 so the client paints each block from a colour curve.
--                 52-60 are outside the checksum.
--   Block 61:     focus serial: changes, mod 8, each time the focus does,
--                 painted in the same pass as the panel's text like 46-47
--   Block 62:     red = you are casting a Summon demon spell (SUMMON_SPELLS),
--                 from UnitCastingInfo, which never hides your own cast.
--                 Outside the checksum.
--   Block 63:     the pet cannot reach the target (red), the focus (green)
--                 or the mouseover (blue) with its Spell Lock, or with a
--                 Succubus its Seduction: set only when the game answers a
--                 plain no (PET_RANGE). A withheld or missing answer, and
--                 neither pet, read 0, so a reader's gate never refuses on
--                 what it does not know. Outside the checksum.
--   Seated flag:  block 38 held a "player is seated" flag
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
-- checksum covers blocks 7-17 and 38-42, the debuff checksum blocks 16-17 and 64-383.
-- Neither can overflow its field. Weighting by index catches a block that
-- changed and debuffs that shifted slots between two samples, which a plain
-- sum or parity would miss. Two checksums so a reader wanting only class or
-- target state reads blocks 7-21 and 38-42 and skips the 320 debuff blocks.
--
-- Text panel: clients with secret values (WoW Forever) withhold some values
-- from addons, such as another player's class in a battleground. The addon
-- cannot compare, count or encode a withheld value, but a FontString can
-- display it, so those values are drawn as text for the reader to OCR. The
-- panel's text is TEXT_WIDTH x TEXT_ROWS * TEXT_ROW pixels, in a frame on the
-- grid's top row: one row per TEXT_UNITS entry from the top, the target, the
-- unit under the mouse and the focus, then a row holding only the name of
-- whatever your last TRACKED_SPELLS cast (block 43) landed on, from
-- UNIT_SPELLCAST_SENT, so a reader knows who it hit whichever key cast it,
-- then one row per TEXT_UNITS entry, in the same order, holding the name of
-- what that unit is casting or channelling, drawn from the secret name, NONE
-- with no cast.
-- Each unit row has three cells starting at the x offsets in TEXT_COLUMNS:
-- class token (WARRIOR, WARLOCK), creature type (Humanoid, Totem) and name,
-- last because NPC names hold spaces. Each cell is cut to its column, so a
-- long name ends in an ellipsis rather than running out of the panel. A cell
-- reads NONE when there is no such value (no unit) and ? when the game
-- refused the read itself. Auras cannot go in the panel: while the game
-- withholds them, reading one raises, so there is no value to display.
--
-- /pixelstate show draws fixed text instead, for measuring a reader against
-- known values: thirteen values separated by ;, the target's class, type and
-- name, the mouseover's, the focus's, then the last-cast name, then the
-- target's, mouseover's and focus's cast names. /pixelstate live goes back.

local BLOCK_SIZE = 1
-- the grid's distance from the screen's left and bottom edges, the same on
-- both, so the grid and the panel on it never touch an edge of the screen
local MARGIN = 6
local GRID_COLUMNS = 64
local GRID_ROWS = 6
-- One block of 3 bits, so it runs 1 to 7 and then starts again: the version
-- after 7 is 2 (1 is left to the oldest readers, still about). 6: the grid
-- MARGIN pixels in from the screen's left and bottom edges, the text panel in
-- a flat frame on it, seven rows (target, mouseover, focus, the last-cast
-- name, then the three units' cast names), its text 89 pixels above block 0
-- and 5 in from the left. 7: block 62, casting a Summon demon spell. 2 (after
-- 7): block 63, the Felhunter out of Spell Lock range. 3: block 42 blue, a
-- Succubus out, and block 63 for Seduction too.
local GRID_VERSION = 3
local DEBUFF_SLOTS = 40
-- the block that says the health thermometer is drawn; its 7 blocks follow
local THERMOMETER = 30
-- blocks 52-60: the casts of these units, whether each can be interrupted, then
-- your mana
local CAST_UNITS = { "target", "focus", "mouseover" }
local CASTING, INTERRUPTIBLE, MANA = 52, 55, 58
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
-- Spell Lock's ranks: known as a pet spell only while a Felhunter is out, as
-- Seduction's only while a Succubus is. IsSpellKnown(id, true) answers for
-- pet spells on Forever; C_SpellBook.IsSpellKnown has no pet bank there
-- (Enum.SpellBookSpellBank.Pet is nil) and answers false for them.
local SPELL_LOCK_IDS = { 19244, 19647 }
local SEDUCTION_IDS = { 6358 }
local isPetSpellKnown = IsSpellKnown
    and function(id) return IsSpellKnown(id, true) end
    or function(id) return C_SpellBook.IsSpellKnown(id, Enum.SpellBookSpellBank.Pet) end
-- Block 62: the summons a reader keeps from being cut short, as pressing a
-- summon macro again runs its /stopcasting. By name, so every rank counts.
local SUMMONING = 62
local SUMMON_SPELLS = {
    ["Summon Imp"] = true, ["Summon Voidwalker"] = true,
    ["Summon Succubus"] = true, ["Summon Felhunter"] = true,
}
-- Block 63: per CAST_UNITS entry, the game says the pet's Spell Lock, or
-- Seduction, cannot reach it. Both go from the pet, so this asks the range of
-- the pet's own spell, by the rank the pet knows; a reader refuses the press
-- rather than let the pet run in and land it too late.
local PET_RANGE = 63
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
-- A narrow face at 10 pixels, Roboto Condensed (SIL OFL, licence beside it),
-- carried with the addon so the panel reads the same whatever fonts a player
-- installs over the game's own: a wider face cut long names short. Measured
-- with a reader on fixed text (/pixelstate show) in the game's narrow number
-- font, every class and creature type read true in this layout; at 8 pixels
-- the OCR merged cells and misread letters, and a monospace face at 9 read
-- worse, its narrow gaps merging cells. Each column
-- is its longest value (WARRIOR 43 pixels, Non-combat Pet 67) plus a 16 pixel
-- gap, the OCR's word break; the name has 120, room for a totem's (Strength of
-- Earth Totem, 101).
local TEXT_SIZE = 10
local TEXT_FONT = "Interface\\AddOns\\PixelState\\RobotoCondensed.ttf"
local TEXT_ROW = 12
local TEXT_WIDTH = 266
local TEXT_COLUMNS = { 2, 61, 144 }
-- the panel's frame: the text this far inside each of its edges
local PANEL_INSET = 5
-- Your spells the reader keeps track of once they land, by name so every rank
-- counts; block 44 holds the position in this list of the last one cast.
local TRACKED_SPELLS = {
    "Curse of Tongues", "Curse of the Elements", "Curse of Weakness",
    "Corruption", "Bane of Agony",
}
local TEXT_UNITS = { "target", "mouseover", "focus" }
-- per unit its row, the last-cast row, then per unit the name of what it is
-- casting
local TEXT_ROWS = 2 * #TEXT_UNITS + 1

local frame = CreateFrame("Frame", "PixelStateFrame", UIParent)
frame:SetIgnoreParentScale(true)
frame:SetFrameStrata("TOOLTIP")
frame:SetPoint("BOTTOMLEFT", MARGIN, MARGIN)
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

-- Your mana percent as 9 bits over blocks MANA to MANA + 2, highest first, by
-- the same means: each block's step curve gives, from half a percent below
-- every whole percent, that block's 3 bits of it as a colour, so the value is
-- rounded as the personal resource display shows it. nil on clients without
-- colour curves.
local manaCurves = nil
if healthCurves then
    manaCurves = {}
    for block = 0, 2 do
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        for percent = 0, 100 do
            local bits = math.floor(percent / 8 ^ (2 - block)) % 8
            curve:AddPoint(math.max(0, percent - 0.5) / 100, CreateColor(math.floor(bits / 4), math.floor(bits / 2) % 2, bits % 2, 1))
        end
        manaCurves[block + 1] = curve
        blocks[MANA + block]:SetColorTexture(1, 1, 1)
    end
end

-- A white texture over each block from INTERRUPTIBLE: the client sets its
-- alpha from the secret "not interruptible", so the block reads white while
-- the cast can be interrupted and stays the block's black otherwise.
local interruptMarks = {}
for i = 0, #CAST_UNITS - 1 do
    local mark = frame:CreateTexture(nil, "OVERLAY", nil, 1)
    mark:SetSize(BLOCK_SIZE, BLOCK_SIZE)
    mark:SetPoint("TOPLEFT", (INTERRUPTIBLE + i) * BLOCK_SIZE, 0)
    mark:SetColorTexture(1, 1, 1)
    mark:SetAlpha(0)
    interruptMarks[i + 1] = mark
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

-- Whether read(unit) returns anything. A secret may be truth-tested though not
-- compared, so this holds for another unit's cast; a client that refuses even
-- that reads no.
local function present(read, unit)
    local ok, found = pcall(function() return read(unit) and true or false end)
    return ok and found
end

-- The rank of `ids` the pet knows, nil when that pet is not out. pcall as in
-- present(): a check the client lacks or refuses reads no such pet, so the
-- reader's gate stands aside.
local function petSpellRank(ids)
    for _, id in ipairs(ids) do
        local ok, known = pcall(isPetSpellKnown, id)
        if ok and flag(known, 1) == 1 then
            return id
        end
    end
    return nil
end

-- Whether the game says the pet's spell `id` cannot reach `unit` now. Only a
-- plain no counts: nil (no answer for this spell or unit), a withheld answer
-- or a refused call all read as reachable, so an unreadable range never
-- blocks a press.
local function petOutOfRange(id, unit)
    if not id or not UnitExists(unit) then
        return false
    end
    local ok, answer = pcall(isSpellInRange, id, unit)
    return ok and not isSecret(answer) and (answer == false or answer == 0)
end

-- Block 63 as one 3-bit number, the first CAST_UNITS entry the highest bit.
local function petRangeBits(id)
    local bits = 0
    for _, unit in ipairs(CAST_UNITS) do
        bits = bits * 2 + (petOutOfRange(id, unit) and 1 or 0)
    end
    return bits
end

-- Your own cast is never withheld; the secret check only keeps a client that
-- did withhold it from raising on the lookup.
local function summoningDemon()
    local name = UnitCastingInfo("player")
    return not isSecret(name) and SUMMON_SPELLS[name] == true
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

local function inRange(unit)
    local answer = isSpellInRange(RANGE_SPELL, unit)
    return answer == true or answer == 1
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
        if inRange("target") then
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

-- What each text cell shows, in TEXT_COLUMNS order. Each may return a value
-- the game withholds; the FontString displays it all the same.
local TEXT_FIELDS = {
    function(unit) return (select(2, UnitClass(unit))) end,
    UnitCreatureType,
    function(unit) return (UnitName(unit)) end,
}

-- the event that says each TEXT_UNITS token now names another unit
local UNIT_CHANGED = {
    PLAYER_TARGET_CHANGED = "target",
    UPDATE_MOUSEOVER_UNIT = "mouseover",
    PLAYER_FOCUS_CHANGED = "focus",
}

-- The name of what a unit is casting or channelling. It is secret for
-- another unit, but a secret may be truth-tested and displayed.
local function castName(unit) return UnitCastingInfo(unit) or UnitChannelInfo(unit) end

-- The panel is a flat frame: a 1 pixel grey hairline round the text rows on
-- a flat near-black body. Only glyphs sit behind the text, so the OCR sees
-- white on one flat colour, with no texture or divider to misread as a letter.
local panelFrame = CreateFrame("Frame", nil, frame)
panelFrame:SetPoint("BOTTOMLEFT", 0, GRID_ROWS)
panelFrame:SetSize(TEXT_WIDTH + 2 * PANEL_INSET, TEXT_ROW * TEXT_ROWS + 2 * PANEL_INSET)
local panelEdge = panelFrame:CreateTexture(nil, "BACKGROUND")
panelEdge:SetColorTexture(0.227, 0.247, 0.275)
panelEdge:SetAllPoints()
local panelBody = panelFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
panelBody:SetColorTexture(0.063, 0.071, 0.078)
panelBody:SetPoint("TOPLEFT", 1, -1)
panelBody:SetPoint("BOTTOMRIGHT", -1, 1)
local textPanel = CreateFrame("Frame", nil, panelFrame)
textPanel:SetPoint("TOPLEFT", PANEL_INSET, -PANEL_INSET)
textPanel:SetSize(TEXT_WIDTH, TEXT_ROW * TEXT_ROWS)
-- A cell one line high and `width` wide: text that does not fit is cut with an
-- ellipsis instead of running into the next column or out of the panel.
local function newCell(x, y, width)
    local cell = textPanel:CreateFontString(nil, "OVERLAY")
    cell:SetFont(TEXT_FONT, TEXT_SIZE, "")
    cell:SetTextColor(1, 1, 1)
    cell:SetPoint("TOPLEFT", x, y)
    cell:SetWidth(width)
    cell:SetJustifyH("LEFT")
    cell:SetWordWrap(false)
    return cell
end
local textCells = {}
for row = 1, #TEXT_UNITS do
    textCells[row] = {}
    for column, x in ipairs(TEXT_COLUMNS) do
        local right = TEXT_COLUMNS[column + 1] or TEXT_WIDTH
        textCells[row][column] = newCell(x, -(row - 1) * TEXT_ROW - 1, right - x - 1)
    end
end
-- the row under the units: who your last tracked cast landed on
local castTargetCell = newCell(TEXT_COLUMNS[1], -#TEXT_UNITS * TEXT_ROW - 1, TEXT_WIDTH - TEXT_COLUMNS[1] - 1)
castTargetCell:SetText("NONE")
-- the rows under that: what each unit is casting, in TEXT_UNITS order
local castCells = {}
for i = 1, #TEXT_UNITS do
    castCells[i] = newCell(TEXT_COLUMNS[1], -(#TEXT_UNITS + i) * TEXT_ROW - 1, TEXT_WIDTH - TEXT_COLUMNS[1] - 1)
end

-- /pixelstate show's values, in panel order; nil while the panel is live
local shown = nil
SLASH_PIXELSTATE1 = "/pixelstate"
SlashCmdList.PIXELSTATE = function(message)
    local command, values = message:match("^(%S*)%s*(.-)$")
    if command ~= "show" then
        shown = nil
        return
    end
    shown = {}
    for value in (values .. ";"):gmatch("(.-);") do
        table.insert(shown, value)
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

-- blocks 46, 47 and 61: bumped by PLAYER_TARGET_CHANGED, UPDATE_MOUSEOVER_UNIT
-- and PLAYER_FOCUS_CHANGED
local serials = { target = 0, mouseover = 0, focus = 0 }

-- A withheld yes/no reads no, as everywhere in the grid.
local function livingEnemy(unit)
    return UnitExists(unit)
        and flag(UnitCanAttack("player", unit), 1) == 1
        and flag(UnitIsDead(unit), 1) == 0
end

local function updateText()
    for row, unit in ipairs(TEXT_UNITS) do
        for column, read in ipairs(TEXT_FIELDS) do
            if shown then
                textCells[row][column]:SetText(shown[(row - 1) * #TEXT_FIELDS + column] or "")
            else
                showText(textCells[row][column], read, unit)
            end
        end
    end
    local lastCast = #TEXT_UNITS * #TEXT_FIELDS + 1
    if shown then
        castTargetCell:SetText(shown[lastCast] or "")
    end
    for i, unit in ipairs(TEXT_UNITS) do
        if shown then
            castCells[i]:SetText(shown[lastCast + i] or "")
        else
            showText(castCells[i], castName, unit)
        end
    end
    setBits(45, 1, (livingEnemy("mouseover") and 4 or 0) + (livingEnemy("target") and 2 or 0))
    setBits(46, 1, serials.target)
    setBits(47, 1, serials.mouseover)
    setBits(61, 1, serials.focus)
end

-- Blocks 48-51 as one 12-bit number: button 1's "not enough mana" is the
-- highest bit, button 12's the lowest. A button on another bar page counts
-- from that page's first slot, as the main bar shows it.
local MAIN_BAR_BUTTONS = 12
local function noManaBits()
    local page = GetActionBarPage and GetActionBarPage() or 1
    local bits = 0
    for button = 1, MAIN_BAR_BUTTONS do
        local _, noMana = IsUsableAction((page - 1) * MAIN_BAR_BUTTONS + button)
        bits = bits * 2 + flag(noMana, 1)
    end
    return bits
end

-- Blocks 38-39 for the focus, 40-41 for the mouseover, as one 6-bit number:
-- 32 is the first block's red, 1 the second block's blue. All 0 with no unit.
local function unitBits(unit)
    if not UnitExists(unit) then
        return 0
    end
    return 32
        + flag(UnitIsPlayer(unit), 16)
        + flag(UnitCanAttack("player", unit), 8)
        + flag(UnitIsDead(unit), 4)
        + flag(ELITE[plain(UnitClassification(unit))], 2)
        + flag(inRange(unit), 1)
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
        -- blue
        targetBits = flag(UnitIsDead("target"), 256)
            + flag(UnitCanAttack("player", "target"), 128)
            + ((present(UnitCastingInfo, "target") or present(UnitChannelInfo, "target")) and 64 or 0)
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
            + flag(inRange("target"), 1)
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
    setBits(38, 2, unitBits("focus"))
    setBits(40, 2, unitBits("mouseover"))
    local spellLock, seduction = petSpellRank(SPELL_LOCK_IDS), petSpellRank(SEDUCTION_IDS)
    setBits(42, 1, flag(UnitIsDeadOrGhost("player"), 4) + (spellLock and 2 or 0) + (seduction and 1 or 0))
    setBits(48, 4, noManaBits())
    setBits(SUMMONING, 1, summoningDemon() and 4 or 0)
    setBits(PET_RANGE, 1, petRangeBits(spellLock or seduction))
    for i, unit in ipairs(CAST_UNITS) do
        local casting, channelling = present(UnitCastingInfo, unit), present(UnitChannelInfo, unit)
        setBits(CASTING + i - 1, 1, (casting and 4 or 0) + (channelling and 2 or 0))
        setBits(INTERRUPTIBLE + i - 1, 1, 0)
        local notInterruptible = nil
        if casting then
            notInterruptible = select(8, UnitCastingInfo(unit))
        elseif channelling then
            notInterruptible = select(7, UnitChannelInfo(unit))
        end
        if isSecret(notInterruptible) then
            interruptMarks[i]:SetAlphaFromBoolean(notInterruptible, 0, 1)
        else
            interruptMarks[i]:SetAlpha(((casting or channelling) and not notInterruptible) and 1 or 0)
        end
    end
    if manaCurves then
        for i, curve in ipairs(manaCurves) do
            blocks[MANA + i - 1]:SetVertexColor(UnitPowerPercent("player", 0, false, curve):GetRGBA())
        end
    else
        local maximum = plain(UnitPowerMax("player", 0))
        setBits(MANA, 3, maximum > 0 and math.floor(plain(UnitPower("player", 0)) / maximum * 100) or 0)
    end
    setBits(18, 4, gridChecksum(7, 17) + gridChecksum(38, 42))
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

-- blocks 43 and 44: your finished TRACKED_SPELLS casts, mod 8, and the last one
local playerCasts, playerCastKind = 0, 0
-- The target name of each cast you send, by castGUID, from
-- UNIT_SPELLCAST_SENT; a name can be withheld, so it is only held and
-- displayed. With the spell queue the next cast can be sent before the last
-- one succeeds, so the cast that succeeded is looked up by its own GUID.
-- lastSent stands in should a GUID ever be withheld. Casts sent that never
-- succeed are dropped once more than SENT_KEPT pile up.
local SENT_KEPT = 8
local sentTargets, sentCount, lastSent = {}, 0, nil

-- Each name is kept in a table of its own: a withheld name raises even when
-- compared with nil, a table does not.
local function noteSent(target, castGUID)
    lastSent = target
    if isSecret(castGUID) or castGUID == nil then
        return
    end
    if sentCount >= SENT_KEPT then
        sentTargets, sentCount = {}, 0
    end
    sentTargets[castGUID] = { target = target }
    sentCount = sentCount + 1
end

local function notePlayerCast(spellID, castGUID)
    if isSecret(spellID) then
        return
    end
    local target = lastSent
    local sent = not isSecret(castGUID) and castGUID ~= nil and sentTargets[castGUID]
    if sent then
        target = sent.target
    end
    local name = C_Spell.GetSpellName(spellID)
    for kind, tracked in ipairs(TRACKED_SPELLS) do
        if name == tracked then
            -- the name first, so the counter never says "new cast" over the
            -- previous cast's name
            showText(castTargetCell, function() return target end)
            playerCasts = (playerCasts + 1) % 8
            playerCastKind = kind
            setBits(43, 1, playerCasts)
            setBits(44, 1, playerCastKind)
        end
    end
end

-- UI_ERROR_MESSAGE gives (errorType, message), UNIT_SPELLCAST_SENT (unit,
-- target, castGUID, spellID), UNIT_SPELLCAST_SUCCEEDED (unit, castGUID,
-- spellID)
local function onEvent(_, event, first, second, third)
    if event == "UNIT_SPELLCAST_SENT" then
        if first == "player" then
            noteSent(second, third)
        end
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if first == "player" then
            notePlayerCast(third, second)
        end
        return
    end
    if UNIT_CHANGED[event] then
        local unit = UNIT_CHANGED[event]
        serials[unit] = (serials[unit] + 1) % 8
        return
    end
    if event == "UI_ERROR_MESSAGE" then
        if FACING_ERRORS[second] then
            facingErrorAt = GetTime()
        end
        return
    end
    matchPhysicalPixels()
end

setBlock(0, 255, 0, 255)
setBits(7, 1, GRID_VERSION)
setBits(43, 1, 0)
setBits(44, 1, 0)
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:RegisterEvent("UI_ERROR_MESSAGE")
frame:RegisterEvent("UNIT_SPELLCAST_SENT")
frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
for event in pairs(UNIT_CHANGED) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", onEvent)
frame:SetScript("OnUpdate", onUpdate)
