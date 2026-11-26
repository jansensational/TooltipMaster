-- Tooltip Master - core: saved settings, bundled modules, slash commands.
local ADDON, ns = ...

local TM = {}
ns.TM = TM
TooltipMaster = TM

TM.ADDON = ADDON
TM.PREFIX = "|cff66ccffTooltip Master:|r "
TM.modules = {}      -- ordered list of module definitions
TM.moduleByKey = {}

function TM:Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage(self.PREFIX .. tostring(msg))
end

function TM.IsSecret(v)
  return issecretvalue and issecretvalue(v) or false
end

function TM.IsAddOnLoaded(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
  if IsAddOnLoaded then return IsAddOnLoaded(name) end
  return false
end

local DEFAULTS = {
  manage = true,       -- hide lines from addons switched off below
  revealKey = "ALT",   -- hold to see everything: ALT / CTRL / SHIFT / NONE
  hiddenNote = true,   -- add "N lines hidden" at the bottom
  maxLines = 0,        -- most lines any one addon may add to a tooltip (0 = no limit)
  listAll = false,     -- options list shows every installed addon, not just tooltip ones
}

local function deepCopy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = deepCopy(v) end
  return out
end
TM.deepCopy = deepCopy

---------------------------------------------------------------------------
-- Bundled modules
--   def = { key, title, notes, standalone = "AddonFolderName",
--           sv = "StandaloneSavedVar", charSv = "StandaloneCharSavedVar",
--           OnLoad = function(db, charDB) end,      -- once, at ADDON_LOADED
--           OnSettings = function(parentCategory) end,
--           slash = "/cmd" (shown in options) }
-- A module stays quiet while its standalone addon is also loaded, so you
-- never get the same lines twice.
---------------------------------------------------------------------------
function TM:RegisterModule(def)
  self.modules[#self.modules + 1] = def
  self.moduleByKey[def.key] = def
end

function TM:ModuleSettings(key)
  local m = TooltipMasterDB and TooltipMasterDB.modules[key]
  return m
end

function TM:IsModuleEnabled(key)
  local m = self:ModuleSettings(key)
  return not m or m.enabled ~= false
end

function TM:IsStandaloneLoaded(key)
  local def = self.moduleByKey[key]
  return def and def.standalone and TM.IsAddOnLoaded(def.standalone) or false
end

-- Modules call this at the top of every tooltip hook.
function TM:IsModuleActive(key)
  return self.loaded and self:IsModuleEnabled(key) and not self:IsStandaloneLoaded(key)
end

function TM:SetModuleEnabled(key, on)
  local m = self:ModuleSettings(key)
  if m then m.enabled = on and true or false end
  local def = self.moduleByKey[key]
  if def and def.OnToggle then pcall(def.OnToggle, on) end
end

---------------------------------------------------------------------------
-- Load
---------------------------------------------------------------------------
local function initDB()
  TooltipMasterDB = TooltipMasterDB or {}
  local db = TooltipMasterDB
  for k, v in pairs(DEFAULTS) do
    if db[k] == nil then db[k] = v end
  end
  db.hidden = db.hidden or {}   -- [addon folder] = true -> its lines are hidden
  db.seen = db.seen or {}       -- [addon folder] = lines added (all time)
  db.modules = db.modules or {}

  TooltipMasterCharDB = TooltipMasterCharDB or {}
  local cdb = TooltipMasterCharDB
  cdb.modules = cdb.modules or {}

  for _, def in ipairs(TM.modules) do
    local m = db.modules[def.key] or { enabled = true }
    db.modules[def.key] = m
    if not m.db then
      -- First run: take over the standalone addon's settings if it's loaded.
      local old = def.sv and _G[def.sv]
      m.db = type(old) == "table" and deepCopy(old) or {}
      if type(old) == "table" then m.migrated = true end
    end
    if not cdb.modules[def.key] then
      local old = def.charSv and _G[def.charSv]
      cdb.modules[def.key] = type(old) == "table" and deepCopy(old) or {}
    end
  end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, name)
  if event == "ADDON_LOADED" then
    if name ~= ADDON then return end
    initDB()
    TM.loaded = true
    for _, def in ipairs(TM.modules) do
      if def.OnLoad then
        local ok, err = pcall(def.OnLoad, TooltipMasterDB.modules[def.key].db,
                              TooltipMasterCharDB.modules[def.key])
        if not ok then TM:Print("|cffff6060" .. def.title .. " failed to load:|r " .. tostring(err)) end
      end
    end
    if ns.BuildOptions then
      local ok, err = pcall(ns.BuildOptions)
      if not ok then TM:Print("|cffff6060options failed:|r " .. tostring(err)) end
    end
    self:UnregisterEvent("ADDON_LOADED")
  else
    local dupes = {}
    for _, def in ipairs(TM.modules) do
      if TM:IsStandaloneLoaded(def.key) then dupes[#dupes + 1] = def.title end
    end
    if #dupes > 0 then
      TM:Print("the standalone " .. table.concat(dupes, ", ") ..
        " addon is still enabled, so the built-in copy is paused. Your settings were copied over; " ..
        "disable the standalone addon (/ttm) to use the built-in one.")
    end
  end
end)

---------------------------------------------------------------------------
-- Slash: /ttm (/tooltipmaster)
---------------------------------------------------------------------------
SLASH_TOOLTIPMASTER1 = "/ttm"
SLASH_TOOLTIPMASTER2 = "/tooltipmaster"
SlashCmdList.TOOLTIPMASTER = function(msg)
  local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "beasts" or cmd == "finder" then
    if ns.OpenBeastFinder then ns.OpenBeastFinder(arg) end
  elseif cmd == "who" then
    if ns.PrintOwners then ns.PrintOwners(GameTooltip) end
  elseif cmd == "list" then
    local names = {}
    for addon, n in pairs(TooltipMasterDB.seen) do
      names[#names + 1] = addon .. " (" .. n .. ")" .. (TooltipMasterDB.hidden[addon] and " |cffff6060hidden|r" or "")
    end
    table.sort(names)
    TM:Print("addons seen adding tooltip lines: " .. (#names > 0 and table.concat(names, ", ") or "none yet"))
  elseif cmd == "hide" or cmd == "show" then
    if arg == "" then TM:Print("usage: /ttm " .. cmd .. " <addon folder name>") return end
    TooltipMasterDB.hidden[arg] = (cmd == "hide") or nil
    TM:Print(arg .. " tooltip lines " .. (cmd == "hide" and "|cffff6060hidden|r" or "|cff40ff40shown|r"))
    if ns.RefreshOptions then ns.RefreshOptions() end
  elseif cmd == "on" or cmd == "off" then
    TooltipMasterDB.manage = (cmd == "on")
    TM:Print("line manager " .. (TooltipMasterDB.manage and "|cff40ff40on|r" or "|cffff6060off|r"))
    if ns.RefreshOptions then ns.RefreshOptions() end
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    if not (ns.OpenOptions and ns.OpenOptions()) then
      TM:Print("the options panel isn't available on this client. Try /ttm list, /ttm hide <addon>, /ttm show <addon>.")
    end
  else
    TM:Print("/ttm - options;  /ttm beasts [skill] - Beast Skill Finder;  /ttm who - which addon added each line of the current tooltip;  " ..
      "/ttm list;  /ttm hide <addon>;  /ttm show <addon>;  /ttm on|off - line manager")
  end
end
