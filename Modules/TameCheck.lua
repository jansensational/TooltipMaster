-- Tooltip Master module: TameCheck
-- Adds a "Tamable" / "Not tamable" line to beast tooltips.
--
-- Classic has no direct "is tameable" API. A beast that a hunter can tame
-- has a creature family (Wolf, Cat, Bear...), which UnitCreatureFamily()
-- returns. Beasts without a family (critters, most quest/boss beasts) can't
-- be tamed. Hunters can tame beasts up to their own level.
--
-- Some beasts have a family but still can't be tamed. A built-in list of
-- those lives in TameCheck_Data.lua; add more with /tamecheck add.

local _, ns = ...
local TM = ns.TM
local KEY = "TameCheck"
local BUILTIN = ns.BUILTIN_UNTAMABLE or {}

local GREEN  = "|cff40ff40"
local ORANGE = "|cffff9933"
local GRAY   = "|cff9d9d9d"
local PREFIX = "|cff40c0ffTameCheck:|r "

-- Pet families tamable by hunters (enUS names). WoW Forever adds Fox and
-- calls owls "Bird of Prey"; "Owl" is kept in case the client still uses it.
local TAMABLE_FAMILIES = {
    ["Bat"] = true, ["Bear"] = true, ["Bird of Prey"] = true, ["Boar"] = true,
    ["Carrion Bird"] = true, ["Cat"] = true, ["Crab"] = true,
    ["Crocolisk"] = true, ["Fox"] = true, ["Gorilla"] = true,
    ["Hyena"] = true, ["Owl"] = true, ["Raptor"] = true, ["Scorpid"] = true,
    ["Spider"] = true, ["Tallstrider"] = true, ["Turtle"] = true,
    ["Wind Serpent"] = true, ["Wolf"] = true,
}

local isEnglish = GetLocale() == "enUS" or GetLocale() == "enGB"

-- Saved exception list. Entries are keyed by NPC ID (when added from a
-- target) or by lower-case name (when added by typing a name).
--   db.exceptions[12345]        = "Display Name"
--   db.exceptions["some beast"] = "Some Beast"
local db

local function GetNpcID(unit)
    local guid = UnitGUID(unit)
    if not guid then return nil end
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID)
    end
    return nil
end

local function IsException(unit)
    if not db then return false end
    local npcID = GetNpcID(unit)
    if npcID and db.exceptions[npcID] then return true end
    if npcID and BUILTIN[npcID] and not db.allowed[npcID] then return true end
    local name = UnitName(unit)
    if name and db.exceptions[name:lower()] then return true end
    return false
end

local function GetTameInfo(unit)
    if not UnitExists(unit) or UnitIsPlayer(unit) or UnitPlayerControlled(unit) then
        return nil
    end

    local creatureType = UnitCreatureType(unit)
    local family = UnitCreatureFamily(unit)

    if family then
        -- On enUS, filter out non-hunter families (demons etc.).
        if isEnglish and not TAMABLE_FAMILIES[family] then
            return nil
        end
        if IsException(unit) then
            return GRAY .. "Not tamable|r (exception)"
        end
        local unitLevel = UnitLevel(unit)
        local playerLevel = UnitLevel("player")
        if unitLevel and unitLevel > 0 and unitLevel <= playerLevel then
            return GREEN .. "Tamable|r (" .. family .. ")"
        elseif unitLevel == -1 then
            return ORANGE .. "Tamable|r (" .. family .. ") - level ?? too high"
        else
            return ORANGE .. "Tamable|r (" .. family .. ") - level " .. unitLevel .. " too high"
        end
    end

    -- No family: only label it when we can tell it's a beast.
    if isEnglish and creatureType == "Beast" then
        return GRAY .. "Not tamable|r"
    end
    return nil
end

-- Pet skills the beast knows when tamed (TameCheck_Skills.lua). A rank the
-- hunter already knows is greyed out, when the client can tell.
local SKILL_COLOR = "|cff66ccff"
local function IsKnownRank(spellID)
    if not IsPlayerSpell then return false end
    local ok, known = pcall(IsPlayerSpell, spellID)
    return ok and known == true
end

local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }

-- "Bite 2", "Faster Attack III"; nil for a rank with no name in the data.
function ns.TameRankLabel(spellID)
    local r = ns.TAME_RANKS and ns.TAME_RANKS[spellID]
    if not r then return nil end
    if r[1]:find("Attack$") then return r[1] .. " " .. (ROMAN[r[2]] or r[2]) end
    return r[1] .. " " .. r[2]
end
ns.TameIsKnownRank = IsKnownRank

-- Faster / Slower Attack are the beast's own attack speed, which it keeps
-- when tamed. They are not skills a hunter can learn or teach to another pet.
function ns.TameIsSpeedRank(spellID)
    local r = ns.TAME_RANKS and ns.TAME_RANKS[spellID]
    return r and r[1]:find("Attack$") and true or false
end

-- Seconds per swing for each speed rank (Wowhead's Forever hunter pet data).
local SPEED_SECONDS = {
    ["Faster Attack"] = { 1.7, 1.6, 1.5, 1.4, 1.3, 1.2, 1.0 },
    ["Slower Attack"] = { [2] = 2.5, [3] = 2.7 },
}

-- "1.5 sec (Faster Attack III)"
function ns.TameSpeedText(spellID)
    local r = ns.TAME_RANKS and ns.TAME_RANKS[spellID]
    if not r then return nil end
    local sec = SPEED_SECONDS[r[1]] and SPEED_SECONDS[r[1]][r[2]]
    local label = ns.TameRankLabel(spellID)
    if sec then return string.format("%.1f sec (%s)", sec, label) end
    return label
end

-- Returns the "Skills:" line and the "Attack speed:" line (either may be nil).
local function GetSkillsLines(unit)
    if db and db.showSkills == false then return nil end
    local npcID = GetNpcID(unit)
    local beast = npcID and ns.TAME_BEASTS and ns.TAME_BEASTS[npcID]
    if not beast then return nil end
    local parts, speed = {}, nil
    for _, spellID in ipairs(beast[7]) do
        local label = ns.TameRankLabel(spellID)
        if label then
            if ns.TameIsSpeedRank(spellID) then
                speed = ns.TameSpeedText(spellID)
            elseif IsKnownRank(spellID) then
                parts[#parts + 1] = GRAY .. label .. " (known)|r"
            else
                parts[#parts + 1] = SKILL_COLOR .. label .. "|r"
            end
        end
    end
    local skills = #parts > 0 and ("Skills: " .. table.concat(parts, ", ")) or nil
    local speedLine = speed and ("Attack speed: " .. SKILL_COLOR .. speed .. "|r") or nil
    return skills, speedLine
end

local function OnTooltipUnit(tooltip)
    if tooltip ~= GameTooltip or not TM:IsModuleActive(KEY) then return end
    -- pcall: this client can return "secret" values that error on use.
    local ok, line, skills, speed = pcall(function()
        local _, unit = tooltip:GetUnit()
        if not unit then unit = "mouseover" end
        local tame = GetTameInfo(unit)
        -- Skills only for beasts a hunter can actually tame (not exceptions).
        if tame and not IsException(unit) then
            return tame, GetSkillsLines(unit)
        end
        return tame
    end)
    if ok and line then
        tooltip:AddLine(line)
        if skills then tooltip:AddLine(skills, 1, 1, 1, true) end
        if speed then tooltip:AddLine(speed, 1, 1, 1) end
        tooltip:Show()
    end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnTooltipUnit)
else
    GameTooltip:HookScript("OnTooltipSetUnit", OnTooltipUnit)
end

-- Slash commands ------------------------------------------------------------

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- Resolve what the user means: a typed name, or the current target.
local function ResolveKey(arg)
    if arg and arg ~= "" then
        return arg:lower(), arg
    end
    if not UnitExists("target") or UnitIsPlayer("target") then
        return nil
    end
    local ok, npcID, name = pcall(function()
        return GetNpcID("target"), UnitName("target")
    end)
    if not ok then return nil end
    if npcID then return npcID, name end
    if name then return name:lower(), name end
    return nil
end

local function Describe(key, name)
    if type(key) == "number" then
        return (name or "?") .. " (NPC " .. key .. ")"
    end
    return name or key
end

local function Slash(msg)
    if not db then Print("not loaded yet.") return end
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()

    if cmd == "add" then
        local key, name = ResolveKey(arg)
        if not key then
            Print("target a beast, or type a name: /tamecheck add <name>")
            return
        end
        if type(key) == "number" and BUILTIN[key] then
            db.allowed[key] = nil
            Print(Describe(key, name) .. " is on the built-in list; it's marked untamable again.")
            return
        end
        db.exceptions[key] = name
        Print("added " .. Describe(key, name) .. " to the untamable list.")

    elseif cmd == "remove" or cmd == "del" then
        local key, name = ResolveKey(arg)
        if not key then
            Print("target the beast, or type a name: /tamecheck remove <name>")
            return
        end
        local done = false
        -- Your own entries: by NPC ID, or by name.
        if db.exceptions[key] ~= nil then
            Print("removed " .. Describe(key, db.exceptions[key]) .. ".")
            db.exceptions[key] = nil
            done = true
        elseif type(key) == "number" and name and db.exceptions[name:lower()] ~= nil then
            Print("removed " .. db.exceptions[name:lower()] .. ".")
            db.exceptions[name:lower()] = nil
            done = true
        end
        -- Built-in entries: by NPC ID (targeted), or every ID with that name.
        for id, builtinName in pairs(BUILTIN) do
            local match = (type(key) == "number" and id == key)
                or (type(key) == "string" and builtinName:lower() == key)
            if match and not db.allowed[id] then
                db.allowed[id] = true
                Print("switched off the built-in entry for " .. Describe(id, builtinName) .. ".")
                done = true
            end
        end
        if not done then
            Print("that beast isn't on the list.")
        end

    elseif cmd == "list" then
        local count = 0
        for key, name in pairs(db.exceptions) do
            count = count + 1
            Print("  " .. Describe(key, name))
        end
        if count == 0 then Print("you haven't added any beasts.") end
        local builtin, off = 0, 0
        for id in pairs(BUILTIN) do
            builtin = builtin + 1
            if db.allowed[id] then
                off = off + 1
                Print("  switched off: " .. Describe(id, BUILTIN[id]))
            end
        end
        Print(builtin .. " built-in untamable beasts (" .. off .. " switched off).")

    elseif cmd == "finder" or cmd == "find" then
        if ns.OpenBeastFinder then ns.OpenBeastFinder(arg) end

    elseif cmd == "skills" then
        db.showSkills = (db.showSkills == false)
        Print("pet skills in the tooltip " .. (db.showSkills and "|cff40ff40on|r" or "|cffff6060off|r") .. ".")

    elseif cmd == "clear" then
        wipe(db.exceptions)
        wipe(db.allowed)
        Print("cleared your list and switched all built-in entries back on.")

    else
        Print("commands:")
        Print("  /tamecheck add [name] - mark your target (or a name) untamable")
        Print("  /tamecheck remove [name] - take it off the list (also switches off built-in entries)")
        Print("  /tamecheck list - show your list and built-in count")
        Print("  /tamecheck clear - empty your list and restore all built-in entries")
        Print("  /tamecheck skills - show or hide a beast's pet skills and attack speed")
        Print("  /tamecheck finder [skill] - pick a pet skill and see every beast that has it")
    end
end

TM:RegisterModule({
    key = KEY,
    title = "TameCheck",
    notes = "Beast tooltips say whether a hunter can tame them, their pet skills and their attack speed.",
    standalone = "TameCheck",
    sv = "TameCheckDB",
    slash = "/tamecheck",
    OnLoad = function(moduleDB)
        moduleDB.exceptions = moduleDB.exceptions or {}
        moduleDB.allowed = moduleDB.allowed or {}  -- built-in entries switched off
        db = moduleDB
        if not TM:IsStandaloneLoaded(KEY) then
            SLASH_TOOLTIPMASTER_TAMECHECK1 = "/tamecheck"
            SlashCmdList.TOOLTIPMASTER_TAMECHECK = Slash
        end
    end,
})
