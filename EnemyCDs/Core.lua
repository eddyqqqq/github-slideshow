-- EnemyCDs (WotLK 3.3.5): deasupra inamicilor (jucatori + mobi) arata
--   * ce casteaza acum (bara de cast)
--   * debuff-urile puse de tine / grupul tau (stun, Polymorph, Frost Nova, DoT-uri...) cu timp ramas
--   * cooldown-urile folosite de inamic (Ice Block, Kick, trinket...)
-- Apare pe nameplate-uri SI deasupra cadrului tintei (target frame).
local ADDON, ECD = ...
EnemyCDs = ECD
ECD.version = "1.2.0"

local defaults = {
  iconSize = 24,      -- marimea iconitelor de cooldown
  maxIcons = 6,       -- cate iconite maxim pe un rand
  offsetY = 4,        -- distanta fata de nameplate
  mobs = true,        -- urmareste si mobii
  showCasts = true,   -- bara de cast
  showDebuffs = true, -- debuff-urile puse de tine / grup
  showTarget = true,  -- afisaj si deasupra cadrului tintei
  autoPlates = true,  -- porneste automat nameplate-urile pentru inamici
  learned = {},       -- [npcID][spellName] = cooldown invatat (secunde)
}

local MOB_MIN_CD = 4
local MOB_MAX_CD = 300
local MOB_UNKNOWN_SHOW = 15
local MOB_FORGET = 120

local GetTime, pairs, ipairs, select, band = GetTime, pairs, ipairs, select, bit.band
local HOSTILE = COMBATLOG_OBJECT_REACTION_HOSTILE or 0x40
local NEUTRAL = COMBATLOG_OBJECT_REACTION_NEUTRAL or 0x20
local FRIENDLY = COMBATLOG_OBJECT_REACTION_FRIENDLY or 0x10
local PLAYER = COMBATLOG_OBJECT_TYPE_PLAYER or 0x400
local OURS = (COMBATLOG_OBJECT_AFFILIATION_MINE or 1) + (COMBATLOG_OBJECT_AFFILIATION_PARTY or 2) + (COMBATLOG_OBJECT_AFFILIATION_RAID or 4)

local db
local byClass, nameOf, debuffDur, isCC = {}, {}, {}, {}
local cds, casts, auras = {}, {}, {}   -- cheie: nume (jucatori) / GUID (mobi)
local mobName, mobSeen, lastCast = {}, {}, {}
local plates = {}
local stats = { events = 0, hostile = 0, casts = 0, debuffs = 0, plates = 0 }
local lastError

local function setSize(f, w, h) f:SetWidth(w) ; f:SetHeight(h) end
local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffff4040EnemyCDs:|r " .. msg) end

local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok and not lastError then
    lastError = tostring(err)
    Print("|cffff0000eroare:|r " .. lastError .. " - trimite-mi textul ăsta.")
  end
end

local function shortName(name)
  if not name then return nil end
  return (name:gsub("%-.*$", ""))
end

local function npcID(guid)
  local id = guid and tonumber(guid:sub(9, 12), 16)
  return id and id > 0 and id or nil
end

---------------------------------------------------------------------------
-- Baze de date (dupa NUME, in limba clientului)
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
  for id, d in pairs(ECD.DEBUFF_DUR or {}) do
    local name = GetSpellInfo(id)
    if name then debuffDur[name] = d end
  end
  for _, id in ipairs(ECD.CC or {}) do
    local name = GetSpellInfo(id)
    if name then isCC[name] = true end
  end
end

local function lookup(guid, spellName, isPlayer)
  local class
  if isPlayer and guid and GetPlayerInfoByGUID then
    local _, c = GetPlayerInfoByGUID(guid)
    class = c
  end
  if class and byClass[class] and byClass[class][spellName] then return byClass[class][spellName] end
  if byClass.ANY and byClass.ANY[spellName] then return byClass.ANY[spellName] end
  if not class then
    for _, t in pairs(byClass) do
      if t[spellName] then return t[spellName] end
    end
  end
end

---------------------------------------------------------------------------
-- Combat log
---------------------------------------------------------------------------
local function setCooldown(key, spellName, dur, icon, now, up, resetsID)
  local u = cds[key]
  if not u then u = {} ; cds[key] = u end
  local old = u[spellName]
  if old and now - old.start < 1.5 and not old.up then return end
  u[spellName] = { start = now, dur = dur, icon = icon, up = up }
  local resets = resetsID and ECD.RESETS[resetsID]
  if resets then
    for _, id in ipairs(resets) do
      local n = nameOf[id]
      if n and n ~= spellName then u[n] = nil end
    end
  end
end

local function mobCooldown(guid, key, spellName, spellId, now)
  local id = npcID(guid)
  local lc = lastCast[guid]
  if not lc then lc = {} ; lastCast[guid] = lc end
  local learned = id and db.learned[id]
  local prev = lc[spellName]
  lc[spellName] = now
  if prev and id then
    local interval = now - prev
    learned = learned or {}
    db.learned[id] = learned
    if interval < MOB_MIN_CD then
      learned[spellName] = -1
    elseif interval <= MOB_MAX_CD then
      local cur = learned[spellName]
      if cur ~= -1 and (not cur or interval < cur) then learned[spellName] = math.floor(interval * 10 + 0.5) / 10 end
    end
  end
  local cd = learned and learned[spellName]
  if cd == -1 then return end
  local _, _, icon = GetSpellInfo(spellId)
  if cd then setCooldown(key, spellName, cd, icon, now, false) else setCooldown(key, spellName, MOB_UNKNOWN_SHOW, icon, now, true) end
end

-- cheia unui inamic: jucatorii dupa nume, restul dupa GUID
local function keyOf(guid, name, flags)
  if not name or not flags then return nil end
  if band(flags, PLAYER) ~= 0 then
    if band(flags, HOSTILE) == 0 then return nil end
    return shortName(name), true
  end
  if band(flags, HOSTILE) == 0 and band(flags, NEUTRAL) == 0 then return nil end
  if not guid then return nil end
  mobName[guid] = shortName(name)
  mobSeen[guid] = GetTime()
  return guid, false
end

local function clearUnit(key, isPlayer)
  casts[key] = nil
  auras[key] = nil
  if not isPlayer then cds[key], lastCast[key], mobName[key], mobSeen[key] = nil, nil, nil, nil end
end

local function onCombatLog(_, event, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, spellId, spellName, _, auraType)
  stats.events = stats.events + 1
  local now = GetTime()

  -- 1) evenimente in care inamicul e TINTA
  if event == "UNIT_DIED" or event == "UNIT_DESTROYED" then
    local key, isPlayer = keyOf(dstGUID, dstName, dstFlags)
    if key then clearUnit(key, isPlayer) end
    return
  elseif event == "SPELL_INTERRUPT" then
    local key = keyOf(dstGUID, dstName, dstFlags)
    if key then casts[key] = nil end
  elseif event == "SPELL_AURA_APPLIED" or event == "SPELL_AURA_REFRESH" or event == "SPELL_AURA_APPLIED_DOSE" then
    if auraType == "DEBUFF" and db.showDebuffs then
      local key = keyOf(dstGUID, dstName, dstFlags)
      local ours = srcFlags and band(srcFlags, OURS) ~= 0 and band(srcFlags, FRIENDLY) ~= 0
      if key and (ours or isCC[spellName]) then
        local a = auras[key]
        if not a then a = {} ; auras[key] = a end
        local _, _, icon = GetSpellInfo(spellId)
        a[spellName] = { icon = icon, start = now, dur = debuffDur[spellName], cc = isCC[spellName], ours = ours }
        stats.debuffs = stats.debuffs + 1
      end
    end
  elseif event == "SPELL_AURA_REMOVED" then
    if auraType == "DEBUFF" then
      local key = keyOf(dstGUID, dstName, dstFlags)
      if key and auras[key] then auras[key][spellName] = nil end
    end
  end

  -- 2) evenimente in care inamicul e SURSA
  local key, isPlayer = keyOf(srcGUID, srcName, srcFlags)
  if not key then return end
  stats.hostile = stats.hostile + 1
  if not isPlayer and not db.mobs then
    if event ~= "SPELL_CAST_SUCCESS" or not lookup(nil, spellName, false) then return end
  end

  if event == "SPELL_CAST_START" then
    if db.showCasts then
      local _, _, icon, _, _, _, castTime = GetSpellInfo(spellId)
      castTime = (castTime and castTime > 0) and castTime / 1000 or 2
      casts[key] = { name = spellName, icon = icon, start = now, stop = now + castTime }
      stats.casts = stats.casts + 1
    end
  elseif event == "SPELL_CAST_SUCCESS" then
    local c = casts[key]
    if c and c.name == spellName then casts[key] = nil end
    local info = lookup(srcGUID, spellName, isPlayer)
    if info then
      setCooldown(key, spellName, info.cd, info.icon, now, false, info.id)
    elseif not isPlayer then
      mobCooldown(srcGUID, key, spellName, spellId, now)
    end
  elseif event == "SPELL_AURA_APPLIED" then
    if isPlayer and srcGUID == dstGUID then
      local info = lookup(srcGUID, spellName, true)
      if info then setCooldown(key, spellName, info.cd, info.icon, now, false, info.id) end
    end
  elseif event == "SPELL_CAST_FAILED" then
    casts[key] = nil
  end
end

-- durata exacta a debuff-urilor pentru unitatile pe care le vedem direct
local function unitKey(unit)
  if not UnitExists(unit) then return nil end
  if UnitIsPlayer(unit) then return shortName(UnitName(unit)), true end
  local guid = UnitGUID(unit)
  if guid then mobName[guid] = UnitName(unit) ; mobSeen[guid] = GetTime() end
  return guid, false
end

local function syncUnit(unit)
  if not db.showDebuffs or not UnitExists(unit) or not UnitCanAttack("player", unit) then return end
  local key = unitKey(unit)
  if not key then return end
  local a = auras[key]
  local seen = {}
  for i = 1, 40 do
    local name, _, icon, _, _, duration, expires, caster = UnitDebuff(unit, i)
    if not name then break end
    seen[name] = true
    local ours = caster == "player" or caster == "pet" or (caster and (UnitInParty(caster) or UnitInRaid(caster)))
    if ours or isCC[name] then
      if not a then a = {} ; auras[key] = a end
      local e = a[name]
      if not e then e = { icon = icon, cc = isCC[name], ours = ours } ; a[name] = e end
      if duration and duration > 0 and expires then
        e.start, e.dur = expires - duration, duration
      elseif not e.start then
        e.start = GetTime()
      end
    end
  end
  -- ce nu mai e pe unitate a expirat
  if a then for name in pairs(a) do if not seen[name] then a[name] = nil end end end
end

---------------------------------------------------------------------------
-- Afisaj (folosit si pe nameplate-uri si deasupra cadrului tintei)
---------------------------------------------------------------------------
local PLATE_BORDER = "Interface\\Tooltips\\Nameplate-Border"

local function isPlate(f)
  if f:GetName() then return false end
  local border = select(2, f:GetRegions())
  return border and border.GetObjectType and border:GetObjectType() == "Texture" and border:GetTexture() == PLATE_BORDER
end

local function fmtTime(s)
  if s >= 60 then return string.format("%d:%02d", math.floor(s / 60), math.floor(s % 60)) end
  if s >= 10 then return tostring(math.floor(s)) end
  return string.format("%.1f", s)
end

local function makeIcon(holder)
  local b = CreateFrame("Frame", nil, holder)
  setSize(b, db.iconSize, db.iconSize)
  local border = b:CreateTexture(nil, "BACKGROUND")
  border:SetPoint("TOPLEFT", -1, 1)
  border:SetPoint("BOTTOMRIGHT", 1, -1)
  border:SetTexture(0, 0, 0, 1)
  b.border = border
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetAllPoints()
  t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.tex = t
  local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
  if not ok or not cd then cd = CreateFrame("Cooldown", nil, b) end
  cd:SetAllPoints()
  cd.noCooldownCount = true
  b.cd = cd
  local txtFrame = CreateFrame("Frame", nil, b)
  txtFrame:SetAllPoints()
  txtFrame:SetFrameLevel((cd:GetFrameLevel() or 1) + 2)
  local txt = txtFrame:CreateFontString(nil, "OVERLAY")
  txt:SetFont(STANDARD_TEXT_FONT, math.max(9, math.floor(db.iconSize * 0.45)), "OUTLINE")
  txt:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.text = txt
  return b
end

local function makeDisplay(parent)
  local holder = CreateFrame("Frame", nil, parent)
  setSize(holder, 1, 1)
  holder.cdIcons, holder.auraIcons = {}, {}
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
  local label = bar:CreateFontString(nil, "OVERLAY")
  label:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
  label:SetPoint("LEFT", 2, 0)
  label:SetWidth(80)
  label:SetJustifyH("LEFT")
  bar.label = label
  local time = bar:CreateFontString(nil, "OVERLAY")
  time:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
  time:SetPoint("RIGHT", -2, 0)
  bar.time = time
  bar:Hide()
  holder.bar = bar
  return holder
end

local function setupPlate(plate)
  local holder = makeDisplay(plate)
  holder:SetPoint("BOTTOM", plate, "TOP", 0, db.offsetY)
  holder.nameRegion = select(7, plate:GetRegions())
  holder.highlight = select(6, plate:GetRegions())
  plate:HookScript("OnHide", function() holder.guid = nil ; holder.guidName = nil end)
  plates[plate] = holder
  stats.plates = stats.plates + 1
end

local numChildren = 0
local function scanPlates()
  local n = WorldFrame:GetNumChildren()
  if n == numChildren then return end
  numChildren = n
  local kids = { WorldFrame:GetChildren() }
  for _, f in ipairs(kids) do
    if not plates[f] then
      local ok, yes = pcall(isPlate, f)
      if ok and yes then setupPlate(f) end
    end
  end
end

-- un rand de iconite; intoarce cate au fost afisate
local list = {}
local function drawRow(holder, pool, data, now, y, size, alpha, isAura)
  for k in pairs(list) do list[k] = nil end
  if data then
    for spell, c in pairs(data) do
      local left = c.dur and (c.start + c.dur - now) or nil
      if not c.dur or left > 0 then
        c.left = left or 9999
        c.spell = spell
        list[#list + 1] = c
      end
    end
  end
  table.sort(list, function(a, b)
    if isAura and (a.cc and true or false) ~= (b.cc and true or false) then return a.cc and true or false end
    return a.left < b.left
  end)
  local count = math.min(#list, db.maxIcons)
  local totalW = count * (size + 2) - 2
  for i = 1, count do
    local c = list[i]
    local ic = pool[i]
    if not ic then ic = makeIcon(holder) ; pool[i] = ic end
    setSize(ic, size, size)
    ic:ClearAllPoints()
    ic:SetPoint("BOTTOMLEFT", holder, "BOTTOM", -totalW / 2 + (i - 1) * (size + 2), y)
    ic.tex:SetTexture(c.icon)
    if isAura then
      if c.cc then ic.border:SetTexture(1, 0.1, 0.1, 1) else ic.border:SetTexture(0.6, 0, 0.6, 1) end
    else
      ic.border:SetTexture(0, 0, 0, 1)
    end
    if c.up or not c.dur then
      ic.cd:Hide()
      ic.text:SetText("+" .. math.floor(now - c.start))
      ic.text:SetTextColor(0.7, 0.7, 1)
    else
      ic.cd:Show()
      if ic.cdStart ~= c.start or ic.cdDur ~= c.dur then
        ic.cd:SetCooldown(c.start, c.dur)
        ic.cdStart, ic.cdDur = c.start, c.dur
      end
      ic.text:SetText(fmtTime(c.left))
      if c.left < 5 then ic.text:SetTextColor(1, 0.2, 0.2) else ic.text:SetTextColor(1, 1, 1) end
    end
    ic:SetAlpha(alpha)
    ic:Show()
  end
  for i = count + 1, #pool do pool[i]:Hide() end
  return count
end

local function render(holder, cdData, cast, auraData, now, alpha)
  local size = db.iconSize
  local y = 0
  if drawRow(holder, holder.cdIcons, cdData, now, y, size, alpha, false) > 0 then y = y + size + 3 end
  local asize = math.floor(size * 0.85)
  if drawRow(holder, holder.auraIcons, db.showDebuffs and auraData or nil, now, y, asize, alpha, true) > 0 then y = y + asize + 3 end
  local bar = holder.bar
  if cast and now < cast.stop + 0.2 then
    bar:SetMinMaxValues(0, cast.stop - cast.start)
    bar:SetValue(math.min(now - cast.start, cast.stop - cast.start))
    bar.icon:SetTexture(cast.icon)
    bar.label:SetText(cast.name)
    bar.time:SetText(string.format("%.1f", math.max(0, cast.stop - now)))
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", holder, "BOTTOM", 8, y)
    bar:SetAlpha(alpha)
    bar:Show()
  else
    bar:Hide()
  end
end

local function assignGUID(plate, holder, unitName)
  local guid
  if UnitExists("target") and plate:GetAlpha() >= 0.99 and UnitName("target") == unitName and not UnitIsPlayer("target") then
    guid = UnitGUID("target")
  elseif holder.highlight and holder.highlight:IsShown() and UnitExists("mouseover") and UnitName("mouseover") == unitName
    and not UnitIsPlayer("mouseover") then
    guid = UnitGUID("mouseover")
  end
  if guid and holder.guid ~= guid then
    for _, h in pairs(plates) do if h.guid == guid then h.guid = nil end end
    holder.guid = guid
    holder.guidName = unitName
  end
end

local merged = { cds = {}, auras = {}, cast = nil }
local function mergeFor(unitName, assigned)
  local m = merged
  for k in pairs(m.cds) do m.cds[k] = nil end
  for k in pairs(m.auras) do m.auras[k] = nil end
  m.cast = nil
  local n = 0
  for guid, name in pairs(mobName) do
    if name == unitName and not assigned[guid] then
      n = n + 1
      for spell, c in pairs(cds[guid] or {}) do
        local cur = m.cds[spell]
        if not cur or c.start > cur.start then m.cds[spell] = c end
      end
      for spell, c in pairs(auras[guid] or {}) do
        local cur = m.auras[spell]
        if not cur or c.start > cur.start then m.auras[spell] = c end
      end
      local c = casts[guid]
      if c and (not m.cast or c.start > m.cast.start) then m.cast = c end
    end
  end
  return n
end

local function cleanup(now)
  for key, u in pairs(cds) do
    for spell, c in pairs(u) do if c.start + c.dur < now then u[spell] = nil end end
    if next(u) == nil then cds[key] = nil end
  end
  for key, a in pairs(auras) do
    for spell, c in pairs(a) do
      if (c.dur and c.start + c.dur < now) or (not c.dur and now - c.start > 120) then a[spell] = nil end
    end
    if next(a) == nil then auras[key] = nil end
  end
  for key, c in pairs(casts) do if now > c.stop + 0.5 then casts[key] = nil end end
  for guid, t in pairs(mobSeen) do
    if now - t > MOB_FORGET and not cds[guid] and not auras[guid] then
      mobName[guid], mobSeen[guid], lastCast[guid], casts[guid] = nil, nil, nil, nil
    end
  end
end

-- afisajul de deasupra cadrului tintei
local targetDisplay
local function updateTarget(now)
  if not db.showTarget or not TargetFrame then
    if targetDisplay then targetDisplay:Hide() end
    return
  end
  if not targetDisplay then
    targetDisplay = makeDisplay(TargetFrame)
    targetDisplay:SetPoint("BOTTOM", TargetFrame, "TOP", -20, -6)
  end
  if not UnitExists("target") or not UnitCanAttack("player", "target") then
    targetDisplay:Hide()
    return
  end
  local key = unitKey("target")
  targetDisplay:Show()
  render(targetDisplay, cds[key], casts[key], auras[key], now, 1)
end

local assigned, freeCount = {}, {}
local elapsed, cleanTimer, syncTimer = 0, 0, 0
local function update(e)
  scanPlates()
  local now = GetTime()
  cleanTimer = cleanTimer + e
  syncTimer = syncTimer + e
  if cleanTimer > 5 then cleanTimer = 0 ; cleanup(now) end
  if syncTimer > 0.3 then
    syncTimer = 0
    syncUnit("target") ; syncUnit("focus") ; syncUnit("mouseover")
  end

  for k in pairs(assigned) do assigned[k] = nil end
  for k in pairs(freeCount) do freeCount[k] = nil end
  for plate, holder in pairs(plates) do
    if plate:IsShown() then
      local unitName = holder.nameRegion and holder.nameRegion:GetText()
      holder.unitName = unitName
      if holder.guid and holder.guidName ~= unitName then holder.guid = nil end
      if unitName and db.mobs then assignGUID(plate, holder, unitName) end
      if holder.guid then
        assigned[holder.guid] = true
      elseif unitName then
        freeCount[unitName] = (freeCount[unitName] or 0) + 1
      end
    end
  end

  for plate, holder in pairs(plates) do
    if plate:IsShown() then
      local unitName = holder.unitName
      if not unitName then
        render(holder, nil, nil, nil, now, 1)
      elseif cds[unitName] or casts[unitName] or auras[unitName] then
        render(holder, cds[unitName], casts[unitName], auras[unitName], now, 1)
      elseif holder.guid then
        render(holder, cds[holder.guid], casts[holder.guid], auras[holder.guid], now, 1)
      else
        local n = mergeFor(unitName, assigned)
        local exact = (n <= 1 and (freeCount[unitName] or 0) <= 1)
        render(holder, merged.cds, merged.cast, merged.auras, now, exact and 1 or 0.55)
      end
    end
  end
  updateTarget(now)
end

local function onUpdate(_, e)
  elapsed = elapsed + e
  if elapsed < 0.1 then return end
  local dt = elapsed
  elapsed = 0
  safe(update, dt)
end

---------------------------------------------------------------------------
-- Pornire + comenzi
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:SetScript("OnEvent", function(self, event, ...)
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then
    if db then safe(onCombatLog, ...) end
  elseif event == "PLAYER_TARGET_CHANGED" then
    if db then safe(syncUnit, "target") end
  elseif event == "ADDON_LOADED" and ... == ADDON then
    EnemyCDsDB = EnemyCDsDB or {}
    for k, v in pairs(defaults) do if EnemyCDsDB[k] == nil then EnemyCDsDB[k] = v end end
    EnemyCDsDB.playersOnly = nil
    db = EnemyCDsDB
    safe(buildSpellDB)
    self:SetScript("OnUpdate", onUpdate)
  elseif event == "PLAYER_ENTERING_WORLD" then
    local _, instance = IsInInstance()
    if instance == "arena" then for k in pairs(cds) do cds[k] = nil end end
    if db and db.autoPlates then
      if SetCVar then pcall(SetCVar, "nameplateShowEnemies", 1) end
      if ShowNameplates then pcall(ShowNameplates) end
    end
    if not self.greeted then
      self.greeted = true
      Print("v" .. ECD.version .. " încărcat. /ecd pentru opțiuni, /ecd test ca să vezi cum arată, /ecd debug dacă nu apare nimic.")
    end
  end
end)

local function testMode()
  local now = GetTime()
  local function fill(n)
    cds[n] = cds[n] or {}
    for i, s in ipairs({ { "MAGE", 45438 }, { "MAGE", 2139 }, { "ANY", 42292 }, { "ROGUE", 2094 } }) do
      local name = nameOf[s[2]]
      local info = name and byClass[s[1]][name]
      if info then cds[n][name] = { start = now - i * 7, dur = info.cd, icon = info.icon } end
    end
    auras[n] = auras[n] or {}
    for _, id in ipairs({ 853, 122, 172 }) do
      local name, _, icon = GetSpellInfo(id)
      if name then auras[n][name] = { icon = icon, start = now, dur = debuffDur[name] or 10, cc = isCC[name], ours = true } end
    end
    local fbName, _, fbIcon = GetSpellInfo(133)
    casts[n] = { name = fbName or "Fireball", icon = fbIcon, start = now, stop = now + 3 }
  end
  local count = 0
  for plate, holder in pairs(plates) do
    if plate:IsShown() and holder.nameRegion and holder.nameRegion:GetText() then
      local n = holder.nameRegion:GetText()
      fill(n)
      -- mobii sunt pe GUID; punem si acolo ca sa apara oricum
      for guid, name in pairs(mobName) do if name == n then fill(guid) end end
      count = count + 1
    end
  end
  if UnitExists("target") then
    local key = unitKey("target")
    if key then fill(key) end
  end
  if count == 0 and not UnitExists("target") then
    Print("Nu văd niciun nameplate și nu ai target. Apasă V (nameplate-uri inamici) sau ia un mob la target, apoi /ecd test.")
    return
  end
  Print("Test pe " .. count .. " nameplate-uri" .. (UnitExists("target") and " + target" or "") .. ". /ecd clear ca să le ștergi.")
end

SLASH_ENEMYCDS1 = "/ecd"
SlashCmdList.ENEMYCDS = function(msg)
  local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
  if cmd == "test" then
    testMode()
  elseif cmd == "clear" then
    for k in pairs(cds) do cds[k] = nil end
    for k in pairs(casts) do casts[k] = nil end
    for k in pairs(auras) do auras[k] = nil end
    Print("Șters.")
  elseif cmd == "debug" then
    local visible = 0
    for plate in pairs(plates) do if plate:IsShown() then visible = visible + 1 end end
    Print(string.format("v%s | nameplate-uri găsite: %d (vizibile acum: %d) | copii WorldFrame: %d", ECD.version, stats.plates, visible, WorldFrame:GetNumChildren()))
    Print(string.format("combat log: %d evenimente, %d de la inamici, %d cast-uri, %d debuff-uri", stats.events, stats.hostile, stats.casts, stats.debuffs))
    Print("eroare: " .. (lastError or "niciuna"))
    if visible == 0 then Print("Nu văd nameplate-uri: apasă V sau Interface > Names > Enemy Units.") end
  elseif cmd == "size" and tonumber(arg) then
    db.iconSize = math.max(12, math.min(48, tonumber(arg)))
    Print("Mărime iconițe: " .. db.iconSize .. " (/reload ca să se aplice complet)")
  elseif cmd == "max" and tonumber(arg) then
    db.maxIcons = math.max(1, math.min(12, tonumber(arg)))
    Print("Maxim iconițe: " .. db.maxIcons)
  elseif cmd == "mobs" then
    db.mobs = not db.mobs
    Print(db.mobs and "Jucători + mobi." or "Doar jucători.")
  elseif cmd == "casts" then
    db.showCasts = not db.showCasts
    Print("Bară de cast: " .. (db.showCasts and "pornită" or "oprită"))
  elseif cmd == "debuffs" then
    db.showDebuffs = not db.showDebuffs
    Print("Debuff-uri (stun etc.): " .. (db.showDebuffs and "pornite" or "oprite"))
  elseif cmd == "target" then
    db.showTarget = not db.showTarget
    Print("Afișaj deasupra cadrului țintei: " .. (db.showTarget and "pornit" or "oprit"))
  elseif cmd == "forget" then
    db.learned = {}
    Print("Am uitat cooldown-urile învățate de la mobi.")
  else
    Print("Comenzi:")
    Print("  /ecd test - exemplu pe nameplate-uri și pe target")
    Print("  /ecd debug - verifică dacă addon-ul vede nameplate-urile și combat log-ul")
    Print("  /ecd clear - șterge tot")
    Print("  /ecd size 24 | /ecd max 6 - mărime / număr iconițe")
    Print("  /ecd casts | debuffs | target | mobs - pornește/oprește fiecare parte")
    Print("  /ecd forget - uită cooldown-urile învățate de la mobi")
  end
end
