-- GoldForge: nucleu (baza de date, evenimente, utilitare)
local ADDON, GF = ...
GoldForge = GF
GF.version = "1.0.0"

local defaults = {
  prices = {},     -- [itemID] = { n=name, cur={min,mkt,qty,auc,t}, hist={{t,mkt,min,qty}}, sales={units,hours} }
  recipes = {},    -- [key] = { n, p, out, qty, r={{id,q}}, learned, diff, chars={} }
  vendor = {},     -- [itemID] = pret la vendor (pe bucata)
  own = {},        -- [numeItem] = { sold=n }
  chars = {},      -- [nume-realm] = { profs = { [prof] = {rank,max} }, level }
  snap = nil,      -- ultimul snapshot de licitatii (pt. estimarea vanzarilor)
  snapTime = nil,
  lastScan = nil,
  lastReplicate = 0,
  scanCount = 0,
  settings = { share = 0.25, minimapAngle = 200, hideMinimap = false, tooltip = true },
}

local function merge(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then
      if type(v) == "table" then dst[k] = {} ; merge(dst[k], v) else dst[k] = v end
    elseif type(v) == "table" and type(dst[k]) == "table" then
      merge(dst[k], v)
    end
  end
end

---------------------------------------------------------------------------
-- Utilitare
---------------------------------------------------------------------------
function GF:Print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100GoldForge:|r " .. table.concat(parts, " "))
end

function GF:Money(c, plain)
  if c == nil then return "|cff808080-|r" end
  local neg = c < 0
  c = math.floor(math.abs(c) + 0.5)
  local g, s, cc = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
  local out
  if plain then
    out = string.format("%dg %ds %dc", g, s, cc)
  elseif g > 0 then
    out = string.format("|cffffd700%d|rg |cffc7c7cf%02d|rs", g, s)
  elseif s > 0 then
    out = string.format("|cffc7c7cf%d|rs |cffeda55f%02d|rc", s, cc)
  else
    out = string.format("|cffeda55f%d|rc", cc)
  end
  if neg then out = (plain and "-" or "|cffff4040-|r") .. out end
  return out
end

function GF:Now() return time() end

function GF:CharKey()
  local name = UnitName("player") or "?"
  local realm = (GetRealmName and GetRealmName()) or "?"
  return name .. "-" .. realm
end

function GF:ItemIDFromLink(link)
  if type(link) ~= "string" then return nil end
  local id = link:match("item:(%d+)")
  return id and tonumber(id) or nil
end

local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstantFn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

function GF:ItemInfo(id)
  if not id then return nil end
  local ok, name, link, quality, ilvl, reqLevel, itype, isub, stack, equip, tex, sellPrice = pcall(GetItemInfoFn, id)
  if ok and name then
    local p = self.db.prices[id]
    if p and not p.n then p.n = name end
    return name, link, quality, ilvl, reqLevel, itype, isub, tex, sellPrice
  end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  return nil
end

function GF:ItemName(id)
  local name, _, quality = self:ItemInfo(id)
  if name then
    if quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
      return ITEM_QUALITY_COLORS[quality].hex .. name .. "|r", name
    end
    return name, name
  end
  local p = self.db.prices[id]
  if p and p.n then return p.n, p.n end
  return "item:" .. tostring(id), "item:" .. tostring(id)
end

function GF:ItemSubType(id)
  if not GetItemInfoInstantFn or not id then return nil end
  local ok, _, itype, isub, _, _, classID, subclassID = pcall(GetItemInfoInstantFn, id)
  if ok then return isub, classID, subclassID, itype end
end

---------------------------------------------------------------------------
-- Evenimente
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
GF.eventFrame = frame
local handlers = {}

function GF:On(event, fn)
  handlers[event] = handlers[event] or {}
  table.insert(handlers[event], fn)
  pcall(frame.RegisterEvent, frame, event) -- evenimentele inexistente pe acest client sunt ignorate
end

frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for _, fn in ipairs(list) do
    local ok, err = pcall(fn, GF, ...)
    if not ok then GF:Print("|cffff4040eroare|r (" .. event .. "): " .. tostring(err)) end
  end
end)

GF.initCallbacks = {}
function GF:OnInit(fn) table.insert(self.initCallbacks, fn) end

GF:On("ADDON_LOADED", function(self, name)
  if name ~= ADDON then return end
  GoldForgeDB = GoldForgeDB or {}
  merge(GoldForgeDB, defaults)
  self.db = GoldForgeDB
  for _, fn in ipairs(self.initCallbacks) do
    local ok, err = pcall(fn, self)
    if not ok then self:Print("|cffff4040eroare init:|r " .. tostring(err)) end
  end
end)

GF:On("PLAYER_LOGIN", function(self)
  local c = self.db.chars[self:CharKey()] or { profs = {} }
  c.level = UnitLevel("player")
  c.class = select(2, UnitClass("player"))
  self.db.chars[self:CharKey()] = c
  self:Print("v" .. self.version .. " încărcat. Scrie |cff00ff00/gf|r pentru fereastră, |cff00ff00/gf scan|r la Casa de Licitații.")
end)

---------------------------------------------------------------------------
-- Pret la vendor (cand deschizi un negustor)
---------------------------------------------------------------------------
GF:On("MERCHANT_SHOW", function(self)
  local num = (GetMerchantNumItems and GetMerchantNumItems()) or 0
  for i = 1, num do
    local name, price, quantity, numAvailable, extendedCost
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local info = C_MerchantFrame.GetItemInfo(i)
      if info then
        name, price, quantity, numAvailable, extendedCost = info.name, info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
      end
    else
      local r = { GetMerchantItemInfo(i) }
      -- clasic: name, texture, price, quantity, numAvailable, [isPurchasable,] isUsable, extendedCost
      name, price, quantity, numAvailable = r[1], r[3], r[4], r[5]
      if #r >= 8 then extendedCost = r[8] else extendedCost = r[7] end
    end
    local link = GetMerchantItemLink and GetMerchantItemLink(i)
    local id = self:ItemIDFromLink(link)
    if id and price and price > 0 and not extendedCost and (numAvailable == nil or numAvailable < 0) then
      self.db.vendor[id] = price / math.max(quantity or 1, 1)
    end
  end
end)

---------------------------------------------------------------------------
-- Vanzarile tale (mesajul "A buyer has been found for your auction of X")
---------------------------------------------------------------------------
local soldPattern
GF:On("CHAT_MSG_SYSTEM", function(self, msg)
  if not soldPattern then
    local fmt = ERR_AUCTION_SOLD_S or "A buyer has been found for your auction of %s."
    soldPattern = "^" .. fmt:gsub("([%.%(%)%-%+%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
  end
  local item = msg and msg:match(soldPattern)
  if item then
    local o = self.db.own[item] or { sold = 0 }
    o.sold = o.sold + 1
    o.last = time()
    self.db.own[item] = o
  end
end)

---------------------------------------------------------------------------
-- Comenzi
---------------------------------------------------------------------------
SLASH_GOLDFORGE1 = "/gf"
SLASH_GOLDFORGE2 = "/goldforge"
SlashCmdList.GOLDFORGE = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "scan" then
    GF:StartScan()
  elseif msg == "reset" then
    GoldForgeDB = nil
    GF:Print("Datele vor fi șterse la /reload.")
  elseif msg == "minimap" then
    GF.db.settings.hideMinimap = not GF.db.settings.hideMinimap
    if GF.UpdateMinimap then GF:UpdateMinimap() end
  elseif msg == "status" then
    GF:PrintStatus()
  else
    GF:ToggleUI()
  end
end

function GF:PrintStatus()
  local n = 0
  for _ in pairs(self.db.prices) do n = n + 1 end
  local r = 0
  for _ in pairs(self.db.recipes) do r = r + 1 end
  self:Print(string.format("%d iteme cu preț, %d rețete, %d scanări. Ultima: %s", n, r, self.db.scanCount or 0,
    self.db.lastScan and date("%d.%m %H:%M", self.db.lastScan) or "niciodată"))
  self:Print("API AH: " .. ((C_AuctionHouse and C_AuctionHouse.ReplicateItems) and "C_AuctionHouse.ReplicateItems" or
    (QueryAuctionItems and "QueryAuctionItems (vechi)" or "NEGĂSIT")))
  self:Print("API profesii: " .. ((C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) and "C_TradeSkillUI (modern)" or
    ((C_TradeSkillUI and C_TradeSkillUI.GetRecipeNumReagents) and "C_TradeSkillUI (vechi)" or
    (GetNumTradeSkills and "GetTradeSkillInfo (clasic)" or "NEGĂSIT"))))
end
