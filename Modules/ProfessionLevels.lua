-- Tooltip Master module: Profession Levels
-- Shows your skill level (e.g. "225") on any action button that holds a
-- profession spell: Cooking, First Aid, Fishing, Smelting, Find Herbs...
-- and on a macro that casts one. "/proflevels max" switches to "225/300".
--
-- Only a FontString is added to each button: nothing secure is touched, so
-- this is safe in combat. Profession data comes from GetProfessions /
-- GetProfessionInfo (the same calls Mealbook and ForeverFishing use here),
-- with the old skill-line list as a fallback.
local _, ns = ...
local TM = ns.TM
local KEY = "ProfessionLevels"
local isSecret = TM.IsSecret

local db = {}

local BUTTONS = {
  { "ActionButton", 12 }, { "BonusActionButton", 12 },
  { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
  { "MultiBarLeftButton", 12 }, { "MultiBarRightButton", 12 },
  { "MultiBar5Button", 12 }, { "MultiBar6Button", 12 },
  { "MultiBar7Button", 12 }, { "MultiBar8Button", 12 },
}

---------------------------------------------------------------------------
-- Which spells belong to which profession, and its level
---------------------------------------------------------------------------
local bySpell, byName = {}, {}   -- spellID / spell name -> { rank, max }

local function spellBookSpell(slot)
  if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
    local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
    local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
    return item and item.spellID
  end
  if GetSpellBookItemInfo then
    local _, id = GetSpellBookItemInfo(slot, BOOKTYPE_SPELL or "spell")
    return id
  end
end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function scanProfessions()
  wipe(bySpell); wipe(byName)
  if GetProfessions and GetProfessionInfo then
    local list = { GetProfessions() }
    for i = 1, select("#", GetProfessions()) do
      local index = list[i]
      if index then
        local ok, name, _, rank, max, numSpells, offset = pcall(GetProfessionInfo, index)
        if ok and name and not isSecret(name) and not isSecret(rank) and rank then
          local info = { rank, max }
          byName[name] = info
          for s = 1, (numSpells or 0) do
            local okS, id = pcall(spellBookSpell, (offset or 0) + s)
            if okS and id and not isSecret(id) then
              bySpell[id] = info
              local n = spellName(id)
              if n and not isSecret(n) then byName[n] = info end
            end
          end
        end
      end
    end
  end
  -- Older skill list: profession names only (the spell is named after it).
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, isHeader, _, rank, _, _, max = GetSkillLineInfo(i)
      if name and not isHeader and not isSecret(name) and not isSecret(rank) and not byName[name] then
        byName[name] = { rank, max }
      end
    end
  end
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
local function slotOf(button)
  if type(button.action) == "number" then return button.action end
  if button.GetPagedID then
    local ok, id = pcall(button.GetPagedID, button)
    if ok and type(id) == "number" then return id end
  end
  if button.GetAttribute then
    local a = button:GetAttribute("action")
    if type(a) == "number" then return a end
  end
end

local function lookup(slot)
  if not slot or not GetActionInfo then return nil end
  local kind, id = GetActionInfo(slot)
  if isSecret(kind) or isSecret(id) then return nil end
  local spellID
  if kind == "spell" then
    spellID = id
  elseif kind == "macro" then
    if GetMacroSpell then spellID = GetMacroSpell(id) end
    -- some clients hand back the macro's spell directly
    if not spellID and type(id) == "number" and bySpell[id] then spellID = id end
  end
  if not spellID or isSecret(spellID) then return nil end
  local info = bySpell[spellID]
  if info then return info end
  local n = spellName(spellID)
  if n and not isSecret(n) then return byName[n] end
end

local function label(button)
  local fs = button.TooltipMasterProfLevel
  if not fs then
    fs = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    fs:SetDrawLayer("OVERLAY", 7)
    fs:SetPoint("BOTTOM", button, "BOTTOM", 0, 3)
    fs:SetTextColor(1, 0.82, 0)
    fs:SetShadowOffset(1, -1)
    button.TooltipMasterProfLevel = fs
  end
  return fs
end

local function updateButton(button, active)
  local info = active and lookup(slotOf(button))
  if info then
    local fs = label(button)
    local rank, max = info[1], info[2]
    if db.showMax and max and max > 0 then
      fs:SetText(rank .. "/" .. max)
    else
      fs:SetText(rank)
    end
    if max and max > 0 and rank >= max then fs:SetTextColor(0.25, 1, 0.25) else fs:SetTextColor(1, 0.82, 0) end
    fs:Show()
  elseif button.TooltipMasterProfLevel then
    button.TooltipMasterProfLevel:Hide()
  end
end

local function updateAll()
  local active = TM:IsModuleActive(KEY)
  if active then pcall(scanProfessions) end
  for _, set in ipairs(BUTTONS) do
    for i = 1, set[2] do
      local button = _G[set[1] .. i]
      if button then pcall(updateButton, button, active) end
    end
  end
end

local pending = false
local function queueUpdate()
  if pending or not TM.loaded then return end
  pending = true
  C_Timer.After(0.2, function() pending = false; updateAll() end)
end

local events = CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
                      "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "SKILL_LINES_CHANGED",
                      "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "CHAT_MSG_SKILL",
                      "TRADE_SKILL_LIST_UPDATE", "UPDATE_MACROS" }) do
  pcall(events.RegisterEvent, events, ev)
end
events:SetScript("OnEvent", queueUpdate)

local function Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "max" then
    db.showMax = not db.showMax
    TM:Print("profession buttons now show " .. (db.showMax and "level/max (225/300)." or "the level only (225)."))
    updateAll()
  else
    TM:Print("/proflevels max - switch between \"225\" and \"225/300\" on profession buttons. " ..
      "Turn the whole thing on or off in /ttm.")
  end
end

TM:RegisterModule({
  key = KEY,
  title = "Profession Levels",
  notes = "Action buttons with a profession spell (Cooking, First Aid, Smelting...) show your skill level.",
  slash = "/proflevels",
  OnLoad = function(moduleDB)
    db = moduleDB
    SLASH_TOOLTIPMASTER_PROFLEVELS1 = "/proflevels"
    SlashCmdList.TOOLTIPMASTER_PROFLEVELS = Slash
  end,
  OnToggle = function() updateAll() end,
})
