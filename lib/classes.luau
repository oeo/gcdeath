-- lib/classes.luau
-- Game facts per class token, as grid.player_class() reads it. The player's
-- own choices (keys, priority order, bait list) are Options; these are what
-- the game decides. A class missing here leaves the Priority key and
-- Interrupt standing aside; the Cast guard follows gcdeath's protected list.
--
-- spells: the casts square 44 names, IN THE ORDER of gcdeath.lua's
--   CLASS_SPELLS[class].tracked (at most 7): the square says "the 3rd", so a
--   list out of step credits the wrong spell, and nothing says so.
--   lasts: seconds it stays on the enemy; refresh: seconds left at which it
--   is cast again. on: the units it is for, by class token, PLAYER or NPC
--   (a pet, an NPC, or a unit whose class could not be read); a class token
--   matches players only, as NPCs report a class too. No `on`: every unit.
--   curse: one of a set of which only one stays on a unit, so a new one
--   replaces the last; the first curse in the priority order that fits the
--   unit is the one cast.
--   first_on: the units, as for on, at which this spell goes before every
--   other, whatever the priority order says.
-- gates: the Interrupt keys' spells (at most 2: square 42 has a green and a blue
--   bit), IN THE ORDER of CLASS_SPELLS[class].gates:
--   square 42 says gate 1 (green) or gate 2 (blue) is known now. label: the
--   strip's "NO <label>". pet: the spell is the pet's, so out of range says
--   "Pet out of range". types: the creature types it lands on. casts: it is an
--   interrupt, gated on the unit's cast; never and always list the player
--   classes it never or always goes at, cast or no cast.
return {
  WARLOCK = {
    spells = {
      { name = "Curse of Tongues", lasts = 30, refresh = 10, curse = true, on = { "PLAYER" } },
      { name = "Curse of the Elements", lasts = 300, refresh = 10, curse = true, on = { "ROGUE", "NPC" } },
      { name = "Curse of Weakness", lasts = 120, refresh = 10, curse = true, on = { "WARRIOR", "HUNTER" } },
      { name = "Corruption", lasts = 18, refresh = 3 },
      -- First at the stealth classes, as a DoT keeps them out of stealth, and
      -- at the classes that remove curses, as a bane is not one.
      { name = "Bane of Agony", lasts = 24, refresh = 3, first_on = { "ROGUE", "DRUID", "MAGE" } },
    },
    gates = {
      -- Spell Lock, from the old WeakAuras "cs immune" check
      {
        label = "LOCK",
        pet = true,
        casts = true,
        never = { "WARRIOR", "HUNTER", "ROGUE" },
        always = { "PALADIN", "PRIEST", "DRUID", "SHAMAN" },
      },
      -- Seduction: a Succubus sent at anything else runs all the way there
      -- before the game says "Invalid target"
      { label = "SEDUCE", pet = true, types = { "Humanoid" } },
    },
  },
  PRIEST = {
    spells = {
      { name = "Shadow Word: Pain", lasts = 18, refresh = 3 },
      { name = "Vampiric Embrace", lasts = 60, refresh = 5 },
    },
    gates = {
      -- Silence
      {
        label = "SILENCE",
        casts = true,
        never = { "WARRIOR", "HUNTER", "ROGUE" },
        always = { "PALADIN", "PRIEST", "DRUID", "SHAMAN" },
      },
    },
  },
}
