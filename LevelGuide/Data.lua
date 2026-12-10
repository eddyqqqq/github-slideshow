-- LevelGuide: rute de leveling WotLK 3.3.5 (Warmane), dungeon-uri si locuri de AoE pentru Mage.
-- Numele zonelor sunt in engleza (ca in client), ca sa poata fi comparate cu zona curenta.
local _, LG = ...

-- Zonele de start (1-12), dupa rasa
LG.START = {
  Human    = { zones = "Elwynn Forest", next = "Westfall" },
  Dwarf    = { zones = "Dun Morogh", next = "Loch Modan" },
  Gnome    = { zones = "Dun Morogh", next = "Loch Modan" },
  NightElf = { zones = "Teldrassil", next = "Darkshore" },
  Draenei  = { zones = "Azuremyst Isle", next = "Bloodmyst Isle" },
  Orc      = { zones = "Durotar", next = "The Barrens" },
  Troll    = { zones = "Durotar", next = "The Barrens" },
  Tauren   = { zones = "Mulgore", next = "The Barrens" },
  Scourge  = { zones = "Tirisfal Glades", next = "Silverpine Forest" },
  BloodElf = { zones = "Eversong Woods", next = "Ghostlands" },
}

-- Rute pe intervale de nivel. zones = unde faci quest-uri, dungeons = dungeon-uri potrivite
LG.ROUTE = {
  Alliance = {
    { 1, 12, nil, nil, tip = "Fă toate quest-urile din zona de start. La 10 alege specializarea (talentele)." },
    { 12, 20, "Westfall, Loch Modan, Darkshore, Bloodmyst Isle", "Deadmines (15-21), Wailing Caverns (17-24)", tip = "Westfall/Loch Modan pentru oameni/pitici, Darkshore pentru elfi, Bloodmyst pentru draenei." },
    { 20, 25, "Redridge Mountains, Ashenvale, Wetlands", "Blackfathom Deeps (20-28), The Stockade (22-30)", tip = "Redridge are quest-uri rapide din Lakeshire. Ashenvale pornește din Astranaar." },
    { 25, 30, "Duskwood, Wetlands, Ashenvale, Hillsbrad Foothills", "Gnomeregan (24-34), Razorfen Kraul (25-35), SM Graveyard (26-36)", tip = "După Duskwood: Hillsbrad (Southshore) și restul quest-urilor din Wetlands/Ashenvale." },
    { 30, 35, "Hillsbrad Foothills, Arathi Highlands, Thousand Needles, Desolace, Stranglethorn Vale (nord)", "SM Library (29-39), SM Armory (32-42)", tip = "Arathi pornește din Refuge Pointe. STV are mult PvP pe serverele PvP." },
    { 35, 40, "Stranglethorn Vale, Dustwallow Marsh, Alterac Mountains, Desolace", "SM Cathedral (35-45), Razorfen Downs (35-43), Uldaman (37-45)", tip = "Dustwallow pornește din Theramore. Ia quest-urile din STV de la Rebel Camp și Booty Bay." },
    { 40, 45, "Stranglethorn Vale (sud), Badlands, Swamp of Sorrows, Feralas, Tanaris", "Uldaman (37-45), Zul'Farrak (44-54)", tip = "Feralas pornește din Feathermoon Stronghold (insula din vest)." },
    { 45, 50, "Tanaris, Feralas, The Hinterlands, Searing Gorge, Azshara", "Zul'Farrak (44-54), Maraudon (45-52)", tip = "Hinterlands pornește din Aerie Peak." },
    { 50, 55, "Un'Goro Crater, Felwood, Burning Steppes, Western Plaguelands, Blasted Lands", "Sunken Temple (50-60), Blackrock Depths (52-60)", tip = "Un'Goro are multe quest-uri; ia-le pe toate de la Marshal's Refuge." },
    { 55, 58, "Winterspring, Eastern Plaguelands, Western Plaguelands, Silithus", "Blackrock Depths, Lower Blackrock Spire, Dire Maul, Stratholme, Scholomance", tip = "La 58 poți trece prin Dark Portal (Blasted Lands)." },
    { 58, 62, "Hellfire Peninsula (Honor Hold)", "Hellfire Ramparts (59-62), Blood Furnace (60-63)", tip = "Quest-urile din Outland dau mult mai mult XP decât cele din Azeroth." },
    { 62, 64, "Zangarmarsh (Telredor)", "Slave Pens (61-64), Underbog (62-65)", tip = "" },
    { 64, 66, "Terokkar Forest (Allerian Stronghold)", "Mana-Tombs (63-66), Auchenai Crypts (64-67)", tip = "" },
    { 66, 68, "Nagrand (Telaar)", "Sethekk Halls (65-68), Old Hillsbrad (66-68)", tip = "" },
    { 68, 70, "Blade's Edge Mountains, Netherstorm, Shadowmoon Valley", "Shadow Labyrinth, Mechanar, Botanica, Black Morass (68-70)", tip = "La 68 poți merge direct în Northrend: barca din Stormwind spre Borean Tundra." },
    { 70, 72, "Borean Tundra (Valiance Keep) sau Howling Fjord (Valgarde)", "Utgarde Keep (69-72), The Nexus (69-73)", tip = "" },
    { 72, 74, "Dragonblight (Wintergarde Keep) sau Grizzly Hills", "Azjol-Nerub (72-74), Ahn'kahet (73-75)", tip = "" },
    { 74, 76, "Grizzly Hills (Amberpine Lodge), Zul'Drak", "Drak'Tharon Keep (74-76), Violet Hold (75-77)", tip = "" },
    { 76, 78, "Zul'Drak, Sholazar Basin", "Gundrak (76-78), Halls of Stone (77-79)", tip = "La 77 poți învăța zborul la rece (Cold Weather Flying)." },
    { 78, 80, "Sholazar Basin, The Storm Peaks, Icecrown", "Halls of Lightning (79-80), Utgarde Pinnacle, Culling of Stratholme, Oculus", tip = "La 80: Heroic-uri pentru echipament." },
  },
  Horde = {
    { 1, 12, nil, nil, tip = "Fă toate quest-urile din zona de start. La 10 alege specializarea (talentele)." },
    { 12, 20, "The Barrens, Silverpine Forest, Ghostlands", "Ragefire Chasm (13-18), Wailing Caverns (17-24), Shadowfang Keep (18-25)", tip = "The Barrens pornește din Crossroads." },
    { 20, 25, "Stonetalon Mountains, The Barrens (sud), Hillsbrad Foothills", "Blackfathom Deeps (20-28), Shadowfang Keep", tip = "Hillsbrad pornește din Tarren Mill." },
    { 25, 30, "Ashenvale (Splintertree Post), Hillsbrad Foothills, Thousand Needles", "Razorfen Kraul (25-35), SM Graveyard (26-36), Gnomeregan (24-34)", tip = "" },
    { 30, 35, "Thousand Needles, Desolace, Arathi Highlands (Hammerfall), Stranglethorn Vale (nord)", "SM Library (29-39), SM Armory (32-42)", tip = "" },
    { 35, 40, "Stranglethorn Vale (Grom'gol), Dustwallow Marsh (Brackenwall), Badlands, Alterac Mountains", "SM Cathedral (35-45), Razorfen Downs (35-43), Uldaman (37-45)", tip = "" },
    { 40, 45, "Stranglethorn Vale (sud), Swamp of Sorrows (Stonard), Feralas (Camp Mojache), Tanaris", "Uldaman (37-45), Zul'Farrak (44-54)", tip = "" },
    { 45, 50, "Tanaris, Feralas, The Hinterlands (Revantusk), Searing Gorge, Azshara", "Zul'Farrak (44-54), Maraudon (45-52)", tip = "" },
    { 50, 55, "Un'Goro Crater, Felwood, Burning Steppes, Western Plaguelands, Blasted Lands", "Sunken Temple (50-60), Blackrock Depths (52-60)", tip = "" },
    { 55, 58, "Winterspring, Eastern Plaguelands, Western Plaguelands, Silithus", "Blackrock Depths, Lower Blackrock Spire, Dire Maul, Stratholme, Scholomance", tip = "La 58 poți trece prin Dark Portal (Blasted Lands)." },
    { 58, 62, "Hellfire Peninsula (Thrallmar)", "Hellfire Ramparts (59-62), Blood Furnace (60-63)", tip = "" },
    { 62, 64, "Zangarmarsh (Zabra'jin)", "Slave Pens (61-64), Underbog (62-65)", tip = "" },
    { 64, 66, "Terokkar Forest (Stonebreaker Hold)", "Mana-Tombs (63-66), Auchenai Crypts (64-67)", tip = "" },
    { 66, 68, "Nagrand (Garadar)", "Sethekk Halls (65-68), Old Hillsbrad (66-68)", tip = "" },
    { 68, 70, "Blade's Edge Mountains, Netherstorm, Shadowmoon Valley", "Shadow Labyrinth, Mechanar, Botanica, Black Morass (68-70)", tip = "La 68 poți merge direct în Northrend: zeppelin din Orgrimmar (Borean) sau Undercity (Howling Fjord)." },
    { 70, 72, "Borean Tundra (Warsong Hold) sau Howling Fjord (Vengeance Landing)", "Utgarde Keep (69-72), The Nexus (69-73)", tip = "" },
    { 72, 74, "Dragonblight (Agmar's Hammer) sau Grizzly Hills", "Azjol-Nerub (72-74), Ahn'kahet (73-75)", tip = "" },
    { 74, 76, "Grizzly Hills (Conquest Hold), Zul'Drak", "Drak'Tharon Keep (74-76), Violet Hold (75-77)", tip = "" },
    { 76, 78, "Zul'Drak, Sholazar Basin", "Gundrak (76-78), Halls of Stone (77-79)", tip = "La 77 poți învăța zborul la rece (Cold Weather Flying)." },
    { 78, 80, "Sholazar Basin, The Storm Peaks, Icecrown", "Halls of Lightning (79-80), Utgarde Pinnacle, Culling of Stratholme, Oculus", tip = "La 80: Heroic-uri pentru echipament." },
  },
}

-- Locuri de AoE pentru Mage (Frost: Blizzard + Frost Nova + Cone of Cold).
-- x,y doar unde sursa le confirma; altfel nil (arata doar zona si reperul).
LG.AOE = {
  { 12, 14, "Darkshore", "Ruins of Mathystra (nordul zonei)", 60, 18, "Troli Shatterspear", "both",
    "Primele încercări de AoE: trage 3-4 troli, Frost Nova, Blizzard.", "AlmostGaming" },
  { 26, 36, "Scarlet Monastery", "Graveyard (dungeon)", nil, nil, "Zombi și fantome (non-elite pe primele săli)", "both",
    "Intră solo, trage grupuri pe culoar, Frost Nova + Blizzard. Atenție la elite.", "clasic, cunoscut" },
  { 33, 35, "Thousand Needles", "Silithid hive, sud-est", 68, 83, "Silithid", "both",
    "Locul cel mai bun pentru nivelul ăsta după Icy Veins; zonă disputată, preferată de Horde (atenție la PvP).", "Icy Veins" },
  { 35, 45, "Scarlet Monastery", "Cathedral / Armory (dungeon)", nil, nil, "Mobi Scarlet (în grupuri)", "both",
    "AoE în săli strânse; trage pe hol și Blizzard la colț.", "clasic, cunoscut" },
  { 44, 50, "Zul'Farrak", "Graveyard (dungeon, partea din stânga după intrare)", nil, nil, "Zombi (non-elite)", "both",
    "Locul clasic de AoE pentru mage: tragi zeci de zombi în cerc și Blizzard.", "clasic, cunoscut" },
  { 46, 52, "Maraudon", "Interior (dungeon)", nil, nil, "Grupuri de mobi non-elite", "both",
    "Bun pentru AoE solo cu Frost.", "clasic, cunoscut" },
  { 53, 55, "Western Plaguelands", "Undead", 47, 53, "Undead (schelete/zombi)", "both",
    "Grupuri dese de undead melee.", "Icy Veins (ghid TBC)" },
  { 63, 64, "Terokkar Forest", "Pe malurile râului", nil, nil, "Dampscale Devourers", "both",
    "Melee, ușor de strâns.", "WoWWiki" },
  { 66, 66, "Nagrand", "La sud de Abandoned Armory", nil, nil, "Stol de păsări", "both",
    "Raportat de un jucător; verifică întâi.", "forum" },
  { 67, 68, "Netherstorm", "The Heap, la sud de Area 52", nil, nil, "Zaxxis", "both",
    "", "WoWWiki" },
  { 67, 68, "Netherstorm", "Manaforge Coruu", nil, nil, "Sunfury Researchers", "both",
    "Omoară întâi patrula de casteri, apoi AoE pe grup.", "WoWWiki" },
  { 68, 72, "Borean Tundra", "Câmpurile cu rinoceri", nil, nil, "Wooly Rhinos", "both",
    "Se poate de la 70; mult spațiu pentru kiting.", "WoWWiki" },
  { 72, 74, "Dragonblight", "La nord de Wyrmrest Temple", nil, nil, "Groapă cu undead (respawn rapid)", "both",
    "Raportat de jucători.", "forum" },
  { 78, 80, "Icecrown", "Vile Hold", nil, nil, "Undead", "both",
    "Raportat de jucători.", "blog 2008" },
}

-- sfaturi generale de AoE pentru Mage
LG.AOE_TIPS = {
  "Spec Frost cu Improved Blizzard (Blizzard încetinește), Ice Shards, Permafrost.",
  "Trage doar mobi MELEE, fără casteri sau mobi care fug.",
  "Rotație: strângi mobii, Frost Nova, te depărtezi, Blizzard; Cone of Cold când se apropie, apoi Frost Nova din nou.",
  "Ține Ice Block și Blink pentru urgențe. Bea până la mana plină înainte de fiecare pull.",
}
