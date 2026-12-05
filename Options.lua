-- Tooltip Master - options panel (Esc > Options > AddOns > Tooltip Master)
local ADDON, ns = ...
local TM = ns.TM

local panel, category
local ROW_H = 34

local function GetNumAddOnsCompat()
  if C_AddOns and C_AddOns.GetNumAddOns then return C_AddOns.GetNumAddOns() end
  return GetNumAddOns and GetNumAddOns() or 0
end

local function GetAddOnInfoCompat(i)
  if C_AddOns and C_AddOns.GetAddOnInfo then return C_AddOns.GetAddOnInfo(i) end
  return GetAddOnInfo(i)
end

local function DisableAddOnCompat(name)
  if C_AddOns and C_AddOns.DisableAddOn then
    pcall(C_AddOns.DisableAddOn, name)   -- all characters
  elseif DisableAddOn then
    DisableAddOn(name)
  end
end

local function bundledStandalone(name)
  for _, def in ipairs(TM.modules) do
    if def.standalone == name then return def end
  end
end

-- Which installed addons go in the list: any that has added tooltip lines,
-- any whose title or notes mention tooltips, any you've hidden - or all of
-- them when "List every installed addon" is ticked.
local function collectAddons()
  local db = TooltipMasterDB
  local list = {}
  for i = 1, GetNumAddOnsCompat() do
    local name, title, notes = GetAddOnInfoCompat(i)
    if name and name ~= ADDON and not name:find("^Blizzard_") then
      local text = ((title or "") .. " " .. (notes or "")):lower()
      local seen = db.seen[name]
      local mentions = text:find("tooltip", 1, true) or text:find("tool tip", 1, true)
      if db.listAll or seen or mentions or db.hidden[name] then
        list[#list + 1] = {
          name = name, title = title or name, notes = notes,
          seen = seen or 0, session = ns.sessionSeen[name] or 0,
          loaded = TM.IsAddOnLoaded(name), mentions = mentions,
        }
      end
    end
  end
  -- Addons that added lines but aren't in the addon list (renamed folders etc.)
  for name, n in pairs(db.seen) do
    local found = false
    for _, e in ipairs(list) do if e.name == name then found = true break end end
    if not found then
      list[#list + 1] = { name = name, title = name, seen = n, session = ns.sessionSeen[name] or 0, loaded = TM.IsAddOnLoaded(name) }
    end
  end
  table.sort(list, function(a, b)
    if (a.seen > 0) ~= (b.seen > 0) then return a.seen > 0 end
    if a.loaded ~= b.loaded then return a.loaded end
    return a.name:lower() < b.name:lower()
  end)
  return list
end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
local function Check(parent, label, tip, onClick)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
  cb.label:SetText(label)
  cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
  if tip then
    cb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(label, 1, 1, 1)
      GameTooltip:AddLine(tip, nil, nil, nil, true)
      GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return cb
end

local function Button(parent, text, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 22)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function Header(parent, text, y)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("TOPLEFT", 16, y)
  fs:SetText(text)
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 0.82, 0, 0.25)
  line:SetHeight(1)
  line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
  line:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
  return fs
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
local REVEAL_ORDER = { "ALT", "CTRL", "SHIFT", "NONE" }
local REVEAL_TEXT = { ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift", NONE = "None" }

local Refresh

local function build()
  panel = CreateFrame("Frame")
  panel.name = "Tooltip Master"
  panel:Hide()

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("Tooltip Master")
  local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  sub:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  sub:SetJustifyH("LEFT")
  sub:SetText("Your tooltip addons in one place, plus a switch for every addon that writes into tooltips. " ..
    "Changes apply the next time a tooltip opens.  /ttm who lists who added each line.")

  -- General ---------------------------------------------------------------
  Header(panel, "Line manager", -64)
  local db = function() return TooltipMasterDB end

  panel.manage = Check(panel, "Hide lines from addons switched off below",
    "Untick to let every addon add its lines again, without losing your choices.",
    function(on) db().manage = on end)
  panel.manage:SetPoint("TOPLEFT", 16, -82)

  panel.note = Check(panel, "Say how many lines were hidden",
    "Adds a small grey \"3 lines hidden\" line at the bottom of the tooltip.",
    function(on) db().hiddenNote = on end)
  panel.note:SetPoint("TOPLEFT", 16, -106)

  panel.reveal = Button(panel, "", 150, function()
    local cur = db().revealKey
    local nextKey = "ALT"
    for i, k in ipairs(REVEAL_ORDER) do
      if k == cur then nextKey = REVEAL_ORDER[i % #REVEAL_ORDER + 1] end
    end
    db().revealKey = nextKey
    Refresh()
  end)
  panel.reveal:SetPoint("TOPLEFT", 340, -82)
  panel.revealLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.revealLabel:SetPoint("LEFT", panel.reveal, "RIGHT", 8, 0)
  panel.revealLabel:SetText("hold to see hidden lines")

  panel.capLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  panel.capLabel:SetPoint("TOPLEFT", 340, -112)
  local minus = Button(panel, "-", 24, function()
    db().maxLines = math.max(0, (db().maxLines or 0) - 1); Refresh()
  end)
  local plus = Button(panel, "+", 24, function()
    db().maxLines = math.min(40, (db().maxLines or 0) + 1); Refresh()
  end)
  minus:SetPoint("LEFT", panel.capLabel, "RIGHT", 8, 0)
  plus:SetPoint("LEFT", minus, "RIGHT", 2, 0)
  plus:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Max lines per addon", 1, 1, 1)
    GameTooltip:AddLine("Each addon may add at most this many lines to one tooltip; the rest are hidden. 0 = no limit. " ..
      "Spacer lines count. Doesn't apply to Tooltip Master's own modules.", nil, nil, nil, true)
    GameTooltip:Show()
  end)
  plus:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Bundled modules -------------------------------------------------------
  Header(panel, "Built-in addons", -142)
  panel.moduleRows = {}
  for i, def in ipairs(TM.modules) do
    local y = -160 - (i - 1) * 30
    local cb = Check(panel, def.title, def.notes .. (def.slash and ("  Chat command: " .. def.slash) or ""),
      function(on) TM:SetModuleEnabled(def.key, on); Refresh() end)
    cb:SetPoint("TOPLEFT", 16, y)
    local status = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    status:SetPoint("TOPLEFT", 200, y - 6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")
    cb.status = status
    cb.def = def
    panel.moduleRows[i] = cb
  end
  local modBottom = -160 - #TM.modules * 30

  panel.disableStandalone = Button(panel, "Disable standalone copies and reload", 260, function()
    for _, def in ipairs(TM.modules) do
      if TM:IsStandaloneLoaded(def.key) then DisableAddOnCompat(def.standalone) end
    end
    ReloadUI()
  end)
  panel.disableStandalone:SetPoint("TOPLEFT", 20, modBottom - 2)

  local finder = Button(panel, "Beast Skill Finder", 150, function()
    if ns.OpenBeastFinder then ns.OpenBeastFinder() end
  end)
  finder:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, modBottom - 2)

  -- Every tooltip addon ---------------------------------------------------
  local listTop = modBottom - 36
  Header(panel, "Installed tooltip addons", listTop)
  panel.listAll = Check(panel, "List every installed addon",
    "Normally the list shows addons seen adding tooltip lines, plus addons whose description mentions tooltips. " ..
    "Addons only show up as \"seen\" after they've added a line, so hover a few things first.",
    function(on) db().listAll = on; Refresh() end)
  panel.listAll:SetPoint("TOPLEFT", 16, listTop - 18)
  local allOn = Button(panel, "Show all", 90, function() wipe(db().hidden); Refresh() end)
  allOn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -112, listTop - 18)
  local allOff = Button(panel, "Hide all", 90, function()
    for _, e in ipairs(collectAddons()) do db().hidden[e.name] = true end
    Refresh()
  end)
  allOff:SetPoint("LEFT", allOn, "RIGHT", 4, 0)

  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 16, listTop - 46)
  scroll:SetPoint("BOTTOMRIGHT", -34, 40)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(560, 1)
  scroll:SetScrollChild(content)
  scroll:SetScript("OnSizeChanged", function(self, w) content:SetWidth(math.max(200, w)) end)
  panel.content = content
  panel.rows = {}
  panel.empty = content:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  panel.empty:SetPoint("TOPLEFT", 4, -4)
  panel.empty:SetText("No tooltip addons seen yet - hover a few items, spells and mobs, then come back.")


  -- Feedback note
  local feedback = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  feedback:SetPoint("BOTTOMLEFT", 16, 12)
  feedback:SetPoint("BOTTOMRIGHT", -16, 12)
  feedback:SetJustifyH("LEFT")
  feedback:SetTextColor(0.75, 0.75, 0.75)
  -- No download sites named: Wago's Developer Agreement forbids promoting another
  -- brand or service inside an addon.
  feedback:SetText("Enjoying Tooltip Master? Please leave a constructive comment for "
    .. "|cffffd100JeanBob Eerste|r on the page you downloaded it from - it helps make it better.")

  panel:SetScript("OnShow", function() Refresh() end)
end

local function addonRow(i)
  local row = panel.rows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, panel.content)
  row:SetHeight(ROW_H)
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  row:SetPoint("RIGHT", panel.content, "RIGHT", 0, 0)
  row.cb = Check(row, "", nil, function(on)
    TooltipMasterDB.hidden[row.addon] = (not on) or nil
    Refresh()
  end)
  row.cb:SetPoint("TOPLEFT", 0, -2)
  row.cb.label:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  row.cb.label:SetJustifyH("LEFT")
  row.cb.label:SetWordWrap(false)
  row.info = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.info:SetPoint("TOPLEFT", 28, -20)
  row.info:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  row.info:SetJustifyH("LEFT")
  row.info:SetWordWrap(false)
  row.cb:SetScript("OnEnter", function(self)
    if not row.notes or row.notes == "" then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(row.titleText or row.addon, 1, 1, 1)
    GameTooltip:AddLine(row.notes, nil, nil, nil, true)
    GameTooltip:Show()
  end)
  row.cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  panel.rows[i] = row
  return row
end

Refresh = function()
  if not panel or not TooltipMasterDB then return end
  local db = TooltipMasterDB
  panel.manage:SetChecked(db.manage)
  panel.note:SetChecked(db.hiddenNote)
  panel.listAll:SetChecked(db.listAll)
  panel.reveal:SetText("Reveal key: " .. (REVEAL_TEXT[db.revealKey] or "Alt"))
  panel.capLabel:SetText("Max lines per addon: " .. ((db.maxLines or 0) > 0 and db.maxLines or "no limit"))

  local anyStandalone = false
  for _, cb in ipairs(panel.moduleRows) do
    local def = cb.def
    cb:SetChecked(TM:IsModuleEnabled(def.key))
    if TM:IsStandaloneLoaded(def.key) then
      anyStandalone = true
      cb.status:SetText("|cffff9933Paused: the standalone " .. def.standalone .. " addon is still enabled.|r")
    elseif TM:IsModuleEnabled(def.key) then
      cb.status:SetText(def.notes)
    else
      cb.status:SetText("Off")
    end
  end
  panel.disableStandalone:SetShown(anyStandalone)

  local list = collectAddons()
  for i, e in ipairs(list) do
    local row = addonRow(i)
    row.addon, row.notes, row.titleText = e.name, e.notes, e.title
    row.cb:SetChecked(not db.hidden[e.name])
    row.cb.label:SetText(e.title .. (e.title ~= e.name and ("  |cff808080(" .. e.name .. ")|r") or ""))
    local bits = {}
    if not e.loaded then bits[#bits + 1] = "not loaded" end
    if e.seen > 0 then
      bits[#bits + 1] = e.session .. " lines this session, " .. e.seen .. " in total"
    elseif e.mentions then
      bits[#bits + 1] = "mentions tooltips; no lines seen yet"
    else
      bits[#bits + 1] = "no tooltip lines seen"
    end
    if bundledStandalone(e.name) then bits[#bits + 1] = "also built into Tooltip Master" end
    if db.hidden[e.name] then bits[#bits + 1] = "|cffff6060lines hidden|r" end
    row.info:SetText(table.concat(bits, "  -  "))
    row:Show()
  end
  for i = #list + 1, #panel.rows do panel.rows[i]:Hide() end
  panel.content:SetHeight(math.max(1, #list * ROW_H))
  panel.empty:SetShown(#list == 0)
end

ns.RefreshOptions = function() if panel and panel:IsShown() then Refresh() end end

function ns.BuildOptions()
  build()
  if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, "Tooltip Master")
    for _, def in ipairs(TM.modules) do
      if def.OnSettings then pcall(def.OnSettings, category) end
    end
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end
end

function ns.OpenOptions()
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
    return true
  elseif panel and InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)
    return true
  end
  return false
end
