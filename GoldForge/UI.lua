-- GoldForge: interfata (fereastra cu tab-uri, buton la AH, buton la minimap, tooltip)
local _, GF = ...

local ROWS = 18
local ROW_H = 19
local W, H = 860, 530

local function money(c) return GF:Money(c) end
local function num(x, d)
  if x == nil then return "|cff808080-|r" end
  return string.format("%." .. (d or 1) .. "f", x)
end
local function pct(x)
  if x == nil then return "|cff808080-|r" end
  local s = string.format("%+.0f%%", x * 100)
  if x > 0 then return "|cff00ff00" .. s .. "|r" end
  if x < 0 then return "|cffff4040" .. s .. "|r" end
  return s
end
local function profitText(c)
  if c == nil then return "|cff808080-|r" end
  if c < 0 then return "|cffff4040-|r" .. GF:Money(-c) end
  return GF:Money(c)
end

local function createFrame(kind, name, parent, template)
  local ok, f = pcall(CreateFrame, kind, name, parent, template)
  if ok and f then return f end
  return CreateFrame(kind, name, parent)
end

---------------------------------------------------------------------------
-- Componenta "tabel" reutilizabila
---------------------------------------------------------------------------
local function MakeTable(parent, columns, opts)
  local t = { columns = columns, offset = 0, rows = {}, data = {}, sortKey = opts and opts.sortKey, sortDesc = true }
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetPoint("TOPLEFT", 10, -(opts and opts.top or 70))
  holder:SetPoint("BOTTOMRIGHT", -12, opts and opts.bottom or 36)
  t.frame = holder

  -- antet
  local x = 0
  for i, col in ipairs(columns) do
    local b = CreateFrame("Button", nil, holder)
    b:SetSize(col.w, 18)
    b:SetPoint("TOPLEFT", x, 0)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetAllPoints()
    fs:SetJustifyH(col.align or "LEFT")
    fs:SetText(col.title)
    b.text = fs
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    if col.sort then
      b:SetScript("OnClick", function()
        if t.sortKey == col.sort then t.sortDesc = not t.sortDesc else t.sortKey = col.sort ; t.sortDesc = col.desc ~= false end
        t:Refresh()
      end)
    end
    if col.tip then
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(col.title)
        GameTooltip:AddLine(col.tip, 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    x = x + col.w
  end

  -- randuri
  for r = 1, ROWS do
    local row = CreateFrame("Button", nil, holder)
    row:SetSize(x, ROW_H)
    row:SetPoint("TOPLEFT", 0, -20 - (r - 1) * ROW_H)
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, (r % 2 == 0) and 0.04 or 0)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.cells = {}
    local cx = 0
    for i, col in ipairs(columns) do
      local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("LEFT", cx + 2, 0)
      fs:SetWidth(col.w - 4)
      fs:SetHeight(ROW_H)
      fs:SetJustifyH(col.align or "LEFT")
      fs:SetWordWrap(false)
      row.cells[i] = fs
      cx = cx + col.w
    end
    row:SetScript("OnEnter", function(self)
      if self.item and opts and opts.tooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        opts.tooltip(GameTooltip, self.item)
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self)
      if self.item and opts and opts.onClick then opts.onClick(self.item) end
    end)
    t.rows[r] = row
  end

  -- navigare
  local info = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  info:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -60, -18)
  t.info = info
  local up = createFrame("Button", nil, holder, "UIPanelButtonTemplate")
  up:SetSize(24, 18) ; up:SetText("<") ; up:SetPoint("BOTTOMRIGHT", -30, -20)
  up:SetScript("OnClick", function() t:Scroll(-ROWS) end)
  local down = createFrame("Button", nil, holder, "UIPanelButtonTemplate")
  down:SetSize(24, 18) ; down:SetText(">") ; down:SetPoint("BOTTOMRIGHT", 0, -20)
  down:SetScript("OnClick", function() t:Scroll(ROWS) end)
  holder:EnableMouseWheel(true)
  holder:SetScript("OnMouseWheel", function(_, delta) t:Scroll(-delta * 3) end)

  function t:Scroll(n)
    local maxOff = math.max(0, #self.data - ROWS)
    self.offset = math.min(maxOff, math.max(0, self.offset + n))
    self:Render()
  end

  function t:SetData(data)
    self.data = data or {}
    self:Refresh(true)
  end

  function t:Refresh(keepOffset)
    if self.sortKey then
      local k, desc = self.sortKey, self.sortDesc
      table.sort(self.data, function(a, b)
        local va, vb = a[k], b[k]
        if va == nil and vb == nil then return false end
        if va == nil then return false end
        if vb == nil then return true end
        if type(va) ~= type(vb) then va, vb = tostring(va), tostring(vb) end
        if desc then return va > vb else return va < vb end
      end)
    end
    if not keepOffset then self.offset = 0 end
    self:Scroll(0)
  end

  function t:Render()
    for r = 1, ROWS do
      local row = self.rows[r]
      local item = self.data[self.offset + r]
      row.item = item
      if item then
        for i, col in ipairs(self.columns) do
          local ok, v = pcall(col.fmt, item, self.offset + r)
          row.cells[i]:SetText(ok and (v ~= nil and tostring(v) or "") or "|cffff0000err|r")
        end
        row:Show()
      else
        row:Hide()
      end
    end
    local n = #self.data
    if n == 0 then
      self.info:SetText(opts and opts.empty or "Nu există date încă.")
    else
      self.info:SetText(string.format("%d-%d din %d", self.offset + 1, math.min(self.offset + ROWS, n), n))
    end
  end

  return t
end

---------------------------------------------------------------------------
-- Tooltip-uri pentru randuri
---------------------------------------------------------------------------
local function itemLink(id)
  local _, link = GF:ItemInfo(id)
  return link
end

local function recipeTooltip(tt, row)
  local link = row.out and itemLink(row.out)
  if link then tt:SetHyperlink(link) else tt:AddLine(row.name or "?") end
  tt:AddLine(" ")
  tt:AddLine("|cffffd100GoldForge - " .. (row.prof or "") .. "|r")
  if not row.learned then tt:AddLine("|cffff8000Rețetă neînvățată încă|r") end
  tt:AddLine("Materiale:")
  for _, m in ipairs(row.rec.r or {}) do
    local c, src = GF:Cost(m.id)
    local name = GF:ItemName(m.id)
    tt:AddDoubleLine("  " .. m.q .. "x " .. name, c and (GF:Money(c * m.q) .. " |cff808080(" .. src .. ")|r") or "|cffff4040fără preț|r")
  end
  tt:AddDoubleLine("Cost total", row.complete and GF:Money(row.cost) or "|cffff4040incomplet|r")
  tt:AddDoubleLine("Vânzare (x" .. (row.qty or 1) .. ")", GF:Money(row.value) .. (row.stale and " |cffff8000(preț vechi)|r" or ""))
  tt:AddDoubleLine("După comision AH 5%", GF:Money(row.net))
  tt:AddDoubleLine("Profit / craft", profitText(row.profit))
  tt:AddDoubleLine("Viteză vânzare", GF:Liquidity(row.spd) .. " (" .. num(row.spd) .. "/zi)")
  if row.gpd then tt:AddDoubleLine("Aur/zi estimat (cota ta " .. math.floor((GF.db.settings.share or 0.25) * 100) .. "%)", GF:Money(row.gpd)) end
  if not row.complete then
    tt:AddLine("Lipsesc prețuri pentru unele materiale - scanează AH sau vizitează vendorul care le vinde.", 1, 0.5, 0, true)
  end
end

local function itemTooltip(tt, row)
  local link = itemLink(row.id)
  if link then tt:SetHyperlink(link) else tt:AddLine(row.name or ("item:" .. row.id)) end
end

---------------------------------------------------------------------------
-- Fereastra principala
---------------------------------------------------------------------------
local main, tabs, panels, current = nil, {}, {}, nil

local function makePanel()
  local p = CreateFrame("Frame", nil, main)
  p:SetPoint("TOPLEFT", 0, -58)
  p:SetPoint("BOTTOMRIGHT", 0, 0)
  p:Hide()
  return p
end

local function label(parent, text, template, ...)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  fs:SetPoint(...)
  fs:SetJustifyH("LEFT")
  fs:SetText(text)
  return fs
end

local function button(parent, text, w, onClick, ...)
  local b = createFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  b:SetText(text)
  b:SetPoint(...)
  b:SetScript("OnClick", onClick)
  return b
end

local function checkbox(parent, text, onClick, ...)
  local c = createFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(24, 24)
  c:SetPoint(...)
  local fs = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
  fs:SetText(text)
  c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
  return c
end

---------------------------------------------------------------------------
-- Tab 1: Retete
---------------------------------------------------------------------------
local recipeFilter = { prof = nil, learned = false, profitable = false }

local function buildRecipes()
  local p = makePanel()
  label(p, "Cele mai profitabile rețete (din toate caracterele tale). Treci cu mouse-ul peste un rând pentru detalii.", "GameFontHighlightSmall", "TOPLEFT", 14, -8)
  local profBtn
  profBtn = button(p, "Profesie: Toate", 170, function()
    local list = { false }
    local seen = {}
    for _, r in pairs(GF.db.recipes) do if r.p and not seen[r.p] then seen[r.p] = true ; list[#list + 1] = r.p end end
    table.sort(list, function(a, b) return tostring(a) < tostring(b) end)
    local idx = 1
    for i, v in ipairs(list) do if v == (recipeFilter.prof or false) then idx = i end end
    local nxt = list[(idx % #list) + 1]
    recipeFilter.prof = nxt or nil
    profBtn:SetText("Profesie: " .. (recipeFilter.prof or "Toate"))
    p:Update()
  end, "TOPLEFT", 12, -26)
  checkbox(p, "Doar rețete învățate", function(v) recipeFilter.learned = v ; p:Update() end, "LEFT", profBtn, "RIGHT", 12, 0)
  checkbox(p, "Doar profitabile", function(v) recipeFilter.profitable = v ; p:Update() end, "LEFT", profBtn, "RIGHT", 170, 0)

  local tbl = MakeTable(p, {
    { title = "Rețetă", w = 210, fmt = function(r)
        local s = r.out and GF:ItemName(r.out) or r.name
        if not r.learned then s = s .. " |cffff8000*|r" end
        return s
      end, sort = "name", desc = false },
    { title = "Profesie", w = 95, fmt = function(r) return r.prof end, sort = "prof", desc = false },
    { title = "Cost", w = 80, align = "RIGHT", fmt = function(r) return r.complete and money(r.cost) or "|cffff4040?|r" end, sort = "cost",
      tip = "Costul materialelor: minimul dintre prețul de la vendor și prețul pieței de pe AH." },
    { title = "Vânzare", w = 80, align = "RIGHT", fmt = function(r) return money(r.value) end, sort = "value" },
    { title = "Profit", w = 80, align = "RIGHT", fmt = function(r) return profitText(r.profit) end, sort = "profit",
      tip = "Profit pe craft după comisionul AH de 5%." },
    { title = "Marjă", w = 55, align = "RIGHT", fmt = function(r) return pct(r.margin) end, sort = "margin" },
    { title = "Vânz/zi", w = 60, align = "RIGHT", fmt = function(r) return num(r.spd) end, sort = "spd",
      tip = "Câte bucăți se vând pe zi pe tot AH-ul (estimare din diferențele dintre scanări). Apare după 2+ scanări." },
    { title = "Aur/zi", w = 85, align = "RIGHT", fmt = function(r) return money(r.gpd) end, sort = "gpd",
      tip = "Profit/zi realist = profit × vânzări/zi × cota ta din piață (setabilă în tab-ul Setări)." },
    { title = "Niv.", w = 40, align = "RIGHT", fmt = function(r) return r.reqLevel or "" end, sort = "reqLevel",
      tip = "Nivelul necesar pentru a folosi itemul craftat." },
  }, { top = 54, tooltip = recipeTooltip, empty = "Deschide fereastra profesiei (ex. Alchemy) pe fiecare caracter ca să salvez rețetele." })

  function p:Update()
    local rows = {}
    for _, r in ipairs(GF:RecipeRows()) do
      if (not recipeFilter.prof or r.prof == recipeFilter.prof)
        and (not recipeFilter.learned or r.learned)
        and (not recipeFilter.profitable or (r.profit and r.profit > 0 and r.complete)) then
        rows[#rows + 1] = r
      end
    end
    tbl:SetData(rows)
  end
  return p
end

---------------------------------------------------------------------------
-- Tab 2: Top profesii
---------------------------------------------------------------------------
local function buildProfs()
  local p = makePanel()
  label(p, "Top profesii după potențialul de aur pe zi (suma celor mai bune 5 rețete / materiale).", "GameFontHighlightSmall", "TOPLEFT", 14, -8)
  label(p, "|cff808080Crafting = profit după costul materialelor. Colectare = valoarea materialelor (costul e timpul tău de farm).|r", "GameFontHighlightSmall", "TOPLEFT", 14, -24)
  local tbl = MakeTable(p, {
    { title = "#", w = 28, fmt = function(_, i) return i end },
    { title = "Profesie", w = 140, fmt = function(r) return "|cffffd100" .. r.prof .. "|r" end, sort = "prof", desc = false },
    { title = "Tip", w = 80, fmt = function(r) return r.kind end, sort = "kind", desc = false },
    { title = "Analizate", w = 70, align = "RIGHT", fmt = function(r) return r.total end, sort = "total" },
    { title = "Profitabile", w = 75, align = "RIGHT", fmt = function(r) return r.profitable end, sort = "profitable" },
    { title = "Top 5 aur/zi", w = 100, align = "RIGHT", fmt = function(r) return money(r.top5) end, sort = "top5" },
    { title = "Marjă medie", w = 85, align = "RIGHT", fmt = function(r) return pct(r.avgMargin) end, sort = "avgMargin" },
    { title = "Cel mai bun item", w = 250, fmt = function(r) return r.best or "" end },
  }, { top = 44, sortKey = "top5", empty = "Ai nevoie de cel puțin un scan la AH și de rețete salvate (deschide ferestrele de profesie)." })
  function p:Update() tbl:SetData(GF:ProfessionRows()) end
  return p
end

---------------------------------------------------------------------------
-- Tab 3: Nivel
---------------------------------------------------------------------------
local function buildLevels()
  local p = makePanel()
  label(p, "La ce nivel faci cel mai mult aur, pe profesie (crafting: nivelul itemului; colectare: nivelul zonelor).", "GameFontHighlightSmall", "TOPLEFT", 14, -8)
  label(p, "|cff808080Skill necesar la antrenor: Apprentice 1-75 (niv. 5), Journeyman 75-150 (niv. 10), Expert 150-225 (niv. 20), Artisan 225-300 (niv. 35).|r", "GameFontHighlightSmall", "TOPLEFT", 14, -24)
  local tbl = MakeTable(p, {
    { title = "#", w = 28, fmt = function(_, i) return i end },
    { title = "Profesie", w = 150, fmt = function(r) return "|cffffd100" .. r.prof .. "|r" end, sort = "prof", desc = false },
    { title = "Nivel", w = 70, fmt = function(r) return r.bracket end, sort = "bracket", desc = false },
    { title = "Aur/zi", w = 100, align = "RIGHT", fmt = function(r) return money(r.gpd) end, sort = "gpd" },
    { title = "Iteme", w = 55, align = "RIGHT", fmt = function(r) return r.n end, sort = "n" },
    { title = "Cel mai bun item", w = 300, fmt = function(r) return r.best end },
  }, { top = 44, sortKey = "gpd", empty = "Apare după cel puțin 2 scanări (ca să știu viteza de vânzare)." })
  function p:Update() tbl:SetData(GF:LevelRows()) end
  return p
end

---------------------------------------------------------------------------
-- Tab 4: Colectare
---------------------------------------------------------------------------
local function buildGather()
  local p = makePanel()
  label(p, "Herbalism / Mining / Skinning / materiale de Enchanting: cât valorează și cât de repede se vând.", "GameFontHighlightSmall", "TOPLEFT", 14, -8)
  local tbl = MakeTable(p, {
    { title = "Item", w = 190, fmt = function(r) return GF:ItemName(r.id) end },
    { title = "Profesie", w = 110, fmt = function(r) return r.prof end, sort = "prof", desc = false },
    { title = "Skill", w = 45, align = "RIGHT", fmt = function(r) return r.skill or "?" end, sort = "skill" },
    { title = "Niv. zonă", w = 65, align = "RIGHT", fmt = function(r) return r.lvl or "?" end },
    { title = "Preț", w = 85, align = "RIGHT", fmt = function(r) return money(r.price) end, sort = "price" },
    { title = "Pe AH", w = 55, align = "RIGHT", fmt = function(r) return r.qty end, sort = "qty" },
    { title = "Vânz/zi", w = 60, align = "RIGHT", fmt = function(r) return num(r.spd) end, sort = "spd" },
    { title = "Viteză", w = 85, fmt = function(r) return GF:Liquidity(r.spd) end },
    { title = "Aur/zi", w = 90, align = "RIGHT", fmt = function(r) return money(r.gpd) end, sort = "gpd" },
  }, { top = 28, sortKey = "gpd", tooltip = itemTooltip })
  function p:Update() tbl:SetData(GF:GatherRows()) end
  return p
end

---------------------------------------------------------------------------
-- Tab 5: Piata
---------------------------------------------------------------------------
local function buildMarket()
  local p = makePanel()
  label(p, "Caută:", "GameFontNormal", "TOPLEFT", 14, -12)
  local box = createFrame("EditBox", nil, p, "InputBoxTemplate")
  box:SetSize(220, 20)
  box:SetPoint("TOPLEFT", 64, -8)
  box:SetAutoFocus(false)
  label(p, "|cff808080Sortat implicit după rulaj (preț × vânzări/zi) = ce se vinde mult și scump.|r", "GameFontHighlightSmall", "LEFT", box, "RIGHT", 14, 0)
  local tbl = MakeTable(p, {
    { title = "Item", w = 210, fmt = function(r) return GF:ItemName(r.id) end, sort = "name", desc = false },
    { title = "Min", w = 80, align = "RIGHT", fmt = function(r) return money(r.min) end, sort = "min" },
    { title = "Piață", w = 80, align = "RIGHT", fmt = function(r) return money(r.price) end, sort = "price",
      tip = "Media celor mai ieftine 25% bucăți de pe AH." },
    { title = "Medie 7z", w = 80, align = "RIGHT", fmt = function(r) return money(r.avg) end, sort = "avg" },
    { title = "Trend", w = 50, align = "RIGHT", fmt = function(r) return pct(r.trend) end, sort = "trend",
      tip = "Prețul de acum față de media pe 7 zile. Negativ = e ieftin acum (bun de cumpărat)." },
    { title = "Cant.", w = 50, align = "RIGHT", fmt = function(r) return r.qty end, sort = "qty" },
    { title = "Licit.", w = 45, align = "RIGHT", fmt = function(r) return r.auc end, sort = "auc" },
    { title = "Vânz/zi", w = 55, align = "RIGHT", fmt = function(r) return num(r.spd) end, sort = "spd" },
    { title = "Viteză", w = 85, fmt = function(r) return GF:Liquidity(r.spd) end },
    { title = "Rulaj/zi", w = 85, align = "RIGHT", fmt = function(r) return money(r.turnover) end, sort = "turnover" },
  }, { top = 36, sortKey = "turnover", tooltip = itemTooltip, empty = "Scanează Casa de Licitații (butonul GoldForge de pe fereastra AH)." })
  local timer
  box:SetScript("OnTextChanged", function()
    if timer then timer:Cancel() end
    timer = C_Timer.NewTimer(0.3, function() p:Update() end)
  end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  function p:Update() tbl:SetData(GF:MarketRows(box:GetText())) end
  return p
end

---------------------------------------------------------------------------
-- Tab 6: Export
---------------------------------------------------------------------------
local function buildExport()
  local p = makePanel()
  label(p, "Generează textul, apoi Ctrl+A, Ctrl+C și lipește-l în conversația cu asistentul (sau în Excel, separator ';').", "GameFontHighlightSmall", "TOPLEFT", 14, -8)
  local sf = createFrame("ScrollFrame", "GoldForgeExportScroll", p, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 14, -60)
  sf:SetPoint("BOTTOMRIGHT", -34, 14)
  local bg = p:CreateTexture(nil, "BACKGROUND")
  bg:SetPoint("TOPLEFT", sf, -4, 4)
  bg:SetPoint("BOTTOMRIGHT", sf, 4, -4)
  bg:SetColorTexture(0, 0, 0, 0.5)
  local eb = CreateFrame("EditBox", nil, sf)
  eb:SetMultiLine(true)
  eb:SetAutoFocus(false)
  eb:SetFontObject(ChatFontNormal)
  eb:SetWidth(W - 60)
  eb:SetMaxLetters(0)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  sf:SetScrollChild(eb)
  local function gen(kind)
    eb:SetText(GF:BuildExport(kind))
    eb:SetFocus()
    eb:HighlightText()
  end
  local b1 = button(p, "Tot (recomandat)", 140, function() gen("all") end, "TOPLEFT", 12, -26)
  local b2 = button(p, "Profesii", 90, function() gen("profs") end, "LEFT", b1, "RIGHT", 6, 0)
  local b3 = button(p, "Rețete", 90, function() gen("recipes") end, "LEFT", b2, "RIGHT", 6, 0)
  local b4 = button(p, "Colectare", 90, function() gen("gather") end, "LEFT", b3, "RIGHT", 6, 0)
  button(p, "Piață (top 300)", 120, function() gen("market") end, "LEFT", b4, "RIGHT", 6, 0)
  function p:Update() end
  return p
end

---------------------------------------------------------------------------
-- Tab 7: Setari / Ajutor
---------------------------------------------------------------------------
local function buildSettings()
  local p = makePanel()
  local status = label(p, "", "GameFontHighlight", "TOPLEFT", 16, -10)
  status:SetWidth(W - 40)
  status:SetJustifyV("TOP")

  label(p, "Cota ta din piață:", "GameFontNormal", "TOPLEFT", 16, -110)
  local shareText = label(p, "", "GameFontHighlight", "TOPLEFT", 160, -110)
  local function updShare() shareText:SetText(math.floor((GF.db.settings.share or 0.25) * 100 + 0.5) .. "%") end
  button(p, "-", 26, function()
    GF.db.settings.share = math.max(0.05, (GF.db.settings.share or 0.25) - 0.05) ; updShare() ; GF:InvalidateAnalysis()
  end, "TOPLEFT", 200, -106)
  button(p, "+", 26, function()
    GF.db.settings.share = math.min(1, (GF.db.settings.share or 0.25) + 0.05) ; updShare() ; GF:InvalidateAnalysis()
  end, "TOPLEFT", 228, -106)
  label(p, "|cff808080Cât din vânzările zilnice ale unui item crezi că poți lua tu (concurența ia restul). 25% e o estimare prudentă.|r",
    "GameFontHighlightSmall", "TOPLEFT", 264, -112)

  local tip = checkbox(p, "Arată prețurile GoldForge în tooltip-ul itemelor", function(v) GF.db.settings.tooltip = v end, "TOPLEFT", 12, -136)
  local mm = checkbox(p, "Ascunde butonul de lângă minimap", function(v) GF.db.settings.hideMinimap = v ; GF:UpdateMinimap() end, "TOPLEFT", 12, -160)

  local help = label(p, table.concat({
    "|cffffd100Cum se folosește:|r",
    "1. Pe fiecare caracter, deschide fereastra fiecărei profesii (o dată) - rețetele se salvează automat.",
    "2. La Casa de Licitații apasă butonul |cff00ff00GoldForge: Scan|r (sau /gf scan). Un scan complet e permis la 15 minute.",
    "3. Scanează de mai multe ori pe zi (ex. la fiecare 30-60 min cât joci). Din diferențele dintre scanări calculez câte se vând pe zi.",
    "4. Vizitează vendorii de materiale (Trade Supplies) - le salvez prețul, ca să știu ce materiale nu trebuie cumpărate de pe AH.",
    "5. După 1-2 zile de scanări, tab-urile Top profesii / Nivel devin de încredere. Exportă și discută rezultatul cu asistentul.",
    " ",
    "|cff808080Viteza de vânzare e o estimare: o licitație dispărută înainte să-i expire timpul e considerată vândută (anulările pot umfla puțin cifra).|r",
    "|cff808080Comenzi: /gf (fereastra), /gf scan, /gf status, /gf minimap, /gf reset.|r",
  }, "\n"), "GameFontHighlightSmall", "TOPLEFT", 16, -196)
  help:SetWidth(W - 40)
  help:SetSpacing(3)

  function p:Update()
    local n, r, chars = 0, 0, {}
    for _ in pairs(GF.db.prices) do n = n + 1 end
    for _ in pairs(GF.db.recipes) do r = r + 1 end
    for name, c in pairs(GF.db.chars) do
      local ps = {}
      for prof, v in pairs(c.profs or {}) do ps[#ps + 1] = prof .. " " .. (v.rank or 0) end
      chars[#chars + 1] = name .. (#ps > 0 and (" (" .. table.concat(ps, ", ") .. ")") or "")
    end
    status:SetText(string.format(
      "|cffffd100Stare|r\nUltimul scan: %s   |   Scanări totale: %d   |   Iteme cu preț: %d   |   Rețete salvate: %d\nCaractere: %s",
      GF.db.lastScan and date("%d.%m %H:%M", GF.db.lastScan) or "niciodată", GF.db.scanCount or 0, n, r,
      #chars > 0 and table.concat(chars, "; ") or "-"))
    updShare()
    tip:SetChecked(GF.db.settings.tooltip)
    mm:SetChecked(GF.db.settings.hideMinimap)
  end
  return p
end

---------------------------------------------------------------------------
function GF:CreateUI()
  if main then return end
  main = createFrame("Frame", "GoldForgeFrame", UIParent, "BasicFrameTemplateWithInset")
  main:SetSize(W, H)
  main:SetPoint("CENTER")
  main:SetFrameStrata("HIGH")
  main:SetMovable(true)
  main:EnableMouse(true)
  main:SetClampedToScreen(true)
  main:RegisterForDrag("LeftButton")
  main:SetScript("OnDragStart", main.StartMoving)
  main:SetScript("OnDragStop", main.StopMovingOrSizing)
  main:Hide()
  table.insert(UISpecialFrames, "GoldForgeFrame")
  if not main.TitleBg and main.SetBackdrop then
    main:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 } })
  end
  local title = main:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
  title:SetText("|cffffd100GoldForge|r - analiza pieței și a profesiilor")

  local scanBtn = button(main, "Scan AH", 110, function() GF:StartScan() end, "TOPRIGHT", -12, -30)
  main.scanBtn = scanBtn

  local defs = {
    { "Rețete", buildRecipes }, { "Top profesii", buildProfs }, { "Nivel", buildLevels },
    { "Colectare", buildGather }, { "Piață", buildMarket }, { "Export", buildExport }, { "Setări / Ajutor", buildSettings },
  }
  local prev
  for i, d in ipairs(defs) do
    panels[i] = d[2]()
    local b = button(main, d[1], (i == 7) and 110 or 92, function() GF:ShowTab(i) end, "TOPLEFT", 10, -30)
    if prev then b:ClearAllPoints() ; b:SetPoint("LEFT", prev, "RIGHT", 2, 0) end
    tabs[i] = b
    prev = b
  end
  GF:ShowTab(2)
end

function GF:ShowTab(i)
  current = i
  for k, p in ipairs(panels) do
    if k == i then p:Show() ; p:Update() else p:Hide() end
    if tabs[k].LockHighlight then
      if k == i then tabs[k]:LockHighlight() else tabs[k]:UnlockHighlight() end
    end
  end
end

function GF:ToggleUI()
  self:CreateUI()
  if main:IsShown() then main:Hide() else main:Show() ; self:ShowTab(current or 2) end
end

function GF:RefreshUI()
  if main and main:IsShown() and current and panels[current] then panels[current]:Update() end
end

---------------------------------------------------------------------------
-- Stare scan (pe butoane)
---------------------------------------------------------------------------
function GF:ScanButtonText()
  local s = self.scan
  if s.state == "waiting" then return "Se scanează..." end
  if s.state == "processing" then return string.format("Procesez %d%%", math.floor((s.progress or 0) * 100)) end
  local cd = self:ScanCooldown()
  if cd > 0 then return string.format("Scan în %d:%02d", math.floor(cd / 60), cd % 60) end
  return nil
end

function GF:OnScanStatus()
  local txt = self:ScanButtonText()
  if main and main.scanBtn then main.scanBtn:SetText(txt or "Scan AH") end
  if self.ahButton then self.ahButton:SetText(txt or "GoldForge: Scan") end
end

C_Timer.NewTicker(1, function()
  if GF.db and (GF.ahButton and GF.ahButton:IsVisible() or (main and main:IsShown())) then GF:OnScanStatus() end
end)

---------------------------------------------------------------------------
-- Butonul de pe fereastra Casei de Licitatii
---------------------------------------------------------------------------
function GF:CreateAHButton()
  local parent = AuctionHouseFrame or AuctionFrame
  if not parent then
    C_Timer.After(0.5, function() if AuctionHouseFrame or AuctionFrame then GF:CreateAHButton() end end)
    return
  end
  if self.ahButton then self.ahButton:Show() ; self:OnScanStatus() ; return end
  local b = createFrame("Button", "GoldForgeAHButton", parent, "UIPanelButtonTemplate")
  b:SetSize(150, 22)
  b:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -30, 0)
  b:SetFrameStrata("HIGH")
  b:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then GF:ToggleUI() else GF:StartScan() end
  end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("GoldForge")
    GameTooltip:AddLine("Click stânga: scanează toată Casa de Licitații", 1, 1, 1)
    GameTooltip:AddLine("Click dreapta: deschide fereastra de analiză", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  self.ahButton = b
  self:OnScanStatus()
end

---------------------------------------------------------------------------
-- Buton minimap
---------------------------------------------------------------------------
local mmButton
local function mmPosition()
  local a = math.rad(GF.db.settings.minimapAngle or 200)
  mmButton:ClearAllPoints()
  mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
end

function GF:UpdateMinimap()
  if not Minimap then return end
  if not mmButton then
    mmButton = CreateFrame("Button", "GoldForgeMinimapButton", Minimap)
    mmButton:SetSize(31, 31)
    mmButton:SetFrameStrata("MEDIUM")
    mmButton:SetFrameLevel(8)
    local icon = mmButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    local border = mmButton:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    mmButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    mmButton:RegisterForDrag("LeftButton")
    mmButton:SetScript("OnDragStart", function(self)
      self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local s = Minimap:GetEffectiveScale()
        GF.db.settings.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
        mmPosition()
      end)
    end)
    mmButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mmButton:SetScript("OnClick", function() GF:ToggleUI() end)
    mmButton:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine("GoldForge")
      GameTooltip:AddLine("Click: deschide analiza. Trage: mută butonul.", 1, 1, 1)
      GameTooltip:Show()
    end)
    mmButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  mmPosition()
  if self.db.settings.hideMinimap then mmButton:Hide() else mmButton:Show() end
end

---------------------------------------------------------------------------
-- Tooltip pe iteme
---------------------------------------------------------------------------
local outputIndex
local function findRecipeFor(id)
  if not outputIndex then
    outputIndex = {}
    for _, rec in pairs(GF.db.recipes) do if rec.out then outputIndex[rec.out] = rec end end
  end
  return outputIndex[id]
end

local function addTooltipLines(tt, id)
  if not GF.db or not GF.db.settings.tooltip or not id then return end
  local price = GF:Price(id)
  local spd = GF:SalesPerDay(id)
  local vendor = GF.db.vendor[id]
  if not price and not vendor then return end
  tt:AddLine(" ")
  if price then
    local p = GF.db.prices[id]
    tt:AddDoubleLine("|cffffd100GoldForge|r piață", GF:Money(price) .. ((p.cur and p.cur.qty or 0) > 0 and (" |cff808080(" .. p.cur.qty .. " pe AH)|r") or " |cffff8000(vechi)|r"))
    local avg = GF:AvgPrice(id)
    if avg then tt:AddDoubleLine("  medie 7 zile", GF:Money(avg)) end
    tt:AddDoubleLine("  vânzări/zi", GF:Liquidity(spd) .. " " .. num(spd))
  end
  if vendor then tt:AddDoubleLine("  preț vendor", GF:Money(vendor)) end
  local rec = findRecipeFor(id)
  if rec then
    local row = GF:AnalyzeRecipe(rec)
    if row.complete then tt:AddDoubleLine("  profit craft (" .. (rec.p or "") .. ")", profitText(row.profit)) end
  end
  tt:Show()
end

function GF:HookTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
      if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
      local id = data and data.id
      if not id and tt.GetItem then id = GF:ItemIDFromLink(select(2, tt:GetItem())) end
      addTooltipLines(tt, id)
    end)
  else
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
      if tt and tt.HookScript then
        pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self)
          local _, link = self:GetItem()
          addTooltipLines(self, GF:ItemIDFromLink(link))
        end)
      end
    end
  end
end

GF:OnInit(function(self)
  self:UpdateMinimap()
  self:HookTooltips()
end)

local baseInvalidate = GF.InvalidateAnalysis
function GF:InvalidateAnalysis()
  outputIndex = nil
  baseInvalidate(self)
end
