-- lib/priority.luau
-- The Priority key's choice: picks the spell for an enemy from what
-- gcdeath's text panel says of it (class, creature type, name), the
-- class's spell facts (lib/classes.luau) and the spells of yours seen to land
-- on it. WoW Forever withholds auras from addons in combat, so what is on the
-- enemy cannot be read: a spell counts as on it from your cast of it,
-- whichever key cast it, for the spell's duration. Dispels, resists and
-- another player's spell are not seen.

local grid = require("lib.grid")

local priority = {}

-- unit -> spell name -> when it runs out, in rb.system.time() ms. A unit is
-- "#" and its fingerprint (grid.fingerprint) when the cast's unit was known,
-- so enemies sharing a name keep apart, else its folded name (grid.fold, so
-- the two OCR'd rows' lookalike misreads meet).
local landed = {}

local function id_key(id: number?): string?
  return if id then "#" .. id else nil
end

-- The name entries that are this unit's. The unit row shows the name alone
-- ("Ayo") and a cast's target the name with its surname ("Ayo Hayd"), so an
-- entry is the unit's when one folded name starts the other. Fingerprint
-- entries ("#") never match a name.
local function name_entries(name: string)
  local key = grid.fold(name)
  local found = {}
  for entry, spells in landed do
    if entry:sub(1, 1) ~= "#" and (entry:sub(1, #key) == key or key:sub(1, #entry) == entry) then
      table.insert(found, spells)
    end
  end
  return found
end

-- when `spell` runs out on `unit` (its name and fingerprint), 0 when it is not
-- on it: from its own fingerprint entry, and from casts known only by its name
local function runs_out(unit, spell: string): number
  local own = unit.id and landed[id_key(unit.id)]
  local latest = own and own[spell] or 0
  if unit.name then
    for _, spells in name_entries(unit.name) do
      latest = math.max(latest, spells[spell] or 0)
    end
  end
  return latest
end

-- Whether a list of units (a spell's `on` or `first_on`) takes `unit`. Pets
-- and NPCs report a class too, mostly WARRIOR on this client, and a unit whose
-- class could not be read says nothing of how it fights, so both are NPC and
-- no class token matches them.
local function fits(list, unit): boolean
  local npc = unit.player == false or not unit.class
  for _, on in list do
    if on == "NPC" then
      if npc then
        return true
      end
    elseif on == "PLAYER" or on == unit.class then
      if not npc then
        return true
      end
    end
  end
  return false
end

-- The spell to cast at `unit` (as grid.unit() gives it, with `player` and
-- `id`, its fingerprint, set when known; {} for a unit the panel could not
-- read) at `now`, from
-- `spells`, the class's spell facts in the player's priority order: nil at a
-- totem, which curses and DoTs do not touch. Of the spells that fit the unit,
-- with only the first fitting curse kept, and a spell whose `first_on` takes
-- the unit moved to the front: the first not on it, else the first close to
-- running out, else, as the filler, the one that runs out soonest (with
-- everything up, usually a DoT, as a curse lasts far longer). An unread name
-- counts as nothing on it.
function priority.choose(spells, unit, now: number): string?
  if unit.creature_type == "Totem" then
    return nil
  end
  local first, kept, curse = {}, {}, false
  for _, spell in spells do
    if (not spell.on or fits(spell.on, unit)) and not (spell.curse and curse) then
      table.insert(if spell.first_on and fits(spell.first_on, unit) then first else kept, spell)
      curse = curse or spell.curse == true
    end
  end
  table.move(kept, 1, #kept, #first + 1, first)
  for _, spell in first do
    if runs_out(unit, spell.name) <= now then
      return spell.name
    end
  end
  local soonest, soonest_at = nil, math.huge
  for _, spell in first do
    local at = runs_out(unit, spell.name)
    if at - now <= spell.refresh * 1000 then
      return spell.name
    end
    if at < soonest_at then
      soonest, soonest_at = spell.name, at
    end
  end
  return soonest
end

-- Records that the spell `fact` landed at `now` on the unit with fingerprint
-- `id`, else the unit named `name`. Nothing is kept for neither, which would
-- otherwise stand for every unread enemy. A curse clears the other curses of
-- `class_spells` on that unit, as it replaced them.
function priority.landed(name: string?, id: number?, fact, now: number, class_spells)
  if not id and not name then
    return
  end
  local key = id_key(id) or grid.fold(name)
  landed[key] = landed[key] or {}
  if fact.curse then
    for _, spell in class_spells do
      if spell.curse then
        landed[key][spell.name] = nil
      end
    end
  end
  landed[key][fact.name] = now + fact.lasts * 1000
end

-- Forgets everything on the unit with fingerprint `id` and named `name`: it
-- died, and comes back clean.
function priority.forget(name: string?, id: number?)
  if id then
    landed[id_key(id)] = nil
  end
  if not name then
    return
  end
  local key = grid.fold(name)
  for entry in landed do
    if entry:sub(1, 1) ~= "#" and (entry:sub(1, #key) == key or key:sub(1, #entry) == entry) then
      landed[entry] = nil
    end
  end
end

return priority
