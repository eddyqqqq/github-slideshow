-- EnemyCDs: cooldown-urile urmarite (WotLK 3.3.5, valori de baza in secunde).
-- Spell-urile sunt recunoscute dupa NUME (orice rank), ID-ul e folosit doar ca sa aflam numele in limba clientului.
-- Talentele/glyph-urile pot scurta unele cooldown-uri; aici sunt valorile uzuale din PvP.
local _, ECD = ...

ECD.COOLDOWNS = {
  MAGE = {
    { 2139, 24 },    -- Counterspell
    { 1953, 15 },    -- Blink
    { 45438, 240 },  -- Ice Block
    { 11958, 384 },  -- Cold Snap
    { 44572, 30 },   -- Deep Freeze
    { 122, 20 },     -- Frost Nova
    { 12472, 180 },  -- Icy Veins
    { 12051, 240 },  -- Evocation
    { 66, 180 },     -- Invisibility
    { 31661, 20 },   -- Dragon's Breath
    { 11113, 30 },   -- Blast Wave
    { 12043, 120 },  -- Presence of Mind
    { 12042, 120 },  -- Arcane Power
    { 11129, 120 },  -- Combustion
    { 31687, 180 },  -- Summon Water Elemental
    { 55342, 180 },  -- Mirror Image
    { 11426, 30 },   -- Ice Barrier
    { 120, 10 },     -- Cone of Cold
  },
  ROGUE = {
    { 1766, 10 },    -- Kick
    { 408, 20 },     -- Kidney Shot
    { 2094, 120 },   -- Blind
    { 31224, 90 },   -- Cloak of Shadows
    { 1856, 180 },   -- Vanish
    { 5277, 180 },   -- Evasion
    { 2983, 180 },   -- Sprint
    { 1776, 10 },    -- Gouge
    { 36554, 30 },   -- Shadowstep
    { 14185, 480 },  -- Preparation
    { 51722, 60 },   -- Dismantle
    { 51713, 60 },   -- Shadow Dance
    { 14177, 180 },  -- Cold Blood
    { 13750, 180 },  -- Adrenaline Rush
    { 51690, 120 },  -- Killing Spree
    { 13877, 120 },  -- Blade Flurry
  },
  WARRIOR = {
    { 6552, 10 },    -- Pummel
    { 72, 12 },      -- Shield Bash
    { 20252, 15 },   -- Intercept
    { 100, 15 },     -- Charge
    { 5246, 120 },   -- Intimidating Shout
    { 23920, 10 },   -- Spell Reflection
    { 46924, 90 },   -- Bladestorm
    { 46968, 20 },   -- Shockwave
    { 676, 60 },     -- Disarm
    { 1719, 300 },   -- Recklessness
    { 871, 300 },    -- Shield Wall
    { 18499, 30 },   -- Berserker Rage
    { 57755, 60 },   -- Heroic Throw
    { 12809, 30 },   -- Concussion Blow
    { 3411, 30 },    -- Intervene
    { 20230, 300 },  -- Retaliation
    { 12292, 180 },  -- Death Wish
  },
  PALADIN = {
    { 853, 40 },     -- Hammer of Justice
    { 642, 300 },    -- Divine Shield
    { 1044, 25 },    -- Hand of Freedom
    { 1022, 300 },   -- Hand of Protection
    { 6940, 120 },   -- Hand of Sacrifice
    { 498, 180 },    -- Divine Protection
    { 31884, 180 },  -- Avenging Wrath
    { 20066, 60 },   -- Repentance
    { 31821, 120 },  -- Aura Mastery
    { 633, 1200 },   -- Lay on Hands
    { 31842, 180 },  -- Divine Illumination
    { 20216, 120 },  -- Divine Favor
  },
  PRIEST = {
    { 8122, 26 },    -- Psychic Scream
    { 33206, 180 },  -- Pain Suppression
    { 47585, 120 },  -- Dispersion
    { 15487, 45 },   -- Silence
    { 64044, 120 },  -- Psychic Horror
    { 34433, 300 },  -- Shadowfiend
    { 6346, 180 },   -- Fear Ward
    { 47788, 180 },  -- Guardian Spirit
    { 10060, 120 },  -- Power Infusion
    { 64901, 360 },  -- Hymn of Hope
    { 64843, 480 },  -- Divine Hymn
  },
  WARLOCK = {
    { 6789, 120 },   -- Death Coil
    { 5484, 40 },    -- Howl of Terror
    { 30283, 20 },   -- Shadowfury
    { 19647, 24 },   -- Spell Lock (felhunter)
    { 48020, 30 },   -- Demonic Circle: Teleport
    { 47241, 180 },  -- Metamorphosis
  },
  HUNTER = {
    { 19503, 30 },   -- Scatter Shot
    { 1499, 28 },    -- Freezing Trap
    { 60192, 28 },   -- Freezing Arrow
    { 19263, 90 },   -- Deterrence
    { 34490, 20 },   -- Silencing Shot
    { 19574, 120 },  -- Bestial Wrath
    { 5384, 30 },    -- Feign Death
    { 781, 25 },     -- Disengage
    { 19577, 60 },   -- Intimidation
    { 53271, 60 },   -- Master's Call
    { 23989, 180 },  -- Readiness
    { 19386, 60 },   -- Wyvern Sting
    { 53480, 60 },   -- Roar of Sacrifice
  },
  DRUID = {
    { 5211, 60 },    -- Bash
    { 16979, 15 },   -- Feral Charge - Bear
    { 49376, 30 },   -- Feral Charge - Cat
    { 22812, 60 },   -- Barkskin
    { 29166, 180 },  -- Innervate
    { 16689, 60 },   -- Nature's Grasp
    { 61336, 180 },  -- Survival Instincts
    { 50516, 20 },   -- Typhoon
    { 48505, 90 },   -- Starfall
    { 17116, 180 },  -- Nature's Swiftness
    { 50334, 180 },  -- Berserk
    { 740, 480 },    -- Tranquility
    { 22842, 180 },  -- Frenzied Regeneration
  },
  SHAMAN = {
    { 57994, 6 },    -- Wind Shear
    { 8177, 15 },    -- Grounding Totem
    { 2484, 15 },    -- Earthbind Totem
    { 16188, 120 },  -- Nature's Swiftness
    { 30823, 60 },   -- Shamanistic Rage
    { 51533, 180 },  -- Feral Spirit
    { 51514, 45 },   -- Hex
    { 51490, 45 },   -- Thunderstorm
    { 32182, 300 },  -- Heroism
    { 2825, 300 },   -- Bloodlust
    { 16190, 300 },  -- Mana Tide Totem
    { 16166, 180 },  -- Elemental Mastery
  },
  DEATHKNIGHT = {
    { 47528, 10 },   -- Mind Freeze
    { 47476, 120 },  -- Strangulate
    { 49576, 25 },   -- Death Grip
    { 48707, 45 },   -- Anti-Magic Shell
    { 48792, 120 },  -- Icebound Fortitude
    { 49039, 120 },  -- Lichborne
    { 49203, 60 },   -- Hungering Cold
    { 47481, 60 },   -- Gnaw (ghoul)
    { 51052, 120 },  -- Anti-Magic Zone
    { 49206, 180 },  -- Summon Gargoyle
    { 49028, 90 },   -- Dancing Rune Weapon
    { 47568, 300 },  -- Empower Rune Weapon
  },
  -- rasiale + trinket PvP (orice clasa)
  ANY = {
    { 42292, 120 },  -- PvP Trinket (Medallion / Insignia)
    { 59752, 120 },  -- Every Man for Himself
    { 7744, 120 },   -- Will of the Forsaken
    { 20589, 105 },  -- Escape Artist
    { 20594, 120 },  -- Stoneform
    { 28730, 120 },  -- Arcane Torrent
    { 25046, 120 },  -- Arcane Torrent (rogue)
    { 50613, 120 },  -- Arcane Torrent (DK)
    { 20549, 120 },  -- War Stomp
    { 20572, 120 },  -- Blood Fury
    { 26297, 180 },  -- Berserking
    { 58984, 120 },  -- Shadowmeld
    { 28880, 180 },  -- Gift of the Naaru
  },
}

-- spell-uri care reseteaza alte cooldown-uri (dupa ID-ul spell-urilor de mai sus)
ECD.RESETS = {
  [11958] = { 45438, 122, 120, 11426, 12472, 44572, 31687 },  -- Cold Snap: Ice Block, Frost Nova, CoC, Ice Barrier, Icy Veins, Deep Freeze, Water Elemental
  [14185] = { 1856, 2983, 5277, 36554, 14177 },                -- Preparation: Vanish, Sprint, Evasion, Shadowstep, Cold Blood
  [23989] = { 19503, 1499, 60192, 19263, 34490, 5384, 781, 19577, 53271, 19386, 53480 }, -- Readiness
}

-- spell-uri care, daca rateaza CAST_SUCCESS, apar ca aura aplicata (ex. Ice Block, Divine Shield)
ECD.AURA_TRIGGERS = true

-- Durate (secunde, PvE) pentru debuff-urile puse de tine/grup pe inamici, folosite cand inamicul nu e target/mouseover.
-- Cand e target, focus sau mouseover, durata exacta se citeste direct din joc.
ECD.DEBUFF_DUR = {
  -- control (stun / fear / incapacitare / silence)
  [853] = 6, [408] = 6, [1833] = 4, [1776] = 4, [6770] = 60, [2094] = 10, [118] = 50,
  [122] = 8, [44572] = 5, [31661] = 5, [8122] = 8, [5782] = 20, [5484] = 8, [6789] = 3,
  [30283] = 3, [5246] = 8, [7922] = 1.5, [20253] = 3, [12809] = 5, [46968] = 4, [5211] = 4,
  [33786] = 6, [2637] = 40, [20066] = 60, [19503] = 4, [19386] = 30, [15487] = 5,
  [47476] = 5, [49203] = 10, [20549] = 2,
  -- incetiniri
  [116] = 9, [120] = 8, [1715] = 15, [45524] = 8, [8056] = 8,
  -- DoT-uri si debuff-uri uzuale
  [980] = 24, [172] = 18, [348] = 15, [589] = 18, [1978] = 15, [772] = 15, [44457] = 12,
  [133] = 8, [11366] = 12, [12294] = 10, [7386] = 30, [6343] = 30, [1160] = 30, [770] = 300, [1130] = 300,
}

-- Debuff-urile de control: au chenar rosu si apar primele
ECD.CC = { 853, 408, 1833, 1776, 6770, 2094, 118, 122, 44572, 31661, 8122, 5782, 5484, 6789, 30283, 5246,
  7922, 20253, 12809, 46968, 5211, 33786, 2637, 20066, 19503, 19386, 15487, 47476, 49203, 20549 }
