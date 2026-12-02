-- Encodes player and target state into a row of small squares at the
-- bottom-left of the screen so an external program (gcdeath) can read it
-- by sampling pixel colors. The top-left corner is left to other addons'
-- strips, such as WoW AI's, which would cover the grid there.
--
-- Each square is BLOCK_SIZE game pixels across and tall, and square N starts
-- N * BLOCK_SIZE pixels to the right of square 0, the grid's top-left
-- square, which is always magenta (255, 0, 255): the anchor a reader finds
-- the rest from. A second magenta square, FAR_ANCHOR squares along the same
-- row, lets the reader measure how many screen pixels a game pixel covers
-- when the game draws at a lower resolution than the screen and stretches
-- the picture; it reads each square at its middle, which that stretching
-- leaves unblended. Every other square uses only full-off and full-on
-- channels, which read true under any gamma, HDR or color filter: a channel
-- is a bit,
-- 1 when above half, and a square's value is red * 4 + green * 2 + blue
-- (0-7). A number wider than 3 bits spans consecutive squares, highest bits
-- first. Squares that carry nothing are not drawn, so the game shows through
-- them, and every square keeps its number.
--
--   Square 6:     white while a text box has keyboard focus (chat or any edit
--                 box), black otherwise
--   Square 7:     GRID_VERSION. Never 0, so a black screen is not a valid grid.
--   Square 8-9:   player class ID (third return of UnitClass), 6 bits
--   Square 10:    red = in a party or raid, blue = has target
--   Square 11:    red = target dead, green = target can be attacked,
--                 blue = target casting or channelling
--   Square 12:    red = target is a player
--   Square 13:    green = target health known
--   Square 14:    target health band 0-7: floor(health / max * 8), 7 when full.
--                 Band N is N/8 up to (N+1)/8 of full health. Valid only while
--                 "health known" is set: it is clear, and the band 0, with no
--                 target or when the game withholds the health.
--   Square 15-17: the target's fingerprint, 9 bits: its unit ID (GUID) hashed
--                 to 1-511, so two enemies sharing a name tell apart; 0 with
--                 no target or when the game withholds the ID.
--   Square 18-20: the mouseover's fingerprint, likewise.
--   Square 30:    white while squares 31-37 hold the health thermometer,
--                 black otherwise
--   Square 31-37: target health thermometer, drawn only while there is a
--                 target whose health the game withholds ("health known"
--                 clear). Square 30 + N is white while the target has at
--                 least N/8 of its health and black below that, so the health
--                 band is the number of white squares, which always come
--                 first: reject a sample with a white square after a black one.
--   Square 38:    the focus: red = exists, green = is a player, blue = can be
--                 attacked
--   Square 39:    red = the focus is dead
--   Square 40:    green = the unit under the mouse (mouseover) is a player
--   Square 42:    red = you are dead or a ghost, green = the first of your
--                 class's gates is known, blue = the second is
--   Square 43:    how many of your tracked casts have finished, mod 8: a
--                 change says one more went off
--   Square 44:    which tracked spell that last cast was, its position in
--                 your class's tracked list from 1; 0 before the first. Your
--                 own casts are never withheld. Read 43, 44, then 43 again,
--                 and keep the pair only when 43 held still.
--   Square 45:    red = the mouseover is a living enemy, green = the target
--                 is a living enemy
--   Square 46:    target serial: changes, mod 8, each time the target does
--   Square 47:    mouseover serial, likewise. A reader can keep what it read
--                 from the text panel for a unit while its serial holds still;
--                 45-47 are painted in the same pass as the panel's text, so a
--                 serial never stands over another unit's text.
--   Square 48-51: not enough mana, one bit per main action bar button 1-12 (the
--                 keys 1-9, 0, - and =), on the bar page shown now: button 1
--                 is square 48 red, button 12 square 51 blue. From
--                 IsUsableAction, which this client does not withhold.
--   Square 52-54: casts of the target, focus and mouseover in turn: red =
--                 casting, green = channelling. Another unit's cast is secret,
--                 but a secret may still be truth-tested, so whether there is
--                 one is known.
--   Square 55-57: white while that unit's cast or channel can be interrupted.
--                 Whether it can is secret for others, so the client paints
--                 it from the secret yes/no (SetAlphaFromBoolean).
--   Square 58-60: your mana percent, 0-100, as 9 bits, highest first. The
--                 client hides your own mana even out of combat, so it paints
--                 each square from a colour curve.
--   Square 61:    focus serial: changes, mod 8, each time the focus does,
--                 painted in the same pass as the panel's text like 46-47
--   Square 62:    red = you are casting one of your class's protected spells,
--                 from UnitCastingInfo, which never hides your own cast
--   Square 63:    the first known gate's spell cannot reach the target (red),
--                 the focus (green) or the mouseover (blue): set only when the
--                 game answers a plain no. A withheld or missing answer, and
--                 no gate known, read 0, so a reader's gate never refuses on
--                 what it does not know.
--
-- All target bits read 0 with no target. A withheld yes/no reads no.
--
-- Text panel: the client withholds some values from addons, such as another
-- player's class in a battleground. The addon cannot compare, count or
-- encode a withheld value, but a FontString can display it, so those values
-- are drawn as text for the reader to OCR. The panel's text is TEXT_WIDTH x
-- TEXT_ROWS * TEXT_ROW pixels, in a frame on the grid's top row: one row per
-- TEXT_UNITS entry from the top, the target, the unit under the mouse and the
-- focus, then a row holding only the name of whatever your last tracked cast
-- (square 43) landed on, from UNIT_SPELLCAST_SENT, so a reader knows who it
-- hit whichever key cast it, then one row per TEXT_UNITS entry, in the same
-- order, holding the name of what that unit is casting or channelling, drawn
-- from the secret name, NONE with no cast.
-- Each unit row has three cells starting at the x offsets in TEXT_COLUMNS:
-- class token (WARRIOR, WARLOCK), creature type (Humanoid, Totem) and name,
-- last because NPC names hold spaces. Each cell is cut to its column, so a
-- long name ends in an ellipsis rather than running out of the panel. A cell
-- reads NONE when there is no such value (no unit) and ? when the game
-- refused the read itself. Auras cannot go in the panel: while the game
-- withholds them, reading one raises, so there is no value to display.
--
-- /gcdeath show draws fixed text instead, for measuring a reader against
-- known values: thirteen values separated by ;, the target's class, type and
-- name, the mouseover's, the focus's, then the last-cast name, then the
-- target's, mouseover's and focus's cast names. /gcdeath live goes back.

-- Game facts per class token. tracked: square 44 names a cast by its
-- position here, so gcdeath's lib/classes.luau lists the same spells in
-- the same order, and at most 7 fit its 3 bits. By name, so every rank
-- counts. gates: square 42 green says gate 1 is known, blue gate 2; pet =
-- the ids are the pet's spells, known only while that pet is out. protected:
-- casts the reader keeps a press from cancelling (square 62), as pressing a
-- summon macro again runs its /stopcasting.
local CLASS_SPELLS = {
    WARLOCK = {
        tracked = { "Curse of Tongues", "Curse of the Elements", "Curse of Weakness", "Corruption", "Bane of Agony" },
        -- Spell Lock's ranks (a Felhunter), then Seduction's (a Succubus)
        gates = { { ids = { 19244, 19647 }, pet = true }, { ids = { 6358 }, pet = true } },
        protected = {
            ["Summon Imp"] = true, ["Summon Voidwalker"] = true,
            ["Summon Succubus"] = true, ["Summon Felhunter"] = true,
        },
    },
    PRIEST = {
        tracked = { "Shadow Word: Pain", "Vampiric Embrace" },
        -- Silence
        gates = { { ids = { 15487 } } },
        protected = {},
    },
}
-- A class missing above gets these, so squares 42 green and blue, 44, 62 and
-- 63 read nothing. Every class does until PLAYER_LOGIN picks its own: the
-- client may not have the player's class yet when this file loads.
local NO_SPELLS = { tracked = {}, gates = {}, protected = {} }
local spells = NO_SPELLS

-- Four pixels a side keep each square's middle pure magenta, black or white
-- when the game's picture is stretched by up to 2.25 times and the scaler
-- blends every edge with its neighbour.
local BLOCK_SIZE = 4
-- the square, well past the end of the row, that holds the second anchor
local FAR_ANCHOR = 160
-- the grid's distance from the screen's left and bottom edges, the same on
-- both, so the grid and the panel on it never touch an edge of the screen
local MARGIN = 6
local GRID_COLUMNS = 64
-- The squares are the top of a frame this many pixels tall: the pixels under
-- them stay empty, and the panel stands on its top edge where gcdeath looks
-- for it.
local GRID_ROWS = 6
-- One square of 3 bits, so it runs 1 to 7 and then starts again at 1: never
-- 8, which reads as 0.
local GRID_VERSION = 6
-- squares that carry nothing, first to last of each run: not drawn
local UNUSED = { { 1, 5 }, { 21, 29 }, { 41, 41 } }
-- the square that says the health thermometer is drawn; its 7 squares follow
local THERMOMETER = 30
-- squares 52-60: the casts of these units, whether each can be interrupted,
-- then your mana
local CAST_UNITS = { "target", "focus", "mouseover" }
local CASTING, INTERRUPTIBLE, MANA = 52, 55, 58
local PROTECTED_CAST = 62
-- Square 63: per CAST_UNITS entry, the game says the gate's spell cannot
-- reach it. C_Spell.IsSpellInRange measures a pet's spell from the pet, so a
-- reader refuses the press rather than let the pet run in and land it too late.
local GATE_RANGE = 63
-- The strip is redrawn this often rather than every frame, so all the squares
-- hold the same values while a reader samples them one square at a time.
local UPDATE_SECONDS = 0.05
-- A narrow face at 10 pixels, Roboto Condensed (SIL OFL, licence beside it),
-- carried with the addon so the panel reads the same whatever fonts a player
-- installs over the game's own: a wider face cut long names short. Measured
-- with a reader on fixed text (/gcdeath show) in the game's narrow number
-- font, every class and creature type read true in this layout; at 8 pixels
-- the OCR merged cells and misread letters, and a monospace face at 9 read
-- worse, its narrow gaps merging cells. Each column
-- is its longest value (WARRIOR 43 pixels, Non-combat Pet 67) plus a 16 pixel
-- gap, the OCR's word break; the name has 120, room for a totem's (Strength of
-- Earth Totem, 101).
local TEXT_SIZE = 10
local TEXT_FONT = "Interface\\AddOns\\gcdeath\\RobotoCondensed.ttf"
local TEXT_ROW = 12
local TEXT_WIDTH = 266
local TEXT_COLUMNS = { 2, 61, 144 }
-- the panel's frame: the text this far inside each of its edges
local PANEL_INSET = 5
local TEXT_UNITS = { "target", "mouseover", "focus" }
-- per unit its row, the last-cast row, then per unit the name of what it is
-- casting
local TEXT_ROWS = 2 * #TEXT_UNITS + 1

local frame = CreateFrame("Frame", "gcdeathFrame", UIParent)
frame:SetIgnoreParentScale(true)
frame:SetFrameStrata("TOOLTIP")
frame:SetPoint("BOTTOMLEFT", MARGIN, MARGIN)
frame:SetSize(BLOCK_SIZE * GRID_COLUMNS, GRID_ROWS)

local blocks = {}
local function newBlock(i)
    local texture = frame:CreateTexture(nil, "OVERLAY")
    texture:SetSize(BLOCK_SIZE, BLOCK_SIZE)
    texture:SetPoint("TOPLEFT", i * BLOCK_SIZE, 0)
    return texture
end
for i = 0, GRID_COLUMNS - 1 do
    blocks[i] = newBlock(i)
end
blocks[FAR_ANCHOR] = newBlock(FAR_ANCHOR)
for _, run in ipairs(UNUSED) do
    for i = run[1], run[2] do
        blocks[i]:Hide()
    end
end

-- The client hides the target's health from addon code but lets it drive a
-- widget: a colour curve turns the hidden health into a colour for a
-- texture. One step curve per thermometer square, black below its eighth of
-- full health and white from it up, puts the health band on screen without
-- the addon ever holding the number.
local healthCurves = {}
for step = 1, 7 do
    local curve = C_CurveUtil.CreateColorCurve()
    curve:SetType(Enum.LuaCurveType.Step)
    curve:AddPoint(0, CreateColor(0, 0, 0, 1))
    curve:AddPoint(step / 8, CreateColor(1, 1, 1, 1))
    healthCurves[step] = curve
    -- white, for the curve's colour to tint
    blocks[THERMOMETER + step]:SetColorTexture(1, 1, 1)
end

-- Your mana percent as 9 bits over squares MANA to MANA + 2, highest first,
-- by the same means: each square's step curve gives, from half a percent
-- below every whole percent, that square's 3 bits of it as a colour, so the
-- value is rounded as the personal resource display shows it.
local manaCurves = {}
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

-- A white texture over each square from INTERRUPTIBLE: the client sets its
-- alpha from the secret "not interruptible", so the square reads white while
-- the cast can be interrupted and stays the square's black otherwise.
local interruptMarks = {}
for i = 0, #CAST_UNITS - 1 do
    local mark = frame:CreateTexture(nil, "OVERLAY", nil, 1)
    mark:SetSize(BLOCK_SIZE, BLOCK_SIZE)
    mark:SetPoint("TOPLEFT", (INTERRUPTIBLE + i) * BLOCK_SIZE, 0)
    mark:SetColorTexture(1, 1, 1)
    mark:SetAlpha(0)
    interruptMarks[i + 1] = mark
end

-- The value each bit square shows. A square is repainted only when its value
-- changes: nearly all of them hold still between updates.
local grid = {}

-- Writes a number across `count` bit squares starting at `index`, 3 bits per
-- square, highest bits first.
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

-- A withheld yes/no reads no: testing one raises an error that would stop
-- the whole strip.
local function flag(answer, weight)
    if issecretvalue(answer) or not answer then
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

-- The rank of the gate's spell that is known, nil when none is. For a pet
-- gate IsSpellKnown(id, true) asks the pet's spellbook; C_SpellBook's
-- IsSpellKnown has no pet bank on this client and answers no. pcall as in
-- present(): a check the client refuses reads not known, so the reader's
-- gate stands aside.
local function knownRank(gate)
    for _, id in ipairs(gate.ids) do
        local ok, known = pcall(IsSpellKnown, id, gate.pet)
        if ok and flag(known, 1) == 1 then
            return id
        end
    end
    return nil
end

-- Whether the game says spell `id` cannot reach `unit` now. Only a plain no
-- counts: nil (no answer for this spell or unit), a withheld answer or a
-- refused call all read as reachable, so an unreadable range never blocks a
-- press.
local function outOfRange(id, unit)
    if not id or not UnitExists(unit) then
        return false
    end
    local ok, answer = pcall(C_Spell.IsSpellInRange, id, unit)
    return ok and not issecretvalue(answer) and answer == false
end

-- Square 63 as one 3-bit number, the first CAST_UNITS entry the highest bit.
local function rangeBits(id)
    local bits = 0
    for _, unit in ipairs(CAST_UNITS) do
        bits = bits * 2 + (outOfRange(id, unit) and 1 or 0)
    end
    return bits
end

-- Your own cast is never withheld; the secret check only keeps a client that
-- did withhold it from raising on the lookup.
local function castingProtected()
    local name = UnitCastingInfo("player")
    return not issecretvalue(name) and spells.protected[name] == true
end

-- 1 UI unit equals 1 physical pixel when the frame scale is 768 / screen height,
-- because the UI coordinate space is always 768 units tall.
local function matchPhysicalPixels()
    local _, screenHeight = GetPhysicalScreenSize()
    frame:SetScale(768 / screenHeight)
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

-- /gcdeath show's values, in panel order; nil while the panel is live
local shown = nil
SLASH_GCDEATH1 = "/gcdeath"
SlashCmdList.GCDEATH = function(message)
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

-- A withheld value raises when tested, so it is checked with issecretvalue
-- before the nil test. pcall catches a read the game refuses and a SetText
-- that refuses the value.
local function showText(cell, read, unit)
    local ok, value = pcall(read, unit)
    if not ok then
        cell:SetText("?")
    elseif not issecretvalue(value) and value == nil then
        cell:SetText("NONE")
    elseif not pcall(cell.SetText, cell, value) then
        cell:SetText("?")
    end
end

-- squares 46, 47 and 61: bumped by PLAYER_TARGET_CHANGED, UPDATE_MOUSEOVER_UNIT
-- and PLAYER_FOCUS_CHANGED
local serials = { target = 0, mouseover = 0, focus = 0 }

-- A withheld yes/no reads no, as everywhere in the grid.
-- A unit's GUID hashed to 1-511, 0 for no unit or a withheld GUID: squares
-- 15-20 hold it so a reader can tell apart enemies that share a name.
local function fingerprint(unit)
    local guid = UnitGUID(unit)
    if issecretvalue(guid) or guid == nil then
        return 0
    end
    local hash = 0
    for i = 1, #guid do
        hash = (hash * 31 + guid:byte(i)) % 511
    end
    return hash + 1
end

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
    setBits(15, 3, fingerprint("target"))
    setBits(18, 3, fingerprint("mouseover"))
    setBits(46, 1, serials.target)
    setBits(47, 1, serials.mouseover)
    setBits(61, 1, serials.focus)
end

-- Squares 48-51 as one 12-bit number: button 1's "not enough mana" is the
-- highest bit, button 12's the lowest. A button on another bar page counts
-- from that page's first slot, as the main bar shows it.
local MAIN_BAR_BUTTONS = 12
local function noManaBits()
    local page = GetActionBarPage()
    local bits = 0
    for button = 1, MAIN_BAR_BUTTONS do
        local _, noMana = IsUsableAction((page - 1) * MAIN_BAR_BUTTONS + button)
        bits = bits * 2 + flag(noMana, 1)
    end
    return bits
end

local function updateGrid()
    local _, _, classID = UnitClass("player")
    local hasTarget = UnitExists("target")
    local targetBits, healthBand, healthKnown = 0, 0, false
    if hasTarget then
        -- squares 11-13 as one 9-bit number: 256 is square 11 red, 2 is square
        -- 13 green
        targetBits = flag(UnitIsDead("target"), 256)
            + flag(UnitCanAttack("player", "target"), 128)
            + ((present(UnitCastingInfo, "target") or present(UnitChannelInfo, "target")) and 64 or 0)
            + flag(UnitIsPlayer("target"), 32)
        local health, healthMax = UnitHealth("target"), UnitHealthMax("target")
        if not issecretvalue(health) and not issecretvalue(healthMax) and healthMax > 0 then
            healthKnown = true
            targetBits = targetBits + 2
            healthBand = math.min(7, math.floor(health / healthMax * 8))
        end
    end
    -- squares 38-39 as one 6-bit number: 32 is square 38 red, 4 square 39 red
    local focusBits = 0
    if UnitExists("focus") then
        focusBits = 32
            + flag(UnitIsPlayer("focus"), 16)
            + flag(UnitCanAttack("player", "focus"), 8)
            + flag(UnitIsDead("focus"), 4)
    end
    local known = {}
    for i, gate in ipairs(spells.gates) do
        known[i] = knownRank(gate)
    end

    setBits(6, 1, GetCurrentKeyBoardFocus() and 7 or 0)
    setBits(8, 2, classID)
    setBits(10, 1, flag(IsInGroup(), 4) + flag(hasTarget, 1))
    setBits(11, 3, targetBits)
    setBits(14, 1, healthBand)
    setBits(38, 2, focusBits)
    setBits(40, 1, flag(UnitIsPlayer("mouseover"), 2))
    setBits(42, 1, flag(UnitIsDeadOrGhost("player"), 4) + (known[1] and 2 or 0) + (known[2] and 1 or 0))
    setBits(48, 4, noManaBits())
    setBits(PROTECTED_CAST, 1, castingProtected() and 4 or 0)
    setBits(GATE_RANGE, 1, rangeBits(known[1] or known[2]))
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
        if issecretvalue(notInterruptible) then
            interruptMarks[i]:SetAlphaFromBoolean(notInterruptible, 0, 1)
        else
            interruptMarks[i]:SetAlpha(((casting or channelling) and not notInterruptible) and 1 or 0)
        end
    end
    for i, curve in ipairs(manaCurves) do
        blocks[MANA + i - 1]:SetVertexColor(UnitPowerPercent("player", 0, false, curve):GetRGBA())
    end

    -- The thermometer stands in for the health band while the game withholds
    -- the health. The client works its colours out, so they are set on every
    -- update.
    local thermometer = hasTarget and not healthKnown
    setBits(THERMOMETER, 1, thermometer and 7 or 0)
    for step = 1, 7 do
        local block = blocks[THERMOMETER + step]
        block:SetShown(thermometer)
        if thermometer then
            block:SetVertexColor(UnitHealthPercent("target", true, healthCurves[step]):GetRGBA())
        end
    end
end

local sinceUpdate = UPDATE_SECONDS
local function onUpdate(_, elapsed)
    sinceUpdate = sinceUpdate + elapsed
    if sinceUpdate >= UPDATE_SECONDS then
        sinceUpdate = 0
        updateGrid()
        updateText()
    end
end

-- squares 43 and 44: your finished tracked casts, mod 8, and the last one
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
    if issecretvalue(castGUID) or castGUID == nil then
        return
    end
    if sentCount >= SENT_KEPT then
        sentTargets, sentCount = {}, 0
    end
    sentTargets[castGUID] = { target = target }
    sentCount = sentCount + 1
end

local function notePlayerCast(spellID, castGUID)
    if issecretvalue(spellID) then
        return
    end
    local target = lastSent
    local sent = not issecretvalue(castGUID) and castGUID ~= nil and sentTargets[castGUID]
    if sent then
        target = sent.target
    end
    local name = C_Spell.GetSpellName(spellID)
    for kind, tracked in ipairs(spells.tracked) do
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

-- The load banner: the logo as halfblock ANSI art (banner.png, drawn by
-- .tools/banner.py), shown inline in chat, which fades it like any line.
local BANNER = "|TInterface\\AddOns\\gcdeath\\banner.png:32:128|t"
local function announce()
    local version = C_AddOns.GetAddOnMetadata("gcdeath", "Version") or "?"
    DEFAULT_CHAT_FRAME:AddMessage(BANNER)
    DEFAULT_CHAT_FRAME:AddMessage("|cff9d7cd8gcdeath|r v" .. version .. " |cff6e6e80::|r loaded, the grid is up")
end

-- UNIT_SPELLCAST_SENT gives (unit, target, castGUID, spellID),
-- UNIT_SPELLCAST_SUCCEEDED (unit, castGUID, spellID)
local function onEvent(_, event, first, second, third)
    if event == "PLAYER_LOGIN" then
        spells = CLASS_SPELLS[select(2, UnitClass("player"))] or NO_SPELLS
        -- after the other addons' login notices, so it is the last thing loaded
        C_Timer.After(6, announce)
        return
    end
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
    matchPhysicalPixels()
end

blocks[0]:SetColorTexture(1, 0, 1)
blocks[FAR_ANCHOR]:SetColorTexture(1, 0, 1)
setBits(7, 1, GRID_VERSION)
setBits(43, 1, 0)
setBits(44, 1, 0)
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:RegisterEvent("UNIT_SPELLCAST_SENT")
frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
for event in pairs(UNIT_CHANGED) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", onEvent)
frame:SetScript("OnUpdate", onUpdate)
