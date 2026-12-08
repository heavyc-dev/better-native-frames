-------------------------------------------------------------------------------
--  Better Native Frames - profiles, per talent spec, and import / export
--
--  The live settings stay in BetterNativeFramesDB (the options read and write
--  them there); a profile is a saved copy of them by name, shared by all your
--  characters. Each character remembers which profile it uses, and can name
--  one per talent spec: switching spec switches profile.
--
--  Export gives one line of text: every setting, plus the party and raid
--  size and layout from your Edit Mode layout. Import takes such a line; the
--  size and layout part waits for "Apply" in the options, like any change
--  there.
-------------------------------------------------------------------------------
local _, ns = ...

local P = {}
ns.Profiles = P

P.DEFAULT = "Default"
local PREFIX = "BNF1:"

-- account and walkthrough settings, not part of a profile
local NOT_PROFILE = { minimapButton = true, minimapAngle = true, wizardOffered = true, debug = true }

local keys
function P.Keys()
    if keys then return keys end
    keys = {}
    for k in pairs(ns.defaults) do
        if not NOT_PROFILE[k] then keys[#keys + 1] = k end
    end
    table.sort(keys)
    return keys
end

local function Snapshot()
    local t = {}
    for _, k in ipairs(P.Keys()) do t[k] = ns.db[k] end
    return t
end

local function Load(t)
    for _, k in ipairs(P.Keys()) do
        local v = t[k]
        if v ~= nil and type(v) == type(ns.defaults[k]) then ns.db[k] = v end
    end
end

-------------------------------------------------------------------------------
--  This character, and its talent spec
-------------------------------------------------------------------------------
local function Me()
    -- some clients give no realm name: then the key is just "Name-"
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName())
    if type(realm) ~= "string" or realm == "" then realm = GetRealmName and GetRealmName() or "" end
    local name = tostring(UnitName("player"))
    local key = name .. "-" .. tostring(realm)
    ns.db.chars = ns.db.chars or {}
    local c = ns.db.chars[key]
    -- a realm name this client gave later: keep what was saved without one
    if not c and realm ~= "" and ns.db.chars[name .. "-"] then
        c = ns.db.chars[name .. "-"]
        ns.db.chars[name .. "-"] = nil
        ns.db.chars[key] = c
    end
    if not c then
        c = { profile = P.DEFAULT, spec = {} }
        ns.db.chars[key] = c
    end
    c.spec = c.spec or {}
    return c
end

function P.SpecGroup()
    local fn = (C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup) or GetActiveTalentGroup
    if fn then
        local ok, g = pcall(fn)
        if ok and type(g) == "number" then return g end
    end
    return 1
end

-------------------------------------------------------------------------------
--  Profiles
-------------------------------------------------------------------------------
function P.Active() return Me().profile end

function P.Names()
    local list = {}
    for name in pairs(ns.db.profiles) do list[#list + 1] = name end
    table.sort(list, function(a, b)
        if a == P.DEFAULT then return true end
        if b == P.DEFAULT then return false end
        return a:lower() < b:lower()
    end)
    return list
end

-- switch to a profile: its settings become the live ones
function P.Use(name, quiet)
    if not (name and ns.db.profiles[name]) then return false end
    local me = Me()
    if me.profile ~= name then
        ns.db.profiles[me.profile] = ns.db.profiles[me.profile] and Snapshot() or nil
        me.profile = name
    end
    Load(ns.db.profiles[name])
    ns.Refresh()
    if not quiet then ns.Print("Profile: %s", name) end
    return true
end

function P.New(name)
    name = name and strtrim(name) or ""
    if name == "" then return false, "A profile needs a name." end
    if ns.db.profiles[name] then return false, ("There's already a profile called %s."):format(name) end
    ns.db.profiles[name] = Snapshot() -- starts as a copy of what you have now
    P.Use(name)
    return true
end

function P.Delete(name)
    if name == P.DEFAULT then return false, "The Default profile stays." end
    if not ns.db.profiles[name] then return false end
    ns.db.profiles[name] = nil
    for _, c in pairs(ns.db.chars or {}) do
        if c.profile == name then c.profile = P.DEFAULT end
        for g, n in pairs(c.spec or {}) do if n == name then c.spec[g] = nil end end
    end
    if Me().profile == P.DEFAULT then P.Use(P.DEFAULT) end
    ns.Print("Deleted profile %s.", name)
    return true
end

-- every setting back to how it comes; the active profile keeps the result
function P.Reset()
    for _, k in ipairs(P.Keys()) do ns.db[k] = ns.defaults[k] end
    ns.Refresh()
    ns.Print("Settings back to defaults (profile %s).", P.Active())
end

-- the profile a talent spec switches to, or nil (stay on whatever is active)
function P.SpecProfile(group) return Me().spec[group] end
function P.SetSpecProfile(group, name)
    if name == "" or not ns.db.profiles[name] then name = nil end
    Me().spec[group] = name
    if name and group == P.SpecGroup() then P.Use(name) end
end

local function FollowSpec()
    local want = Me().spec[P.SpecGroup()]
    if want and ns.db.profiles[want] and want ~= Me().profile then P.Use(want) end
end

-------------------------------------------------------------------------------
--  Import / export: "BNF1:party=1;powerText=auto;...;em.partyW=120"
-------------------------------------------------------------------------------
local EDIT = { raidStyle = "boolean", horizontal = "boolean", partyW = "number", partyH = "number",
    raidW = "number", raidH = "number", raidGroups = "number", raidRow = "number" }

local function Encode(v)
    if type(v) == "boolean" then return v and "1" or "0" end
    return tostring(v)
end

local function Decode(s, kind)
    if kind == "boolean" then
        if s == "1" then return true elseif s == "0" then return false end
    elseif kind == "number" then
        return tonumber(s)
    elseif kind == "string" and s:match("^[%w_]+$") then
        return s
    end
end

function P.Export()
    local parts = {}
    for _, k in ipairs(P.Keys()) do parts[#parts + 1] = k .. "=" .. Encode(ns.db[k]) end
    local v = ns.Options and ns.Options.Values() or ns.EditMode.Read() or {}
    local ek = {}
    for k in pairs(EDIT) do ek[#ek + 1] = k end
    table.sort(ek)
    for _, k in ipairs(ek) do
        if v[k] ~= nil then parts[#parts + 1] = "em." .. k .. "=" .. Encode(v[k]) end
    end
    return PREFIX .. table.concat(parts, ";")
end

-- returns how many settings and Edit Mode values it took, or nil and why
function P.Import(text)
    text = text and text:gsub("%s", "") or ""
    if text:sub(1, #PREFIX) ~= PREFIX then return nil, "That isn't a Better Native Frames export." end
    local got, gotEdit = 0, 0
    local L = ns.EditMode.LIMITS
    for pair in text:sub(#PREFIX + 1):gmatch("[^;]+") do
        local k, s = pair:match("^([%w_%.]+)=(.*)$")
        local ek = k and k:match("^em%.(.+)$")
        if ek and EDIT[ek] then
            local v = Decode(s, EDIT[ek])
            if type(v) == "number" then
                local lo, hi = 0, 3
                if ek == "partyW" or ek == "raidW" then lo, hi = L.minW, L.maxW
                elseif ek == "partyH" or ek == "raidH" then lo, hi = L.minH, L.maxH
                elseif ek == "raidRow" then lo, hi = L.minRow, L.maxRow end
                v = math.min(hi, math.max(lo, math.floor(v + 0.5)))
            end
            if v ~= nil and ns.Options then
                ns.Options.SetPending(ek, v)
                gotEdit = gotEdit + 1
            end
        elseif k and ns.defaults[k] ~= nil and not NOT_PROFILE[k] then
            local v = Decode(s, type(ns.defaults[k]))
            if v ~= nil then
                ns.db[k] = v
                got = got + 1
            end
        end
    end
    if got + gotEdit == 0 then return nil, "Nothing in that text could be used." end
    ns.Refresh()
    return got, gotEdit
end

-------------------------------------------------------------------------------
--  Dialogs (Blizzard's own popups)
-------------------------------------------------------------------------------
local function EditBox(dialog)
    return (dialog.GetEditBox and dialog:GetEditBox()) or dialog.editBox
end

StaticPopupDialogs["BETTERNATIVEFRAMES_EXPORT"] = {
    text = "Your settings, as text. Copy it (Ctrl+C) to keep or share it.",
    button1 = CLOSE or "Close",
    hasEditBox = true,
    editBoxWidth = 350,
    OnShow = function(dialog)
        local eb = EditBox(dialog)
        if not eb then return end
        eb:SetMaxLetters(0)
        eb:SetText(P.Export())
        eb:HighlightText()
        eb:SetFocus()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs["BETTERNATIVEFRAMES_IMPORT"] = {
    text = "Paste settings exported from Better Native Frames (Ctrl+V). They replace the active profile's.",
    button1 = "Import",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    editBoxWidth = 350,
    OnShow = function(dialog)
        local eb = EditBox(dialog)
        if not eb then return end
        eb:SetMaxLetters(0)
        eb:SetText("")
        eb:SetFocus()
    end,
    OnAccept = function(dialog)
        local eb = EditBox(dialog)
        local got, extra = P.Import(eb and eb:GetText())
        if not got then
            ns.Print(extra)
        elseif extra > 0 then
            ns.Print("Imported %d settings. Size and layout are waiting: Apply in the options (reloads).", got)
        else
            ns.Print("Imported %d settings.", got)
        end
    end,
    EditBoxOnEnterPressed = function(eb)
        local dialog = eb:GetParent()
        StaticPopupDialogs["BETTERNATIVEFRAMES_IMPORT"].OnAccept(dialog)
        dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs["BETTERNATIVEFRAMES_NEWPROFILE"] = {
    text = "Name for the new profile (it starts as a copy of your current settings):",
    button1 = OKAY or "Okay",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 32,
    OnAccept = function(dialog)
        local eb = EditBox(dialog)
        local ok, why = P.New(eb and eb:GetText())
        if not ok then ns.Print(why) end
    end,
    EditBoxOnEnterPressed = function(eb)
        local dialog = eb:GetParent()
        StaticPopupDialogs["BETTERNATIVEFRAMES_NEWPROFILE"].OnAccept(dialog)
        dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs["BETTERNATIVEFRAMES_DELETEPROFILE"] = {
    text = "Delete the profile %s?",
    button1 = DELETE or "Delete",
    button2 = CANCEL or "Cancel",
    OnAccept = function(_, data) P.Delete(data) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs["BETTERNATIVEFRAMES_RESET"] = {
    text = "Put every Better Native Frames setting in the profile %s back to how it comes?\n\n(Size & layout are your Edit Mode layout's and stay as they are.)",
    button1 = RESET or "Reset",
    button2 = CANCEL or "Cancel",
    OnAccept = function()
        P.Reset()
        if ns.Options and ns.Options.Redisplay then ns.Options.Redisplay() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function P.ShowReset() StaticPopup_Show("BETTERNATIVEFRAMES_RESET", P.Active()) end
function P.ShowExport() StaticPopup_Show("BETTERNATIVEFRAMES_EXPORT") end
function P.ShowImport() StaticPopup_Show("BETTERNATIVEFRAMES_IMPORT") end
function P.ShowNew() StaticPopup_Show("BETTERNATIVEFRAMES_NEWPROFILE") end
function P.ShowDelete()
    local name = P.Active()
    if name == P.DEFAULT then
        ns.Print("The Default profile stays. Switch to another one to delete it.")
        return
    end
    StaticPopup_Show("BETTERNATIVEFRAMES_DELETEPROFILE", name, nil, name)
end

-------------------------------------------------------------------------------
--  Login: this character's profile (or its spec's) before the frames start
-------------------------------------------------------------------------------
ns.OnLogin(function()
    ns.db.profiles = ns.db.profiles or {}
    if not ns.db.profiles[P.DEFAULT] then ns.db.profiles[P.DEFAULT] = Snapshot() end
    local me = Me()
    if not ns.db.profiles[me.profile] then me.profile = P.DEFAULT end
    local want = me.spec[P.SpecGroup()]
    if want and ns.db.profiles[want] then me.profile = want end
    Load(ns.db.profiles[me.profile])

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
        ns.Try("profile for spec", FollowSpec)
    end)
end)

-- every change is kept in the active profile
ns.OnRefresh(function()
    if ns.db.profiles then ns.db.profiles[P.Active()] = Snapshot() end
end)

ns.AddStats(function()
    return ("profiles: active=%s spec=%d (%s) count=%d"):format(P.Active(), P.SpecGroup(),
        tostring(P.SpecProfile(P.SpecGroup())), #P.Names())
end)
