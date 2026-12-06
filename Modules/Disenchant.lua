-- Tooltip Master module: Disenchant
-- Weapon and armor tooltips (green, blue, purple) list the enchanting
-- materials the item can disenchant into, with the chance of each:
--
--   Disenchants into:
--     75%  Strange Dust x4-6
--     15%  Lesser Astral Essence x1-2
--     10%  Small Glimmering Shard
--   Requires Enchanting 25
--
-- Chances are the Classic disenchanting tables (warcraft.wiki.gg,
-- "Disenchanting tables"). When a quantity is a range, each amount in it is
-- equally likely.
local _, ns = ...
local TM = ns.TM
local KEY = "Disenchant"
local isSecret = TM.IsSecret

local db = {}

---------------------------------------------------------------------------
-- Materials
---------------------------------------------------------------------------
local MAT = {
  STRANGE = { 10940, "Strange Dust" },
  SOUL = { 11083, "Soul Dust" },
  VISION = { 11137, "Vision Dust" },
  DREAM = { 11176, "Dream Dust" },
  ILLUSION = { 16204, "Illusion Dust" },
  LMAGIC = { 10938, "Lesser Magic Essence" },
  GMAGIC = { 10939, "Greater Magic Essence" },
  LASTRAL = { 10998, "Lesser Astral Essence" },
  GASTRAL = { 11082, "Greater Astral Essence" },
  LMYSTIC = { 11134, "Lesser Mystic Essence" },
  GMYSTIC = { 11135, "Greater Mystic Essence" },
  LNETHER = { 11174, "Lesser Nether Essence" },
  GNETHER = { 11175, "Greater Nether Essence" },
  LETERNAL = { 16202, "Lesser Eternal Essence" },
  GETERNAL = { 16203, "Greater Eternal Essence" },
  SGLIMMER = { 10978, "Small Glimmering Shard" },
  LGLIMMER = { 11084, "Large Glimmering Shard" },
  SGLOW = { 11138, "Small Glowing Shard" },
  LGLOW = { 11139, "Large Glowing Shard" },
  SRADIANT = { 11177, "Small Radiant Shard" },
  LRADIANT = { 11178, "Large Radiant Shard" },
  SBRILLIANT = { 14343, "Small Brilliant Shard" },
  LBRILLIANT = { 14344, "Large Brilliant Shard" },
  NEXUS = { 20725, "Nexus Crystal" },
}

---------------------------------------------------------------------------
-- Tables: { highest item level, { { mat, chance %, min, max }, ... } }
-- The last row of each table also covers anything above it.
---------------------------------------------------------------------------
local UNCOMMON_ARMOR = {
  { 15, { { MAT.STRANGE, 80, 1, 2 }, { MAT.LMAGIC, 20, 1, 2 } } },
  { 20, { { MAT.STRANGE, 75, 2, 3 }, { MAT.GMAGIC, 20, 1, 2 }, { MAT.SGLIMMER, 5, 1, 1 } } },
  { 25, { { MAT.STRANGE, 75, 4, 6 }, { MAT.LASTRAL, 15, 1, 2 }, { MAT.SGLIMMER, 10, 1, 1 } } },
  { 30, { { MAT.SOUL, 75, 1, 2 }, { MAT.GASTRAL, 20, 1, 2 }, { MAT.LGLIMMER, 5, 1, 1 } } },
  { 35, { { MAT.SOUL, 75, 2, 5 }, { MAT.LMYSTIC, 20, 1, 2 }, { MAT.SGLOW, 5, 1, 1 } } },
  { 40, { { MAT.VISION, 75, 1, 2 }, { MAT.GMYSTIC, 20, 1, 2 }, { MAT.LGLOW, 5, 1, 1 } } },
  { 45, { { MAT.VISION, 75, 2, 5 }, { MAT.LNETHER, 20, 1, 2 }, { MAT.SRADIANT, 5, 1, 1 } } },
  { 50, { { MAT.DREAM, 75, 1, 2 }, { MAT.GNETHER, 20, 1, 2 }, { MAT.LRADIANT, 5, 1, 1 } } },
  { 55, { { MAT.DREAM, 75, 2, 5 }, { MAT.LETERNAL, 20, 1, 2 }, { MAT.SBRILLIANT, 5, 1, 1 } } },
  { 60, { { MAT.ILLUSION, 75, 1, 2 }, { MAT.GETERNAL, 20, 1, 2 }, { MAT.LBRILLIANT, 5, 1, 1 } } },
  { 65, { { MAT.ILLUSION, 75, 2, 5 }, { MAT.GETERNAL, 20, 2, 3 }, { MAT.LBRILLIANT, 5, 1, 1 } } },
}

local UNCOMMON_WEAPON = {
  { 15, { { MAT.LMAGIC, 80, 1, 2 }, { MAT.STRANGE, 20, 1, 2 } } },
  { 20, { { MAT.GMAGIC, 75, 1, 2 }, { MAT.STRANGE, 20, 2, 3 }, { MAT.SGLIMMER, 5, 1, 1 } } },
  { 25, { { MAT.LASTRAL, 75, 1, 2 }, { MAT.STRANGE, 15, 4, 6 }, { MAT.SGLIMMER, 10, 1, 1 } } },
  { 30, { { MAT.GASTRAL, 75, 1, 2 }, { MAT.SOUL, 20, 1, 2 }, { MAT.LGLIMMER, 5, 1, 1 } } },
  { 35, { { MAT.LMYSTIC, 75, 1, 2 }, { MAT.SOUL, 20, 2, 5 }, { MAT.SGLOW, 5, 1, 1 } } },
  { 40, { { MAT.GMYSTIC, 75, 1, 2 }, { MAT.VISION, 20, 1, 2 }, { MAT.LGLOW, 5, 1, 1 } } },
  { 45, { { MAT.LNETHER, 75, 1, 2 }, { MAT.VISION, 20, 2, 5 }, { MAT.SRADIANT, 5, 1, 1 } } },
  { 50, { { MAT.GNETHER, 75, 1, 2 }, { MAT.DREAM, 20, 1, 2 }, { MAT.LRADIANT, 5, 1, 1 } } },
  { 55, { { MAT.LETERNAL, 75, 1, 2 }, { MAT.DREAM, 22, 2, 5 }, { MAT.SBRILLIANT, 3, 1, 1 } } },
  { 60, { { MAT.GETERNAL, 75, 1, 2 }, { MAT.ILLUSION, 22, 1, 2 }, { MAT.LBRILLIANT, 3, 1, 1 } } },
  { 65, { { MAT.GETERNAL, 75, 2, 3 }, { MAT.ILLUSION, 22, 2, 5 }, { MAT.LBRILLIANT, 3, 1, 1 } } },
}

local RARE = {
  { 25, { { MAT.SGLIMMER, 100, 1, 1 } } },
  { 30, { { MAT.LGLIMMER, 100, 1, 1 } } },
  { 35, { { MAT.SGLOW, 100, 1, 1 } } },
  { 40, { { MAT.LGLOW, 100, 1, 1 } } },
  { 45, { { MAT.SRADIANT, 100, 1, 1 } } },
  { 50, { { MAT.LRADIANT, 100, 1, 1 } } },
  { 55, { { MAT.SBRILLIANT, 100, 1, 1 } } },
  { 65, { { MAT.LBRILLIANT, 99.5, 1, 1 }, { MAT.NEXUS, 0.5, 1, 1 } } },
}

local EPIC = {
  { 45, { { MAT.SRADIANT, 100, 2, 4 } } },
  { 50, { { MAT.LRADIANT, 100, 2, 4 } } },
  { 55, { { MAT.SBRILLIANT, 100, 2, 4 } } },
  { 60, { { MAT.NEXUS, 100, 1, 1 } } },
  { 100, { { MAT.NEXUS, 100, 1, 2 } } },
}

-- Enchanting skill needed, by item level (the last row covers the rest).
local SKILL = {
  { 20, 1 }, { 25, 25 }, { 30, 50 }, { 35, 75 }, { 40, 100 },
  { 45, 125 }, { 50, 150 }, { 55, 175 }, { 60, 200 }, { 999, 225 },
}

local function pick(rows, ilvl)
  for _, row in ipairs(rows) do
    if ilvl <= row[1] then return row[2] end
  end
  return rows[#rows][2]
end

local function skillFor(ilvl)
  for _, row in ipairs(SKILL) do
    if ilvl <= row[1] then return row[2] end
  end
end

---------------------------------------------------------------------------
-- Which items can be disenchanted
---------------------------------------------------------------------------
local CLASS_WEAPON, CLASS_ARMOR = 2, 4
local NOT_DE_SLOT = { [""] = true, INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_BAG = true }
local NOT_DE_WEAPON = { [14] = true, [20] = true } -- miscellaneous, fishing poles

local function getInfo(item)
  if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(item) end
  if GetItemInfo then return GetItemInfo(item) end
end

-- Returns the result list and the skill needed, or nil.
local function resultsFor(item)
  local _, _, quality, ilvl, _, _, _, _, equipLoc, _, _, classID, subclassID = getInfo(item)
  if not quality or not ilvl or isSecret(quality) or isSecret(ilvl) then return end
  if quality < 2 or quality > 4 then return end
  if classID ~= CLASS_WEAPON and classID ~= CLASS_ARMOR then return end
  if NOT_DE_SLOT[equipLoc or ""] then return end
  if classID == CLASS_WEAPON and NOT_DE_WEAPON[subclassID] then return end
  if ilvl < 5 then return end

  local list
  if quality == 2 then
    list = pick(classID == CLASS_WEAPON and UNCOMMON_WEAPON or UNCOMMON_ARMOR, ilvl)
  elseif quality == 3 then
    list = pick(RARE, ilvl)
  else
    if ilvl < 40 then return end
    list = pick(EPIC, ilvl)
  end
  return list, skillFor(ilvl)
end

---------------------------------------------------------------------------
-- Your Enchanting skill (nil = you don't have Enchanting)
---------------------------------------------------------------------------
local ENCHANTING_LINE = 333

local function enchantingSkill()
  if GetProfessions and GetProfessionInfo then
    local list = { GetProfessions() }
    for i = 1, select("#", GetProfessions()) do
      local index = list[i]
      if index then
        local ok, name, _, rank, _, _, _, skillLine = pcall(GetProfessionInfo, index)
        if ok and not isSecret(skillLine) and not isSecret(rank)
            and (skillLine == ENCHANTING_LINE or name == "Enchanting") then
          return rank
        end
      end
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, isHeader, _, rank = GetSkillLineInfo(i)
      if name == "Enchanting" and not isHeader and not isSecret(rank) then return rank end
    end
  end
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function icon(id)
  local tex = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
    or (GetItemIcon and GetItemIcon(id))
  return tex and ("|T" .. tex .. ":0|t ") or ""
end

local function pct(chance)
  if chance == math.floor(chance) then return chance .. "%" end
  return string.format("%.1f%%", chance)
end

local function amount(lo, hi)
  if hi > lo then return " x" .. lo .. "-" .. hi end
  if lo > 1 then return " x" .. lo end
  return ""
end

local function addLines(tip, item, dedupe)
  if dedupe then
    if tip.TooltipMasterDEDone == item then return end
    tip.TooltipMasterDEDone = item
  end
  local list, skill = resultsFor(item)
  if not list then return end

  local mySkill = enchantingSkill()
  if db.onlyEnchanters and not mySkill then return end

  tip:AddLine("Disenchants into:", 0.75, 0.55, 1)
  for _, r in ipairs(list) do
    local mat, chance, lo, hi = r[1], r[2], r[3], r[4]
    tip:AddDoubleLine("  " .. icon(mat[1]) .. mat[2] .. amount(lo, hi), pct(chance),
      1, 1, 1, 1, 0.82, 0)
  end
  if db.showSkill ~= false and skill then
    local r, g, b = 0.6, 0.6, 0.6
    if mySkill and mySkill < skill then r, g, b = 1, 0.25, 0.25 end
    tip:AddLine("Requires Enchanting " .. skill, r, g, b)
  end
  tip:Show()
end

local function safeAdd(tip, item, dedupe)
  if not item or isSecret(item) or not TM:IsModuleActive(KEY) then return end
  local ok, err = pcall(addLines, tip, item, dedupe)
  if not ok and not ns.deErrorShown then
    ns.deErrorShown = true
    TM:Print("Disenchant error: " .. tostring(err))
  end
end

local TIPS = { GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
    if data and data.id then safeAdd(tip, data.id) end
  end)
else
  local function onItem(tip)
    local _, link = tip:GetItem()
    if type(link) ~= "string" or isSecret(link) then return end
    safeAdd(tip, link, true)
  end
  for _, tip in ipairs(TIPS) do
    if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", onItem) end
  end
end

for _, tip in ipairs(TIPS) do
  if tip and tip.HookScript then
    tip:HookScript("OnTooltipCleared", function(t) t.TooltipMasterDEDone = nil end)
  end
end

---------------------------------------------------------------------------
-- /dechance
---------------------------------------------------------------------------
local function onOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end

local function Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "enchanter" then
    db.onlyEnchanters = not db.onlyEnchanters
    TM:Print("Disenchant lines only for characters with Enchanting: " .. onOff(db.onlyEnchanters))
  elseif msg == "skill" then
    db.showSkill = db.showSkill == false
    TM:Print("\"Requires Enchanting\" line: " .. onOff(db.showSkill ~= false))
  else
    TM:Print("Disenchant: hover a green, blue or purple weapon or armor piece to see what it disenchants into.")
    TM:Print("  /dechance enchanter - only show it on characters with Enchanting (now " .. onOff(db.onlyEnchanters) .. ")")
    TM:Print("  /dechance skill - show the \"Requires Enchanting\" line (now " .. onOff(db.showSkill ~= false) .. ")")
  end
end

TM:RegisterModule({
  key = KEY,
  title = "Disenchant",
  notes = "Weapon and armor tooltips list the enchanting materials they disenchant into, with the chance of each.",
  slash = "/dechance",
  OnLoad = function(moduleDB)
    db = moduleDB
    SLASH_TOOLTIPMASTER_DECHANCE1 = "/dechance"
    SlashCmdList.TOOLTIPMASTER_DECHANCE = Slash
  end,
})
