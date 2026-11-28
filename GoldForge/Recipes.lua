-- GoldForge: citirea retetelor din fereastra de profesie (se salveaza pentru toate caracterele tale)
local _, GF = ...

local pending = false

local function schedule()
  if pending then return end
  pending = true
  C_Timer.After(0.5, function()
    pending = false
    local ok, err = pcall(GF.ReadProfession, GF)
    if not ok then GF:Print("|cffff4040eroare la citirea profesiei:|r " .. tostring(err)) end
  end)
end

GF:On("TRADE_SKILL_SHOW", schedule)
GF:On("TRADE_SKILL_LIST_UPDATE", schedule)
GF:On("TRADE_SKILL_UPDATE", schedule)
if C_TradeSkillUI then
  pcall(GF.On, GF, "TRADE_SKILL_DATA_SOURCE_CHANGED", schedule)
end

local function avgQty(a, b)
  a = a or 1 ; b = b or a
  return (a + b) / 2
end

function GF:SaveRecipe(prof, key, rec)
  rec.p = prof
  local old = self.db.recipes[prof .. ":" .. key]
  rec.chars = (old and old.chars) or {}
  if rec.learned ~= false then rec.chars[self:CharKey()] = true end
  self.db.recipes[prof .. ":" .. key] = rec
end

-- 1) API modern (Forever 1.60.x): C_TradeSkillUI.GetRecipeSchematic
local function readModern(self)
  local T = C_TradeSkillUI
  local prof, rank, maxRank
  if T.GetChildProfessionInfo then
    local c = T.GetChildProfessionInfo()
    if c then prof, rank, maxRank = c.professionName, c.skillLevel, c.maxSkillLevel end
  end
  if (not prof or prof == "") and T.GetBaseProfessionInfo then
    local b = T.GetBaseProfessionInfo()
    if b then prof = b.professionName ; rank = rank or b.skillLevel ; maxRank = maxRank or b.maxSkillLevel end
  end
  if (not prof or prof == "") and T.GetTradeSkillLine then
    local _, n, r, m = T.GetTradeSkillLine()
    prof, rank, maxRank = n, r, m
  end
  if not prof or prof == "" then return 0 end

  local ids = (T.GetAllRecipeIDs and T.GetAllRecipeIDs()) or (T.GetFilteredRecipeIDs and T.GetFilteredRecipeIDs()) or {}
  local n = 0
  for _, id in ipairs(ids) do
    local info = T.GetRecipeInfo(id)
    if info and not info.isDummyRecipe then
      local rec = { n = info.name, learned = info.learned, diff = info.relativeDifficulty, r = {} }
      local s = T.GetRecipeSchematic and T.GetRecipeSchematic(id, false)
      if s then
        rec.out = s.outputItemID
        rec.qty = avgQty(s.quantityMin, s.quantityMax)
        for _, slot in ipairs(s.reagentSlotSchematics or {}) do
          local basic = (slot.required ~= false) and (slot.reagentType == nil or slot.reagentType == 1 or
            (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic))
          local reagent = slot.reagents and slot.reagents[1]
          if basic and reagent and reagent.itemID then
            rec.r[#rec.r + 1] = { id = reagent.itemID, q = slot.quantityRequired or 1 }
          end
        end
      elseif T.GetRecipeNumReagents then
        -- API C_TradeSkillUI mai vechi
        rec.out = T.GetRecipeItemLink and self:ItemIDFromLink(T.GetRecipeItemLink(id))
        if T.GetRecipeNumItemsProduced then rec.qty = avgQty(T.GetRecipeNumItemsProduced(id)) end
        for j = 1, T.GetRecipeNumReagents(id) do
          local _, _, count = T.GetRecipeReagentInfo(id, j)
          local rid = T.GetRecipeReagentItemLink and self:ItemIDFromLink(T.GetRecipeReagentItemLink(id, j))
          if rid then rec.r[#rec.r + 1] = { id = rid, q = count or 1 } end
        end
      end
      if not rec.out and info.hyperlink then rec.out = self:ItemIDFromLink(info.hyperlink) end
      self:SaveRecipe(prof, tostring(id), rec)
      n = n + 1
    end
  end
  return n, prof, rank, maxRank
end

-- 2) API clasic: GetTradeSkillInfo
local function readLegacy(self)
  local prof, rank, maxRank = GetTradeSkillLine()
  if not prof or prof == "UNKNOWN" then return 0 end
  local n = 0
  for i = 1, GetNumTradeSkills() do
    local name, kind = GetTradeSkillInfo(i)
    if name and kind ~= "header" and kind ~= "subheader" then
      local rec = { n = name, learned = true, diff = kind, r = {} }
      rec.out = self:ItemIDFromLink(GetTradeSkillItemLink(i))
      if GetTradeSkillNumMade then rec.qty = avgQty(GetTradeSkillNumMade(i)) end
      for j = 1, GetTradeSkillNumReagents(i) do
        local _, _, count = GetTradeSkillReagentInfo(i, j)
        local rid = self:ItemIDFromLink(GetTradeSkillReagentItemLink(i, j))
        if rid then rec.r[#rec.r + 1] = { id = rid, q = count or 1 } end
      end
      self:SaveRecipe(prof, name, rec)
      n = n + 1
    end
  end
  return n, prof, rank, maxRank
end

function GF:ReadProfession()
  if not self.db then return end
  local n, prof, rank, maxRank
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo and (C_TradeSkillUI.GetAllRecipeIDs or C_TradeSkillUI.GetFilteredRecipeIDs) then
    n, prof, rank, maxRank = readModern(self)
  elseif GetNumTradeSkills then
    n, prof, rank, maxRank = readLegacy(self)
  end
  if not n or n == 0 then return end
  -- skill-ul caracterului
  if (not rank or rank == 0) and GetProfessions and GetProfessionInfo then
    for _, idx in ipairs({ GetProfessions() }) do
      if idx then
        local name, _, r, m = GetProfessionInfo(idx)
        if name == prof then rank, maxRank = r, m end
      end
    end
  end
  local c = self.db.chars[self:CharKey()] or { profs = {} }
  c.profs = c.profs or {}
  c.profs[prof] = { rank = rank or 0, max = maxRank or 0 }
  self.db.chars[self:CharKey()] = c

  if self.lastReadProf ~= prof or (self.lastReadCount or 0) ~= n then
    self:Print(string.format("%s: %d rețete salvate pentru analiză.", prof, n))
  end
  self.lastReadProf, self.lastReadCount = prof, n
  self:InvalidateAnalysis()
  if self.RefreshUI then self:RefreshUI() end
end
