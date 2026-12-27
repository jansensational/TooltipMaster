-- Tooltip Master module: Kill XP
-- Creature tooltips show the experience a kill should give you:
--
--   XP: 105 (+105 rested)          31 kills to level
--
-- The formula was checked against kills recorded in WoW: Forever. It is the
-- Classic one except below your level, where the base comes from the
-- creature's level instead of yours:
--   same level or higher:  (5 x your level + 45) x (1 + 5% per level, max 4)
--   lower:                 (5 x its level + 45) x (1 - levels below / zero gap)
--   elites double, grey creatures nothing.
-- Forever also gives characters bonuses (+5%, +20%, +25%... seen) that no
-- formula knows, so your own kills are compared with it and the tooltip is
-- corrected. "~" marks a number that hasn't been checked that way yet.
local _, ns = ...
local TM = ns.TM
local KEY = "KillXP"
local isSecret = TM.IsSecret
local floor, min, max = math.floor, math.min, math.max

local db = {}       -- settings (account-wide)
local charDB = {}   -- this character: recent = { actual / formula, ... }

local KEEP = 5      -- kills remembered for the correction

-- Dungeons can hide unit values: nil then, so nothing below touches a secret.
local function ask(fn, ...)
  if not fn then return nil end
  local ok, v = pcall(fn, ...)
  if not ok or isSecret(v) then return nil end
  return v
end

---------------------------------------------------------------------------
-- Formula
---------------------------------------------------------------------------
local ZERO_GAP = { { 7, 5 }, { 9, 6 }, { 11, 7 }, { 15, 8 }, { 19, 9 }, { 29, 11 }, { 39, 12 },
                   { 44, 13 }, { 49, 14 }, { 54, 15 }, { 59, 16 }, { 999, 17 } }

local function zeroGap(level)
  for _, row in ipairs(ZERO_GAP) do
    if level <= row[1] then return row[2] end
  end
end

local function greyLevel(level)   -- highest level that gives nothing
  if level <= 5 then return 0 end
  if level <= 39 then return level - 5 - floor(level / 10) end
  if level <= 59 then return level - 1 - floor(level / 5) end
  return level - 9
end

-- XP before any bonus.
local function formula(me, mob, elite)
  local xp
  if mob >= me then
    xp = (me * 5 + 45) * (20 + min(mob - me, 4)) / 20
  elseif mob <= greyLevel(me) then
    return 0
  else
    local gap = zeroGap(me)
    xp = (mob * 5 + 45) * (gap - (me - mob)) / gap
  end
  return floor(max(0, xp)) * (elite and 2 or 1)
end
ns.KillXPFormula = formula

-- The middle of the last few kills, so one odd kill doesn't matter.
local function correction()
  local r = charDB.recent
  if not r or #r == 0 then return 1, false end
  local s = {}
  for i = 1, #r do s[i] = r[i] end
  table.sort(s)
  return s[floor((#s + 1) / 2)], true
end

---------------------------------------------------------------------------
-- Units
---------------------------------------------------------------------------
local ELITE = { elite = true, rareelite = true, worldboss = true }

local function maxLevel()
  return ask(GetMaxPlayerLevel) or MAX_PLAYER_LEVEL or 60
end

-- level, elite; nil if hidden. A "??" creature is at least 10 levels up.
local function creature(unit, me)
  local level = ask(UnitLevel, unit)
  if not level then return nil end
  if level <= 0 then level = me + 10 end
  return level, ELITE[ask(UnitClassification, unit) or ""] or false
end

local NO_XP_TYPE = { Critter = true, Totem = true, ["Non-combat Pet"] = true }

local GROUP_BONUS = { 1, 1.1, 1.2, 1.3, 1.4 }

-- In a party the highest member sets the XP, which is then shared by level.
-- Returns that level and your share; nil if someone's level is hidden.
local function party(me)
  local n = ask(GetNumGroupMembers) or 0
  if n < 2 then return me, 1 end
  local top, sum, count = me, me, 1
  for i = 1, min(n - 1, 4) do
    local level = ask(UnitLevel, "party" .. i)
    if not level or level <= 0 then return nil end
    top, sum, count = max(top, level), sum + level, count + 1
  end
  return top, me / sum * GROUP_BONUS[count], true
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function addXP(tip, unit)
  if ask(UnitExists, unit) ~= true or ask(UnitIsPlayer, unit) ~= false then return end
  if ask(UnitPlayerControlled, unit) or ask(UnitIsDead, unit) then return end
  if not ask(UnitCanAttack, "player", unit) then return end
  if NO_XP_TYPE[ask(UnitCreatureType, unit) or ""] then return end
  if ask(IsInRaid) or ask(IsXPUserDisabled) then return end

  local me = ask(UnitLevel, "player")
  if not me or me >= maxLevel() then return end
  local mob, elite = creature(unit, me)
  if not mob then return end

  if ask(UnitIsTapDenied, unit) then
    tip:AddLine("XP: none (someone else's kill)", 0.6, 0.6, 0.6)
    tip:Show()
    return
  end

  local top, share, grouped = party(me)
  if not top then return end
  local mult, known = correction()
  local xp = floor(formula(top, mob, elite) * share * mult + 0.5)
  if xp <= 0 then
    tip:AddLine("XP: none (too low)", 0.6, 0.6, 0.6)
    tip:Show()
    return
  end

  local rested = min(ask(GetXPExhaustion) or 0, xp)
  local text = "XP: " .. (known and "" or "~") .. xp
  if rested > 0 then text = text .. " |cff66aaff(+" .. rested .. " rested)|r" end
  if grouped then text = text .. " |cff999999in group|r" end

  local right = ""
  if db.kills ~= false then
    local have, need = ask(UnitXP, "player"), ask(UnitXPMax, "player")
    if have and need and need > have then
      -- Rested XP runs out: only the kills it covers count double.
      local left, pool = need - have, ask(GetXPExhaustion) or 0
      local n
      if pool * 2 >= left then
        n = math.ceil(left / (xp * 2))
      else
        n = math.ceil((left - pool) / xp)
      end
      right = n .. (n == 1 and " kill to level" or " kills to level")
    end
  end
  tip:AddDoubleLine(text, right, 0.75, 0.55, 1, 0.6, 0.6, 0.6)
  tip:Show()
end

local function OnTooltipUnit(tip)
  if tip ~= GameTooltip or not TM:IsModuleActive(KEY) then return end
  local ok, err = pcall(function()
    local _, unit = tip:GetUnit()
    if isSecret(unit) or not unit then unit = "mouseover" end
    addXP(tip, unit)
  end)
  if not ok and not ns.killXPErrorShown then
    ns.killXPErrorShown = true
    TM:Print("Kill XP error: " .. tostring(err))
  end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnTooltipUnit)
else
  GameTooltip:HookScript("OnTooltipSetUnit", OnTooltipUnit)
end

---------------------------------------------------------------------------
-- Learning from your own kills
---------------------------------------------------------------------------
local lastTarget      -- { name, level, elite } of the last creature targeted
local restedPool = 0  -- rested XP before the kill

local function noteTarget()
  if ask(UnitExists, "target") ~= true or ask(UnitIsPlayer, "target") ~= false then return end
  local name, me = ask(UnitName, "target"), ask(UnitLevel, "player")
  local level = ask(UnitLevel, "target")
  if not name or not me or not level or level <= 0 then return end
  local _, elite = creature("target", me)
  lastTarget = { name = name, level = level, elite = elite }
end

-- "%s dies, you gain %d experience." in the player's language -> name, XP
local pattern
local function killPattern()
  if not pattern then
    local s = COMBATLOG_XPGAIN_FIRSTPERSON
    if type(s) ~= "string" then s = "%s dies, you gain %d experience." end
    s = s:gsub("%%%d%$", "%%")
    s = s:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
    s = s:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    pattern = "^" .. s
  end
  return pattern
end

local function learn(text)
  local pool = restedPool
  restedPool = ask(GetXPExhaustion) or 0
  if type(text) ~= "string" or isSecret(text) then return end
  if (ask(GetNumGroupMembers) or 0) > 1 then return end   -- shared XP says little
  local name, xp = text:match(killPattern())
  xp = tonumber(xp)
  if not name or not xp or not lastTarget or lastTarget.name ~= name then return end

  local bonus = tonumber(text:match("%(%+(%d+)"))
  if bonus then
    xp = xp - bonus
  elseif pool > 0 then
    return   -- rested, but the message doesn't say how much of it was
  end

  local base = formula(ask(UnitLevel, "player") or 0, lastTarget.level, lastTarget.elite)
  if base < 20 then return end   -- too small to measure a percentage
  local ratio = xp / base
  if ratio < 0.8 or ratio > 3 then return end
  charDB.recent = charDB.recent or {}
  table.insert(charDB.recent, ratio)
  while #charDB.recent > KEEP do table.remove(charDB.recent, 1) end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "CHAT_MSG_COMBAT_XP_GAIN", "PLAYER_ENTERING_WORLD", "UPDATE_EXHAUSTION" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, text)
  if not TM:IsModuleActive(KEY) then return end
  if event == "PLAYER_TARGET_CHANGED" then
    pcall(noteTarget)
  elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
    pcall(learn, text)
  else
    -- Never lower it here: this can fire just before the kill message.
    restedPool = max(restedPool, ask(GetXPExhaustion) or 0)
  end
end)

---------------------------------------------------------------------------
-- /killxp
---------------------------------------------------------------------------
local function onOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end

local function Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "kills" then
    db.kills = db.kills == false
    TM:Print("\"Kills to level\" on creature tooltips: " .. onOff(db.kills ~= false))
  elseif msg == "reset" then
    charDB.recent = nil
    TM:Print("Kill XP forgot this character's bonus. It learns it again from your next kills.")
  else
    local mult, known = correction()
    TM:Print("Kill XP: creature tooltips show what a kill should give you.")
    if known then
      TM:Print(string.format("  Your last %d solo kills gave %d%% of the normal amount; tooltips include that.",
        #charDB.recent, floor(mult * 100 + 0.5)))
    else
      TM:Print("  Not checked against your kills yet: target and kill something on your own.")
    end
    TM:Print("  /killxp kills - show \"kills to level\" (now " .. onOff(db.kills ~= false) .. ")")
    TM:Print("  /killxp reset - learn this character's XP bonus again")
  end
end

TM:RegisterModule({
  key = KEY,
  title = "Kill XP",
  notes = "Creature tooltips show the experience a kill should give you, your rested bonus, and how many kills are left to your next level.",
  slash = "/killxp",
  OnLoad = function(moduleDB, moduleCharDB)
    db, charDB = moduleDB, moduleCharDB
    SLASH_TOOLTIPMASTER_KILLXP1 = "/killxp"
    SlashCmdList.TOOLTIPMASTER_KILLXP = Slash
  end,
})
