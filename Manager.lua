-- Tooltip Master - line manager.
--
-- Every AddLine / AddDoubleLine on the game's tooltips is traced back to the
-- addon that called it (debugstack shows the calling file's AddOns folder).
-- When the tooltip is shown, lines from addons you switched off (or past the
-- per-addon line limit) are removed: the lines below move up into the gap and
-- the tooltip is shrunk to fit. Nothing is replaced or wrapped - only
-- hooksecurefunc post-hooks are used, so Blizzard code is never tainted.
--
-- Safety: if any line that would move holds a "secret" value (this client
-- returns those in combat), or a money frame / inserted frame sits below the
-- first hidden line, the tooltip is left exactly as the game built it.
local ADDON, ns = ...
local TM = ns.TM

local BLIZZARD = "Blizzard"
local BLANK, NOTE = "!blank", "!note"
local OWN = ADDON:lower()
local isSecret = TM.IsSecret

ns.BLIZZARD = BLIZZARD

local states = setmetatable({}, { __mode = "k" })
local function state(tip)
  local s = states[tip]
  if not s then
    s = { owners = {}, gen = 0, hidden = 0 }
    states[tip] = s
  end
  return s
end

---------------------------------------------------------------------------
-- Who called AddLine?
---------------------------------------------------------------------------
local function findOwner()
  if not debugstack then return nil end
  local ok, stack = pcall(debugstack, 2, 20, 0)
  if not ok or type(stack) ~= "string" or isSecret(stack) then return nil end
  for line in stack:gmatch("[^\n]+") do
    -- skip C frames (the secure-hook wrapper) and this file
    if not line:find("[C]", 1, true) and not line:find("TooltipMaster[/\\]Manager%.lua") then
      local addon = line:match("[Aa][Dd][Dd][Oo][Nn][Ss][/\\]([^/\\%]\"]+)[/\\]")
      if not addon then return BLIZZARD end   -- FrameXML / SharedXML / macro
      if addon:lower() == OWN then return ADDON end
      if addon:find("^Blizzard_") then return BLIZZARD end
      return addon
    end
  end
  return nil
end

-- Addon lines Tooltip Master is allowed to remove.
local function isManaged(owner)
  return owner and owner ~= BLIZZARD and owner ~= ADDON and owner ~= BLANK and owner ~= NOTE
end

---------------------------------------------------------------------------
-- Compaction
---------------------------------------------------------------------------
local compacting = false

local function fs(tip, name, side, i) return _G[name .. side .. i] end

local function revealHeld()
  local k = TooltipMasterDB.revealKey
  if k == "ALT" then return IsAltKeyDown()
  elseif k == "CTRL" then return IsControlKeyDown()
  elseif k == "SHIFT" then return IsShiftKeyDown() end
  return false
end

local KEY_LABEL = { ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift" }

local function lineBottom(tip, name, i)
  local L = fs(tip, name, "TextLeft", i)
  local b = L and L:GetBottom()
  local R = fs(tip, name, "TextRight", i)
  if R and R:IsShown() then
    local rb = R:GetBottom()
    if rb and (not b or rb < b) then b = rb end
  end
  return b
end

-- A money frame or inserted frame below `from` is pinned to a line we'd move.
local function framesBelow(tip, name, from)
  for i = 1, (tip.shownMoneyFrames or 0) do
    local mf = _G[name .. "MoneyFrame" .. i]
    if mf and mf:IsShown() then
      local _, rel = mf:GetPoint(1)
      local rn = rel and rel.GetName and rel:GetName()
      local idx = rn and tonumber(rn:match("TextLeft(%d+)$"))
      if not idx or idx >= from then return true end
    end
  end
  if tip.insertedFrames and #tip.insertedFrames > 0 then return true end
  return false
end

local function grab(tip, name, i, owner)
  local L, R = fs(tip, name, "TextLeft", i), fs(tip, name, "TextRight", i)
  if not L then return nil end
  local d = { owner = owner }
  d.lt = L:GetText()
  d.lr, d.lg, d.lb = L:GetTextColor()
  d.lf = L:GetFontObject()
  d.lw = L.CanWordWrap and L:CanWordWrap()
  if R and R:IsShown() then
    d.rt = R:GetText()
    d.rr, d.rg, d.rb = R:GetTextColor()
    d.rf = R:GetFontObject()
  end
  local vals = { d.lt, d.lr, d.lg, d.lb, d.rt, d.rr, d.rg, d.rb }
  for k = 1, 8 do   -- not ipairs: it would stop at the first nil
    if isSecret(vals[k]) then return nil end
  end
  return d
end

local function put(tip, name, i, d)
  local L, R = fs(tip, name, "TextLeft", i), fs(tip, name, "TextRight", i)
  if d.lf then L:SetFontObject(d.lf) end
  L:SetText(d.lt)
  L:SetTextColor(d.lr or 1, d.lg or 1, d.lb or 1)
  if L.SetWordWrap and d.lw ~= nil then L:SetWordWrap(d.lw) end
  L:Show()
  if R then
    if d.rt and d.rt ~= "" then
      if d.rf then R:SetFontObject(d.rf) end
      R:SetText(d.rt)
      R:SetTextColor(d.rr or 1, d.rg or 1, d.rb or 1)
      R:Show()
    else
      R:SetText("")
      R:Hide()
    end
  end
end

local function blank(tip, name, i)
  local L, R = fs(tip, name, "TextLeft", i), fs(tip, name, "TextRight", i)
  if L then L:SetText(""); L:Hide() end
  if R then R:SetText(""); R:Hide() end
end

local function resize(tip, name, s, last)
  local top, b = tip:GetTop(), lineBottom(tip, name, last)
  if top and b and s.pad then
    local h = top - b + s.pad
    if h > 0 then tip:SetHeight(h) end
  end
end

local function compact(tip)
  if compacting or not TM.loaded then return end
  local s = states[tip]
  if not s then return end
  local db = TooltipMasterDB
  local name = tip:GetName()
  local n = tip:NumLines()
  if not name or not n or n < 2 then return end

  local reveal = revealHeld()
  local manage = db.manage
  local cap = db.maxLines or 0
  local keep, counts = {}, {}
  local firstDrop, newlyHidden = nil, 0
  local wouldHide = false

  for i = 1, n do
    local o = s.owners[i]
    local drop = false
    if i > 1 then
      if o == BLANK or o == NOTE then
        drop = true
      elseif manage and isManaged(o) then
        if db.hidden[o] then
          drop = true
        elseif cap > 0 then
          counts[o] = (counts[o] or 0) + 1
          drop = counts[o] > cap
        end
        if drop then
          wouldHide = true
          if reveal then drop = false else newlyHidden = newlyHidden + 1 end
        end
      end
    end
    if drop then firstDrop = firstDrop or i else keep[#keep + 1] = i end
  end
  s.wouldHide = wouldHide
  if not firstDrop then return end

  -- Pad below the last line, measured while the last line is still a real one.
  if s.owners[n] ~= BLANK and s.owners[n] ~= NOTE then
    local lb, tb = lineBottom(tip, name, n), tip:GetBottom()
    if lb and tb and lb - tb >= 0 and lb - tb < 200 then s.pad = lb - tb end
  end
  s.pad = s.pad or 10

  local lastKept = keep[#keep]
  if newlyHidden == 0 and firstDrop > lastKept then
    -- Only our own blank / note slots at the end: just keep the size right.
    local last = (s.owners[lastKept + 1] == NOTE) and lastKept + 1 or lastKept
    resize(tip, name, s, last)
    return
  end

  if framesBelow(tip, name, firstDrop) then return end

  local snap = {}
  for _, i in ipairs(keep) do
    if i > firstDrop then
      local d = grab(tip, name, i, s.owners[i])
      if not d then return end   -- secret value: leave the tooltip alone
      snap[#snap + 1] = d
    end
  end

  compacting = true
  local slot = firstDrop
  for _, d in ipairs(snap) do
    put(tip, name, slot, d)
    s.owners[slot] = d.owner
    slot = slot + 1
  end
  s.hidden = (s.hidden or 0) + newlyHidden
  local last = slot - 1
  if db.hiddenNote and s.hidden > 0 and slot <= n then
    local key = KEY_LABEL[db.revealKey]
    put(tip, name, slot, {
      lt = s.hidden .. (s.hidden == 1 and " line" or " lines") .. " hidden" .. (key and (" - hold " .. key .. " to show") or ""),
      lr = 0.5, lg = 0.5, lb = 0.5,
      lf = GameTooltipTextSmall or nil,
    })
    s.owners[slot] = NOTE
    last = slot
    slot = slot + 1
  end
  for i = slot, n do
    blank(tip, name, i)
    s.owners[i] = BLANK
  end
  compacting = false
  s.compacted = true
  resize(tip, name, s, last)
end

local function safeCompact(tip)
  local ok, err = pcall(compact, tip)
  compacting = false
  if not ok and not ns.compactErrorShown then
    ns.compactErrorShown = true
    TM:Print("|cffff6060line manager error (tooltip left as is):|r " .. tostring(err))
  end
end

---------------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------------
ns.sessionSeen = {}   -- [addon] = lines added this session

local function onAdd(tip)
  if compacting or not TM.loaded then return end
  local s = state(tip)
  local idx = tip:NumLines()
  if not idx or isSecret(idx) then return end
  local o = findOwner() or BLIZZARD
  s.owners[idx] = o
  if isManaged(o) then
    local seen = TooltipMasterDB.seen
    seen[o] = (seen[o] or 0) + 1
    ns.sessionSeen[o] = (ns.sessionSeen[o] or 0) + 1
  end
  -- A line added after we already compacted lands below the blank slots;
  -- tidy up next frame in case the addon doesn't call Show() itself.
  if s.compacted and not s.pending and C_Timer and C_Timer.After then
    s.pending = true
    local gen = s.gen
    C_Timer.After(0, function()
      s.pending = false
      if s.gen == gen and tip:IsShown() then safeCompact(tip) end
    end)
  end
end

local function onCleared(tip)
  local s = state(tip)
  wipe(s.owners)
  s.hidden = 0
  s.compacted = false
  s.wouldHide = false
  s.gen = s.gen + 1
end

ns.managedTooltips = {}
local function manage(tip)
  if not tip or not tip.AddLine or not tip.GetName or not tip:GetName() then return end
  ns.managedTooltips[#ns.managedTooltips + 1] = tip
  hooksecurefunc(tip, "AddLine", onAdd)
  hooksecurefunc(tip, "AddDoubleLine", onAdd)
  hooksecurefunc(tip, "Show", safeCompact)
  if tip.HookScript then tip:HookScript("OnTooltipCleared", onCleared) end
end

for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
  pcall(manage, tip)
end

-- Holding / releasing the reveal key rebuilds the tooltip with or without
-- the hidden lines.
local REVEAL_KEYS = { ALT = { LALT = true, RALT = true }, CTRL = { LCTRL = true, RCTRL = true },
                      SHIFT = { LSHIFT = true, RSHIFT = true } }
local modFrame = CreateFrame("Frame")
pcall(modFrame.RegisterEvent, modFrame, "MODIFIER_STATE_CHANGED")
modFrame:SetScript("OnEvent", function(_, _, key)
  if not TM.loaded then return end
  local keys = REVEAL_KEYS[TooltipMasterDB.revealKey]
  if not keys or not keys[key] then return end
  for _, tip in ipairs(ns.managedTooltips) do
    local s = states[tip]
    if s and tip:IsShown() and s.wouldHide and tip.RefreshData then
      pcall(tip.RefreshData, tip)
    end
  end
end)

-- /ttm who
function ns.PrintOwners(tip)
  local s = states[tip]
  if not tip:IsShown() or not s then
    TM:Print("hover something first, then type /ttm who (bind it to a macro to use while hovering).")
    return
  end
  local name = tip:GetName()
  TM:Print("lines on " .. name .. ":")
  for i = 1, tip:NumLines() do
    local o = s.owners[i] or "(game)"
    if o ~= BLANK then
      local L = fs(tip, name, "TextLeft", i)
      local t = L and L:GetText()
      if t == nil or isSecret(t) then t = "?" end
      t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if #t > 40 then t = t:sub(1, 40) .. "..." end
      DEFAULT_CHAT_FRAME:AddMessage(("  %d. |cffffd100%s|r  %s"):format(i, o, t))
    end
  end
end
