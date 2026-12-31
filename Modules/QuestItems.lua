-- Tooltip Master module: Quest Items
-- Item tooltips name the quest an item belongs to:
--
--   Quest: Pie for Billy                    2/4
--   Starts quest: The Broken Hammer         not started
--   Quest: Gathering Materials              from level 10
--
-- Where the answer comes from:
--   1. The game: your quest log's objectives, a quest's usable item, and what
--      the game says about the items in your bags. Always available.
--   2. The QuestieDB library, when installed: also quests you don't have yet
--      or already did. Its data is stored per quest, so the item -> quests
--      list is worked out once per QuestieDB version, a little each frame,
--      and kept in the saved settings.
local _, ns = ...
local TM = ns.TM
local KEY = "QuestItems"
local isSecret = TM.IsSecret

local MAX_OTHER = 3        -- quests not in your log shown before "hold Shift"
local LIB = "QuestieDB"
local LIB_CONTRACT = 8     -- the QuestieDB interface version this was written for
local INDEX_FORMAT = 1     -- raise when the saved list's layout changes

local db, charDB = {}, {}

---------------------------------------------------------------------------
-- Safe reads
---------------------------------------------------------------------------
-- fn's results, or nothing when fn is missing or fails.
local function ask(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c = pcall(fn, ...)
  if ok then return a, b, c end
end

-- v when it is a readable value of that type, else nil.
local function plain(v, kind)
  if isSecret(v) or type(v) ~= kind then return nil end
  return v
end

local function itemName(id)
  local name = ask(C_Item and C_Item.GetItemInfo or GetItemInfo, id)
  return plain(name, "string")
end

local function onQuest(quest)
  local CQ = C_QuestLog
  if not CQ then return false end
  if CQ.IsOnQuest then return plain(ask(CQ.IsOnQuest, quest), "boolean") == true end
  return (plain(ask(CQ.GetLogIndexForQuestID, quest), "number") or 0) > 0
end

local function isCompleted(quest)
  return plain(ask(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, quest), "boolean") == true
end

---------------------------------------------------------------------------
-- Your quest log
---------------------------------------------------------------------------
-- "Linen Cloth: 2/6" or "2/6 Linen Cloth" -> "linen cloth"
local function objectiveName(text)
  local s = text:gsub("\194\160", " ")
  s = s:gsub("^%s*%d+%s*/%s*%d+%s+", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
  return (s:gsub("^%s+", ""):gsub("%s+$", "")):lower()
end

local logCache          -- [questID] = { title, complete, items = { [name] = {have, need} }, special }
local logDirty = true

local function readQuest(quest, title, index)
  local CQ = C_QuestLog
  local entry = { items = {}, title = plain(title, "string")
    or plain(ask(CQ.GetTitleForQuestID, quest), "string") }
  entry.complete = plain(ask(CQ.IsComplete, quest), "boolean") == true
  local objectives = ask(CQ.GetQuestObjectives, quest)
  if type(objectives) == "table" and not isSecret(objectives) then
    for _, o in ipairs(objectives) do
      local text = plain(o.text, "string")
      if text and plain(o.type, "string") == "item" then
        local name = objectiveName(text)
        if name ~= "" then
          entry.items[name] = { plain(o.numFulfilled, "number"), plain(o.numRequired, "number") }
        end
      end
    end
  end
  index = index or plain(ask(CQ.GetLogIndexForQuestID, quest), "number")
  if index and index > 0 then
    local link = plain(ask(GetQuestLogSpecialItemInfo, index), "string")
    entry.special = link and tonumber(link:match("item:(%d+)"))
  end
  return entry
end

local function questLog()
  if logCache and not logDirty then return logCache end
  logDirty = false
  logCache = {}
  local CQ = C_QuestLog
  if not (CQ and CQ.GetNumQuestLogEntries and CQ.GetInfo) then return logCache end
  charDB.seen = charDB.seen or {}
  local rows = plain(ask(CQ.GetNumQuestLogEntries), "number") or 0
  if rows == 0 then return logCache end   -- empty, or not loaded yet at login
  for i = 1, rows do
    local info = ask(CQ.GetInfo, i)
    if type(info) == "table" and not isSecret(info) and not plain(info.isHeader, "boolean") then
      local quest = plain(info.questID, "number")
      if quest and quest > 0 then
        logCache[quest] = readQuest(quest, info.title, i)
        charDB.seen[quest] = true
      end
    end
  end
  -- Quests under a collapsed header are missing from that list: ask about the
  -- ones seen before, and forget those you no longer have.
  for quest in pairs(charDB.seen) do
    if not logCache[quest] then
      if onQuest(quest) then logCache[quest] = readQuest(quest) else charDB.seen[quest] = nil end
    end
  end
  return logCache
end

---------------------------------------------------------------------------
-- Your bags: the game says which items begin a quest
---------------------------------------------------------------------------
local bagStarts          -- [itemID] = questID
local bagsDirty = true

local function bagQuests()
  if bagStarts and not bagsDirty then return bagStarts end
  bagsDirty = false
  bagStarts = {}
  local C = C_Container
  if not (C and C.GetContainerItemQuestInfo and C.GetContainerNumSlots and C.GetContainerItemID) then
    return bagStarts
  end
  for bag = 0, (plain(NUM_BAG_SLOTS, "number") or 4) + 1 do
    for slot = 1, plain(ask(C.GetContainerNumSlots, bag), "number") or 0 do
      local item = plain(ask(C.GetContainerItemID, bag, slot), "number")
      local info = item and ask(C.GetContainerItemQuestInfo, bag, slot)
      if type(info) == "table" and not isSecret(info) then
        local quest = plain(info.questID, "number")
        if quest and quest > 0 then bagStarts[item] = quest end
      end
    end
  end
  return bagStarts
end

---------------------------------------------------------------------------
-- QuestieDB: item -> quests
---------------------------------------------------------------------------
local lib
local function library()
  if lib == nil then
    lib = false
    if type(GetLibQuestieDB) == "function" then
      -- The third argument keeps its version warnings out of the player's chat.
      local found = ask(GetLibQuestieDB, LIB_CONTRACT, "TooltipMaster", function() end)
      if type(found) == "table" and type(found.Quest) == "table" and type(found.Item) == "table" then
        lib = found
      end
    end
  end
  return lib or nil
end

local function questField(quest, field)
  local L = library()
  return L and ask(L.Quest.Get, quest, field) or nil
end

local function libVersion()
  local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  return INDEX_FORMAT .. ":" .. tostring(plain(ask(get, LIB, "Version"), "string"))
end

local function indexReady()
  return db.index and library() and db.index.version == libVersion() and db.index.items or nil
end

-- One quest's items go into `items` as "86" (needed or handed out) or "86s"
-- (the item starts the quest), separated by spaces.
local function indexQuest(items, quest)
  local done = {}
  local function put(item, suffix)
    if type(item) ~= "number" or item <= 0 or done[item] then return end
    done[item] = true
    local tag = quest .. suffix
    items[item] = items[item] and (items[item] .. " " .. tag) or tag
  end
  local startedBy = questField(quest, "startedBy")
  if type(startedBy) == "table" and type(startedBy[3]) == "table" then
    for _, item in pairs(startedBy[3]) do put(item, "s") end
  end
  local objectives = questField(quest, "objectives")
  if type(objectives) == "table" and type(objectives[3]) == "table" then
    for _, o in pairs(objectives[3]) do
      if type(o) == "table" then put(o[1], "") end
    end
  end
  put(questField(quest, "sourceItemId"), "")
  local required = questField(quest, "requiredSourceItems")
  if type(required) == "table" then
    for _, item in pairs(required) do put(item, "") end
  end
end

local builder
local function buildIndex()
  if builder or not library() or indexReady() then return end
  local quests = ask(library().Quest.GetAllIds)
  if type(quests) ~= "table" then return end
  local items, at, version = {}, 0, libVersion()
  builder = CreateFrame("Frame")
  builder:SetScript("OnUpdate", function(self)
    if InCombatLockdown and InCombatLockdown() then return end
    local started = debugprofilestop and debugprofilestop()
    for _ = 1, started and 200 or 25 do
      at = at + 1
      local quest = quests[at]
      if not quest then
        self:SetScript("OnUpdate", nil)
        builder = nil
        db.index = { version = version, items = items }
        return
      end
      pcall(indexQuest, items, quest)
      if started and debugprofilestop() - started > 3 then return end   -- 3 ms a frame
    end
  end)
end

---------------------------------------------------------------------------
-- Can this character do the quest?
---------------------------------------------------------------------------
local function hasBit(mask, bit) return math.floor(mask / 2 ^ bit) % 2 == 1 end

local function sharesBit(a, b)
  for bit = 0, 52 do
    if hasBit(a, bit) and hasBit(b, bit) then return true end
  end
  return false
end

local function forMe(quest)
  local races = questField(quest, "requiredRaces")
  if type(races) == "number" and races > 0 then
    local faction = plain(ask(UnitFactionGroup, "player"), "string")
    local masks = library().Enum and library().Enum.factionRaceMasks
    local mine = masks and faction and masks[faction]
    if type(mine) == "number" and not sharesBit(races, mine) then return false end
    -- The original races' numbers match their bit; Forever's new ones may not.
    local _, _, race = ask(UnitRace, "player")
    race = plain(race, "number")
    if race and race <= 8 and not hasBit(races, race - 1) then return false end
  end
  local classes = questField(quest, "requiredClasses")
  if type(classes) == "number" and classes > 0 then
    local _, _, class = ask(UnitClass, "player")
    class = plain(class, "number")
    if class and not hasBit(classes, class - 1) then return false end
  end
  return true
end

---------------------------------------------------------------------------
-- The quests of an item
---------------------------------------------------------------------------
-- Returns three lists: in your log, not started, completed. Rows are
-- { quest, title, starts, have, need, complete, level }.
local function questsFor(item)
  local log, name = questLog(), itemName(item)
  local current, open, done = {}, {}, {}
  local starts, found = {}, {}

  local function add(quest, isStart)
    if type(quest) ~= "number" or quest <= 0 then return end
    found[quest] = true
    if isStart then starts[quest] = true end
  end

  name = name and name:lower()
  for quest, entry in pairs(log) do
    if (name and entry.items[name]) or entry.special == item then add(quest) end
  end
  add(bagQuests()[item], true)

  local L = library()
  if L then
    add(ask(L.Item.Get, item, "startQuest"), true)
    local related = ask(L.Item.Get, item, "relatedQuests")
    if type(related) == "table" then
      for _, quest in pairs(related) do add(quest) end
    end
    local index = indexReady()
    for quest, tag in (index and index[item] or ""):gmatch("(%d+)(s?)") do
      add(tonumber(quest), tag == "s")
    end
  end

  local titles = {}
  for quest in pairs(found) do
    local entry = log[quest]
    if not entry and onQuest(quest) then entry = readQuest(quest) end
    local row = { quest = quest, starts = starts[quest] }
    if entry then
      local progress = name and entry.items[name]
      row.title = entry.title or questField(quest, "name")
      row.complete = entry.complete
      if progress then row.have, row.need = progress[1], progress[2] end
      current[#current + 1] = row
      if row.title then titles[row.title] = true end
    elseif not db.logOnly then
      row.title = questField(quest, "name") or plain(ask(C_QuestLog and C_QuestLog.GetTitleForQuestID, quest), "string")
      row.level = plain(questField(quest, "requiredLevel"), "number")
      if isCompleted(quest) then
        if row.title then done[#done + 1] = row end
      elseif (row.title or row.starts) and (not L or forMe(quest)) then
        open[#open + 1] = row
      end
    end
  end

  local function order(a, b)
    if (a.starts or false) ~= (b.starts or false) then return a.starts or false end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
    return a.quest < b.quest
  end
  -- Several quests can share a title (one per class, or steps of a chain):
  -- one line is enough, and none when a quest of that name is in your log.
  local function tidy(list)
    table.sort(list, order)
    local out = {}
    for _, row in ipairs(list) do
      if not row.title or not titles[row.title] then
        if row.title then titles[row.title] = true end
        out[#out + 1] = row
      end
    end
    return out
  end
  table.sort(current, order)
  return current, tidy(open), tidy(done)
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function addRow(tip, row, right, r, g, b)
  local label = row.starts and "Starts quest: " or "Quest: "
  local title = row.title or "(name not known yet)"
  tip:AddDoubleLine("|cffffd100" .. label .. "|r" .. title, right, 1, 1, 1, r, g, b)
end

local function addLines(tip, item, dedupe)
  if dedupe then
    if tip.TooltipMasterQIDone == item then return end
    tip.TooltipMasterQIDone = item
  end
  local current, open, done = questsFor(item)
  if #current == 0 and #open == 0 and #done == 0 then return end

  for _, row in ipairs(current) do
    if row.complete then
      addRow(tip, row, "ready to turn in", 0.25, 1, 0.25)
    elseif row.have and row.need and row.need > 0 then
      local enough = row.have >= row.need
      addRow(tip, row, row.have .. "/" .. row.need, enough and 0.25 or 1, enough and 1 or 0.82, enough and 0.25 or 0)
    else
      addRow(tip, row, "in your quest log", 1, 0.82, 0)
    end
  end

  local level = plain(ask(UnitLevel, "player"), "number")
  local all = IsShiftKeyDown and IsShiftKeyDown()
  local shown = all and #open or math.min(#open, MAX_OTHER)
  for i = 1, shown do
    local row = open[i]
    if row.level and level and row.level > level then
      addRow(tip, row, "from level " .. row.level, 1, 0.35, 0.35)
    else
      addRow(tip, row, "not started", 0.6, 0.6, 0.6)
    end
  end
  if #open > shown then
    tip:AddLine("...and " .. (#open - shown) .. " more quests (hold Shift)", 0.6, 0.6, 0.6)
  end

  -- Only worth a line when nothing else needs the item any more.
  if #current == 0 and #open == 0 then
    for i = 1, all and #done or 1 do addRow(tip, done[i], "completed", 0.6, 0.6, 0.6) end
  end
  tip:Show()
end

local function safeAdd(tip, item, dedupe)
  if not tip or type(item) ~= "number" or isSecret(item) or not TM:IsModuleActive(KEY) then return end
  local ok, err = pcall(addLines, tip, item, dedupe)
  if not ok and not ns.qiErrorShown then
    ns.qiErrorShown = true
    TM:Print("Quest Items error: " .. tostring(err))
  end
end

local TIPS = { GameTooltip, ItemRefTooltip }
local wanted = {}
for _, tip in ipairs(TIPS) do wanted[tip] = true end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
    if wanted[tip] and data then safeAdd(tip, data.id) end
  end)
else
  for _, tip in ipairs(TIPS) do
    if tip.HookScript then
      tip:HookScript("OnTooltipSetItem", function(self)
        local _, link = self:GetItem()
        link = plain(link, "string")
        safeAdd(self, link and tonumber(link:match("item:(%d+)")), true)
      end)
      tip:HookScript("OnTooltipCleared", function(self) self.TooltipMasterQIDone = nil end)
    end
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
  "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "BAG_UPDATE_DELAYED" then
    bagsDirty = true
    return
  end
  logDirty, bagsDirty = true, true
  if event == "PLAYER_ENTERING_WORLD" and TM:IsModuleActive(KEY) then
    -- Let the login rush pass first.
    if C_Timer and C_Timer.After then C_Timer.After(8, buildIndex) else buildIndex() end
  end
end)

---------------------------------------------------------------------------
-- /questitems
---------------------------------------------------------------------------
local function onOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end

local function Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "log" then
    db.logOnly = not db.logOnly
    TM:Print("Quest Items: only quests in your quest log: " .. onOff(db.logOnly))
    return
  end
  TM:Print("Quest Items: hover an item to see which quest it belongs to.")
  if not library() then
    TM:Print("  Showing quests in your log and items that start a quest. Install the QuestieDB library to also see quests you don't have yet.")
  elseif builder then
    TM:Print("  QuestieDB found. Its quest items are still being read; this takes a moment, once per version.")
  elseif indexReady() then
    TM:Print("  QuestieDB found: quests you don't have yet are shown too.")
  else
    TM:Print("  QuestieDB found, but not read yet. Reading it now.")
    buildIndex()
  end
  TM:Print("  /questitems log - only show quests in your quest log (now " .. onOff(db.logOnly) .. ")")
end

TM:RegisterModule({
  key = KEY,
  title = "Quest Items",
  notes = "Item tooltips name the quest an item belongs to, with your progress. The QuestieDB library adds quests you don't have yet.",
  slash = "/questitems",
  OnLoad = function(moduleDB, moduleCharDB)
    db = moduleDB
    charDB = moduleCharDB or charDB
    SLASH_TOOLTIPMASTER_QUESTITEMS1 = "/questitems"
    SlashCmdList.TOOLTIPMASTER_QUESTITEMS = Slash
  end,
  OnToggle = function(on)
    if on then buildIndex() end
  end,
})
