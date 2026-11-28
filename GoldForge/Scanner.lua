-- GoldForge: scanarea Casei de Licitatii + estimarea vitezei de vanzare
local _, GF = ...

local REPLICATE_COOLDOWN = 15 * 60       -- serverul permite un scan complet la ~15 minute
local CHUNK = 1500                       -- licitatii procesate pe frame (evita blocarea jocului)
local HIST_MAX = 60                      -- cate puncte de istoric pastram per item
local MARKET_SHARE = 0.25                -- "pretul pietei" = media celor mai ieftine 25% bucati

-- limita inferioara (ore) a fiecarei benzi de timp ramas, normalizata 1..4
-- 1: <30m  2: 30m-2h  3: 2h-8/12h  4: 8/12h-24/48h
local TL_LOWER = { 0, 0.5, 2, 8 }

GF.scan = { state = "idle", progress = 0 }

local function hasReplicate()
  return C_AuctionHouse and C_AuctionHouse.ReplicateItems and C_AuctionHouse.GetNumReplicateItems
end

function GF:IsAHOpen()
  return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) or self.ahOpen
end

function GF:ScanCooldown()
  if not hasReplicate() then return 0 end
  local left = (self.db.lastReplicate or 0) + REPLICATE_COOLDOWN - time()
  return left > 0 and left or 0
end

function GF:SetScanStatus(state, progress)
  self.scan.state = state
  self.scan.progress = progress or 0
  if self.OnScanStatus then self:OnScanStatus() end
end

function GF:StartScan()
  if self.scan.state == "waiting" or self.scan.state == "processing" then
    self:Print("Scanarea rulează deja.")
    return
  end
  if not self:IsAHOpen() then
    self:Print("Deschide întâi Casa de Licitații (vorbește cu un auctioneer).")
    return
  end
  if hasReplicate() then
    local cd = self:ScanCooldown()
    if cd > 0 then
      self:Print(string.format("Serverul permite un scan complet la 15 minute. Mai așteaptă %d:%02d.", math.floor(cd / 60), cd % 60))
      return
    end
    self.scan.mode = "replicate"
    self:SetScanStatus("waiting")
    self.db.lastReplicate = time()
    C_AuctionHouse.ReplicateItems()
    self:Print("Scan pornit... poate dura câteva secunde.")
    -- daca evenimentul nu vine (sau a venit deja), incercam si noi dupa cateva secunde
    C_Timer.After(8, function()
      if GF.scan.state == "waiting" and C_AuctionHouse.GetNumReplicateItems() > 0 then GF:ProcessScan() end
    end)
  elseif QueryAuctionItems and CanSendAuctionQuery then
    local canQuery, canMass = CanSendAuctionQuery()
    if not canMass then
      self:Print("Serverul nu permite încă un scan complet (getAll). Încearcă peste câteva minute.")
      return
    end
    self.scan.mode = "legacy"
    self:SetScanStatus("waiting")
    QueryAuctionItems("", nil, nil, 0, false, 0, true, false, nil)
    self:Print("Scan complet (mod vechi) pornit...")
  else
    self:Print("|cffff4040Nu am găsit API-ul Casei de Licitații pe acest client.|r Scrie /gf status și trimite-mi rezultatul.")
  end
end

GF:On("REPLICATE_ITEM_LIST_UPDATE", function(self)
  if self.scan.state == "waiting" and self.scan.mode == "replicate" then
    self:ProcessScan()
  end
end)

GF:On("AUCTION_ITEM_LIST_UPDATE", function(self)
  if self.scan.state == "waiting" and self.scan.mode == "legacy" then
    self:ProcessScan()
  end
end)

GF:On("AUCTION_HOUSE_SHOW", function(self)
  self.ahOpen = true
  if self.CreateAHButton then self:CreateAHButton() end
end)
GF:On("AUCTION_HOUSE_CLOSED", function(self)
  self.ahOpen = false
  if self.scan.state == "waiting" then self:SetScanStatus("idle") end
end)

-- citeste o licitatie: count, buyout total, owner, itemID, nume, banda de timp (1..4)
local function readEntry(mode, i)
  local name, count, buyout, owner, itemID, tl, _
  if mode == "replicate" then
    name, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemID = C_AuctionHouse.GetReplicateItemInfo(i)
    tl = C_AuctionHouse.GetReplicateItemTimeLeft and C_AuctionHouse.GetReplicateItemTimeLeft(i)
    -- Enum.AuctionHouseTimeLeftBand incepe de obicei de la 0 (Short=0); normalizam la 1..4
    local band = Enum and Enum.AuctionHouseTimeLeftBand
    if tl and (not band or band.Short == nil or band.Short == 0) then tl = tl + 1 end
    if not itemID and C_AuctionHouse.GetReplicateItemLink then
      itemID = GF:ItemIDFromLink(C_AuctionHouse.GetReplicateItemLink(i))
    end
  else
    name, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemID = GetAuctionItemInfo("list", i)
    tl = GetAuctionItemTimeLeft and GetAuctionItemTimeLeft("list", i)
    if not itemID and GetAuctionItemLink then itemID = GF:ItemIDFromLink(GetAuctionItemLink("list", i)) end
  end
  if tl and (tl < 1 or tl > 4) then tl = nil end
  return itemID, count, buyout, owner, name, tl
end

function GF:ProcessScan()
  local mode = self.scan.mode
  local total
  if mode == "replicate" then
    total = C_AuctionHouse.GetNumReplicateItems()
  else
    total = GetNumAuctionItems("list")
  end
  total = total or 0
  if total == 0 then
    self:Print("Scanarea nu a returnat nicio licitație. Mai încearcă o dată peste câteva minute.")
    self:SetScanStatus("idle")
    return
  end

  local agg, snap, names = {}, {}, {}
  local i = 1
  self:SetScanStatus("processing", 0)

  local ticker
  local function step()
    local last = math.min(i + CHUNK - 1, total)
    for idx = i, last do
      local ok, itemID, count, buyout, owner, name, tl = pcall(readEntry, mode, idx - (mode == "replicate" and 1 or 0))
      if ok and itemID and count and count > 0 and buyout and buyout > 0 then
        local a = agg[itemID]
        if not a then a = {} ; agg[itemID] = a end
        a[#a + 1] = { buyout / count, count }
        local s = snap[itemID]
        if not s then s = {} ; snap[itemID] = s end
        s[#s + 1] = count .. ":" .. buyout .. ":" .. (owner or "?") .. ":" .. (tl or 0)
        if name and not names[itemID] then names[itemID] = name end
      end
    end
    i = last + 1
    GF:SetScanStatus("processing", (i - 1) / total)
    if i > total then
      ticker:Cancel()
      GF:FinishScan(agg, snap, names, total)
    end
  end
  ticker = C_Timer.NewTicker(0.01, step)
end

local function marketValue(list)
  table.sort(list, function(a, b) return a[1] < b[1] end)
  local qty = 0
  for _, e in ipairs(list) do qty = qty + e[2] end
  local target = math.max(1, qty * MARKET_SHARE)
  local sum, taken = 0, 0
  for _, e in ipairs(list) do
    local take = math.min(e[2], target - taken)
    if take <= 0 then break end
    sum = sum + e[1] * take
    taken = taken + take
  end
  return list[1][1], (taken > 0 and sum / taken or list[1][1]), qty
end
GF.MarketValue = marketValue

-- compara snapshotul vechi cu cel nou: licitatiile disparute inainte sa le expire timpul = (probabil) vandute
function GF:EstimateSales(oldSnap, newSnap, hours)
  local result = {}
  for itemID, oldList in pairs(oldSnap) do
    local remaining = {}
    for _, sig in ipairs(newSnap[itemID] or {}) do
      local key = sig:match("^(.*):%d+$") or sig
      remaining[key] = (remaining[key] or 0) + 1
    end
    local sold = 0
    for _, sig in ipairs(oldList) do
      local count, rest, tl = sig:match("^(%d+):(.*):(%d+)$")
      local key = sig:match("^(.*):%d+$") or sig
      if remaining[key] and remaining[key] > 0 then
        remaining[key] = remaining[key] - 1
      else
        tl = tonumber(tl) or 0
        if tl >= 1 and TL_LOWER[tl] > hours then
          sold = sold + (tonumber(count) or 0)
        end
      end
    end
    result[itemID] = sold
  end
  return result
end

function GF:FinishScan(agg, snap, names, total)
  local now = time()
  local db = self.db
  local items = 0

  -- 1) preturi
  for itemID, list in pairs(agg) do
    items = items + 1
    local minP, mkt, qty = marketValue(list)
    local p = db.prices[itemID]
    if not p then p = { hist = {}, sales = { units = 0, hours = 0 } } ; db.prices[itemID] = p end
    p.hist = p.hist or {}
    p.sales = p.sales or { units = 0, hours = 0 }
    if names[itemID] then p.n = names[itemID] end
    p.cur = { min = minP, mkt = mkt, qty = qty, auc = #list, t = now }
    local h = p.hist
    local entry = { now, math.floor(mkt), math.floor(minP), qty }
    if #h > 0 and now - h[#h][1] < 3600 then h[#h] = entry else h[#h + 1] = entry end
    while #h > HIST_MAX do table.remove(h, 1) end
  end
  -- itemele care nu mai sunt pe AH
  for itemID, p in pairs(db.prices) do
    if not agg[itemID] and p.cur then
      p.cur.qty, p.cur.auc, p.cur.t = 0, 0, now
    end
  end

  -- 2) viteza de vanzare
  local estimated = 0
  if db.snap and db.snapTime then
    local hours = (now - db.snapTime) / 3600
    if hours > 0.05 and hours <= 48 then
      local sold = self:EstimateSales(db.snap, snap, hours)
      for itemID, units in pairs(sold) do
        local p = db.prices[itemID]
        if p then
          p.sales = p.sales or { units = 0, hours = 0 }
          p.sales.units = p.sales.units + units
          p.sales.hours = p.sales.hours + hours
          -- pastram cam ultimele 14 zile de observatii
          if p.sales.hours > 24 * 14 then
            p.sales.units = p.sales.units * 0.5
            p.sales.hours = p.sales.hours * 0.5
          end
          estimated = estimated + 1
        end
      end
    end
  end
  db.snap = snap
  db.snapTime = now
  db.lastScan = now
  db.scanCount = (db.scanCount or 0) + 1

  self:SetScanStatus("idle", 1)
  self:Print(string.format("Scan gata: %d licitații, %d iteme diferite.%s", total, items,
    estimated > 0 and (" Viteză de vânzare actualizată pt. " .. estimated .. " iteme.") or
    " (Viteza de vânzare apare după al 2-lea scan — scanează din nou peste 15-60 min.)"))
  self:InvalidateAnalysis()
  if self.RefreshUI then self:RefreshUI() end
end
