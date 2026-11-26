-- Tooltip Master module: Fish Recipe Tips
-- Adds "what can I make with this fish, and where do I learn it" to fish tooltips.
local _, ns = ...
local TM = ns.TM
local KEY = "FishRecipeTips"

local MAX_VENDORS = 2 -- vendors shown before "hold Shift for more"

local PROF_COLOR = { Cooking = "|cffffd100", Alchemy = "|cff40c0ff" }
local GREY, WHITE, GREEN, RESET = "|cff9d9d9d", "|cffffffff", "|cff40ff40", "|r"

local isSecret = TM.IsSecret

-- fish itemID -> list of recipes, sorted by profession then skill
local byFish = {}
for _, r in ipairs(ns.Recipes) do
  for _, reagent in ipairs(r.reagents) do
    local id = reagent[1]
    if ns.Fish[id] then
      byFish[id] = byFish[id] or {}
      table.insert(byFish[id], r)
    end
  end
end
for _, list in pairs(byFish) do
  table.sort(list, function(a, b)
    if a.prof ~= b.prof then return a.prof == "Cooking" end
    if a.skill ~= b.skill then return a.skill < b.skill end
    return a.name < b.name
  end)
end

local function money(copper)
  if not copper or copper <= 0 then return nil end
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = g .. "g" end
  if s > 0 then parts[#parts + 1] = s .. "s" end
  if c > 0 then parts[#parts + 1] = c .. "c" end
  return table.concat(parts, " ")
end

local function itemName(id)
  local name = GetItemInfo and GetItemInfo(id)
  return name or ns.ReagentNames[id] or ("item " .. id)
end

local function playerFaction()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return (f == "Alliance" and "A") or (f == "Horde" and "H") or nil
end

local function vendorText(npcID, price)
  local v = ns.Vendors[npcID]
  if not v then return nil end
  local name, zone, x, y, fac = v[1], v[2], v[3], v[4], v[5]
  local where = x and string.format("%s (%.1f, %.1f)", zone, x, y) or zone
  local tag = (fac == "A" and " [A]") or (fac == "H" and " [H]") or ""
  local cost = money(price)
  return WHITE .. name .. RESET .. tag .. " - " .. where .. (cost and (" - " .. cost) or "")
end

-- Returns a list of "how to learn" lines for a recipe.
local function learnLines(r, showAll)
  local L, out = r.learn, {}
  if L.type == "vendor" then
    local mine, other = {}, {}
    local fac = playerFaction()
    for _, id in ipairs(L.vendors) do
      local v = ns.Vendors[id]
      if v then
        if not fac or v[5] == "N" or v[5] == fac then mine[#mine + 1] = id else other[#other + 1] = id end
      end
    end
    local list = mine
    if showAll then
      list = {}
      for _, id in ipairs(mine) do list[#list + 1] = id end
      for _, id in ipairs(other) do list[#list + 1] = id end
    end
    if #list == 0 then
      out[#out + 1] = "Recipe sold only to the other faction (hold Shift to see vendors)"
    else
      out[#out + 1] = "Buy the recipe from:"
      local shown = showAll and #list or math.min(#list, MAX_VENDORS)
      for i = 1, shown do
        local t = vendorText(list[i], L.price)
        if t then out[#out + 1] = "  " .. t end
      end
      local hidden = #list - shown + (showAll and 0 or #other)
      if hidden > 0 then
        out[#out + 1] = GREY .. "  ...and " .. hidden .. " more (hold Shift)" .. RESET
      end
    end
  elseif L.type == "trainer" then
    local cost = money(L.cost)
    out[#out + 1] = "Learn from any " .. r.prof .. " trainer" .. (cost and (" - " .. cost) or "")
  elseif L.type == "drop" or L.type == "object" then
    out[#out + 1] = L.note
  else
    out[#out + 1] = GREY .. (L.note or "Recipe source unknown.") .. RESET
  end
  return out
end

---------------------------------------------------------------------------------------------------
-- Known recipes (per character)
---------------------------------------------------------------------------------------------------
local RED = "|cffff4040"
local charDB = { known = {} }  -- replaced at load

local function db() return charDB end

-- Forever uses the modern profession system: a learned recipe is a spell the character has
-- (IsPlayerSpell), and the profession window is read through C_TradeSkillUI.
local SKILL_LINE = { Cooking = 185, Alchemy = 171 }

local function markKnownSpell(spell)
  if type(spell) == "number" and not isSecret(spell) then db().known[spell] = true end
end

-- Read the open profession window (backup for IsPlayerSpell).
local function scanWindow()
  if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo then
    for _, id in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
      if not isSecret(id) then
        local info = C_TradeSkillUI.GetRecipeInfo(id)
        if info and info.learned == true then markKnownSpell(id) end
      end
    end
  end
end

-- true if the character has the profession, false if not, nil if it can't be told.
local function hasProfession(prof)
  if GetProfessions and GetProfessionInfo then
    local slots = { GetProfessions() }
    for i = 1, select("#", GetProfessions()) do
      local index = slots[i]
      if index then
        local name, _, _, _, _, _, line = GetProfessionInfo(index)
        if (not isSecret(line) and line == SKILL_LINE[prof]) or (not isSecret(name) and name == prof) then
          return true
        end
      end
    end
    return false
  end
  if GetNumSkillLines and GetSkillLineInfo then
    local collapsed = false
    for i = 1, GetNumSkillLines() do
      local name, isHeader, isExpanded = GetSkillLineInfo(i)
      if isSecret(name) then return nil end
      if name == prof and not isHeader then return true end
      if isHeader and not isExpanded then collapsed = true end
    end
    if not collapsed then return false end
  end
  return nil
end

-- "known" | "unknown" | "noprof" | nil (can't tell)
local function knownState(r)
  local spell = ns.SpellIDs[r.name]
  if not spell then return nil end
  if db().known[spell] then return "known" end
  if IsPlayerSpell then
    local ok, has = pcall(IsPlayerSpell, spell)
    if ok and not isSecret(has) then
      if has then markKnownSpell(spell); return "known" end
      local p = hasProfession(r.prof)
      if p == false then return "noprof" end
      return "unknown"
    end
  end
  if hasProfession(r.prof) == false then return "noprof" end
  return nil
end

-- Event names differ between clients: register each one safely so a missing
-- event can never stop the addon from loading.
local events = CreateFrame("Frame")
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "NEW_RECIPE_LEARNED" }) do
  pcall(events.RegisterEvent, events, ev)
end
events:SetScript("OnEvent", function(_, event, arg)
  if not TM.loaded then return end
  if event == "NEW_RECIPE_LEARNED" then
    markKnownSpell(arg)
  else
    pcall(scanWindow)
  end
end)

-- dish itemID -> recipe that makes it
local byDish = {}
for _, r in ipairs(ns.Recipes) do
  local made = ns.Creates[r.name]
  if made then byDish[made] = r end
end

local function addFishInfo(tip, itemID, dedupe)
  local list, isDish = byFish[itemID], false
  if not list then
    local r = byDish[itemID]
    if not r then return end
    list, isDish = { r }, true
  end
  if dedupe then
    -- old-style OnTooltipSetItem can fire twice for one tooltip; OnTooltipCleared resets this
    if tip.FishRecipeTipsDone == itemID then return end
    tip.FishRecipeTipsDone = itemID
  end

  local showAll = IsShiftKeyDown and IsShiftKeyDown()
  tip:AddLine(" ")
  tip:AddLine(isDish and "Recipe for this item:" or "Recipes using this fish:", 0.4, 0.8, 1)
  for _, r in ipairs(list) do
    local color = PROF_COLOR[r.prof] or WHITE
    -- the known check must never stop the rest of the tooltip
    local okState, state = pcall(knownState, r)
    if not okState then
      if not ns.knownErrorShown then
        ns.knownErrorShown = true
        print("|cffff6060FishRecipeTips known-check error:|r " .. tostring(state))
      end
      state = nil
    end
    local tag
    if state == "known" then tag = GREEN .. " - Known" .. RESET
    elseif state == "unknown" then tag = RED .. " - Not known" .. RESET
    elseif state == "noprof" then tag = GREY .. " - no " .. r.prof .. RESET
    else tag = "" end
    tip:AddDoubleLine(color .. r.name .. RESET .. GREY .. " (" .. r.prof .. " " .. r.skill .. ")" .. RESET .. tag,
                      GREEN .. (r.effect or "") .. RESET)
    -- Reagents: always on a dish; on a fish only when it needs more than one of this fish alone
    if isDish or #r.reagents > 1 or r.reagents[1][2] > 1 then
      local parts = {}
      for _, reagent in ipairs(r.reagents) do
        parts[#parts + 1] = reagent[2] .. "x " .. itemName(reagent[1])
      end
      tip:AddLine("  Needs: " .. table.concat(parts, ", "), 0.8, 0.8, 0.8, true)
    end
    for _, line in ipairs(learnLines(r, showAll)) do
      tip:AddLine("  " .. line, 0.85, 0.85, 0.85, true)
    end
  end
  tip:Show() -- resize to fit the new lines
end

local function safeAdd(tip, itemID, dedupe)
  if isSecret(itemID) or not TM:IsModuleActive(KEY) then return end
  local ok, err = pcall(addFishInfo, tip, itemID, dedupe)
  if not ok and err then
    -- never break the game's tooltip; report once
    if not ns.fishErrorShown then
      ns.fishErrorShown = true
      print("|cffff6060FishRecipeTips error:|r " .. tostring(err))
    end
  end
end

local function clearMark(tip) tip.FishRecipeTipsDone = nil end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
    if data and data.id then safeAdd(tip, data.id) end
  end)
else
  local function onItem(tip)
    local _, link = tip:GetItem()
    if type(link) ~= "string" or isSecret(link) then return end
    local id = tonumber(link:match("item:(%d+)"))
    if id then safeAdd(tip, id, true) end
  end
  for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
    if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", onItem) end
  end
end

for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
  if tip and tip.HookScript then tip:HookScript("OnTooltipCleared", clearMark) end
end

-- /fishrecipe <fish name> prints the same info to chat
local function Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "" then
    print("|cff66ccffFishRecipeTips:|r hover a fish to see its recipes, or type /fishrecipe <fish name>.")
    return
  end
  local found = false
  for id, list in pairs(byFish) do
    local name = itemName(id)
    if name:lower():find(msg, 1, true) then
      found = true
      print("|cff66ccff" .. name .. ":|r")
      for _, r in ipairs(list) do
        print("  " .. (PROF_COLOR[r.prof] or "") .. r.name .. RESET .. " (" .. r.prof .. " " .. r.skill .. ") " .. GREEN .. (r.effect or "") .. RESET)
        for _, line in ipairs(learnLines(r, true)) do print("    " .. line) end
      end
    end
  end
  if not found then print("|cff66ccffFishRecipeTips:|r no fish matching '" .. msg .. "'.") end
end

TM:RegisterModule({
  key = KEY,
  title = "Fish Recipe Tips",
  notes = "Fish and fish-dish tooltips show their Cooking / Alchemy recipes, whether you know them, and where to learn them.",
  standalone = "FishRecipeTips",
  charSv = "FishRecipeTipsCharDB",
  slash = "/fishrecipe",
  OnLoad = function(_, moduleCharDB)
    moduleCharDB.known = moduleCharDB.known or {} -- [recipe spell ID] = true
    charDB = moduleCharDB
    if not TM:IsStandaloneLoaded(KEY) then
      SLASH_TOOLTIPMASTER_FISHRECIPE1 = "/fishrecipe"
      SlashCmdList.TOOLTIPMASTER_FISHRECIPE = Slash
    end
  end,
})
