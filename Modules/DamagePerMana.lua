-- Tooltip Master module: Damage per Mana
-- Adds "Damage per Mana" to spell tooltips by reading the spell's mana cost
-- and parsing the damage numbers out of the spell description.

local _, ns = ...
local TM = ns.TM
local KEY = "DamagePerMana"
local DB = {}   -- replaced by TooltipMasterDB.modules.DamagePerMana.db at load
local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

---------------------------------------------------------------------------
-- Settings (saved per account in DB)
---------------------------------------------------------------------------

local DEFAULTS = { damage = true, healing = true, details = true, hideInCombat = false, costPerSecond = false,
                   dps = false, hps = false, rank = false }

local function IsShown(key)
    local db = DB
    if not db or db[key] == nil then return DEFAULTS[key] end
    return db[key]
end

---------------------------------------------------------------------------
-- Line colors (saved in DB.colors)
---------------------------------------------------------------------------

local COLOR_KEYS = { "damage", "healing", "dps", "hps", "cost", "rank", "details" }

local COLOR_DEFAULTS = {
    damage  = { r = 0.40, g = 0.80, b = 1.00 },
    healing = { r = 0.30, g = 1.00, b = 0.40 },
    dps     = { r = 1.00, g = 0.50, b = 0.25 },
    hps     = { r = 0.40, g = 1.00, b = 0.80 },
    cost    = { r = 1.00, g = 0.82, b = 0.00 },
    rank    = { r = 0.85, g = 0.65, b = 1.00 },
    details = { r = 0.60, g = 0.60, b = 0.60 },
}

local COLOR_LABELS = {
    damage  = "Damage per Mana",
    healing = "Healing per Mana",
    dps     = "Damage per Second",
    hps     = "Healing per Second",
    cost    = "Mana per Second",
    rank    = "Efficiency rank",
    details = "Detail lines",
}

local function GetColor(key)
    local saved = DB and DB.colors and DB.colors[key]
    local c = saved or COLOR_DEFAULTS[key]
    return c.r, c.g, c.b
end

---------------------------------------------------------------------------
-- Color swatches shown next to the "Change" buttons in the options panel.
-- Settings rows are pooled and reused, so every button row is checked when
-- it is set up: ours get a visible swatch, everyone else's get it hidden.
---------------------------------------------------------------------------

local activeSwatches = {}   -- [frame] = colorKey

local function GetSwatch(frame)
    if frame.TMDPMSwatch then return frame.TMDPMSwatch end

    local swatch = CreateFrame("Frame", nil, frame)
    swatch:SetSize(20, 20)
    if frame.Button then
        swatch:SetPoint("LEFT", frame.Button, "RIGHT", 8, 0)
    else
        swatch:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    end

    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0, 0, 0, 1)

    local edge = swatch:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", 1, -1)
    edge:SetPoint("BOTTOMRIGHT", -1, 1)
    edge:SetColorTexture(0.8, 0.8, 0.8, 1)

    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    swatch.Fill = fill

    frame.TMDPMSwatch = swatch
    return swatch
end

local function UpdateSwatch(frame, initializer)
    local key = initializer and initializer.tmdpmColorKey
    if key then
        local swatch = GetSwatch(frame)
        swatch.Fill:SetColorTexture(GetColor(key))
        swatch:Show()
        activeSwatches[frame] = key
    else
        if frame.TMDPMSwatch then frame.TMDPMSwatch:Hide() end
        activeSwatches[frame] = nil
    end
end

local function RefreshSwatches()
    for frame, key in pairs(activeSwatches) do
        if frame.TMDPMSwatch then
            frame.TMDPMSwatch.Fill:SetColorTexture(GetColor(key))
        end
    end
end

-- Hide our swatch when a pooled button row is reused by another setting.
if SettingsButtonControlMixin and SettingsButtonControlMixin.Init then
    hooksecurefunc(SettingsButtonControlMixin, "Init", function(frame, initializer)
        pcall(UpdateSwatch, frame, initializer)
    end)
end

local function SetColor(key, r, g, b)
    DB = DB or {}
    DB.colors = DB.colors or {}
    DB.colors[key] = { r = r, g = g, b = b }
    RefreshSwatches()
end

local function ResetColors()
    if DB then DB.colors = {} end
    RefreshSwatches()
end

local function OpenColorPicker(key)
    if not ColorPickerFrame then return false end
    local oldR, oldG, oldB = GetColor(key)

    local function apply()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        SetColor(key, r, g, b)
    end
    local function cancel()
        SetColor(key, oldR, oldG, oldB)
    end

    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = oldR, g = oldG, b = oldB,
            hasOpacity = false,
            swatchFunc = apply,
            cancelFunc = cancel,
        })
    else
        -- Older clients
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = apply
        ColorPickerFrame.cancelFunc = cancel
        ColorPickerFrame.previousValues = { oldR, oldG, oldB }
        ColorPickerFrame:SetColorRGB(oldR, oldG, oldB)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
    return true
end

---------------------------------------------------------------------------
-- Options panel (Esc > Options > AddOns > Damage per Mana)
---------------------------------------------------------------------------

local optionsCategory
local settingObjects = {}

local OPTIONS = {
    { key = "damage",  label = "Show Damage per Mana",
      tooltip = "Add a Damage per Mana line to spell tooltips." },
    { key = "healing", label = "Show Healing per Mana",
      tooltip = "Add a Healing per Mana line to spell tooltips." },
    { key = "dps", label = "Show Damage per Second",
      tooltip = "Show damage per second of cast time. Instant spells use the 1.5 sec global cooldown; channeled spells use the channel duration. Damage over time is counted in full." },
    { key = "hps", label = "Show Healing per Second",
      tooltip = "Show healing per second of cast time. Instant spells use the 1.5 sec global cooldown; channeled spells use the channel duration. Healing over time is counted in full." },
    { key = "costPerSecond", label = "Show Mana per Second",
      tooltip = "Show mana cost per second of cast time. Instant spells use the 1.5 sec global cooldown; channeled spells use the channel duration." },
    { key = "rank", label = "Show efficiency rank",
      tooltip = "Show how the spell ranks against the other mana-costing spells in your spellbook, e.g. \"Damage efficiency: #2 of 9\"." },
    { key = "details", label = "Show detail lines",
      tooltip = "Show the grey \"(avg dmg / mana)\" line under each value." },
    { key = "hideInCombat", label = "Hide in combat",
      tooltip = "Don't add any Damage per Mana lines to tooltips while you are in combat." },
}

local ConfirmResetAll   -- defined below, after SetShown
local ToggleRankWindow  -- defined below, in the rankings section

local function RegisterOptions(parent)
    if not (parent and Settings and Settings.RegisterVerticalLayoutSubcategory and Settings.RegisterAddOnSetting) then
        return
    end

    local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, "Damage per Mana")
    for _, opt in ipairs(OPTIONS) do
        local setting = Settings.RegisterAddOnSetting(
            category,
            "TooltipMaster_DPM_" .. opt.key,   -- unique variable name
            opt.key,                       -- key in DB
            DB,
            type(DEFAULTS[opt.key]),
            opt.label,
            DEFAULTS[opt.key])
        Settings.CreateCheckbox(category, setting, opt.tooltip)
        settingObjects[opt.key] = setting
    end

    -- Color buttons
    if layout and CreateSettingsButtonInitializer then
        if CreateSettingsListSectionHeaderInitializer then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Colors"))
        end
        for _, key in ipairs(COLOR_KEYS) do
            local init = CreateSettingsButtonInitializer(
                COLOR_LABELS[key] .. " color",
                "Change",
                function() OpenColorPicker(key) end,
                "Pick the color for the " .. COLOR_LABELS[key] .. " line.",
                true)
            init.tmdpmColorKey = key
            -- Also draw the swatch from the initializer itself, in case the
            -- mixin hook above isn't available on this client.
            local origInitFrame = init.InitFrame
            if origInitFrame then
                init.InitFrame = function(self, frame)
                    origInitFrame(self, frame)
                    pcall(UpdateSwatch, frame, self)
                end
            end
            layout:AddInitializer(init)
        end
        layout:AddInitializer(CreateSettingsButtonInitializer(
            "Reset colors",
            "Reset",
            ResetColors,
            "Put all line colors back to their defaults.",
            true))
    end

    if layout and CreateSettingsButtonInitializer then
        if CreateSettingsListSectionHeaderInitializer then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Rankings"))
        end
        layout:AddInitializer(CreateSettingsButtonInitializer(
            "Mana efficiency rankings",
            "Open",
            function() ToggleRankWindow(true) end,
            "Open a window that ranks your spells from most to least mana-efficient.",
            true))
    end

    if layout and CreateSettingsButtonInitializer then
        if CreateSettingsListSectionHeaderInitializer then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Reset"))
        end
        layout:AddInitializer(CreateSettingsButtonInitializer(
            "Reset all settings",
            "Reset all",
            function() ConfirmResetAll() end,
            "Put every option and color back to its default.",
            true))
    end

    optionsCategory = category
end

local function SetShown(key, value)
    if settingObjects[key] then
        settingObjects[key]:SetValue(value)   -- keeps the panel in sync
    else
        DB[key] = value
    end
end

local function ResetAll()
    DB = DB or {}
    for key, value in pairs(DEFAULTS) do
        SetShown(key, value)
    end
    ResetColors()
    print("|cff66ccffDamagePerMana:|r All settings reset to defaults.")
end

ConfirmResetAll = function()
    if StaticPopupDialogs and StaticPopup_Show then
        StaticPopupDialogs["TOOLTIPMASTER_DPM_RESET_ALL"] = StaticPopupDialogs["TOOLTIPMASTER_DPM_RESET_ALL"] or {
            text = "Reset all Damage per Mana settings and colors to their defaults?",
            button1 = YES or "Yes",
            button2 = NO or "No",
            OnAccept = ResetAll,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
        StaticPopup_Show("TOOLTIPMASTER_DPM_RESET_ALL")
    else
        ResetAll()
    end
end

local function OpenOptions()
    if optionsCategory and Settings.OpenToCategory then
        Settings.OpenToCategory(optionsCategory:GetID())
        return true
    end
    return false
end

local function Print(msg)
    print("|cff66ccffDamagePerMana:|r " .. msg)
end

local function StateText(on)
    return on and "|cff00ff00on|r" or "|cffff0000off|r"
end

local function Slash(msg)
    local arg
    msg, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
    DB = DB or {}

    if msg == "color" or msg == "colour" then
        local ckey = ({ damage = "damage", dmg = "damage", heal = "healing", healing = "healing",
                        details = "details", detail = "details", cost = "cost", mps = "cost", dps = "dps", hps = "hps", rank = "rank" })[arg]
        if arg == "reset" then
            ResetColors()
            Print("Colors reset to defaults.")
        elseif ckey then
            if not OpenColorPicker(ckey) then
                Print("The color picker isn't available on this client.")
            end
        else
            Print("Usage: /dpm color damage, /dpm color heal, /dpm color dps, /dpm color hps, /dpm color cost, /dpm color rank, /dpm color details, /dpm color reset")
        end
        return
    end

    local key
    if msg == "damage" or msg == "dmg" then
        key = "damage"
    elseif msg == "healing" or msg == "heal" then
        key = "healing"
    elseif msg == "details" or msg == "detail" then
        key = "details"
    elseif msg == "combat" then
        key = "hideInCombat"
    elseif msg == "cost" or msg == "mps" then
        key = "costPerSecond"
    elseif msg == "dps" then
        key = "dps"
    elseif msg == "hps" then
        key = "hps"
    elseif msg == "ranktip" then
        key = "rank"
    end

    local LABELS = { damage = "Damage per Mana", healing = "Healing per Mana", details = "Detail lines",
                     hideInCombat = "Hide in combat", costPerSecond = "Mana per Second",
                     dps = "Damage per Second", hps = "Healing per Second", rank = "Efficiency rank" }

    if msg == "rank" or msg == "ranks" or msg == "rankings" then
        ToggleRankWindow()
    elseif key then
        SetShown(key, not IsShown(key))
        Print(LABELS[key] .. " " .. StateText(IsShown(key)))
    elseif msg == "reset" then
        ConfirmResetAll()
    elseif msg == "options" or msg == "config" then
        if not OpenOptions() then
            Print("The options panel isn't available on this client.")
        end
    else
        Print("Damage per Mana " .. StateText(IsShown("damage"))
            .. ", Healing per Mana " .. StateText(IsShown("healing"))
            .. ", Detail lines " .. StateText(IsShown("details"))
            .. ", Damage per Second " .. StateText(IsShown("dps"))
            .. ", Healing per Second " .. StateText(IsShown("hps"))
            .. ", Mana per Second " .. StateText(IsShown("costPerSecond"))
            .. ", Efficiency rank " .. StateText(IsShown("rank"))
            .. ", Hide in combat " .. StateText(IsShown("hideInCombat")))
        Print("Usage: /dpm damage, /dpm heal, /dpm dps, /dpm hps, /dpm cost, /dpm ranktip, /dpm details, /dpm combat, /dpm color, /dpm rank, /dpm reset, /dpm options")
    end
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function ToNumber(s)
    if not s then return nil end
    s = s:gsub(",", "")          -- "1,234" -> "1234"
    return tonumber(s)
end

local function StripCodes(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("|n", " ")
    text = text:gsub("\n", " ")
    return text
end

---------------------------------------------------------------------------
-- Mana cost
---------------------------------------------------------------------------

local function GetManaCostFromAPI(spellID)
    local getCost = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    if not getCost or not spellID then return nil end
    local costs = getCost(spellID)
    if type(costs) ~= "table" then return nil end
    for _, c in ipairs(costs) do
        if c.type == MANA or c.name == "MANA" then
            local cost = c.cost or c.minCost
            if cost and cost > 0 then return cost end
        end
    end
    return nil
end

local function GetManaCostFromTooltip(tooltip)
    local name = tooltip:GetName()
    if not name then return nil end
    for i = 1, tooltip:NumLines() do
        local fs = _G[name .. "TextLeft" .. i]
        local text = fs and fs:GetText()
        if text and not IsSecret(text) then
            local n = text:match("^(%d[%d,]*) Mana")
            if n then return ToNumber(n) end
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- Reading spell descriptions
--
-- Normalize() makes the wording uniform so the parsers stay simple:
--   lower case, no color codes, "1,234" -> "1234", "25.2" -> "25_2" (so a
--   "." always ends a sentence), minutes -> seconds, and
--   "each second" / "every second" -> "every 1 sec".
---------------------------------------------------------------------------

local NUM = "(%d[%d_]*)"

local function Num(s)
    return s and tonumber((s:gsub("_", "."))) or nil
end

local function Normalize(desc)
    local t = StripCodes(desc)
    t = t:gsub("(%d),(%d%d%d)", "%1%2"):gsub("(%d),(%d%d%d)", "%1%2")
    t = t:gsub("(%d)%.(%d)", "%1_%2")
    t = t:gsub("(sec)%.(%s+%l)", "%1%2"):gsub("(min)%.(%s+%l)", "%1%2")
    t = t:lower()
    t = t:gsub("%f[%a]seconds?%f[%A]", "sec"):gsub("%f[%a]secs%f[%A]", "sec")
    t = t:gsub("%f[%a]minutes?%f[%A]", "min")
    t = t:gsub("(%d+) min%f[%A]", function(n) return (tonumber(n) * 60) .. " sec" end)
    t = t:gsub("%f[%a]each sec%f[%A]", "every 1 sec")
    t = t:gsub("%f[%a]every sec%f[%A]", "every 1 sec")
    t = t:gsub("%f[%a]per sec%f[%A]", "every 1 sec")
    return t
end

-- The sentence around position pos: its start and end.
local function SentenceBounds(text, pos)
    local first, from = 1, 1
    while true do
        local dot = text:find(".", from, true)
        if not dot or dot >= pos then return first, (dot or #text + 1) - 1 end
        first, from = dot + 1, dot + 1
    end
end

-- How many times the amount ending at position e lands. 1 for direct damage
-- and for totals ("40 damage over 12 sec"); duration / interval for ticks
-- ("27 damage every 1 sec for 3 sec", "12 health every 1 sec ... Lasts 5 sec").
-- "nextAmount" is where the next amount in the text starts, if any.
local function TickCount(text, e, nextAmount)
    local first, last = SentenceBounds(text, e)
    local sentence = text:sub(first, last)

    -- "42 damage to an enemy, or 252 healing to an ally, instantly and
    -- every 1 sec for 2 sec": both amounts tick, plus one hit up front.
    local every, dur = sentence:match("instantly and every " .. NUM .. " sec for " .. NUM .. " sec")
    if every then return math.floor(Num(dur) / Num(every) + 0.01) + 1 end

    local after = text:sub(e + 1, math.min(last, (nextAmount or math.huge) - 1))
    local at
    at, _, every = after:find("every " .. NUM .. " sec")
    every = Num(every)
    if not every or every <= 0 then return 1 end
    if after:sub(1, at):find("over %d") then return 1 end   -- already a total

    dur = after:match("every [%d_]+ sec for " .. NUM .. " sec")
        or after:match("every [%d_]+ sec over " .. NUM .. " sec")
        or text:sub(e + 1):match("lasts " .. NUM .. " sec")
        or sentence:match("for " .. NUM .. " sec")
    dur = Num(dur)
    if not dur then return 1 end
    return math.max(1, math.floor(dur / every + 0.01))
end

---------------------------------------------------------------------------
-- Damage
---------------------------------------------------------------------------

-- Words that mean the number in front of them isn't an amount of damage
-- ("5 sec and causes damage", "drains 2 mana per damage absorbed").
local NOT_DAMAGE = {}
for w in ("sec min yard yards yd yds mana health per target targets enemy enemies time times charge charges and or your you all any while when if the"):gmatch("%a+") do
    NOT_DAMAGE[w] = true
end

-- The amount right before the word "damage" at position s, and where it starts.
local function AmountBefore(text, from, s)
    local chunk = text:sub(from, s - 1)
    local at, _, lo, hi, words = chunk:find(NUM .. " to " .. NUM .. "([%a%s]-)$")
    local amount
    if at then
        amount = (Num(lo) + Num(hi)) / 2
    else
        at, _, lo, words = chunk:find("%f[%d_]" .. NUM .. "([%a%s]-)$")
        if not at then return nil end
        amount = Num(lo)
    end
    for w in words:gmatch("%a+") do
        if NOT_DAMAGE[w] then return nil end
    end
    return amount, from + at - 1
end

local function CountsAsDamage(text, at, s, e)
    local first, last = SentenceBounds(text, s)
    local before = text:sub(first, at - 1)
    local after = text:sub(e + 1, last)

    if before:find("weapon damage plus", 1, true) then return false end  -- only part of the hit
    if before:find("repeatedly attacks", 1, true) then return false end  -- Searing Totem: attack speed isn't given
    if after:find("^ taken") or after:find("^ absorbed") then return false end
    if after:find("^ to himself") or after:find("^ to herself") or after:find("^ to yourself") then return false end
    if after:find("^ to the dispeller") then return false end

    -- "Heals the target of 45 damage", "absorbing 44 damage"
    local clause = before:match("[^,]*$")
    clause = (clause:match(".*%sand%s(.*)$") or clause):gsub("health", "")
    return not (clause:find("heal", 1, true) or clause:find("absorb", 1, true))
end

-- "Transfers 12 health every 1 sec from the target to the caster."
-- Returns the total drained and whether the caster gets it.
local function ParseDrain(text)
    local s, e, n = text:find("transfers " .. NUM .. " health")
    if not s then s, e, n = text:find("drains " .. NUM .. " health") end
    if not s then return nil end
    local first, last = SentenceBounds(text, s)
    local sentence = text:sub(first, last)
    local toCaster = sentence:find("to the caster", 1, true) or sentence:find("to you", 1, true)
    return Num(n) * TickCount(text, e), toCaster and true or false
end

local function ParseDamage(desc)
    if not desc or desc == "" then return nil end
    local text = Normalize(desc)

    -- Find every amount first, so ticks are matched to the right one.
    local hits, pos = {}, 1
    while true do
        local s, e = text:find("damage", pos, true)
        if not s then break end
        local amount, at = AmountBefore(text, pos, s)
        if amount then hits[#hits + 1] = { amount = amount, at = at, s = s, e = e } end
        pos = e + 1
    end

    local total, found = 0, false
    for i, h in ipairs(hits) do
        if CountsAsDamage(text, h.at, h.s, h.e) then
            local amount = h.amount
            -- "For each mana drained in this way, the target takes 0.5 damage"
            local drained = text:match("drains " .. NUM .. " mana")
            if drained and text:find("for each mana drained", 1, true) then
                amount = amount * Num(drained)
            end
            total = total + amount * TickCount(text, h.e, hits[i + 1] and hits[i + 1].at)
            found = true
        end
    end

    local drain = ParseDrain(text)
    if drain then total, found = total + drain, true end

    return found and total or nil
end

---------------------------------------------------------------------------
-- Healing
--
--   "Heals a friendly target for 47 to 58."
--   "Heals a friendly target for 87 and another 91 over 21 sec."
--   "Heals the target of 45 damage over 15 sec."
--   "Heals your pet 25 health every 1 sec ... Lasts 5 sec."
--   "...or 374 healing to an ally."
-- plus drains, and spells that heal for a share of their damage.
---------------------------------------------------------------------------

local HEAL_PREFIXES = { "%sfor ", "%sof ", "^%a* " }
local NOT_HEALING = { sec = true, yard = true, yards = true, yd = true, yds = true,
                      total = true, target = true, targets = true, charges = true, times = true }

-- First amount healed in the text after the word "heal", and where it ends.
local function FindHealAmount(rest)
    for _, p in ipairs(HEAL_PREFIXES) do
        local _, e, lo, hi = rest:find(p .. NUM .. " to " .. NUM)
        if e then return (Num(lo) + Num(hi)) / 2, e end
    end
    for _, p in ipairs(HEAL_PREFIXES) do
        local init = 1
        while true do
            local s, e, n = rest:find(p .. NUM, init)
            if not s then break end
            local unit = rest:match("^%s*(%a+)", e + 1)
            if rest:sub(e + 1, e + 1) ~= "%" and not (unit and NOT_HEALING[unit]) then
                return Num(n), e
            end
            if p:sub(1, 1) == "^" then break end
            init = e + 1
        end
    end
    local _, e, n = rest:find("%s" .. NUM .. " health")
    if e then return Num(n), e end
    return nil
end

local function ParseHealing(desc)
    if not desc or desc == "" then return nil end
    local text = Normalize(desc)

    local total, found = 0, false
    local pos = 1
    while true do
        local s, e = text:find("heal", pos, true)
        if not s then break end
        pos = e + 1

        if text:sub(e + 1, e + 2) ~= "th" then   -- not "health"
            local first, last = SentenceBounds(text, s)
            local amount = Num(text:sub(first, s - 1):match("%f[%d_]" .. NUM .. " $"))
            local amountEnd = e
            if not (amount and text:find("^ing to ", e + 1)) then   -- "374 healing to an ally"
                local endInRest
                amount, endInRest = FindHealAmount(text:sub(e + 1, last))
                amountEnd = endInRest and e + endInRest
            end
            if amount then
                total = total + amount * TickCount(text, amountEnd)
                found = true
                local extra = text:sub(amountEnd + 1, last):match("^ and another " .. NUM .. " over ")
                if extra then total = total + Num(extra) end
                pos = math.max(pos, amountEnd + 1)
            end
        end
    end

    local drain, toCaster = ParseDrain(text)
    if drain and toCaster then total, found = total + drain, true end

    -- Healing worked out from the spell's own damage
    local share = Num(text:match("gains " .. NUM .. "%% of the damage caused in health")
        or text:match("healed for " .. NUM .. "%% of the damage it dealt"))
    if not share and text:find("damage caused by [^%.]- heals the caster") then share = 100 end
    if share then
        local dmg = ParseDamage(desc)
        if dmg then total, found = total + dmg * share / 100, true end
    end

    return found and total or nil
end

local function GetDescription(spellID, tooltip)
    if spellID then
        local getDesc = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
        if getDesc then
            local d = getDesc(spellID)
            if d and d ~= "" and not IsSecret(d) then return d end
        end
    end
    -- Fallback: concatenate all tooltip lines
    if not tooltip then return nil end
    local name = tooltip:GetName()
    if not name then return nil end
    local parts = {}
    for i = 2, tooltip:NumLines() do
        local fs = _G[name .. "TextLeft" .. i]
        local text = fs and fs:GetText()
        if text and not IsSecret(text) then parts[#parts + 1] = text end
    end
    return table.concat(parts, " ")
end

---------------------------------------------------------------------------
-- Cast time
--
-- Returns seconds and a short note:
--   cast-time spells -> cast time
--   channeled spells -> channel duration from the description ("over 5 sec",
--                       "Lasts 5 sec")
--   instant spells   -> the 1.5 sec global cooldown
---------------------------------------------------------------------------

local GCD = 1.5

local function TooltipHasLine(tooltip, wanted)
    local name = tooltip:GetName()
    if not name then return false end
    for i = 1, tooltip:NumLines() do
        for _, side in ipairs({ "TextLeft", "TextRight" }) do
            local fs = _G[name .. side .. i]
            local text = fs and fs:GetText()
            if text and not IsSecret(text) and text == wanted then return true end
        end
    end
    return false
end

local function GetCastSeconds(spellID, tooltip, desc)
    local castMS
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        castMS = info and info.castTime
    elseif GetSpellInfo then
        castMS = select(7, GetSpellInfo(spellID))
    end
    if castMS and not IsSecret(castMS) and castMS > 0 then
        return castMS / 1000, nil
    end

    if desc and TooltipHasLine(tooltip, SPELL_CAST_CHANNELED or "Channeled") then
        local text = Normalize(desc)
        local dur = Num(text:match("over " .. NUM .. " sec")
            or text:match("lasts " .. NUM .. " sec")
            or text:match("for " .. NUM .. " sec"))
        if dur and dur > 0 then return dur, "channeled" end
    end

    return GCD, "instant, GCD"
end

---------------------------------------------------------------------------
-- Mana efficiency rankings
--
-- Scans the spellbook for spells that cost mana, works out damage per mana
-- and healing per mana for each, and sorts them best first. The result is
-- cached and rebuilt when your spells or gear change.
---------------------------------------------------------------------------

local rankCache = { dirty = true, time = 0, damage = {}, healing = {} }
local RANK_MAX_AGE = 10   -- seconds; descriptions can change with buffs

local function SpellDisplayName(spellID)
    local name, sub
    if C_Spell and C_Spell.GetSpellName then
        name = C_Spell.GetSpellName(spellID)
    elseif GetSpellInfo then
        name = GetSpellInfo(spellID)
    end
    if C_Spell and C_Spell.GetSpellSubtext then
        sub = C_Spell.GetSpellSubtext(spellID)
    elseif GetSpellSubtext then
        sub = GetSpellSubtext(spellID)
    end
    name = name or ("Spell " .. spellID)
    if sub and sub ~= "" and not IsSecret(sub) then
        return name .. " (" .. sub .. ")"
    end
    return name
end

local function SpellIcon(spellID)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(spellID) end
    if GetSpellTexture then return GetSpellTexture(spellID) end
    return nil
end

local function ForEachSpellbookSpell(fn)
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        local bank = (Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        local spellType = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
        for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
            if line and not line.shouldHide then
                local first = line.itemIndexOffset + 1
                local last = line.itemIndexOffset + line.numSpellBookItems
                for slot = first, last do
                    local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                    if item and item.spellID and not item.isPassive
                       and (not spellType or item.itemType == spellType) then
                        fn(item.spellID)
                    end
                end
            end
        end
    elseif GetNumSpellTabs then
        for i = 1, GetNumSpellTabs() do
            local _, _, offset, numSlots = GetSpellTabInfo(i)
            for slot = offset + 1, offset + numSlots do
                local kind, id = GetSpellBookItemInfo(slot, BOOKTYPE_SPELL or "spell")
                if kind == "SPELL" and id then fn(id) end
            end
        end
    end
end

local function ComputeSpell(spellID)
    local mana = GetManaCostFromAPI(spellID)
    if not mana or mana <= 0 then return nil end
    local desc = GetDescription(spellID, nil)
    return mana, ParseDamage(desc), ParseHealing(desc)
end

local function ByValue(a, b) return a.value > b.value end

local function RebuildRanks()
    local dmgList, healList, seen = {}, {}, {}
    ForEachSpellbookSpell(function(id)
        if seen[id] then return end
        seen[id] = true
        local ok, mana, dmg, heal = pcall(ComputeSpell, id)
        if not ok or not mana then return end
        if dmg and dmg > 0 then
            dmgList[#dmgList + 1] = { id = id, value = dmg / mana, amount = dmg, mana = mana }
        end
        if heal and heal > 0 then
            healList[#healList + 1] = { id = id, value = heal / mana, amount = heal, mana = mana }
        end
    end)
    table.sort(dmgList, ByValue)
    table.sort(healList, ByValue)
    rankCache.damage, rankCache.healing = dmgList, healList
    rankCache.dirty = false
    rankCache.time = GetTime()
end

local function GetRanks()
    if rankCache.dirty or (GetTime() - rankCache.time) > RANK_MAX_AGE then
        pcall(RebuildRanks)
    end
    return rankCache
end

-- Rank of a value within a list. Works for spells that aren't in the
-- spellbook too (e.g. a lower rank on your action bar).
local function FindRank(list, spellID, value)
    local rank, total, inList = 1, #list, false
    for _, e in ipairs(list) do
        if e.id == spellID then
            inList = true
        elseif e.value > value then
            rank = rank + 1
        end
    end
    if not inList then total = total + 1 end
    return rank, total
end

---------------------------------------------------------------------------
-- Rankings window (/dpm rank)
---------------------------------------------------------------------------

local rankWindow
local rankMode = "damage"
local ROW_HEIGHT = 22

local RefreshRankWindow

local function CreateRankRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(360, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)

    row.Rank = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.Rank:SetPoint("LEFT", 2, 0)
    row.Rank:SetWidth(26)
    row.Rank:SetJustifyH("RIGHT")

    row.Icon = row:CreateTexture(nil, "ARTWORK")
    row.Icon:SetSize(18, 18)
    row.Icon:SetPoint("LEFT", 34, 0)

    row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.Name:SetPoint("LEFT", 58, 0)
    row.Name:SetWidth(160)
    row.Name:SetJustifyH("LEFT")
    row.Name:SetWordWrap(false)

    row.Value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.Value:SetPoint("LEFT", 220, 0)
    row.Value:SetWidth(50)
    row.Value:SetJustifyH("RIGHT")

    row.Detail = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.Detail:SetPoint("LEFT", 276, 0)
    row.Detail:SetWidth(82)
    row.Detail:SetJustifyH("RIGHT")

    row:SetScript("OnEnter", function(self)
        if not self.spellID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function CreateRankWindow()
    local f = CreateFrame("Frame", "TooltipMasterDPMRankFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(410, 440)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "TooltipMasterDPMRankFrame")   -- close with Esc

    local title = f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not f.TitleText then title:SetPoint("TOP", 0, -5) end
    title:SetText("Mana Efficiency Rankings")

    local function ModeButton(label, mode, x)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(110, 22)
        b:SetPoint("TOPLEFT", x, -30)
        b:SetText(label)
        b:SetScript("OnClick", function()
            rankMode = mode
            RefreshRankWindow()
        end)
        return b
    end
    f.DamageButton = ModeButton("Damage", "damage", 14)
    f.HealingButton = ModeButton("Healing", "healing", 128)

    -- Column headers, lined up with the row columns (rows start at x = 12)
    local function HeaderText(x, width, justify, text)
        local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", 12 + x, -60)
        fs:SetWidth(width)
        fs:SetJustifyH(justify)
        fs:SetText(text)
        return fs
    end
    HeaderText(2, 26, "RIGHT", "#")
    HeaderText(58, 160, "LEFT", "Spell")
    f.HeaderValue = HeaderText(200, 70, "RIGHT", "")
    f.HeaderDetail = HeaderText(276, 82, "RIGHT", "")

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -76)
    scroll:SetPoint("BOTTOMRIGHT", -32, 12)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(360, 1)
    scroll:SetScrollChild(content)
    f.Content = content
    f.Rows = {}

    f.Empty = content:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.Empty:SetPoint("TOPLEFT", 6, -6)
    f.Empty:SetWidth(340)
    f.Empty:SetJustifyH("LEFT")

    f:SetScript("OnShow", function() RefreshRankWindow() end)
    return f
end

RefreshRankWindow = function()
    if not rankWindow or not rankWindow:IsShown() then return end
    local f = rankWindow
    local list = GetRanks()[rankMode] or {}
    local isDamage = rankMode == "damage"

    f.DamageButton:SetEnabled(not isDamage)
    f.HealingButton:SetEnabled(isDamage)
    f.HeaderValue:SetText(isDamage and "Dmg/Mana" or "Heal/Mana")
    f.HeaderDetail:SetText(isDamage and "Dmg / Mana" or "Heal / Mana")

    local r, g, b = GetColor(isDamage and "damage" or "healing")
    for i, e in ipairs(list) do
        local row = f.Rows[i] or CreateRankRow(f.Content, i)
        f.Rows[i] = row
        row.spellID = e.id
        row.Rank:SetText(i)
        row.Icon:SetTexture(SpellIcon(e.id))
        row.Name:SetText(SpellDisplayName(e.id))
        row.Value:SetText(string.format("%.2f", e.value))
        row.Value:SetTextColor(r, g, b)
        row.Detail:SetText(string.format("%d / %d", math.floor(e.amount + 0.5), e.mana))
        row:Show()
    end
    for i = #list + 1, #f.Rows do f.Rows[i]:Hide() end

    f.Content:SetHeight(math.max(1, #list * ROW_HEIGHT))
    if #list == 0 then
        f.Empty:SetText(isDamage
            and "No mana-costing damage spells found in your spellbook."
            or  "No mana-costing healing spells found in your spellbook.")
        f.Empty:Show()
    else
        f.Empty:Hide()
    end
end

ToggleRankWindow = function(forceShow)
    if not rankWindow then rankWindow = CreateRankWindow() end
    if rankWindow:IsShown() and not forceShow then
        rankWindow:Hide()
    else
        rankCache.dirty = true
        rankWindow:Show()
        RefreshRankWindow()
    end
end

-- Rebuild when spells or gear change.
local rankEvents = CreateFrame("Frame")
for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_TALENT_UPDATE" }) do
    pcall(rankEvents.RegisterEvent, rankEvents, ev)
end
rankEvents:SetScript("OnEvent", function()
    rankCache.dirty = true
    if rankWindow and rankWindow:IsShown() then RefreshRankWindow() end
end)

local function AddDamagePerMana(tooltip, spellID)
    if not spellID or IsSecret(spellID) then return end

    local mana = GetManaCostFromAPI(spellID) or GetManaCostFromTooltip(tooltip)
    if not mana or mana <= 0 then return end

    if IsShown("hideInCombat") and (InCombatLockdown() or UnitAffectingCombat("player")) then
        return
    end

    local showDmg, showHeal = IsShown("damage"), IsShown("healing")
    local showCost = IsShown("costPerSecond")
    local showDps = IsShown("dps")
    local showHps = IsShown("hps")
    local showRank = IsShown("rank")
    if not showDmg and not showHeal and not showCost and not showDps and not showHps and not showRank then return end
    local showDetails = IsShown("details")

    local desc = GetDescription(spellID, tooltip)
    local dmg = (showDmg or showDps or showRank) and ParseDamage(desc) or nil
    local heal = (showHeal or showHps or showRank) and ParseHealing(desc) or nil
    if dmg and dmg <= 0 then dmg = nil end
    if heal and heal <= 0 then heal = nil end

    local castSec, castNote
    if showCost or (showDps and dmg) or (showHps and heal) then
        castSec, castNote = GetCastSeconds(spellID, tooltip, desc)
    end

    local dpmValue = showDmg and dmg or nil
    local hpmValue = showHeal and heal or nil
    local dpsValue = showDps and dmg and castSec and (dmg / castSec) or nil
    local hpsValue = showHps and heal and castSec and (heal / castSec) or nil
    local costValue = showCost and castSec and (mana / castSec) or nil

    local dmgRank, dmgTotal, healRank, healTotal
    if showRank and (dmg or heal) then
        local ranks = GetRanks()
        if dmg then dmgRank, dmgTotal = FindRank(ranks.damage, spellID, dmg / mana) end
        if heal then healRank, healTotal = FindRank(ranks.healing, spellID, heal / mana) end
    end

    if not dpmValue and not hpmValue and not dpsValue and not hpsValue and not costValue
       and not dmgRank and not healRank then return end

    local function Fmt(n)
        n = math.floor(n + 0.5)
        return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
    end

    tooltip:AddLine(" ")
    if dpmValue then
        local r, g, b = GetColor("damage")
        tooltip:AddDoubleLine(
            "Damage per Mana:", string.format("%.2f", dmg / mana),
            r, g, b, r, g, b)
        if showDetails then
            tooltip:AddLine(string.format("(%s avg dmg / %s mana)", Fmt(dmg), mana), GetColor("details"))
        end
    end
    if hpmValue then
        local r, g, b = GetColor("healing")
        tooltip:AddDoubleLine(
            "Healing per Mana:", string.format("%.2f", heal / mana),
            r, g, b, r, g, b)
        if showDetails then
            tooltip:AddLine(string.format("(%s avg heal / %s mana)", Fmt(heal), mana), GetColor("details"))
        end
    end
    if dpsValue then
        local r, g, b = GetColor("dps")
        tooltip:AddDoubleLine(
            "Damage per Second:", string.format("%.1f", dpsValue),
            r, g, b, r, g, b)
        if showDetails then
            local note = castNote and (", " .. castNote) or ""
            tooltip:AddLine(string.format("(%s avg dmg / %.2f sec%s)", Fmt(dmg), castSec, note), GetColor("details"))
        end
    end
    if hpsValue then
        local r, g, b = GetColor("hps")
        tooltip:AddDoubleLine(
            "Healing per Second:", string.format("%.1f", hpsValue),
            r, g, b, r, g, b)
        if showDetails then
            local note = castNote and (", " .. castNote) or ""
            tooltip:AddLine(string.format("(%s avg heal / %.2f sec%s)", Fmt(heal), castSec, note), GetColor("details"))
        end
    end
    if costValue then
        local r, g, b = GetColor("cost")
        tooltip:AddDoubleLine(
            "Mana per Second:", string.format("%.1f", costValue),
            r, g, b, r, g, b)
        if showDetails then
            local note = castNote and (", " .. castNote) or ""
            tooltip:AddLine(string.format("(%s mana / %.2f sec%s)", mana, castSec, note), GetColor("details"))
        end
    end
    if dmgRank or healRank then
        local r, g, b = GetColor("rank")
        if dmgRank then
            tooltip:AddDoubleLine("Damage efficiency:", string.format("#%d of %d", dmgRank, dmgTotal),
                r, g, b, r, g, b)
        end
        if healRank then
            tooltip:AddDoubleLine("Healing efficiency:", string.format("#%d of %d", healRank, healTotal),
                r, g, b, r, g, b)
        end
    end
    tooltip:Show()
end

local function SafeAdd(tooltip, spellID)
    if not TM:IsModuleActive(KEY) then return end
    local ok, err = pcall(AddDamagePerMana, tooltip, spellID)
    if not ok and err then
        -- Swallow errors (e.g. restricted values in combat) so tooltips never break.
    end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    -- Modern client (Retail / Midnight-based clients such as WoW Forever)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        SafeAdd(tooltip, data and data.id)
    end)
    if Enum.TooltipDataType.Macro then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Macro, function(tooltip)
            if tooltip ~= GameTooltip then return end
            local _, spellID = tooltip:GetSpell()
            SafeAdd(tooltip, spellID)
        end)
    end
else
    -- Older clients
    GameTooltip:HookScript("OnTooltipSetSpell", function(tooltip)
        local _, a, b = tooltip:GetSpell()
        SafeAdd(tooltip, b or a)
    end)
end

TM:RegisterModule({
    key = KEY,
    title = "Damage per Mana",
    notes = "Spell tooltips show damage / healing per mana, per second, and an efficiency rank.",
    standalone = "DamagePerMana",
    sv = "DamagePerManaDB",
    slash = "/dpm",
    OnLoad = function(moduleDB)
        DB = moduleDB
        for k, v in pairs(DEFAULTS) do
            if DB[k] == nil then DB[k] = v end
        end
        if not TM:IsStandaloneLoaded(KEY) then
            SLASH_TOOLTIPMASTER_DPM1 = "/dpm"
            SlashCmdList.TOOLTIPMASTER_DPM = Slash
        end
    end,
    OnSettings = function(parent)
        RegisterOptions(parent)
    end,
})