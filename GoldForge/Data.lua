-- GoldForge: date statice pentru profesiile de colectare (Azeroth original).
-- skill = skill-ul minim necesar; lvl = intervalul aproximativ de nivel al zonelor unde se gaseste.
-- Valorile sunt orientative; preturile si viteza de vanzare vin din scanarile tale.
local _, GF = ...

GF.GATHER = {
  -- Herbalism
  { id = 2447,  p = "Herbalism", s = 1,   lvl = "1-15",  n = "Peacebloom" },
  { id = 765,   p = "Herbalism", s = 1,   lvl = "1-15",  n = "Silverleaf" },
  { id = 2449,  p = "Herbalism", s = 15,  lvl = "5-20",  n = "Earthroot" },
  { id = 785,   p = "Herbalism", s = 50,  lvl = "10-25", n = "Mageroyal" },
  { id = 2450,  p = "Herbalism", s = 70,  lvl = "10-30", n = "Briarthorn" },
  { id = 3820,  p = "Herbalism", s = 85,  lvl = "15-35", n = "Stranglekelp" },
  { id = 2453,  p = "Herbalism", s = 100, lvl = "15-35", n = "Bruiseweed" },
  { id = 3355,  p = "Herbalism", s = 115, lvl = "20-40", n = "Wild Steelbloom" },
  { id = 3369,  p = "Herbalism", s = 120, lvl = "20-40", n = "Grave Moss" },
  { id = 3356,  p = "Herbalism", s = 125, lvl = "25-45", n = "Kingsblood" },
  { id = 3357,  p = "Herbalism", s = 150, lvl = "30-45", n = "Liferoot" },
  { id = 3818,  p = "Herbalism", s = 160, lvl = "30-45", n = "Fadeleaf" },
  { id = 3821,  p = "Herbalism", s = 170, lvl = "35-50", n = "Goldthorn" },
  { id = 3358,  p = "Herbalism", s = 185, lvl = "35-50", n = "Khadgar's Whisker" },
  { id = 3819,  p = "Herbalism", s = 195, lvl = "40-50", n = "Wintersbite" },
  { id = 4625,  p = "Herbalism", s = 205, lvl = "40-55", n = "Firebloom" },
  { id = 8831,  p = "Herbalism", s = 210, lvl = "40-55", n = "Purple Lotus" },
  { id = 8836,  p = "Herbalism", s = 220, lvl = "45-55", n = "Arthas' Tears" },
  { id = 8838,  p = "Herbalism", s = 230, lvl = "45-60", n = "Sungrass" },
  { id = 8839,  p = "Herbalism", s = 235, lvl = "45-55", n = "Blindweed" },
  { id = 8845,  p = "Herbalism", s = 245, lvl = "45-55", n = "Ghost Mushroom" },
  { id = 8846,  p = "Herbalism", s = 250, lvl = "50-60", n = "Gromsblood" },
  { id = 13464, p = "Herbalism", s = 260, lvl = "50-60", n = "Golden Sansam" },
  { id = 13463, p = "Herbalism", s = 270, lvl = "50-60", n = "Dreamfoil" },
  { id = 13465, p = "Herbalism", s = 280, lvl = "55-60", n = "Mountain Silversage" },
  { id = 13466, p = "Herbalism", s = 285, lvl = "55-60", n = "Plaguebloom" },
  { id = 13467, p = "Herbalism", s = 290, lvl = "55-60", n = "Icecap" },
  { id = 13468, p = "Herbalism", s = 300, lvl = "55-60", n = "Black Lotus" },
  -- Mining (minereu + piatra)
  { id = 2770,  p = "Mining", s = 1,   lvl = "1-20",  n = "Copper Ore" },
  { id = 2835,  p = "Mining", s = 1,   lvl = "1-20",  n = "Rough Stone" },
  { id = 2771,  p = "Mining", s = 65,  lvl = "10-30", n = "Tin Ore" },
  { id = 2836,  p = "Mining", s = 65,  lvl = "10-30", n = "Coarse Stone" },
  { id = 2775,  p = "Mining", s = 75,  lvl = "15-35", n = "Silver Ore" },
  { id = 2772,  p = "Mining", s = 125, lvl = "30-45", n = "Iron Ore" },
  { id = 2838,  p = "Mining", s = 125, lvl = "30-45", n = "Heavy Stone" },
  { id = 2776,  p = "Mining", s = 155, lvl = "30-50", n = "Gold Ore" },
  { id = 3858,  p = "Mining", s = 175, lvl = "35-55", n = "Mithril Ore" },
  { id = 7912,  p = "Mining", s = 175, lvl = "35-55", n = "Solid Stone" },
  { id = 7911,  p = "Mining", s = 230, lvl = "40-55", n = "Truesilver Ore" },
  { id = 11370, p = "Mining", s = 230, lvl = "50-60", n = "Dark Iron Ore" },
  { id = 10620, p = "Mining", s = 245, lvl = "48-60", n = "Thorium Ore" },
  { id = 12365, p = "Mining", s = 245, lvl = "48-60", n = "Dense Stone" },
  -- Skinning
  { id = 2934,  p = "Skinning", s = 1,   lvl = "1-15",  n = "Ruined Leather Scraps" },
  { id = 2318,  p = "Skinning", s = 1,   lvl = "1-20",  n = "Light Leather" },
  { id = 783,   p = "Skinning", s = 1,   lvl = "1-20",  n = "Light Hide" },
  { id = 2319,  p = "Skinning", s = 100, lvl = "15-30", n = "Medium Leather" },
  { id = 4232,  p = "Skinning", s = 100, lvl = "15-30", n = "Medium Hide" },
  { id = 4234,  p = "Skinning", s = 150, lvl = "25-40", n = "Heavy Leather" },
  { id = 4235,  p = "Skinning", s = 150, lvl = "25-40", n = "Heavy Hide" },
  { id = 4304,  p = "Skinning", s = 200, lvl = "35-50", n = "Thick Leather" },
  { id = 8169,  p = "Skinning", s = 200, lvl = "35-50", n = "Thick Hide" },
  { id = 8170,  p = "Skinning", s = 250, lvl = "45-60", n = "Rugged Leather" },
  { id = 8171,  p = "Skinning", s = 250, lvl = "45-60", n = "Rugged Hide" },
  -- Enchanting (materiale din disenchant) - util pt. a compara cu vanzarea itemelor verzi
  { id = 10940, p = "Enchanting (DE)", s = 1,   lvl = "5-20",  n = "Strange Dust" },
  { id = 10938, p = "Enchanting (DE)", s = 1,   lvl = "5-15",  n = "Lesser Magic Essence" },
  { id = 10939, p = "Enchanting (DE)", s = 1,   lvl = "10-20", n = "Greater Magic Essence" },
  { id = 11083, p = "Enchanting (DE)", s = 25,  lvl = "20-30", n = "Soul Dust" },
  { id = 11137, p = "Enchanting (DE)", s = 75,  lvl = "30-40", n = "Vision Dust" },
  { id = 11176, p = "Enchanting (DE)", s = 125, lvl = "40-50", n = "Dream Dust" },
  { id = 16204, p = "Enchanting (DE)", s = 175, lvl = "50-60", n = "Illusion Dust" },
  { id = 16202, p = "Enchanting (DE)", s = 175, lvl = "50-60", n = "Lesser Eternal Essence" },
  { id = 16203, p = "Enchanting (DE)", s = 225, lvl = "55-60", n = "Greater Eternal Essence" },
  { id = 14343, p = "Enchanting (DE)", s = 175, lvl = "50-60", n = "Small Brilliant Shard" },
  { id = 14344, p = "Enchanting (DE)", s = 225, lvl = "55-60", n = "Large Brilliant Shard" },
}

-- Detectie pentru iteme noi (de ex. din zonele noi din Forever) dupa subtipul itemului (client in engleza).
GF.GATHER_SUBTYPES = {
  ["Herb"] = "Herbalism",
  ["Metal & Stone"] = "Mining",
  ["Leather"] = "Skinning",
}

-- Intervalele de skill si nivelul minim de caracter pentru antrenor (Azeroth original).
GF.SKILL_TIERS = {
  { max = 75,  name = "Apprentice (1-75)",   lvl = 5 },
  { max = 150, name = "Journeyman (75-150)", lvl = 10 },
  { max = 225, name = "Expert (150-225)",    lvl = 20 },
  { max = 300, name = "Artisan (225-300)",   lvl = 35 },
}

GF.LEVEL_BRACKETS = {
  { min = 0,  max = 19, name = "1-19" },
  { min = 20, max = 29, name = "20-29" },
  { min = 30, max = 39, name = "30-39" },
  { min = 40, max = 49, name = "40-49" },
  { min = 50, max = 59, name = "50-59" },
  { min = 60, max = 999, name = "60+" },
}
