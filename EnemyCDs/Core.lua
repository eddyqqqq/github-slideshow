-- EnemyCDs (WotLK 3.3.5): cast-uri si cooldown-uri ale inamicilor (jucatori + mobi) deasupra nameplate-urilor
local ADDON, ECD = ...
EnemyCDs = ECD

local defaults = {
  iconSize = 24,      -- marimea iconitelor de cooldown
  maxIcons = 6,       -- cate cooldown-uri maxim deasupra unui inamic
  offsetY = 4,        -- distanta fata de nameplate
  mobs = true,        -- urmareste si mobii
  showCasts = true,   -- bara de cast deasupra nameplate-ului
  autoPlates = true,  -- porneste automat nameplate-urile pentru inamici
  learned = {},       -- [npcID][spellName] = cooldown invatat (secunde)
}

local MOB_MIN_CD = 4       -- sub atat, vraja e "spam" (ex. Frostbolt la 3s), nu cooldown
local MOB_MAX_CD = 300
local MOB_UNKNOWN_SHOW = 15 -- cat timp aratam o vraja de mob cu cooldown inca necunoscut
local MOB_FORGET = 120      -- dupa cat timp uitam un mob pe care nu-l mai vedem

local GetTime, pairs, ipairs, select, band = GetTime, pairs, ipairs, select, bit.band
local HOSTILE = COMBATLOG_OBJECT_REACTION_HOSTILE or 0x40
local NEUTRAL = COMBATLOG_OBJECT_REACTION_NEUTRAL or 0x20
local PLAYER = COMBATLOG_OBJECT_TYPE_PLAYER or 0x400

local db
local byClass = {}      -- [CLASS][spellName] = { cd, icon, id }
local nameOf = {}       -- [spellID] = spellName
-- cheie = numele (jucatori) sau GUID-ul (mobi / pet-uri)
local cds = {}          -- [key][spellName] = { start, dur, icon, up }
local casts = {}        -- [key] = { name, icon, start, stop }
local mobName = {}      -- [guid] = nume
local mobSeen = {}      -- [guid] = ultima activitate
local lastCast = {}     -- [guid][spellName] = ultima folosire (pt. invatarea cooldown-ului)
local plates = {}       -- [plateFrame] = holder

local function setSize(f, w, h) f:SetWidth(w) ; f:SetHeight(h) end
local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffff4040EnemyCDs:|r " .. msg) end

local function shortName(name)
  if not name then return nil end
  return (name:gsub("%-.*$", ""))
end

local function npcID(guid)
  local id = guid and tonumber(guid:sub(9, 12), 16)
  return id and id > 0 and id or nil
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
  if old and now - old.start < 1.5 and not old.up then return end -- dublura (cast + aura)
  u[spellName] = { start = now, dur = dur, icon = icon, up = up }
  local resets = resetsID and ECD.RESETS[resetsID]
  if resets then
    for _, id in ipairs(resets) do
      local n = nameOf[id]
      if n and n ~= spellName then u[n] = nil end
    end
  end
end

-- mob: invata cooldown-ul din intervalul dintre doua folosiri
local function mobCooldown(guid, key, spellName, spellId, now)
  local id = npcID(guid)
  local lc = lastCast[guid]
  if not lc then lc = {} ; lastCast[guid] = lc end
  local learned = id and db.learned[id]
  local prev = lc[spellName]
  lc[spellName] = now
  if prev and id then
    local interval = now - prev
    if interval < MOB_MIN_CD then
      -- vraja folosita des: nu e cooldown, o marcam ca spam
      learned = learned or {}
      db.learned[id] = learned
      learned[spellName] = -1
    elseif interval <= MOB_MAX_CD then
      learned = learned or {}
      db.learned[id] = learned
      local cur = learned[spellName]
      if cur ~= -1 and (not cur or interval < cur) then learned[spellName] = math.floor(interval * 10 + 0.5) / 10 end
    end
  end
  local cd = learned and learned[spellName]
  if cd == -1 then return end
  local _, _, icon = GetSpellInfo(spellId)
  if cd then
    setCooldown(key, spellName, cd, icon, now, false)
  else
    setCooldown(key, spellName, MOB_UNKNOWN_SHOW, icon, now, true)
  end
end

-- cheia unei unitati: jucatorii dupa nume, restul dupa GUID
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

local function onCombatLog(_, event, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, spellId, spellName)
  -- evenimente unde inamicul e tinta
  if event == "SPELL_INTERRUPT" or event == "UNIT_DIED" then
    local key, isPlayer = keyOf(dstGUID, dstName, dstFlags)
    if key then
      casts[key] = nil
      if event == "UNIT_DIED" and not isPlayer then
        cds[key], lastCast[key], mobName[key], mobSeen[key] = nil, nil, nil, nil
      end
    end
    if event == "SPELL_INTERRUPT" then
      -- si cel care a intrerupt a folosit o abilitate (Kick etc.) -> continuam mai jos
    else
      return
    end
  end

  local key, isPlayer = keyOf(srcGUID, srcName, srcFlags)
  if not key then return end
  if not isPlayer and not db.mobs then
    -- chiar si cu mobii opriti, pet-urile jucatorilor (felhunter, ghoul) au cooldown-uri cunoscute
    if event ~= "SPELL_CAST_SUCCESS" or not lookup(nil, spellName, false) then return end
  end
  local now = GetTime()

  if event == "SPELL_CAST_START" then
    if db.showCasts then
      local _, _, icon, _, _, _, castTime = GetSpellInfo(spellId)
      castTime = (castTime and castTime > 0) and castTime / 1000 or 2
      casts[key] = { name = spellName, icon = icon, start = now, stop = now + castTime }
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
    -- unele abilitati (Ice Block, Divine Shield) apar doar ca aura pe sine
    if isPlayer and srcGUID == dstGUID then
      local info = lookup(srcGUID, spellName, true)
      if info then setCooldown(key, spellName, info.cd, info.icon, now, false, info.id) end
    end
  elseif event == "SPELL_CAST_FAILED" then
    casts[key] = nil
  end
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
  holder.highlight = select(6, plate:GetRegions())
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

  -- nameplate-urile sunt refolosite pentru alte unitati: uitam GUID-ul cand se ascunde
  plate:HookScript("OnHide", function() holder.guid = nil ; holder.guidName = nil end)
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

-- leaga GUID-ul de nameplate pentru target si mouseover (singurele unitati identificabile in 3.3.5)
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

-- date combinate pentru un nameplate de mob fara GUID cunoscut
local merged = { cds = {}, cast = nil }
local function mergeFor(unitName, assigned)
  local m = merged
  for k in pairs(m.cds) do m.cds[k] = nil end
  m.cast = nil
  local n = 0
  for guid, name in pairs(mobName) do
    if name == unitName and not assigned[guid] then
      n = n + 1
      for spell, c in pairs(cds[guid] or {}) do
        local cur = m.cds[spell]
        if not cur or c.start > cur.start then m.cds[spell] = c end
      end
      local c = casts[guid]
      if c and (not m.cast or c.start > m.cast.start) then m.cast = c end
    end
  end
  return n
end

local list = {}
local function render(holder, u, cast, now, alpha)
  -- cooldown-uri
  local count = 0
  if u then
    for k in pairs(list) do list[k] = nil end
    for spell, c in pairs(u) do
      local left = c.start + c.dur - now
      if left > 0 then
        list[#list + 1] = c
        c.left = left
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
      if c.up then
        -- cooldown necunoscut (mob): aratam de cat timp a folosit-o
        ic.cd:Hide()
        ic.text:SetText("+" .. math.floor(now - c.start))
        ic.text:SetTextColor(0.7, 0.7, 1)
      else
        ic.cd:Show()
        if ic.cdStart ~= c.start then
          ic.cd:SetCooldown(c.start, c.dur)
          ic.cdStart = c.start
        end
        ic.text:SetText(fmtTime(c.left))
        if c.left < 5 then ic.text:SetTextColor(1, 0.2, 0.2) else ic.text:SetTextColor(1, 1, 1) end
      end
      ic:SetAlpha(alpha)
      ic:Show()
    end
  end
  for i = count + 1, #holder.icons do holder.icons[i]:Hide() end

  -- cast
  local bar = holder.bar
  if cast and now < cast.stop + 0.2 then
    bar:SetMinMaxValues(0, cast.stop - cast.start)
    bar:SetValue(math.min(now - cast.start, cast.stop - cast.start))
    bar.icon:SetTexture(cast.icon)
    bar.label:SetText(cast.name)
    bar.time:SetText(string.format("%.1f", math.max(0, cast.stop - now)))
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", holder, "BOTTOM", 8, count > 0 and (db.iconSize + 3) or 0)
    bar:SetAlpha(alpha)
    bar:Show()
  else
    bar:Hide()
  end
end

local function cleanup(now)
  for key, u in pairs(cds) do
    for spell, c in pairs(u) do
      if c.start + c.dur < now then u[spell] = nil end
    end
    if next(u) == nil then cds[key] = nil end
  end
  for key, c in pairs(casts) do
    if now > c.stop + 0.5 then casts[key] = nil end
  end
  for guid, t in pairs(mobSeen) do
    if now - t > MOB_FORGET and not cds[guid] then
      mobName[guid], mobSeen[guid], lastCast[guid], casts[guid] = nil, nil, nil, nil
    end
  end
end

local assigned, freeCount = {}, {}
local elapsed, cleanTimer = 0, 0
local function onUpdate(_, e)
  elapsed = elapsed + e
  if elapsed < 0.1 then return end
  cleanTimer = cleanTimer + elapsed
  elapsed = 0
  scanPlates()
  local now = GetTime()
  if cleanTimer > 5 then cleanTimer = 0 ; cleanup(now) end

  -- 1) GUID-uri cunoscute + cate nameplate-uri fara GUID are fiecare nume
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

  -- 2) desenare
  for plate, holder in pairs(plates) do
    if plate:IsShown() then
      local unitName = holder.unitName
      if not unitName then
        render(holder, nil, nil, now, 1)
      elseif cds[unitName] or casts[unitName] then
        render(holder, cds[unitName], casts[unitName], now, 1) -- jucator
      elseif holder.guid then
        render(holder, cds[holder.guid], casts[holder.guid], now, 1) -- mob identificat exact
      else
        local n = mergeFor(unitName, assigned)
        -- un singur mob cu numele asta -> sigur e el; altfel aratam estompat (aproximativ)
        local exact = (n <= 1 and (freeCount[unitName] or 0) <= 1)
        render(holder, merged.cds, merged.cast, now, exact and 1 or 0.55)
      end
    end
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
    if db then onCombatLog(...) end
  elseif event == "ADDON_LOADED" and ... == ADDON then
    EnemyCDsDB = EnemyCDsDB or {}
    for k, v in pairs(defaults) do if EnemyCDsDB[k] == nil then EnemyCDsDB[k] = v end end
    EnemyCDsDB.playersOnly = nil -- setare veche (v1.0)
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
    Print("Nu văd niciun nameplate. Apasă V (sau pornește nameplate-urile din Interface > Names) și stai lângă mobi.")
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
    db.mobs = not db.mobs
    Print(db.mobs and "Jucători + mobi." or "Doar jucători.")
  elseif cmd == "casts" then
    db.showCasts = not db.showCasts
    Print("Bară de cast: " .. (db.showCasts and "pornită" or "oprită"))
  elseif cmd == "forget" then
    db.learned = {}
    Print("Am uitat cooldown-urile învățate de la mobi.")
  elseif cmd == "learned" then
    local n, s = 0, 0
    for _, t in pairs(db.learned) do
      n = n + 1
      for _, v in pairs(t) do if v > 0 then s = s + 1 end end
    end
    Print(string.format("Cooldown-uri învățate: %d vrăji la %d tipuri de mobi.", s, n))
  else
    Print("Comenzi:")
    Print("  /ecd test - arată un exemplu pe nameplate-urile vizibile")
    Print("  /ecd clear - șterge tot")
    Print("  /ecd size 24 - mărimea iconițelor (acum " .. db.iconSize .. ")")
    Print("  /ecd max 6 - câte cooldown-uri maxim pe inamic (acum " .. db.maxIcons .. ")")
    Print("  /ecd casts - pornește/oprește bara de cast (acum " .. (db.showCasts and "pornită" or "oprită") .. ")")
    Print("  /ecd mobs - pornește/oprește mobii (acum " .. (db.mobs and "pornit" or "oprit") .. ")")
    Print("  /ecd learned - câte cooldown-uri de mobi am învățat; /ecd forget - le uită")
  end
end
