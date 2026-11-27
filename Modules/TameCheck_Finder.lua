-- Tooltip Master: Beast Skill Finder (part of the TameCheck module).
-- Pick a pet skill from the drop-down; the list shows every beast that
-- has it, rank by rank, with level, family, rarity and zone. Faster / Slower
-- Attack are listed last: they're the beast's own attack speed, kept when
-- tamed, not a skill that can be taught to another pet.
-- Open with /tamecheck finder, /ttm beasts, or the button in the options.
local _, ns = ...
local TM = ns.TM

local ROW_H = 18
local WIDTH, HEIGHT = 600, 500
local ORANGE, GRAY, GOLD, GREEN = "|cffff9933", "|cff9d9d9d", "|cffffd100", "|cff40ff40"

local frame
local selected          -- skill name, e.g. "Bite"
local onlyTamable = false

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
local skills            -- sorted skill names
local ranksBySkill      -- skill -> { spellID, ... } lowest rank first
local teachersByRank    -- spellID -> { npcID, ... }

local function buildIndex()
  if skills then return end
  skills, ranksBySkill, teachersByRank = {}, {}, {}
  for npcID, b in pairs(ns.TAME_BEASTS or {}) do
    for _, spellID in ipairs(b[7]) do
      local r = ns.TAME_RANKS[spellID]
      if r then
        local list = teachersByRank[spellID]
        if not list then
          list = {}
          teachersByRank[spellID] = list
          ranksBySkill[r[1]] = ranksBySkill[r[1]] or {}
          table.insert(ranksBySkill[r[1]], spellID)
        end
        list[#list + 1] = npcID
      end
    end
  end
  for name, ranks in pairs(ranksBySkill) do
    skills[#skills + 1] = name
    table.sort(ranks, function(a, b) return ns.TAME_RANKS[a][2] < ns.TAME_RANKS[b][2] end)
  end
  -- Real skills alphabetically, then the attack-speed traits.
  table.sort(skills, function(a, b)
    local sa, sb = a:find("Attack$") ~= nil, b:find("Attack$") ~= nil
    if sa ~= sb then return sb end
    return a < b
  end)
  for _, list in pairs(teachersByRank) do
    table.sort(list, function(a, b)
      local A, B = ns.TAME_BEASTS[a], ns.TAME_BEASTS[b]
      if A[3] ~= B[3] then return A[3] < B[3] end
      return A[1] < B[1]
    end)
  end
end

local function playerLevel() return UnitLevel("player") or 60 end

local function zoneText(b)
  local names = {}
  for _, z in ipairs(b[6]) do names[#names + 1] = ns.TAME_ZONES[z] or ("zone " .. z) end
  return table.concat(names, ", ")
end

local function levelText(b)
  local t = (b[3] == b[4]) and tostring(b[3]) or (b[3] .. "-" .. b[4])
  if b[3] > playerLevel() then return ORANGE .. t .. "|r" end
  return t
end

-- Flat list of rows for the current skill: rank headers, then beasts.
local function buildRows()
  local rows = {}
  for _, spellID in ipairs(ranksBySkill[selected] or {}) do
    local r = ns.TAME_RANKS[spellID]
    local beasts = {}
    for _, npcID in ipairs(teachersByRank[spellID]) do
      if not onlyTamable or ns.TAME_BEASTS[npcID][3] <= playerLevel() then
        beasts[#beasts + 1] = npcID
      end
    end
    if #beasts > 0 then
      local head
      if ns.TameIsSpeedRank(spellID) then
        head = GOLD .. (ns.TameSpeedText(spellID) or r[1]) .. "|r"
      else
        head = GOLD .. (ns.TameRankLabel(spellID) or r[1]) .. "|r"
        if r[3] and r[3] > 0 then head = head .. GRAY .. "  -  pet level " .. r[3] .. "|r" end
        if ns.TameIsKnownRank and ns.TameIsKnownRank(spellID) then head = head .. GREEN .. "  (you know this)|r" end
      end
      rows[#rows + 1] = { header = head }
      for _, npcID in ipairs(beasts) do rows[#rows + 1] = { npcID = npcID } end
    end
  end
  return rows
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local Refresh

local function rowTooltip(row)
  local b = row.npcID and ns.TAME_BEASTS[row.npcID]
  if not b then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine(b[1], 1, 1, 1)
  local rarity = ns.TAME_RARITY[b[5]]
  GameTooltip:AddLine("Level " .. levelText(b) .. "  " .. (ns.TAME_FAMILIES[b[2]] or "?") ..
    (rarity and ("  -  " .. rarity) or ""), 0.9, 0.9, 0.9)
  GameTooltip:AddLine(zoneText(b), 0.8, 0.8, 0.8, true)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Skills:", 0.4, 0.8, 1)
  local any, speed = false, nil
  for _, spellID in ipairs(b[7]) do
    local label = ns.TameRankLabel(spellID)
    if label then
      if ns.TameIsSpeedRank(spellID) then
        speed = ns.TameSpeedText(spellID)
      else
        GameTooltip:AddLine("  " .. label, 1, 1, 1)
        any = true
      end
    end
  end
  if not any then GameTooltip:AddLine("  none", 0.6, 0.6, 0.6) end
  if speed then
    GameTooltip:AddLine("Attack speed: " .. speed, 0.4, 0.8, 1)
    GameTooltip:AddLine("Kept by the tamed beast; can't be taught to another pet.", 0.6, 0.6, 0.6, true)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("NPC " .. row.npcID, 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function getRow(i)
  local row = frame.rows[i]
  if row then return row end
  row = CreateFrame("Button", nil, frame.content)
  row:SetHeight(ROW_H)
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  row:SetPoint("RIGHT", frame.content, "RIGHT", 0, 0)
  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)
  row.hl = hl
  local function col(x, w, font)
    local fs = row:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetPoint("LEFT", x, 0)
    if w then fs:SetWidth(w) end
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
  end
  row.name = col(14, 170)
  row.level = col(188, 44)
  row.family = col(236, 84)
  row.zone = col(324)
  row.zone:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  row.head = col(2, nil, "GameFontNormal")
  row.head:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  row:SetScript("OnEnter", rowTooltip)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.rows[i] = row
  return row
end

Refresh = function()
  if not frame or not frame:IsShown() then return end
  frame.pick:SetText((selected or "Choose a pet skill") .. "  v")
  frame.onlyTamable:SetChecked(onlyTamable)
  local rows = selected and buildRows() or {}
  local beasts = 0
  for i, r in ipairs(rows) do
    local row = getRow(i)
    if r.header then
      row.npcID = nil
      row.head:SetText(r.header); row.head:Show()
      row.name:Hide(); row.level:Hide(); row.family:Hide(); row.zone:Hide()
      row.hl:SetAlpha(0)
    else
      beasts = beasts + 1
      local b = ns.TAME_BEASTS[r.npcID]
      local rarity = ns.TAME_RARITY[b[5]]
      row.npcID = r.npcID
      row.head:Hide()
      row.name:SetText(b[1] .. (rarity and (" " .. GOLD .. "(" .. rarity .. ")|r") or ""))
      row.level:SetText(levelText(b))
      row.family:SetText(ns.TAME_FAMILIES[b[2]] or "?")
      row.zone:SetText(zoneText(b))
      row.name:Show(); row.level:Show(); row.family:Show(); row.zone:Show()
      row.hl:SetAlpha(1)
    end
    row:Show()
  end
  for i = #rows + 1, #frame.rows do frame.rows[i]:Hide() end
  frame.content:SetHeight(math.max(1, #rows * ROW_H))
  local isSpeed = selected and selected:find("Attack$")
  if not selected then
    frame.status:SetText("Pick a skill to see every beast that has it.")
  elseif beasts == 0 then
    frame.status:SetText("No beast at or below your level has " .. selected .. ".")
  elseif isSpeed then
    frame.status:SetText(beasts .. (beasts == 1 and " beast has " or " beasts have ") .. selected ..
      ". Attack speed stays with the tamed beast; it can't be taught.  " .. ORANGE .. "Orange|r levels are above yours.")
  else
    frame.status:SetText(beasts .. (beasts == 1 and " beast has " or " beasts have ") .. selected ..
      ".  " .. ORANGE .. "Orange|r levels are above yours.")
  end
end

---------------------------------------------------------------------------
-- Skill drop-down (own menu, so it works whatever drop-down API the client has)
---------------------------------------------------------------------------
local function buildMenu()
  local menu = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetPoint("TOPLEFT", frame.pick, "BOTTOMLEFT", 0, -2)
  if menu.SetBackdrop then
    menu:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    menu:SetBackdropColor(0.05, 0.05, 0.08, 0.97)
  end
  local perCol = math.ceil(#skills / 2)
  local colW = 170
  for i, name in ipairs(skills) do
    local b = CreateFrame("Button", nil, menu)
    b:SetSize(colW, 18)
    local c = math.floor((i - 1) / perCol)
    b:SetPoint("TOPLEFT", 8 + c * colW, -8 - ((i - 1) % perCol) * 18)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.15)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", 4, 0)
    local count = 0
    for _, spellID in ipairs(ranksBySkill[name]) do count = count + #teachersByRank[spellID] end
    if name:find("Attack$") then
      fs:SetText(GRAY .. name .. " (speed)  " .. count .. "|r")   -- not a teachable skill
    else
      fs:SetText(name .. GRAY .. "  " .. count .. "|r")
    end
    b:SetScript("OnClick", function()
      selected = name
      menu:Hide()
      frame.scroll:SetVerticalScroll(0)
      Refresh()
    end)
  end
  menu:SetSize(16 + colW * 2, 16 + perCol * 18)
  menu:Hide()
  return menu
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function build()
  buildIndex()
  frame = CreateFrame("Frame", "TooltipMasterBeastFinder", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  tinsert(UISpecialFrames, "TooltipMasterBeastFinder")   -- close with Esc

  local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if not frame.TitleText then title:SetPoint("TOP", 0, -5) end
  title:SetText("Beast Skill Finder")

  frame.pick = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.pick:SetSize(220, 24)
  frame.pick:SetPoint("TOPLEFT", 14, -32)
  frame.menu = buildMenu()
  frame.pick:SetScript("OnClick", function()
    frame.menu:SetShown(not frame.menu:IsShown())
  end)

  local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb:SetPoint("LEFT", frame.pick, "RIGHT", 16, 0)
  local cbText = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  cbText:SetPoint("LEFT", cb, "RIGHT", 2, 1)
  cbText:SetText("Only beasts I can tame now")
  cb:SetScript("OnClick", function(self) onlyTamable = self:GetChecked() and true or false; Refresh() end)
  frame.onlyTamable = cb

  local function header(x, text)
    local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", 14 + x, -66)
    fs:SetText(text)
  end
  header(14, "Beast"); header(188, "Level"); header(236, "Family"); header(324, "Where")

  local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 14, -82)
  scroll:SetPoint("BOTTOMRIGHT", -34, 32)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(WIDTH - 50, 1)
  scroll:SetScrollChild(content)
  frame.scroll, frame.content, frame.rows = scroll, content, {}

  frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.status:SetPoint("BOTTOMLEFT", 16, 12)
  frame.status:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  frame.status:SetJustifyH("LEFT")

  frame:SetScript("OnShow", function() Refresh() end)
  frame:SetScript("OnHide", function() frame.menu:Hide() end)
end

-- Open the finder, optionally on a skill ("bite", "furious howl").
function ns.OpenBeastFinder(skill)
  if not ns.TAME_BEASTS then return end
  if not frame then build() end
  if skill and skill ~= "" then
    for _, name in ipairs(skills) do
      if name:lower() == skill:lower() or name:lower():find(skill:lower(), 1, true) == 1 then
        selected = name
        break
      end
    end
  end
  frame:Show()
  Refresh()
end

function ns.ToggleBeastFinder()
  if frame and frame:IsShown() then frame:Hide() else ns.OpenBeastFinder() end
end
