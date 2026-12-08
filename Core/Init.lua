-------------------------------------------------------------------------------
--  Better Native Frames - Core
--  Namespace, saved settings, login callbacks, combat-safe queue, caught
--  errors, reload prompt, slash command.
-------------------------------------------------------------------------------
local ADDON, ns = ...

ns.NAME = "Better Native Frames"

-- the version the packager writes into the toc; "dev" when run from the source
do
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = get and get(ADDON, "Version")
    ns.VERSION = (type(v) == "string" and v ~= "" and not v:find("^@")) and v or "dev"
end

function ns.Print(msg, ...)
    print("|cffffd200" .. ns.NAME .. "|r: " .. string.format(msg, ...))
end

-------------------------------------------------------------------------------
--  Caught errors: work on Blizzard's frames runs through ns.Try, so one frame
--  this client builds differently can't break the rest. Each different error
--  is kept once (with a count) for /bnf debug.
-------------------------------------------------------------------------------
ns.errors, ns.errorOrder = {}, {}

function ns.Try(what, fn, ...)
    local ok, a, b = pcall(fn, ...)
    if ok then return true, a, b end
    local line = ("%s: %s"):format(tostring(what), tostring(a))
    if not ns.errors[line] then
        ns.errorOrder[#ns.errorOrder + 1] = line
        if ns.db and ns.db.debug then ns.Print("|cffff6060error|r %s", line) end
    end
    ns.errors[line] = (ns.errors[line] or 0) + 1
    return false, a
end

-------------------------------------------------------------------------------
--  Combat queue: work only allowed out of combat waits for
--  PLAYER_REGEN_ENABLED. Keyed, so repeats collapse into one.
-------------------------------------------------------------------------------
local queued, queueOrder = {}, {}
function ns.RunOutOfCombat(key, fn)
    if not InCombatLockdown() then
        fn()
        return
    end
    if not queued[key] then queueOrder[#queueOrder + 1] = key end
    queued[key] = fn
end

-------------------------------------------------------------------------------
--  "Blocked from an action only available to the Blizzard UI": not a Lua
--  error, so nothing else says which call it was. Keep the call and where it
--  came from (saved, so it survives a reload) for /bnf debug.
-------------------------------------------------------------------------------
local refused = CreateFrame("Frame")
refused:RegisterEvent("ADDON_ACTION_FORBIDDEN")
refused:RegisterEvent("ADDON_ACTION_BLOCKED")
refused:SetScript("OnEvent", function(_, event, addon, func)
    if addon ~= ADDON or not ns.db then return end
    ns.db.refused = ns.db.refused or {}
    local log = ns.db.refused
    log[#log + 1] = ("%s | %s | %s | combat=%s | %s"):format(date("%m/%d %H:%M:%S"), event, tostring(func),
        tostring(InCombatLockdown()), debugstack and debugstack(2, 10, 0) or "")
    while #log > 20 do table.remove(log, 1) end
end)

-------------------------------------------------------------------------------
--  Modules register what runs at PLAYER_LOGIN. One failing doesn't stop the rest.
-------------------------------------------------------------------------------
local loginCallbacks = {}
function ns.OnLogin(fn) loginCallbacks[#loginCallbacks + 1] = fn end

-- Settings changed from the options: modules register what to redo.
local refreshers = {}
function ns.OnRefresh(fn) refreshers[#refreshers + 1] = fn end
function ns.Refresh()
    for _, fn in ipairs(refreshers) do ns.Try("refresh", fn) end
end

-------------------------------------------------------------------------------
--  Saved settings (account-wide). `schema` is the format number: a change to
--  the format adds a step that brings older settings up to it.
-------------------------------------------------------------------------------
ns.SCHEMA = 1

ns.defaults = {
    -- party and raid frames in the native look (Blizzard's raid-style frames)
    party          = true,   -- raid-style party frames
    raid           = true,   -- raid frames
    threat         = true,   -- outline in threat colors
    dispel         = true,   -- outline in the color of a debuff you can remove
    classIcons     = true,   -- round class icon on the party frames' name strip
    levels         = true,   -- level at the name strip's right end
    powerText      = "auto", -- numbers on the power bar: always / auto (combat, mouseover) / off
    healthText     = true,   -- health as "961 | 100%" when Blizzard's health text is on
    deadLook       = true,   -- dead / offline: grey outline, crest and name
    groupIcons     = true,   -- leader crown and raid marker on the frames
    healBars       = true,   -- incoming heals in the bar texture, your own frame's colors
    -- buff icons on the party and raid frames
    buffIcons      = "missing", -- missing (clickable, buffs you can cast) / yours (your buffs on them) / off
    dispelIcons    = true,   -- clickable icon for a debuff you can remove
    hotIcons       = true,   -- your heals over time, with timers
    groupBuffs     = true,   -- several in a party missing a buff: the group version
    buffGlow       = true,   -- a soft pulse on the clickable icons
    -- small frames
    tot            = true,   -- target of target, right of the target frame
    focus          = true,   -- focus, where Blizzard's focus frame is (move it in Edit Mode)
    pet            = true,   -- pet, left of your own frame
    rangeFade      = true,   -- small frames fade out of range, like the party frames
    totX           = 0,      -- target of target moved from its spot (UI units)
    totY           = 0,
    petX           = 0,      -- pet moved from its spot
    petY           = 0,
    -- access
    minimapButton  = false,  -- round minimap button (the addon compartment entry is always there)
    minimapAngle   = 200,    -- its spot around the minimap, in degrees
    wizardOffered  = false,  -- the setup walkthrough was offered once
    debug          = false,
}

local function Defaults(db)
    for k, v in pairs(ns.defaults) do
        if db[k] == nil then db[k] = v end
    end
end

-------------------------------------------------------------------------------
--  Reload prompt (Blizzard's own popup)
-------------------------------------------------------------------------------
StaticPopupDialogs["BETTERNATIVEFRAMES_RELOAD"] = {
    text = "%s",
    button1 = RELOADUI or "Reload UI",
    button2 = LATER or "Later",
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function ns.AskReload(why)
    StaticPopup_Show("BETTERNATIVEFRAMES_RELOAD", (why or "") .. "\n\nReload now?")
end

-------------------------------------------------------------------------------
--  Login
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        BetterNativeFramesDB = BetterNativeFramesDB or {}
        ns.db = BetterNativeFramesDB
        ns.db.schema = ns.db.schema or ns.SCHEMA
        Defaults(ns.db)
    elseif event == "PLAYER_LOGIN" then
        for _, fn in ipairs(loginCallbacks) do ns.Try("login", fn) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        local order = queueOrder
        queueOrder = {}
        for _, key in ipairs(order) do
            local fn = queued[key]
            queued[key] = nil
            if fn then ns.Try("after combat: " .. key, fn) end
        end
    end
end)

-------------------------------------------------------------------------------
--  Slash command
-------------------------------------------------------------------------------
SLASH_BETTERNATIVEFRAMES1 = "/bnf"
SlashCmdList.BETTERNATIVEFRAMES = function(msg)
    local cmd = strtrim((msg or ""):lower())
    if cmd == "demo" then
        if ns.ToggleDemo then ns.ToggleDemo() end
    elseif cmd == "export" then
        if ns.Profiles then ns.Profiles.ShowExport() end
    elseif cmd == "import" then
        if ns.Profiles then ns.Profiles.ShowImport() end
    elseif cmd == "setup" or cmd == "wizard" then
        if ns.OpenWizard then ns.OpenWizard() end
    elseif cmd == "debug" then
        ns.db.debug = not ns.db.debug
        ns.Print("%s - debug messages %s", ns.VERSION, ns.db.debug and "on" or "off")
        if ns.Stats then
            for _, line in ipairs(ns.Stats()) do print("  " .. line) end
        end
        for _, line in ipairs(ns.errorOrder) do print(("  |cffff6060%dx|r %s"):format(ns.errors[line], line)) end
        for _, line in ipairs(ns.db.refused or {}) do
            print("  |cffff6060refused|r " .. (line:match("^[^|]+|[^|]+|[^|]+|[^|]+") or line))
        end
    elseif cmd == "" or cmd == "options" or cmd == "config" then
        if ns.OpenOptions then ns.OpenOptions() end
    else
        ns.Print("/bnf - options;  /bnf demo - preview every frame;  /bnf setup - the setup walkthrough;  /bnf export, /bnf import - settings as text;  /bnf debug")
    end
end

-- what the debug command prints: modules add lines
local statLines = {}
function ns.AddStats(fn) statLines[#statLines + 1] = fn end
function ns.Stats()
    local out = {}
    for _, fn in ipairs(statLines) do
        local ok, line = pcall(fn)
        out[#out + 1] = ok and tostring(line) or ("stats error: " .. tostring(line))
    end
    return out
end
