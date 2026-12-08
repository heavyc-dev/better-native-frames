-------------------------------------------------------------------------------
--  Better Native Frames - party and raid frames
--
--  Blizzard's own raid-style frames (party when "Use Raid-Style Party
--  Frames" is on in Edit Mode, and raid), drawn in the native look
--  (Frames/Look.lua):
--    * party: a name strip (class icon, role, gold name, level), health and
--      power bars, each in a rounded bronze outline; numbers like your own
--    * raid: the same bars and outlines, smaller: no strip, the name stays
--      inside the health bar
--    * outline color: a debuff you can remove (its type's color), else
--      threat (yellow about to pull, orange / red has aggro), else bronze
--
--  Every frame is still Blizzard's: clicks, click casting, targeting, range
--  fading, its auras and dispel indicator all work as before. This only
--  changes looks, and moves pieces out of combat only. Health, power, names,
--  threat and auras can be hidden from addons in combat: they are only handed
--  to widgets, never compared.
--
--  This client draws raid frame auras in the game itself (no Lua aura update
--  to hook), so the dispel color follows UNIT_AURA here.
-------------------------------------------------------------------------------
local _, ns = ...

local L = ns.Look
local isSecret = issecretvalue or function() return false end

local G = {}
ns.Group = G

-------------------------------------------------------------------------------
--  Which frames
-------------------------------------------------------------------------------
function G.PartyMembers()
    local list = {}
    for i = 1, 5 do
        local f = _G["CompactPartyFrameMember" .. i]
        if f then list[#list + 1] = f end
    end
    return list
end

function G.RaidMembers()
    local list = {}
    for i = 1, 40 do
        local f = _G["CompactRaidFrame" .. i]
        if f then list[#list + 1] = f end
    end
    for g = 1, 8 do
        for m = 1, 5 do
            local f = _G["CompactRaidGroup" .. g .. "Member" .. m]
            if f then list[#list + 1] = f end
        end
    end
    return list
end

local function NameOf(f)
    local name = f and f.GetName and f:GetName()
    return type(name) == "string" and name or ""
end

function G.IsParty(f) return NameOf(f):find("^CompactPartyFrameMember") ~= nil end
function G.IsRaid(f)
    local n = NameOf(f)
    return n:find("^CompactRaidFrame%d") ~= nil or n:find("^CompactRaidGroup%d+Member") ~= nil
end

-- the look a frame gets, or nil when it stays Blizzard's
function G.StyleOf(f)
    if ns.db.party and G.IsParty(f) then return L.PARTY end
    if ns.db.raid and G.IsRaid(f) then return L.RAID end
end

-- Kept until Blizzard sets its frames up again (a new frame, the roster, a
-- vehicle, the layout): in a raid the unit events below come many times a
-- second, and looking 80 frame names up each time adds up. Don't change the
-- returned list.
local styled
local byUnit = {} -- unit token -> the styled frames showing it

function G.Forget()
    styled = nil
    wipe(byUnit)
end

function G.AllStyled()
    if styled then return styled end
    local list = {}
    if ns.db.party then
        for _, f in ipairs(G.PartyMembers()) do list[#list + 1] = f end
    end
    if ns.db.raid then
        for _, f in ipairs(G.RaidMembers()) do list[#list + 1] = f end
    end
    styled = list
    return list
end

local function UnitOf(f) return f.displayedUnit or f.unit end

-- the styled frames showing unit (by its own token, or another for the same
-- person: "player" is also a "raidN"). Worked out once per token; not kept
-- when the game hid whether two tokens are the same person.
local function FramesFor(unit)
    local list = byUnit[unit]
    if list then return list end
    list = {}
    local sure = true
    for _, f in ipairs(G.AllStyled()) do
        local u = UnitOf(f)
        if u == unit then
            list[#list + 1] = f
        elseif u then
            local ok, same = pcall(UnitIsUnit, u, unit)
            if not ok or isSecret(same) then
                sure = false
            elseif same then
                list[#list + 1] = f
            end
        end
    end
    if sure then byUnit[unit] = list end
    return list
end

-- dead, a ghost, or offline (never a hidden value: those read as "no")
function G.Gone(unit)
    if not (unit and UnitExists(unit)) then return false end
    local okC, on = pcall(UnitIsConnected, unit)
    if okC and not isSecret(on) and on == false then return true end
    local okD, dead = pcall(UnitIsDeadOrGhost, unit)
    return okD and not isSecret(dead) and dead == true
end
local GONE = { 0.35, 0.35, 0.35 } -- the outline of someone dead or offline

-------------------------------------------------------------------------------
--  Outline color: dispel, else threat, else bronze
-------------------------------------------------------------------------------
G.DISPEL = {
    Magic = { 0.2, 0.6, 1.0 }, Curse = { 0.6, 0.0, 1.0 },
    Poison = { 0.0, 0.6, 0.0 }, Disease = { 0.6, 0.4, 0.0 },
}
local DISPEL_UNKNOWN = { 1, 1, 1 } -- there is one; its type is hidden right now
G.stats = { threatRead = 0, threatHidden = 0, dispelHidden = 0 }

-- 0-3, or nil when the game keeps it from addons right now
local function ThreatOf(unit)
    local ok, st = pcall(UnitThreatSituation, unit)
    if not ok then return 0 end
    if isSecret(st) then return nil end
    if st == nil then return 0 end
    return st
end

-- the color of a debuff YOU can remove on unit (HARMFUL|RAID means exactly
-- that), or nil
local function DispelOf(unit)
    if not (ns.db.dispel and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL|RAID")
        if not ok or not aura or isSecret(aura) then return nil end
        local kind = aura.dispelName
        if isSecret(kind) then
            G.stats.dispelHidden = G.stats.dispelHidden + 1
            return DISPEL_UNKNOWN
        end
        if kind and G.DISPEL[kind] then return G.DISPEL[kind] end
    end
end

function G.UpdateOutline(f)
    if not (f.__bnfDeco and G.StyleOf(f)) then return end
    local unit = UnitOf(f)
    if not (unit and UnitExists(unit)) then
        L.SetEdgeColor(f)
        return
    end
    if ns.db.deadLook and G.Gone(unit) then
        if f.aggroHighlight then f.aggroHighlight:SetAlpha(0) end
        L.SetEdgeColor(f, GONE[1], GONE[2], GONE[3])
        return
    end
    local okD, dc = pcall(DispelOf, unit)
    dc = okD and dc or nil
    local st = 0
    if ns.db.threat then
        st = ThreatOf(unit)
        if st == nil then
            -- hidden: Blizzard's own aggro glow (it may still read it) says it
            G.stats.threatHidden = G.stats.threatHidden + 1
            if f.aggroHighlight then f.aggroHighlight:SetAlpha(1) end
            st = 0
        else
            G.stats.threatRead = G.stats.threatRead + 1
            -- the outline says it, unless the dispel color has it: then the glow does
            if f.aggroHighlight then f.aggroHighlight:SetAlpha((dc and st > 0) and 1 or 0) end
        end
    elseif f.aggroHighlight then
        f.aggroHighlight:SetAlpha(1)
    end
    if dc then
        L.SetEdgeColor(f, dc[1], dc[2], dc[3])
    elseif st > 0 and GetThreatStatusColor then
        L.SetEdgeColor(f, GetThreatStatusColor(st))
    else
        L.SetEdgeColor(f)
    end
end

-------------------------------------------------------------------------------
--  Power numbers on the party frames' power bar: always, or in combat and on
--  mouseover ("auto"), or never
-------------------------------------------------------------------------------
local function PowerString(f)
    local fs = f.__bnfPower
    if fs then return fs end
    local bar = f.powerBar
    if not bar then return nil end
    fs = bar:CreateFontString(nil, "OVERLAY", TextStatusBarText and "TextStatusBarText" or "GameFontHighlightSmall")
    fs:SetPoint("CENTER", bar, "CENTER", 0, 0)
    f.__bnfPower = fs
    f:HookScript("OnEnter", function(self) ns.Try("power", G.UpdatePower, self) end)
    f:HookScript("OnLeave", function(self) ns.Try("power", G.UpdatePower, self) end)
    return fs
end

function G.UpdatePower(f)
    if not (ns.db.party and G.IsParty(f)) then
        if f.__bnfPower then f.__bnfPower:Hide() end
        return
    end
    local fs = PowerString(f)
    if not fs then return end
    local unit = UnitOf(f)
    local mode = ns.db.powerText
    local show = mode ~= "off" and unit and UnitExists(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit)
        and f.powerBar:IsShown() and (mode == "always" or InCombatLockdown() or f:IsMouseOver())
    if not show then
        fs:Hide()
        return
    end
    L.PowerText(fs, unit)
    fs:Show()
end

local function UpdateAllPower()
    for _, f in ipairs(G.PartyMembers()) do ns.Try("power", G.UpdatePower, f) end
end

-- class icon and level on the party frames' strip (allowed in combat: looks only)
function G.UpdateStrip(f)
    if not (ns.db.party and G.IsParty(f) and f.__bnfDeco) then return end
    local unit = UnitOf(f)
    local exists = unit and UnitExists(unit)
    local class
    if exists then
        local ok, _, token = pcall(UnitClass, unit)
        if ok and not isSecret(token) then class = token end
    end
    local c = L.ClassIcon(f)
    L.ShowClass(c, class)
    -- dead / offline: a grey crest and name
    local gone = ns.db.deadLook and exists and G.Gone(unit)
    c.tex:SetDesaturated(gone and true or false)
    c:SetAlpha(gone and 0.6 or 1)
    if f.name then
        if gone then f.name:SetTextColor(0.5, 0.5, 0.5) else f.name:SetTextColor(L.GOLD[1], L.GOLD[2], L.GOLD[3]) end
    end
    f.__bnfGone = gone
    local b = L.Level(f)
    if exists then L.ShowLevel(b, unit) else b:Hide() end
end

-------------------------------------------------------------------------------
--  Drawing the real frames, out of combat
-------------------------------------------------------------------------------
local HIDE = { "horizTopBorder", "horizBottomBorder", "verticalLeftBorder", "verticalRightBorder",
    "horizDivider", "background" }

local function Skin(f)
    local st = f and f.healthBar and G.StyleOf(f)
    if not st then return end
    local h = f:GetHeight()
    if not h or h <= 0 then return end
    local m = L.Metrics(h, st)
    for _, k in ipairs(HIDE) do
        if f[k] then f[k]:SetAlpha(0) end
    end
    L.Decorate(f, m)
    L.PlaceBars(f, f.healthBar, f.powerBar, m)
    if ns.Touches then
        ns.Touches.StyleHeals(f)
        ns.Touches.UpdateBadges(f)
    end
    G.UpdateOutline(f)
    if st ~= L.PARTY then return end -- raid: name and role stay where the game puts them

    -- the strip: class icon, role icon, name, level
    L.PlaceClass(L.ClassIcon(f), f, m)
    local role = f.roleIcon
    if role then
        role:ClearAllPoints()
        role:SetPoint("LEFT", f, "TOPLEFT", m.edge + L.BadgeSize(m) + 1, -(m.edge + m.strip / 2))
        if role:GetHeight() > m.strip then role:SetSize(m.strip, m.strip) end
    end
    if f.name then L.StyleName(f.name, f, role, m) end
    L.PlaceLevel(L.Level(f), f, m)
    -- health text in the middle of the bar, in the unit frames' bar font
    local stx = f.statusText
    if stx then
        stx:ClearAllPoints()
        stx:SetPoint("CENTER", f.healthBar, "CENTER", 0, 0)
        if TextStatusBarText then stx:SetFontObject(TextStatusBarText) end
    end
    G.UpdateStrip(f)
end

local function SkinAll()
    if not (ns.db.party or ns.db.raid) then return end
    if InCombatLockdown() then
        ns.RunOutOfCombat("group", SkinAll)
        return
    end
    -- the boxes Blizzard can draw around the party / raid / each raid group
    local boxes = {}
    if ns.db.party then boxes[#boxes + 1] = CompactPartyFrame end
    if ns.db.raid then
        boxes[#boxes + 1] = CompactRaidFrameContainer
        for g = 1, 8 do boxes[#boxes + 1] = _G["CompactRaidGroup" .. g] end
    end
    for _, box in pairs(boxes) do
        if box and box.borderFrame then box.borderFrame:SetAlpha(0) end
    end
    for _, f in ipairs(G.AllStyled()) do ns.Try("skin", Skin, f) end
    UpdateAllPower()
end

local queued
function G.Queue()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = nil
        SkinAll()
    end)
end

-------------------------------------------------------------------------------
--  Hooks: Blizzard lays its frames out again on roster / option changes, and
--  re-writes the name and health text on every update.
-------------------------------------------------------------------------------
local function OnSetup(f)
    G.Forget() -- a frame was set up or given another unit
    if G.StyleOf(f) then G.Queue() end
end

local function OnName(f)
    if ns.db.party and G.IsParty(f) and f.name then
        if ns.db.deadLook and G.Gone(UnitOf(f)) then
            f.name:SetTextColor(0.5, 0.5, 0.5)
        else
            f.name:SetTextColor(L.GOLD[1], L.GOLD[2], L.GOLD[3])
        end
    end
end

local function OnStatusText(f)
    if not (ns.db.party and ns.db.healthText and G.IsParty(f)) then return end
    local fs, unit = f.statusText, UnitOf(f)
    if not (fs and fs:IsShown() and unit and UnitExists(unit)) then return end
    if UnitIsDeadOrGhost(unit) or not UnitIsConnected(unit) then return end
    L.HealthText(fs, unit)
end

local hooked
local function InstallHooks()
    if hooked then return end
    hooked = true
    for _, fn in ipairs({ "CompactUnitFrame_SetUpFrame", "DefaultCompactUnitFrameSetup", "CompactUnitFrame_UpdateAll",
        "CompactUnitFrame_SetUnit" }) do
        if type(_G[fn]) == "function" then hooksecurefunc(fn, OnSetup) end
    end
    if type(CompactUnitFrame_UpdateName) == "function" then
        hooksecurefunc("CompactUnitFrame_UpdateName", function(f) ns.Try("name", OnName, f) end)
    end
    if type(CompactUnitFrame_UpdateStatusText) == "function" then
        hooksecurefunc("CompactUnitFrame_UpdateStatusText", function(f) ns.Try("health text", OnStatusText, f) end)
    end
    -- Blizzard's aggro glow comes back on each of its updates: ours decides
    if type(CompactUnitFrame_UpdateAggroHighlight) == "function" then
        hooksecurefunc("CompactUnitFrame_UpdateAggroHighlight", function(f) ns.Try("outline", G.UpdateOutline, f) end)
    end
    if CompactPartyFrame then CompactPartyFrame:HookScript("OnShow", G.Queue) end
    if CompactRaidFrameContainer then CompactRaidFrameContainer:HookScript("OnShow", G.Queue) end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
        "EDIT_MODE_LAYOUTS_UPDATED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    pcall(ev.RegisterEvent, ev, "UNIT_ENTERED_VEHICLE")
    pcall(ev.RegisterEvent, ev, "UNIT_EXITED_VEHICLE")
    ev:SetScript("OnEvent", function()
        G.Forget()
        G.Queue()
    end)

    -- by unit, straight away: power numbers, the outline (threat, dispel),
    -- class and level
    local uev = CreateFrame("Frame")
    for _, e in ipairs({ "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_CONNECTION",
        "UNIT_HEALTH", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE", "UNIT_AURA", "UNIT_LEVEL",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE" }) do
        pcall(uev.RegisterEvent, uev, e)
    end
    -- everyone at once, at most every 0.1s: threat lists change constantly in a fight
    local everyQueued
    local function Every()
        everyQueued = nil
        UpdateAllPower()
        for _, f in ipairs(G.AllStyled()) do
            ns.Try("outline", G.UpdateOutline, f)
            ns.Try("strip", G.UpdateStrip, f)
        end
    end
    uev:SetScript("OnEvent", function(_, event, unit)
        if event == "GROUP_ROSTER_UPDATE" then G.Forget() end
        -- combat state, roster, or a mob's threat list (its unit is the mob): everyone
        if event == "UNIT_THREAT_LIST_UPDATE" or not (event:find("^UNIT_") and unit) then
            if not everyQueued then
                everyQueued = true
                C_Timer.After(0.1, Every)
            end
            return
        end
        if not (unit == "player" or unit:match("^party%d$") or unit:match("^raid%d+$")) then return end
        local health = event == "UNIT_HEALTH" -- only dying and coming back matter here
        local outline = event == "UNIT_THREAT_SITUATION_UPDATE" or event == "UNIT_AURA"
        local strip = event == "UNIT_LEVEL" or event == "UNIT_CONNECTION"
        for _, f in ipairs(FramesFor(unit)) do
            local u = UnitOf(f)
            if health then
                local gone = ns.db.deadLook and G.Gone(u) or false
                if gone ~= (f.__bnfGone or false) then
                    f.__bnfGone = gone
                    ns.Try("outline", G.UpdateOutline, f)
                    ns.Try("strip", G.UpdateStrip, f)
                    ns.Try("power", G.UpdatePower, f)
                end
            elseif outline then
                ns.Try("outline", G.UpdateOutline, f)
            elseif strip then
                ns.Try("strip", G.UpdateStrip, f)
                ns.Try("power", G.UpdatePower, f)
            else
                ns.Try("power", G.UpdatePower, f)
            end
        end
    end)
end

ns.OnLogin(function()
    if not (ns.db.party or ns.db.raid) then return end
    InstallHooks()
    G.Queue()
end)

-- an option changed: turning a look on works straight away; off needs a
-- reload to give Blizzard's own look back
G.wasOn = {}
ns.OnLogin(function() G.wasOn = { party = ns.db.party, raid = ns.db.raid, healBars = ns.db.healBars } end)
ns.OnRefresh(function()
    G.Forget()
    if ns.db.party or ns.db.raid then InstallHooks() end
    if (G.wasOn.party and not ns.db.party) or (G.wasOn.raid and not ns.db.raid)
        or (G.wasOn.healBars and not ns.db.healBars) then
        G.wasOn = { party = ns.db.party, raid = ns.db.raid, healBars = ns.db.healBars }
        ns.AskReload("Blizzard's own look comes back after a reload.")
    end
    G.Queue()
end)

ns.AddStats(function()
    local shown = 0
    for _, f in ipairs(G.AllStyled()) do if f:IsShown() then shown = shown + 1 end end
    local s = G.stats
    return ("group: party=%s raid=%s styled shown=%d  threat read=%d hidden=%d  dispel hidden=%d"):format(
        tostring(ns.db.party), tostring(ns.db.raid), shown, s.threatRead, s.threatHidden, s.dispelHidden)
end)
