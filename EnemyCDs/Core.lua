-- EnemyCDs (WotLK 3.3.5): cast-uri si cooldown-uri ale inamicilor deasupra nameplate-urilor
local ADDON, ECD = ...
EnemyCDs = ECD

local defaults = {
  iconSize = 24,      -- marimea iconitelor de cooldown
  maxIcons = 6,       -- cate cooldown-uri maxim deasupra unui inamic
  offsetY = 4,        -- distanta fata de nameplate
  playersOnly = true, -- doar jucatori (nu mob-uri)
  showCasts = true,   -- bara de cast deasupra nameplate-ului
  autoPlates = true,  -- porneste automat nameplate-urile pentru inamici
}

local GetTime, pairs, ipairs, select, band = GetTime, pairs, ipairs, select, bit.band
local HOSTILE = COMBATLOG_OBJECT_REACTION_HOSTILE or 0x40
local PLAYER = COMBATLOG_OBJECT_TYPE_PLAYER or 0x400

local db
local byClass = {}      -- [CLASS][spellName] = { cd, icon, id }
local nameOf = {}       -- [spellID] = spellName
local cds = {}          -- [unitName][spellName] = { start, dur, icon }
local casts = {}        -- [unitName] = { name, icon, start, stop }
local plates = {}       -- [plateFrame] = holder
local test = false

local function setSize(f, w, h) f:SetWidth(w) ; f:SetHeight(h) end

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffff4040EnemyCDs:|r " .. msg) end

local function shortName(name)
  if not name then return nil end
  return (name:gsub("%-.*$", ""))
end

---------------------------------------------------------------------------
-- Baza de date de spell-uri (dupa nume, in limba clientului)
---------------------------------------------------------------------------
local function buildSpellDB()
  for class, list in pairs(ECD.COOLDOWNS) do
    byClass[class] = {}
    for _, e in ipairs(list) do
      local name, _, icon = GetSpellInfo(e[1])
      if name then
        byClass[class][name] = { cd = e[2], icon = icon, id = e[1] }
        nameOf[e[1]] = name
      end
    end
  end
end

local function lookup(guid, spellName)
  local class
  if guid and GetPlayerInfoByGUID then
    local _, c = GetPlayerInfoByGUID(guid)
    class = c
  end
  if class and byClass[class] and byClass[class][spellName] then return byClass[class][spellName] end
  if byClass.ANY[spellName] then return byClass.ANY[spellName] end
  if not class then
    -- clasa necunoscuta (ex. pet): cautam in toate
    for c, t in pairs(byClass) do
      if t[spellName] then return t[spellName] end
    end
  end
end

---------------------------------------------------------------------------
-- Combat log
---------------------------------------------------------------------------
local function startCooldown(unit, spellName, info, now)
  local u = cds[unit]
  if not u then u = {} ; cds[unit] = u end
  local old = u[spellName]
  -- acelasi spell raportat de 2 ori (cast + aura) -> ignoram dublura
  if old and now - old.start < 1.5 then return end
  u[spellName] = { start = now, dur = info.cd, icon = info.icon }
  local resets = ECD.RESETS[info.id]
  if resets then
    for _, id in ipairs(resets) do
      local n = nameOf[id]
      if n and n ~= spellName then u[n] = nil end
    end
  end
end

local function onCombatLog(_, event, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, spellId, spellName)
  if not srcName or not srcFlags or band(srcFlags, HOSTILE) == 0 then return end
  if db.playersOnly and band(srcFlags, PLAYER) == 0 then
    -- pet-ii jucatorilor (felhunter, ghoul) ii lasam doar pentru cooldown-uri
    if event ~= "SPELL_CAST_SUCCESS" then return end
  end
  local unit = shortName(srcName)
  local now = GetTime()

  if event == "SPELL_CAST_START" then
    if db.showCasts and (not db.playersOnly or band(srcFlags, PLAYER) ~= 0) then
      local _, _, icon, _, _, _, castTime = GetSpellInfo(spellId)
      castTime = (castTime and castTime > 0) and castTime / 1000 or 2
      casts[unit] = { name = spellName, icon = icon, start = now, stop = now + castTime }
    end
  elseif event == "SPELL_CAST_SUCCESS" or event == "SPELL_AURA_APPLIED" then
    if event == "SPELL_CAST_SUCCESS" then
      local c = casts[unit]
      if c and c.name == spellName then casts[unit] = nil end
    elseif srcGUID ~= dstGUID then
      return -- aura pusa pe altcineva: cooldown-ul e deja prins de CAST_SUCCESS
    end
    local info = lookup(srcGUID, spellName)
    if info then startCooldown(unit, spellName, info, now) end
  elseif event == "SPELL_CAST_FAILED" or event == "SPELL_INTERRUPT" then
    local who = (event == "SPELL_INTERRUPT") and shortName(dstName) or unit
    if casts[who] then casts[who] = nil end
  end
end

-- cand un inamic e intrerupt, SPELL_INTERRUPT are ca destinatie pe cel intrerupt (care nu e "hostile source")
local function onCombatLogRaw(timestamp, event, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, ...)
  if event == "SPELL_INTERRUPT" and dstName then
    casts[shortName(dstName)] = nil
    return
  end
  if event == "UNIT_DIED" and dstName then
    casts[shortName(dstName)] = nil
    return
  end
  onCombatLog(timestamp, event, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, ...)
end

---------------------------------------------------------------------------
-- Nameplate-uri (3.3.5: copii fara nume ai WorldFrame)
---------------------------------------------------------------------------
local PLATE_BORDER = "Interface\\Tooltips\\Nameplate-Border"

local function isPlate(f)
  if f:GetName() then return false end
  local border = select(2, f:GetRegions())
  return border and border.GetTexture and border:GetTexture() == PLATE_BORDER
end

local function fmtTime(s)
  if s >= 60 then return string.format("%d:%02d", math.floor(s / 60), math.floor(s % 60)) end
  if s >= 10 then return tostring(math.floor(s)) end
  return string.format("%.1f", s)
end

local function makeIcon(holder)
  local size = db.iconSize
  local b = CreateFrame("Frame", nil, holder)
  setSize(b, size, size)
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetAllPoints()
  t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.tex = t
  local border = b:CreateTexture(nil, "BACKGROUND")
  border:SetPoint("TOPLEFT", -1, 1)
  border:SetPoint("BOTTOMRIGHT", 1, -1)
  border:SetTexture(0, 0, 0, 1)
  local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
  if not ok or not cd then cd = CreateFrame("Cooldown", nil, b) end
  cd:SetAllPoints()
  cd.noCooldownCount = true -- OmniCC: textul il punem noi
  b.cd = cd
  local txt = cd:CreateFontString(nil, "OVERLAY")
  txt:SetFont(STANDARD_TEXT_FONT, math.max(9, math.floor(size * 0.45)), "OUTLINE")
  txt:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.text = txt
  return b
end

local function setupPlate(plate)
  local holder = CreateFrame("Frame", nil, plate)
  setSize(holder, 1, 1)
  holder:SetPoint("BOTTOM", plate, "TOP", 0, db.offsetY)
  holder.nameRegion = select(7, plate:GetRegions())
  holder.icons = {}

  -- bara de cast
  local bar = CreateFrame("StatusBar", nil, holder)
  setSize(bar, 110, 12)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetStatusBarColor(1, 0.7, 0)
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetTexture(0, 0, 0, 0.6)
  local icon = bar:CreateTexture(nil, "OVERLAY")
  setSize(icon, 14, 14)
  icon:SetPoint("RIGHT", bar, "LEFT", -2, 0)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  bar.icon = icon
  local name = bar:CreateFontString(nil, "OVERLAY")
  name:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
  name:SetPoint("LEFT", 2, 0)
  name:SetWidth(80)
  name:SetJustifyH("LEFT")
  bar.label = name
  local time = bar:CreateFontString(nil, "OVERLAY")
  time:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
  time:SetPoint("RIGHT", -2, 0)
  bar.time = time
  bar:Hide()
  holder.bar = bar

  plates[plate] = holder
end

local numChildren = 0
local function scanPlates()
  local n = WorldFrame:GetNumChildren()
  if n == numChildren then return end
  numChildren = n
  local kids = { WorldFrame:GetChildren() }
  for _, f in ipairs(kids) do
    if not plates[f] and isPlate(f) then setupPlate(f) end
  end
end

local list = {}
local function renderPlate(plate, holder, now)
  local unit = holder.nameRegion and holder.nameRegion:GetText()
  local u = unit and cds[unit]
  -- cooldown-uri
  local count = 0
  if u then
    for k in pairs(list) do list[k] = nil end
    for spell, c in pairs(u) do
      local left = c.start + c.dur - now
      if left > 0 then
        list[#list + 1] = c
        c.left = left
      else
        u[spell] = nil
      end
    end
    table.sort(list, function(a, b) return a.left < b.left end)
    count = math.min(#list, db.maxIcons)
    local size = db.iconSize
    local totalW = count * (size + 2) - 2
    for i = 1, count do
      local c = list[i]
      local ic = holder.icons[i]
      if not ic then ic = makeIcon(holder) ; holder.icons[i] = ic end
      setSize(ic, size, size)
      ic:ClearAllPoints()
      ic:SetPoint("BOTTOMLEFT", holder, "BOTTOM", -totalW / 2 + (i - 1) * (size + 2), 0)
      ic.tex:SetTexture(c.icon)
      if ic.cdStart ~= c.start then
        ic.cd:SetCooldown(c.start, c.dur)
        ic.cdStart = c.start
      end
      ic.text:SetText(fmtTime(c.left))
      if c.left < 5 then ic.text:SetTextColor(1, 0.2, 0.2) else ic.text:SetTextColor(1, 1, 1) end
      ic:Show()
    end
  end
  for i = count + 1, #holder.icons do holder.icons[i]:Hide() end

  -- cast
  local c = unit and casts[unit]
  local bar = holder.bar
  if c and now < c.stop + 0.2 then
    bar:SetMinMaxValues(0, c.stop - c.start)
    bar:SetValue(math.min(now - c.start, c.stop - c.start))
    bar.icon:SetTexture(c.icon)
    bar.label:SetText(c.name)
    bar.time:SetText(string.format("%.1f", math.max(0, c.stop - now)))
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", holder, "BOTTOM", 8, count > 0 and (db.iconSize + 3) or 0)
    bar:Show()
  else
    if c then casts[unit] = nil end
    bar:Hide()
  end
end

local elapsed = 0
local function onUpdate(_, e)
  elapsed = elapsed + e
  if elapsed < 0.1 then return end
  elapsed = 0
  scanPlates()
  local now = GetTime()
  for plate, holder in pairs(plates) do
    if plate:IsShown() then renderPlate(plate, holder, now) end
  end
end

---------------------------------------------------------------------------
-- Pornire + comenzi
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
frame:SetScript("OnEvent", function(self, event, ...)
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then
    if db then onCombatLogRaw(...) end
  elseif event == "ADDON_LOADED" and ... == ADDON then
    EnemyCDsDB = EnemyCDsDB or {}
    for k, v in pairs(defaults) do if EnemyCDsDB[k] == nil then EnemyCDsDB[k] = v end end
    db = EnemyCDsDB
    buildSpellDB()
    self:SetScript("OnUpdate", onUpdate)
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- arena noua / BG nou: cooldown-urile vechi nu mai sunt valabile
    local _, instance = IsInInstance()
    if instance == "arena" then
      for k in pairs(cds) do cds[k] = nil end
    end
    if db and db.autoPlates and SetCVar then SetCVar("nameplateShowEnemies", 1) end
    if not self.greeted then
      self.greeted = true
      Print("încărcat. /ecd pentru opțiuni, /ecd test ca să vezi cum arată.")
    end
  end
end)

local function testMode()
  local names = {}
  for plate, holder in pairs(plates) do
    if plate:IsShown() and holder.nameRegion then names[#names + 1] = holder.nameRegion:GetText() end
  end
  if #names == 0 then
    Print("Nu văd niciun nameplate. Apasă V (sau pornește nameplate-urile din Interface > Names) și stai lângă mob-uri.")
    return
  end
  local now = GetTime()
  local sample = { { "MAGE", 45438 }, { "MAGE", 2139 }, { "ANY", 42292 }, { "ROGUE", 2094 } }
  for _, n in ipairs(names) do
    for i, s in ipairs(sample) do
      local name = nameOf[s[2]]
      local info = name and byClass[s[1]][name]
      if info then cds[n] = cds[n] or {} ; cds[n][name] = { start = now - i * 7, dur = info.cd, icon = info.icon } end
    end
    local fbName, _, fbIcon = GetSpellInfo(133)
    casts[n] = { name = fbName or "Fireball", icon = fbIcon, start = now, stop = now + 3 }
  end
  Print("Test pe " .. #names .. " nameplate-uri. /ecd clear ca să le ștergi.")
end

SLASH_ENEMYCDS1 = "/ecd"
SlashCmdList.ENEMYCDS = function(msg)
  local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
  if cmd == "test" then
    testMode()
  elseif cmd == "clear" then
    for k in pairs(cds) do cds[k] = nil end
    for k in pairs(casts) do casts[k] = nil end
    Print("Șters.")
  elseif cmd == "size" and tonumber(arg) then
    db.iconSize = math.max(12, math.min(48, tonumber(arg)))
    for _, holder in pairs(plates) do
      for _, ic in ipairs(holder.icons) do
        ic.text:SetFont(STANDARD_TEXT_FONT, math.max(9, math.floor(db.iconSize * 0.45)), "OUTLINE")
      end
    end
    Print("Mărime iconițe: " .. db.iconSize)
  elseif cmd == "max" and tonumber(arg) then
    db.maxIcons = math.max(1, math.min(12, tonumber(arg)))
    Print("Maxim iconițe: " .. db.maxIcons)
  elseif cmd == "mobs" then
    db.playersOnly = not db.playersOnly
    Print(db.playersOnly and "Doar jucători." or "Jucători + mob-uri (atenție: mob-urile cu același nume apar toate).")
  elseif cmd == "casts" then
    db.showCasts = not db.showCasts
    Print("Bară de cast: " .. (db.showCasts and "pornită" or "oprită"))
  else
    Print("Comenzi:")
    Print("  /ecd test - arată un exemplu pe nameplate-urile vizibile")
    Print("  /ecd clear - șterge tot")
    Print("  /ecd size 24 - mărimea iconițelor (acum " .. db.iconSize .. ")")
    Print("  /ecd max 6 - câte cooldown-uri maxim pe inamic (acum " .. db.maxIcons .. ")")
    Print("  /ecd casts - pornește/oprește bara de cast (acum " .. (db.showCasts and "pornită" or "oprită") .. ")")
    Print("  /ecd mobs - include și mob-urile (acum " .. (db.playersOnly and "doar jucători" or "toți") .. ")")
  end
end
