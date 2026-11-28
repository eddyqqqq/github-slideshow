-- GoldForge: calculul profitului, viteza de vanzare si top-urile
local _, GF = ...

local AH_CUT = 0.05      -- comisionul Casei de Licitatii
local STALE = 3 * 86400  -- un pret mai vechi de 3 zile e marcat ca "vechi"

local cache = {}
function GF:InvalidateAnalysis() cache = {} end

---------------------------------------------------------------------------
-- Preturi
---------------------------------------------------------------------------
-- pretul pietei (cel curent; daca itemul nu e acum pe AH, ultimul cunoscut)
function GF:Price(id)
  local p = self.db.prices[id]
  if not p then return nil end
  if p.cur and p.cur.qty and p.cur.qty > 0 then return p.cur.mkt, false end
  local h = p.hist
  if h and #h > 0 then return h[#h][2], true end
  return nil
end

function GF:AvgPrice(id)
  local p = self.db.prices[id]
  if not p or not p.hist or #p.hist == 0 then return nil end
  local sum, n = 0, 0
  local cutoff = time() - 7 * 86400
  for _, e in ipairs(p.hist) do
    if e[1] >= cutoff then sum = sum + e[2] ; n = n + 1 end
  end
  return n > 0 and sum / n or nil
end

-- tendinta: pret curent fata de media pe 7 zile (procent)
function GF:Trend(id)
  local cur = self:Price(id)
  local avg = self:AvgPrice(id)
  if not cur or not avg or avg == 0 then return nil end
  return (cur - avg) / avg
end

-- costul unui material: minimul dintre vendor si AH
function GF:Cost(id)
  local v = self.db.vendor[id]
  local ah = self:Price(id)
  if v and (not ah or v <= ah) then return v, "vendor" end
  if ah then return ah, "AH" end
  return nil, nil
end

-- bucati vandute pe zi (estimat din diferentele dintre scanari)
function GF:SalesPerDay(id)
  local p = self.db.prices[id]
  if not p or not p.sales or (p.sales.hours or 0) < 0.25 then return nil end
  return p.sales.units / p.sales.hours * 24
end

function GF:Liquidity(spd)
  if not spd then return "|cff808080?|r" end
  if spd >= 20 then return "|cff00ff00Foarte rapid|r" end
  if spd >= 5 then return "|cff80ff00Rapid|r" end
  if spd >= 1 then return "|cffffff00Mediu|r" end
  if spd > 0 then return "|cffff8000Lent|r" end
  return "|cffff4040Nu se vinde|r"
end

---------------------------------------------------------------------------
-- Retete
---------------------------------------------------------------------------
function GF:AnalyzeRecipe(rec)
  local row = { rec = rec, name = rec.n, prof = rec.p, out = rec.out, qty = rec.qty or 1, learned = rec.learned ~= false }
  local cost, complete, missing = 0, true, {}
  for _, r in ipairs(rec.r or {}) do
    local c = self:Cost(r.id)
    if c then cost = cost + c * r.q else complete = false ; missing[#missing + 1] = r.id end
  end
  row.cost = cost
  row.complete = complete
  row.missing = missing
  if rec.out then
    local price, stale = self:Price(rec.out)
    row.stale = stale
    if price then
      row.value = price * row.qty
      row.net = row.value * (1 - AH_CUT)
      row.profit = row.net - cost
      row.margin = cost > 0 and row.profit / cost or nil
    end
    local spd = self:SalesPerDay(rec.out)
    row.spd = spd
    if spd and row.profit then
      local craftsPerDay = spd * (self.db.settings.share or 0.25) / row.qty
      row.gpd = math.max(row.profit, 0) * craftsPerDay
    end
    local _, _, _, ilvl, reqLevel = self:ItemInfo(rec.out)
    row.reqLevel = reqLevel
    row.ilvl = ilvl
  end
  -- scor de sortare: aur/zi daca stim viteza, altfel profitul pe bucata redus
  row.score = row.gpd or ((row.profit or -1e12) * 0.1)
  if not complete then row.score = row.score - 1e12 end
  return row
end

function GF:RecipeRows()
  if cache.recipes then return cache.recipes end
  local rows = {}
  for key, rec in pairs(self.db.recipes) do
    if rec.out then
      local row = self:AnalyzeRecipe(rec)
      row.key = key
      rows[#rows + 1] = row
    end
  end
  table.sort(rows, function(a, b) return a.score > b.score end)
  cache.recipes = rows
  return rows
end

---------------------------------------------------------------------------
-- Colectare (Herbalism / Mining / Skinning / materiale de Enchanting)
---------------------------------------------------------------------------
function GF:GatherRows()
  if cache.gather then return cache.gather end
  local rows, seen = {}, {}
  local share = self.db.settings.share or 0.25
  local function add(id, prof, skill, lvl)
    if seen[id] then return end
    seen[id] = true
    local price = self:Price(id)
    local spd = self:SalesPerDay(id)
    local p = self.db.prices[id]
    rows[#rows + 1] = {
      id = id, prof = prof, skill = skill, lvl = lvl, price = price, spd = spd,
      qty = p and p.cur and p.cur.qty or 0,
      gpd = (price and spd) and price * (1 - AH_CUT) * spd * share or nil,
    }
  end
  for _, g in ipairs(self.GATHER) do add(g.id, g.p, g.s, g.lvl) end
  -- iteme noi recunoscute dupa subtip (ex. zonele noi din Forever)
  for id in pairs(self.db.prices) do
    if not seen[id] then
      local sub = self:ItemSubType(id)
      local prof = sub and self.GATHER_SUBTYPES[sub]
      if prof then add(id, prof, nil, "?") end
    end
  end
  table.sort(rows, function(a, b) return (a.gpd or -1) > (b.gpd or -1) end)
  cache.gather = rows
  return rows
end

---------------------------------------------------------------------------
-- Top profesii
---------------------------------------------------------------------------
function GF:ProfessionRows()
  if cache.profs then return cache.profs end
  local byProf = {}
  local function bucket(name, kind)
    local b = byProf[name]
    if not b then
      b = { prof = name, kind = kind, total = 0, profitable = 0, gpdList = {}, best = nil, marginSum = 0, marginN = 0 }
      byProf[name] = b
    end
    return b
  end
  for _, row in ipairs(self:RecipeRows()) do
    if row.complete and row.profit then
      local b = bucket(row.prof, "Crafting")
      b.total = b.total + 1
      if row.profit > 0 then
        b.profitable = b.profitable + 1
        if row.margin then b.marginSum = b.marginSum + math.min(row.margin, 5) ; b.marginN = b.marginN + 1 end
      end
      if row.gpd and row.gpd > 0 then b.gpdList[#b.gpdList + 1] = { row.gpd, row.name } end
      if not b.best or (row.score > b.bestScore) then b.best = row.name ; b.bestScore = row.score end
    end
  end
  for _, g in ipairs(self:GatherRows()) do
    if g.price then
      local b = bucket(g.prof, "Colectare")
      b.total = b.total + 1
      b.profitable = b.profitable + 1
      if g.gpd and g.gpd > 0 then b.gpdList[#b.gpdList + 1] = { g.gpd, select(2, self:ItemName(g.id)) } end
      if not b.best or (g.gpd or 0) > (b.bestScore or 0) then b.best = select(2, self:ItemName(g.id)) ; b.bestScore = g.gpd or 0 end
    end
  end
  local rows = {}
  for _, b in pairs(byProf) do
    table.sort(b.gpdList, function(x, y) return x[1] > y[1] end)
    local top = 0
    for i = 1, math.min(5, #b.gpdList) do top = top + b.gpdList[i][1] end
    b.top5 = top
    b.avgMargin = b.marginN > 0 and b.marginSum / b.marginN or nil
    rows[#rows + 1] = b
  end
  table.sort(rows, function(a, b) return a.top5 > b.top5 end)
  cache.profs = rows
  return rows
end

---------------------------------------------------------------------------
-- Pe ce nivel faci cel mai mult aur
---------------------------------------------------------------------------
local function bracketOf(level)
  for _, b in ipairs(GF.LEVEL_BRACKETS) do
    if level >= b.min and level <= b.max then return b.name end
  end
  return "?"
end

local function bracketFromRange(lvl)
  local a = tonumber((lvl or ""):match("^(%d+)"))
  local b = tonumber((lvl or ""):match("(%d+)$"))
  if not a then return "?" end
  return bracketOf(math.floor(((a + (b or a)) / 2)))
end

function GF:LevelRows()
  if cache.levels then return cache.levels end
  local map = {}
  local function add(prof, bracket, gpd, name)
    if not gpd or gpd <= 0 then return end
    local k = prof .. "|" .. bracket
    local e = map[k]
    if not e then e = { prof = prof, bracket = bracket, gpd = 0, best = name, bestG = 0, n = 0 } ; map[k] = e end
    e.gpd = e.gpd + gpd
    e.n = e.n + 1
    if gpd > e.bestG then e.best, e.bestG = name, gpd end
  end
  for _, row in ipairs(self:RecipeRows()) do
    if row.complete and row.gpd then
      add(row.prof, row.reqLevel and bracketOf(row.reqLevel) or "?", row.gpd, row.name)
    end
  end
  for _, g in ipairs(self:GatherRows()) do
    add(g.prof, bracketFromRange(g.lvl), g.gpd, select(2, self:ItemName(g.id)))
  end
  local rows = {}
  for _, e in pairs(map) do rows[#rows + 1] = e end
  table.sort(rows, function(a, b) return a.gpd > b.gpd end)
  cache.levels = rows
  return rows
end

---------------------------------------------------------------------------
-- Piata (toate itemele)
---------------------------------------------------------------------------
function GF:MarketRows(filter)
  filter = filter and filter:lower() or ""
  local rows = {}
  for id, p in pairs(self.db.prices) do
    local _, plain = self:ItemName(id)
    if filter == "" or plain:lower():find(filter, 1, true) then
      local price = self:Price(id)
      local spd = self:SalesPerDay(id)
      rows[#rows + 1] = {
        id = id, name = plain, min = p.cur and p.cur.qty > 0 and p.cur.min or nil, price = price,
        avg = self:AvgPrice(id), qty = p.cur and p.cur.qty or 0, auc = p.cur and p.cur.auc or 0,
        spd = spd, trend = self:Trend(id), turnover = (price and spd) and price * spd or nil,
      }
    end
  end
  table.sort(rows, function(a, b) return (a.turnover or -1) > (b.turnover or -1) end)
  return rows
end

---------------------------------------------------------------------------
-- Export (text pe care il poti lipi intr-o conversatie / Excel)
---------------------------------------------------------------------------
local function g(c) return c and string.format("%.2f", c / 10000) or "" end
local function f(x, d) return x and string.format("%." .. (d or 1) .. "f", x) or "" end

function GF:BuildExport(kind)
  local out = {}
  local function line(s) out[#out + 1] = s end
  line("# GoldForge v" .. self.version .. " export | " .. date("%Y-%m-%d %H:%M") .. " | realm " .. (GetRealmName and GetRealmName() or "?")
    .. " | scanari " .. (self.db.scanCount or 0) .. " | cota piata " .. f((self.db.settings.share or 0.25) * 100, 0) .. "%")
  line("# preturi in gold; vanz/zi = bucati vandute pe zi pe tot AH-ul (estimare)")
  if kind == "profs" or kind == "all" then
    line("")
    line("[PROFESII] profesie;tip;retete_analizate;profitabile;top5_gold_zi;marja_medie_%;cea_mai_buna")
    for _, r in ipairs(self:ProfessionRows()) do
      line(table.concat({ r.prof, r.kind, r.total, r.profitable, g(r.top5), f(r.avgMargin and r.avgMargin * 100, 0), r.best or "" }, ";"))
    end
    line("")
    line("[CARACTERE] caracter;nivel;profesii")
    for name, c in pairs(self.db.chars) do
      local ps = {}
      for p, v in pairs(c.profs or {}) do ps[#ps + 1] = p .. " " .. (v.rank or 0) .. "/" .. (v.max or 0) end
      line(table.concat({ name, c.level or "", table.concat(ps, ", ") }, ";"))
    end
  end
  if kind == "recipes" or kind == "all" then
    line("")
    line("[RETETE] reteta;profesie;invatata;cost;pret_vanzare;profit;marja_%;vanz_zi;gold_zi;nivel_item;materiale")
    for _, r in ipairs(self:RecipeRows()) do
      local mats = {}
      for _, m in ipairs(r.rec.r or {}) do
        local _, n = self:ItemName(m.id)
        local c = self:Cost(m.id)
        mats[#mats + 1] = m.q .. "x " .. n .. "@" .. g(c)
      end
      line(table.concat({ r.name or "?", r.prof or "?", r.learned and "da" or "nu", r.complete and g(r.cost) or "?",
        g(r.value), g(r.profit), f(r.margin and r.margin * 100, 0), f(r.spd), g(r.gpd), r.reqLevel or "", table.concat(mats, ", ") }, ";"))
    end
  end
  if kind == "gather" or kind == "all" then
    line("")
    line("[COLECTARE] item;profesie;skill;nivel_zona;pret;vanz_zi;gold_zi;pe_ah")
    for _, r in ipairs(self:GatherRows()) do
      if r.price then
      local _, n = self:ItemName(r.id)
      line(table.concat({ n, r.prof, r.skill or "?", r.lvl or "?", g(r.price), f(r.spd), g(r.gpd), r.qty or 0 }, ";"))
      end
    end
  end
  if kind == "market" or kind == "all" then
    line("")
    line("[PIATA top 300 dupa rulaj] item;id;min;pret_piata;medie_7z;cantitate;licitatii;vanz_zi;trend_%")
    for i, r in ipairs(self:MarketRows()) do
      if i > 300 then break end
      line(table.concat({ r.name, r.id, g(r.min), g(r.price), g(r.avg), r.qty, r.auc, f(r.spd), f(r.trend and r.trend * 100, 0) }, ";"))
    end
  end
  return table.concat(out, "\n")
end
