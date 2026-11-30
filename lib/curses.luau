-- lib/curses.luau
-- Smart curse: picks the warlock spell for an enemy from what PixelState's
-- text panel says of it (class, creature type, name) and the spells of yours
-- seen to land on it. WoW Forever withholds auras from addons in combat, so
-- what is on the enemy cannot be read: a spell counts as on it from your cast
-- of it, whichever key cast it, for the spell's duration. Dispels, resists
-- and another warlock's curse are not seen.

local grid = require("lib.grid")

local curses = {}

-- In PixelState's TRACKED_SPELLS order: square 44 names a cast by position.
curses.SPELLS = {
  "Curse of Tongues", "Curse of the Elements", "Curse of Weakness",
  "Corruption", "Bane of Agony",
}

-- seconds each lasts, and how few may be left before it is cast again
local DURATION = {
  ["Curse of Tongues"] = 30,
  ["Curse of the Elements"] = 300,
  ["Curse of Weakness"] = 120,
  Corruption = 18,
  ["Bane of Agony"] = 24,
}
local REFRESH = {
  ["Curse of Tongues"] = 10,
  ["Curse of the Elements"] = 10,
  ["Curse of Weakness"] = 10,
  Corruption = 3,
  ["Bane of Agony"] = 3,
}
-- A warlock has one curse on a target at a time: a new one replaces the last.
local CURSES = {
  ["Curse of Tongues"] = true,
  ["Curse of the Elements"] = true,
  ["Curse of Weakness"] = true,
}

-- Weakness for the physical hitters, Elements for a Rogue, whose damage
-- Weakness barely touches, and Tongues for every caster and hybrid.
local CURSE_BY_CLASS = {
  WARRIOR = "Curse of Weakness",
  HUNTER = "Curse of Weakness",
  ROGUE = "Curse of the Elements",
}

-- folded name -> spell -> when it runs out, in rb.system.time() ms. Names are
-- folded (grid.fold) so the two OCR'd rows' lookalike misreads meet.
local landed = {}

-- The entries that are this unit's. The unit row shows the name alone
-- ("Ayo") and a cast's target the name with its surname ("Ayo Hayd"), so an
-- entry is the unit's when one folded name starts the other.
local function entries(name: string)
  local key = grid.fold(name)
  local found = {}
  for entry, spells in landed do
    if entry:sub(1, #key) == key or key:sub(1, #entry) == entry then
      table.insert(found, spells)
    end
  end
  return found
end

-- when `spell` runs out on the unit named `name`, 0 when it is not on it
local function runs_out(name: string?, spell: string): number
  local latest = 0
  if name then
    for _, spells in entries(name) do
      latest = math.max(latest, spells[spell] or 0)
    end
  end
  return latest
end

-- The spell to cast at `unit` (as grid.unit() gives it, with `player` set
-- when known) at `now`: nil at a totem, which curses and DoTs do not touch;
-- else the first of its curse, Corruption and Bane of Agony not on it, else
-- the first of them close to running out; else its curse again,
-- refreshed early, as the filler. Pets and NPCs, whose class says nothing of
-- how they fight, and units whose class could not be read get Elements,
-- which helps against anyone. An unread name counts as nothing on it.
function curses.choose(unit, now: number): string?
  if unit.creature_type == "Totem" then
    return nil
  end
  local curse = if unit.player == false or not unit.class
    then "Curse of the Elements"
    else CURSE_BY_CLASS[unit.class] or "Curse of Tongues"
  local order = { curse, "Corruption", "Bane of Agony" }
  for _, spell in order do
    if runs_out(unit.name, spell) <= now then
      return spell
    end
  end
  for _, spell in order do
    if runs_out(unit.name, spell) - now <= REFRESH[spell] * 1000 then
      return spell
    end
  end
  return curse
end

-- Records that `spell` landed on the unit named `name` at `now`. Nothing is
-- kept for a spell with no duration or an unread name, which
-- would otherwise stand for every unread enemy. A curse clears your other
-- curses on that unit, as it replaced them.
function curses.landed(name: string?, spell: string, now: number)
  local duration = DURATION[spell]
  if not duration or not name then
    return
  end
  local key = grid.fold(name)
  landed[key] = landed[key] or {}
  if CURSES[spell] then
    for curse in CURSES do
      landed[key][curse] = nil
    end
  end
  landed[key][spell] = now + duration * 1000
end

-- Forgets everything on the unit named `name`: it died, and comes back clean.
function curses.forget(name: string?)
  if not name then
    return
  end
  local key = grid.fold(name)
  for entry in landed do
    if entry:sub(1, #key) == key or key:sub(1, #entry) == entry then
      landed[entry] = nil
    end
  end
end

return curses
