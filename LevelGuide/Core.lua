-- LevelGuide (WotLK 3.3.5): unde faci level, dungeon-uri, AoE pentru Mage, XP/ora si sageata spre locul ales
local ADDON, LG = ...
LevelGuide = LG

local db
local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff40ff40LevelGuide:|r " .. msg) end
local function setSize(f, w, h) f:SetWidth(w) ; f:SetHeight(h) end

---------------------------------------------------------------------------
-- Contor XP
---------------------------------------------------------------------------
local xp = { start = nil, gained = 0, lastXP = nil, lastMax = nil, lastKill = nil }

local function resetXP()
  xp.start = GetTime()
  xp.gained = 0
  xp.lastXP = UnitXP("player")
  xp.lastMax = UnitXPMax("player")
end

local function onXPUpdate()
  local cur, max = UnitXP("player"), UnitXPMax("player")
  if not xp.lastXP then xp.lastXP, xp.lastMax = cur, max ; return end
  local d = cur - xp.lastXP
  if d < 0 then d = (xp.lastMax - xp.lastXP) + cur end -- level up
  xp.gained = xp.gained + d
  xp.lastXP, xp.lastMax = cur, max
end

local function fmtDuration(sec)
  if not sec or sec ~= sec or sec == math.huge then return "-" end
  sec = math.floor(sec)
  if sec >= 3600 then return string.format("%dh %02dm", math.floor(sec / 3600), math.floor(sec % 3600 / 60)) end
  return string.format("%dm", math.max(1, math.floor(sec / 60)))
end

local function xpStats()
  local cur, max = UnitXP("player"), UnitXPMax("player")
  local elapsed = GetTime() - (xp.start or GetTime())
  local perHour = elapsed > 60 and xp.gained / elapsed * 3600 or nil
  local left = max - cur
  local ttl = perHour and perHour > 0 and left / perHour * 3600 or nil
  local kills = xp.lastKill and xp.lastKill > 0 and math.ceil(left / xp.lastKill) or nil
  return cur, max, perHour, ttl, kills, GetXPExhaustion and GetXPExhaustion() or nil
end

---------------------------------------------------------------------------
-- Ce recomandam pentru nivelul curent
---------------------------------------------------------------------------
function LG:Faction()
  local f = UnitFactionGroup("player")
  return (f == "Horde") and "Horde" or "Alliance"
end

function LG:CurrentRoute(level)
  level = level or UnitLevel("player")
  for _, r in ipairs(self.ROUTE[self:Faction()]) do
    if level >= r[1] and level < r[2] then return r end
  end
  local list = self.ROUTE[self:Faction()]
  return list[#list]
end

function LG:NextRoute(level)
  level = level or UnitLevel("player")
  for _, r in ipairs(self.ROUTE[self:Faction()]) do
    if r[1] > level then return r end
  end
end

-- locurile de AoE potrivite nivelului (cel mai apropiat interval primul)
function LG:AoESpots(level)
  level = level or UnitLevel("player")
  local fac = self:Faction()
  local out = {}
  for _, s in ipairs(self.AOE) do
    if s[8] == "both" or s[8] == fac then
      local dist = 0
      if level < s[1] then dist = s[1] - level elseif level > s[2] then dist = level - s[2] end
      if dist <= 3 then out[#out + 1] = { spot = s, dist = dist } end
    end
  end
  table.sort(out, function(a, b) return a.dist < b.dist end)
  return out
end

---------------------------------------------------------------------------
-- Sageata (pozitia pe harta + directia in care te uiti)
---------------------------------------------------------------------------
local arrow
local MAP_ASPECT = 1.5 -- hartile de zona sunt ~1.5x mai late decat inalte

local function playerPos()
  if WorldMapFrame and WorldMapFrame:IsShown() then return nil end
  if SetMapToCurrentZone then SetMapToCurrentZone() end
  local x, y = GetPlayerMapPosition("player")
  if not x or (x == 0 and y == 0) then return nil end
  return x, y
end

local function rotateTexture(tex, angle)
  if tex.SetRotation then
    tex:SetRotation(angle)
    return
  end
  -- fallback: rotire prin coordonatele texturii
  local c, s = math.cos(angle), math.sin(angle)
  local function corner(dx, dy) return 0.5 + dx * c - dy * s, 0.5 + dx * s + dy * c end
  local ulx, uly = corner(-0.5, -0.5)
  local llx, lly = corner(-0.5, 0.5)
  local urx, ury = corner(0.5, -0.5)
  local lrx, lry = corner(0.5, 0.5)
  tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
end

local function createArrow()
  arrow = CreateFrame("Frame", "LevelGuideArrow", UIParent)
  setSize(arrow, 64, 84)
  arrow:SetPoint("TOP", UIParent, "TOP", 0, -120)
  arrow:SetMovable(true)
  arrow:EnableMouse(true)
  arrow:RegisterForDrag("LeftButton")
  arrow:SetScript("OnDragStart", arrow.StartMoving)
  arrow:SetScript("OnDragStop", arrow.StopMovingOrSizing)
  local tex = arrow:CreateTexture(nil, "ARTWORK")
  setSize(tex, 48, 48)
  tex:SetPoint("TOP")
  tex:SetTexture("Interface\\Minimap\\MinimapArrow")
  arrow.tex = tex
  local txt = arrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  txt:SetPoint("TOP", tex, "BOTTOM", 0, -2)
  txt:SetWidth(200)
  arrow.text = txt
  arrow:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then LG:ClearWaypoint() end end)
  arrow:Hide()
end

function LG:SetWaypoint(zone, x, y, label)
  if not arrow then createArrow() end
  db.way = { zone = zone, x = x / 100, y = y / 100, label = label }
  arrow:Show()
  Print(string.format("Săgeată spre %s %.1f, %.1f%s. Click dreapta pe săgeată ca s-o închizi.", zone, x, y, label and (" (" .. label .. ")") or ""))
end

function LG:ClearWaypoint()
  db.way = nil
  if arrow then arrow:Hide() end
end

local function updateArrow()
  local w = db.way
  if not w or not arrow or not arrow:IsShown() then return end
  local zone = GetRealZoneText()
  if zone ~= w.zone then
    arrow.tex:SetAlpha(0.3)
    arrow.text:SetText("Mergi în |cffffd100" .. w.zone .. "|r\n(" .. string.format("%.0f, %.0f", w.x * 100, w.y * 100) .. ")")
    return
  end
  local px, py = playerPos()
  if not px then
    arrow.tex:SetAlpha(0.3)
    arrow.text:SetText("Poziție indisponibilă")
    return
  end
  local dx, dy = (w.x - px) * MAP_ASPECT, w.y - py
  local dist = math.sqrt(dx * dx + dy * dy)
  if dist < 0.012 then
    arrow.tex:SetAlpha(1)
    arrow.tex:SetVertexColor(0.2, 1, 0.2)
    arrow.text:SetText("|cff40ff40Ai ajuns!|r " .. (w.label or ""))
    return
  end
  local bearing = math.atan2(-dx, -dy)       -- unghi fata de nord, in sens trigonometric
  local facing = GetPlayerFacing and GetPlayerFacing() or 0
  rotateTexture(arrow.tex, bearing - facing)
  arrow.tex:SetAlpha(1)
  local r = math.min(1, dist * 8)
  arrow.tex:SetVertexColor(1, 1 - r * 0.6, 0.2)
  arrow.text:SetText((w.label or "") .. "\n|cffaaaaaa" .. string.format("%.0f, %.0f", w.x * 100, w.y * 100) .. "|r")
end

---------------------------------------------------------------------------
-- Fereastra
---------------------------------------------------------------------------
local main, body, spotIndex = nil, nil, 1

local function section(title, text)
  return "|cffffd100" .. title .. "|r\n" .. text .. "\n\n"
end

function LG:BuildText()
  local level = UnitLevel("player")
  local _, race = UnitRace("player")
  local _, class = UnitClass("player")
  local out = {}
  local cur, max, perHour, ttl, kills, rested = xpStats()
  out[#out + 1] = string.format("|cff40ff40Nivel %d|r  -  %d%% XP%s\n", level, max > 0 and math.floor(cur / max * 100) or 0,
    rested and rested > 0 and string.format("  |cff4080ff(rested %d%%)|r", math.floor(rested / max * 100)) or "")
  out[#out + 1] = string.format("XP/oră: |cffffffff%s|r   Până la nivel: |cffffffff%s|r   Kill-uri: |cffffffff%s|r\n\n",
    perHour and string.format("%.0fk", perHour / 1000) or "-", fmtDuration(ttl), kills and tostring(kills) or "-")

  local r = self:CurrentRoute(level)
  if level < 12 and self.START[race] then
    local s = self.START[race]
    out[#out + 1] = section("Unde mergi acum", s.zones .. "\n|cffaaaaaaApoi: " .. s.next .. "|r")
  else
    out[#out + 1] = section("Unde mergi acum (" .. r[1] .. "-" .. r[2] .. ")", r[3] or "-")
  end
  if r[4] then out[#out + 1] = section("Dungeon-uri (Dungeon Finder)", r[4]) end
  if r.tip and r.tip ~= "" then out[#out + 1] = "|cff80c0ffSfat:|r " .. r.tip .. "\n\n" end
  local nxt = self:NextRoute(level)
  if nxt then out[#out + 1] = "|cffaaaaaaUrmează la " .. nxt[1] .. ": " .. (nxt[3] or "") .. "|r\n\n" end

  if class == "MAGE" then
    local spots = self:AoESpots(level)
    if #spots > 0 then
      if spotIndex > #spots then spotIndex = 1 end
      local s = spots[spotIndex].spot
      local coords = s[5] and string.format(" (%d, %d)", s[5], s[6]) or ""
      out[#out + 1] = section(string.format("AoE farm Mage %d/%d", spotIndex, #spots),
        string.format("|cffffffff%s|r - %s%s\nMobi: %s (niv. %d-%d)\n%s\n|cff808080sursă: %s|r",
          s[3], s[4], coords, s[7], s[1], s[2], s[9] or "", s[10] or "?"))
      self.currentSpot = s
    else
      out[#out + 1] = section("AoE farm Mage", "Niciun loc confirmat pentru nivelul tău. Folosește dungeon-urile de mai sus sau orice grup de mobi melee.")
      self.currentSpot = nil
    end
    out[#out + 1] = "|cff80c0ffAoE:|r " .. self.AOE_TIPS[(level % #self.AOE_TIPS) + 1] .. "\n"
  end
  return table.concat(out)
end

function LG:Refresh()
  if not main or not main:IsShown() then return end
  body:SetText(self:BuildText())
  local h = body:GetHeight() + 70
  main:SetHeight(math.max(160, h))
  if main.wayBtn then
    if self.currentSpot and self.currentSpot[5] then main.wayBtn:Enable() else main.wayBtn:Disable() end
  end
end

local function button(parent, text, w, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  setSize(b, w, 20)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

function LG:CreateUI()
  if main then return end
  main = CreateFrame("Frame", "LevelGuideFrame", UIParent)
  setSize(main, 340, 300)
  main:SetPoint(db.point or "RIGHT", UIParent, db.point or "RIGHT", db.x or -40, db.y or 80)
  main:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
  main:SetBackdropColor(0, 0, 0, 0.85)
  main:SetMovable(true)
  main:EnableMouse(true)
  main:SetClampedToScreen(true)
  main:RegisterForDrag("LeftButton")
  main:SetScript("OnDragStart", main.StartMoving)
  main:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, _, x, y = self:GetPoint()
    db.point, db.x, db.y = p, x, y
  end)

  local title = main:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("LevelGuide")
  local close = CreateFrame("Button", nil, main, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() main:Hide() ; db.hidden = true end)

  body = main:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  body:SetPoint("TOPLEFT", 12, -30)
  body:SetWidth(316)
  body:SetJustifyH("LEFT")
  body:SetJustifyV("TOP")

  local prev = button(main, "<", 26, function() spotIndex = math.max(1, spotIndex - 1) ; LG:Refresh() end)
  prev:SetPoint("BOTTOMLEFT", 10, 10)
  local nextB = button(main, ">", 26, function() spotIndex = spotIndex + 1 ; LG:Refresh() end)
  nextB:SetPoint("LEFT", prev, "RIGHT", 2, 0)
  local way = button(main, "Săgeată spre AoE", 120, function()
    local s = LG.currentSpot
    if s and s[5] then LG:SetWaypoint(s[3], s[5], s[6], s[4]) end
  end)
  way:SetPoint("LEFT", nextB, "RIGHT", 6, 0)
  main.wayBtn = way
  local reset = button(main, "Reset XP/oră", 100, function() resetXP() ; LG:Refresh() end)
  reset:SetPoint("LEFT", way, "RIGHT", 6, 0)

  if UnitClass and select(2, UnitClass("player")) ~= "MAGE" then
    prev:Hide() ; nextB:Hide() ; way:Hide()
    reset:ClearAllPoints()
    reset:SetPoint("BOTTOMLEFT", 10, 10)
  end
end

function LG:Toggle()
  self:CreateUI()
  if main:IsShown() then main:Hide() ; db.hidden = true else main:Show() ; db.hidden = false ; self:Refresh() end
end

---------------------------------------------------------------------------
-- Evenimente
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_XP_UPDATE")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:SetScript("OnEvent", function(self, event, ...)
  if event == "ADDON_LOADED" and ... == ADDON then
    LevelGuideDB = LevelGuideDB or {}
    db = LevelGuideDB
  elseif event == "PLAYER_LOGIN" then
    resetXP()
    LG:CreateUI()
    if db.hidden then main:Hide() else main:Show() ; LG:Refresh() end
    if db.way then
      createArrow()
      arrow:Show()
    end
    Print("încărcat. /lg arată/ascunde ghidul, /lg way 45 60 pune o săgeată.")
  elseif event == "PLAYER_XP_UPDATE" then
    onXPUpdate()
    LG:Refresh()
  elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
    local msg = ...
    local n = msg and (msg:match("gain (%d+)") or msg:match("(%d+)"))
    if n and msg:find(",") then xp.lastKill = tonumber(n) end -- doar kill-uri ("X dies, you gain N")
  elseif event == "PLAYER_LEVEL_UP" then
    local level = ...
    spotIndex = 1
    Print("|cffffff00Nivel " .. tostring(level) .. "!|r Treci pe la trainer-ul de clasă pentru vrăji noi.")
    local r = LG:CurrentRoute(level)
    if r and r[1] == level then Print("Zonă nouă recomandată: |cffffd100" .. (r[3] or "") .. "|r") end
    LG:Refresh()
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    LG:Refresh()
  end
end)

local acc = 0
f:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 0.1 then return end
  acc = 0
  if db then updateArrow() end
end)

-- reimprospatare a textului (XP/ora) la cateva secunde
local acc2 = 0
local f2 = CreateFrame("Frame")
f2:SetScript("OnUpdate", function(_, e)
  acc2 = acc2 + e
  if acc2 < 5 then return end
  acc2 = 0
  if db then LG:Refresh() end
end)

SLASH_LEVELGUIDE1 = "/lg"
SLASH_LEVELGUIDE2 = "/levelguide"
SlashCmdList.LEVELGUIDE = function(msg)
  msg = msg or ""
  local cmd, rest = msg:lower():match("^(%S*)%s*(.-)$")
  if cmd == "way" then
    local x, y = rest:match("([%d%.]+)[,%s]+([%d%.]+)")
    if x then
      LG:SetWaypoint(GetRealZoneText(), tonumber(x), tonumber(y), nil)
    else
      Print("Folosire: /lg way 45.2 67.8  (coordonate în zona curentă)")
    end
  elseif cmd == "clear" then
    LG:ClearWaypoint()
  elseif cmd == "reset" then
    resetXP()
    LG:Refresh()
    Print("Contorul XP/oră a fost resetat.")
  else
    LG:Toggle()
  end
end
