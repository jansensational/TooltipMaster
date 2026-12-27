-- Tooltip Master module: Likely Drops
-- Hold Shift while hovering a creature to see the items it drops most often:
--
--   Likely drops (ForeverDB):
--     [icon] Linen Cloth ............ 28.6%
--     [icon] Stolen Book ............ 13.8%
--
-- Where the chances come from, in order:
--   1. ForeverDB, if the player has it installed (a separate, load-on-demand
--      database addon: github.com/foreverfraddons/forever-db). We only read
--      its global table at runtime; none of its data ships with this addon.
--   2. Otherwise, what this player's own characters have looted: every
--      creature corpse looted is counted once, with the items it held.
local _, ns = ...
local TM = ns.TM
local KEY = "Drops"
local isSecret = TM.IsSecret

local db = {}        -- module settings + recordings (account-wide)
local SHOW = 8       -- lines in the list
local MIN_KILLS = 3  -- own recordings: kills needed before a list is shown

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function npcIDFromGUID(guid)
  if not guid or isSecret(guid) then return nil end
  local unitType, _, _, _, _, id = strsplit("-", guid)
  if unitType == "Creature" or unitType == "Vehicle" then return tonumber(id) end
end

local function clientItem(id)
  local name, _, quality
  if C_Item and C_Item.GetItemInfo then
    name, _, quality = C_Item.GetItemInfo(id)
  elseif GetItemInfo then
    name, _, quality = GetItemInfo(id)
  end
  return name, quality
end

local function icon(id)
  local tex = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
    or (GetItemIcon and GetItemIcon(id))
  return tex and ("|T" .. tex .. ":0|t ") or ""
end

local function inCombat()
  return InCombatLockdown and InCombatLockdown()
end

---------------------------------------------------------------------------
-- Source 1: ForeverDB (read at runtime)
-- ForeverDB.drop[item] = { npc, chance per 10000, npc, chance, ... }
-- (0 = known to drop, chance unknown). We turn that around once into
-- byNpc[npc] = { item, chance, item, chance, ... }, best SHOW non-grey items.
---------------------------------------------------------------------------
local FDB                 -- the ForeverDB table, once loaded
local fdbState = "idle"   -- idle / loading / indexing / ready / missing
local byNpc = {}

local function fdbQuality(item)
  local row = FDB and FDB.item and FDB.item[item]
  return row and row[2]
end

local function finishNpcLists(raw)
  for npc, list in pairs(raw) do
    table.sort(list, function(a, b) return a[2] > b[2] end)
    local flat = {}
    for i = 1, math.min(#list, SHOW) do
      flat[#flat + 1] = list[i][1]
      flat[#flat + 1] = list[i][2]
    end
    byNpc[npc] = flat
  end
end

-- Builds byNpc a slice at a time so it never freezes the game.
local function buildIndex()
  fdbState = "indexing"
  local drop = FDB.drop
  local raw = {}
  local items = {}
  for item in pairs(drop) do items[#items + 1] = item end
  local i = 1
  local function step()
    local stop = math.min(i + 400, #items)
    for n = i, stop do
      local item = items[n]
      local q = fdbQuality(item)
      if q == nil or q >= 1 then              -- leave grey items out
        local row = drop[item]
        for k = 1, #row - 1, 2 do
          local npc, chance = row[k], row[k + 1]
          local list = raw[npc]
          if not list then list = {}; raw[npc] = list end
          list[#list + 1] = { item, chance }
        end
      end
    end
    i = stop + 1
    if i <= #items then
      C_Timer.After(0, step)
    else
      finishNpcLists(raw)
      fdbState = "ready"
    end
  end
  step()
end

local fdbReason   -- why loading failed, shown by /ttdrops

local function loadForeverDB()
  if fdbState ~= "idle" then return end
  if ForeverDB and ForeverDB.drop then
    FDB = ForeverDB
    buildIndex()
    return
  end
  -- ForeverDB.net's own addon (unrelated, same folder name) keeps its data
  -- private: nothing to read there.
  if ForeverDB_Companion then fdbState = "other"; return end
  fdbState = "loading"
  -- Just ask the game to load it; its answer says why if it can't.
  local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
  local okCall, loaded, reason = pcall(load, "ForeverDB")
  if okCall and ForeverDB and ForeverDB.drop then
    FDB = ForeverDB
    fdbReason = nil
    buildIndex()
  else
    fdbState = "missing"
    if not okCall then
      fdbReason = "error: " .. tostring(loaded)
    elseif loaded and not (ForeverDB and ForeverDB.drop) then
      fdbReason = "loaded, but no drop table in it"
    else
      fdbReason = tostring(reason or "unknown")
    end
  end
end

---------------------------------------------------------------------------
-- Source 2: own looting
-- db.kills[npc] = corpses looted; db.loot[npc][item] = corpses that held it.
---------------------------------------------------------------------------
local seenCorpse = {}   -- this session: corpse GUIDs already counted

local function recordLoot()
  if db.record == false then return end
  if IsFishingLoot and IsFishingLoot() then return end
  if not GetNumLootItems or not GetLootSourceInfo then return end
  local corpses = {}      -- guid -> { [item] = true }
  for slot = 1, GetNumLootItems() do
    local link = GetLootSlotLink(slot)
    local item = type(link) == "string" and not isSecret(link) and tonumber(link:match("item:(%d+)"))
    local sources = { GetLootSourceInfo(slot) }
    for s = 1, #sources, 2 do
      local guid = sources[s]
      local npc = npcIDFromGUID(guid)
      if npc and not seenCorpse[guid] then
        corpses[guid] = corpses[guid] or { npc = npc }
        if item then corpses[guid][item] = true end
      end
    end
  end
  for guid, held in pairs(corpses) do
    seenCorpse[guid] = true
    local npc = held.npc
    db.kills[npc] = (db.kills[npc] or 0) + 1
    local t = db.loot[npc]
    if not t then t = {}; db.loot[npc] = t end
    for item in pairs(held) do
      if item ~= "npc" then t[item] = (t[item] or 0) + 1 end
    end
  end
end

local function ownList(npc)
  local kills = db.kills and db.kills[npc]
  local loot = db.loot and db.loot[npc]
  if not kills or kills < MIN_KILLS or not loot then return nil end
  local list = {}
  for item, n in pairs(loot) do
    local _, q = clientItem(item)
    if q == nil then q = fdbQuality(item) end
    if q == nil or q >= 1 then list[#list + 1] = { item, math.floor(n / kills * 10000 + 0.5) } end
  end
  if #list == 0 then return nil end
  table.sort(list, function(a, b) return a[2] > b[2] end)
  local flat = {}
  for i = 1, math.min(#list, SHOW) do
    flat[#flat + 1] = list[i][1]
    flat[#flat + 1] = list[i][2]
  end
  return flat, kills
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local waiting = {}   -- itemID -> true while its name loads from the server

local function pct(per10000)
  if per10000 <= 0 then return "?" end
  local p = per10000 / 100
  if p < 0.1 then return "<0.1%" end
  if p >= 10 then return string.format("%d%%", math.floor(p + 0.5)) end
  return string.format("%.1f%%", p)
end

local function itemLine(item)
  local name, quality = clientItem(item)
  if not name then
    local row = FDB and FDB.item and FDB.item[item]
    if row then name, quality = row[1], row[2] end
  end
  if not name then
    waiting[item] = true
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
    return "loading...", 0.6, 0.6, 0.6
  end
  local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  if c then return name, c.r, c.g, c.b end
  return name, 1, 1, 1
end

local function addDrops(tip, unit)
  local npc = npcIDFromGUID(UnitGUID(unit))
  if not npc then return end

  local list, title
  if fdbState == "ready" and byNpc[npc] then
    list, title = byNpc[npc], "Likely drops (ForeverDB):"
  else
    local own, kills = ownList(npc)
    if own then list, title = own, "Likely drops (your " .. kills .. " kills):" end
  end

  if not (IsShiftKeyDown and IsShiftKeyDown()) then
    if list and db.hint ~= false then tip:AddLine("Hold Shift for likely drops", 0.5, 0.5, 0.5) end
    return
  end

  if not list then
    if fdbState == "loading" or fdbState == "indexing" then
      tip:AddLine("Likely drops: ForeverDB is still loading...", 0.6, 0.6, 0.6)
    elseif fdbState == "missing" or fdbState == "other" then
      local kills = db.kills and db.kills[npc] or 0
      tip:AddLine("Likely drops: not known yet (looted " .. kills .. "x).", 0.6, 0.6, 0.6)
      tip:AddLine("The forever-db library (by Fatedfr) adds drop chances for every creature.", 0.6, 0.6, 0.6, true)
    end
    tip:Show()
    return
  end

  tip:AddLine(title, 1, 0.82, 0)
  for i = 1, #list - 1, 2 do
    local item, chance = list[i], list[i + 1]
    local name, r, g, b = itemLine(item)
    tip:AddDoubleLine("  " .. icon(item) .. name, pct(chance), r, g, b, 1, 1, 1)
  end
  tip:Show()
end

local function OnTooltipUnit(tip)
  if tip ~= GameTooltip or not TM:IsModuleActive(KEY) then return end
  local ok, err = pcall(function()
    local _, unit = tip:GetUnit()
    if not unit or isSecret(unit) then unit = "mouseover" end
    if not UnitExists(unit) or UnitIsPlayer(unit) then return end
    addDrops(tip, unit)
  end)
  if not ok and not ns.dropsErrorShown then
    ns.dropsErrorShown = true
    TM:Print("Likely Drops error: " .. tostring(err))
  end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnTooltipUnit)
else
  GameTooltip:HookScript("OnTooltipSetUnit", OnTooltipUnit)
end

-- Rebuild the tooltip when Shift goes down or up, and when an item name we
-- asked the server for arrives.
local function refresh()
  if not GameTooltip:IsShown() or not GameTooltip:GetUnit() then return end
  if GameTooltip.RefreshData then
    pcall(GameTooltip.RefreshData, GameTooltip)
  elseif UnitExists("mouseover") then
    GameTooltip:SetUnit("mouseover")
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "MODIFIER_STATE_CHANGED",
                     "GET_ITEM_INFO_RECEIVED", "LOOT_OPENED" }) do
  pcall(ev.RegisterEvent, ev, e)
end

local function startLoad()
  -- ForeverDB is big: load it a little after login, never in combat.
  if fdbState ~= "idle" or not TM:IsModuleActive(KEY) or db.useForeverDB == false then return end
  if inCombat() then return end   -- PLAYER_REGEN_ENABLED tries again
  pcall(loadForeverDB)
end

ev:SetScript("OnEvent", function(_, event, a)
  if not TM.loaded then return end
  if event == "PLAYER_LOGIN" then
    C_Timer.After(5, startLoad)
  elseif event == "PLAYER_REGEN_ENABLED" then
    startLoad()
  elseif not TM:IsModuleActive(KEY) then
    return
  elseif event == "LOOT_OPENED" then
    local ok, err = pcall(recordLoot)
    if not ok and not ns.dropsRecordErrorShown then
      ns.dropsRecordErrorShown = true
      TM:Print("Likely Drops loot-recording error: " .. tostring(err))
    end
  elseif event == "MODIFIER_STATE_CHANGED" then
    if a == "LSHIFT" or a == "RSHIFT" then refresh() end
  elseif event == "GET_ITEM_INFO_RECEIVED" and waiting[a] then
    waiting[a] = nil
    if IsShiftKeyDown() then refresh() end
  end
end)

---------------------------------------------------------------------------
-- /ttdrops
---------------------------------------------------------------------------
local function onOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end

local STATE_TEXT = {
  idle = "not loaded yet", loading = "loading", indexing = "loading",
  ready = "in use", missing = "not installed",
  other = "not installed (the ForeverDB addon you have is ForeverDB.net's, which shares no drop data)",
}

local function Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "hint" then
    db.hint = db.hint == false
    TM:Print("\"Hold Shift for likely drops\" line: " .. onOff(db.hint ~= false))
  elseif msg == "record" then
    db.record = db.record == false
    TM:Print("Recording what your characters loot: " .. onOff(db.record ~= false))
  elseif msg == "forget" then
    wipe(db.kills); wipe(db.loot)
    TM:Print("Your recorded loot has been cleared.")
  elseif msg == "load" then
    if fdbState == "ready" then
      local n = 0
      for _ in pairs(byNpc) do n = n + 1 end
      TM:Print("forever-db library is already loaded: drop chances for " .. n
        .. " creatures. Nothing to do - this command is only for when it failed to load.")
      return
    end
    if inCombat() then TM:Print("Leave combat first."); return end
    if fdbState == "missing" then fdbState = "idle" end
    pcall(loadForeverDB)
    TM:Print("forever-db library: " .. (STATE_TEXT[fdbState] or fdbState)
      .. (fdbState == "missing" and fdbReason and (" (" .. fdbReason .. ")") or ""))
  else
    local n = 0
    for _ in pairs(db.kills) do n = n + 1 end
    TM:Print("Likely Drops: hold Shift while hovering a creature to see its most common drops.")
    TM:Print("  forever-db library: " .. (STATE_TEXT[fdbState] or fdbState)
      .. (fdbState == "missing" and fdbReason and (" (" .. fdbReason .. ")") or "")
      .. ". Your own loot: " .. n .. " kinds of creature recorded.")
    TM:Print("  /ttdrops hint - the \"Hold Shift\" reminder line (now " .. onOff(db.hint ~= false) .. ")")
    TM:Print("  /ttdrops record - record what you loot (now " .. onOff(db.record ~= false) .. ")")
    TM:Print("  /ttdrops forget - clear your recorded loot")
    TM:Print("  /ttdrops load - try loading the forever-db library again")
  end
end

TM:RegisterModule({
  key = KEY,
  title = "Likely Drops",
  notes = "Hold Shift while hovering a creature to see what it drops most often. Uses the forever-db library (by Fatedfr) if you have it installed, otherwise what you have looted yourself.",
  slash = "/ttdrops",
  OnLoad = function(moduleDB)
    db = moduleDB
    db.kills = db.kills or {}
    db.loot = db.loot or {}
    SLASH_TOOLTIPMASTER_DROPS1 = "/ttdrops"
    SlashCmdList.TOOLTIPMASTER_DROPS = Slash
  end,
  OnToggle = function(on) if on then startLoad() end end,
})
