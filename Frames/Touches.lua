-------------------------------------------------------------------------------
--  Better Native Frames - small touches on the party and raid frames
--
--    * a leader crown (or assistant badge) on the frame's top-left corner,
--      and the raid marker on its top edge, as on the target frame
--    * incoming heals drawn in the bar texture, in your own frame's colors
--
--  Already Blizzard's on these frames and kept as they are: role icons, the
--  ready check, incoming summons and resurrections, fading out of range.
--  The dead / offline look lives with the outline (Frames/Group.lua).
-------------------------------------------------------------------------------
local _, ns = ...

local L = ns.Look
local G = ns.Group
local isSecret = issecretvalue or function() return false end

local T = {}
ns.Touches = T

local LEADER = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local ASSIST = "Interface\\GroupFrame\\UI-Group-AssistantIcon"
local MARKERS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

local function UnitOf(f) return f.displayedUnit or f.unit end

-- a plain flag from the game, or nil when hidden or missing
local function Flag(fn, unit)
    if not fn then return nil end
    local ok, v = pcall(fn, unit)
    if not ok or isSecret(v) then return nil end
    return v
end

-------------------------------------------------------------------------------
--  Badges: leader / assistant, raid marker
-------------------------------------------------------------------------------
local function Badges(f)
    local b = f.__bnfBadges
    if b or InCombatLockdown() then return b end
    b = CreateFrame("Frame", nil, f)
    b:SetAllPoints(f)
    b:EnableMouse(false)
    b.lead = b:CreateTexture(nil, "OVERLAY")
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetTexture(MARKERS)
    f.__bnfBadges = b
    return b
end

function T.UpdateBadges(f)
    local b = f.__bnfBadges
    local st = G.StyleOf(f)
    if not (ns.db.groupIcons and st) then
        if b then b:Hide() end
        return
    end
    b = Badges(f)
    if not b then return end
    b:SetFrameLevel(f:GetFrameLevel() + 9) -- over the outlines
    local unit = UnitOf(f)
    if not (unit and UnitExists(unit)) then
        b:Hide()
        return
    end
    local raid = st == L.RAID
    local s = raid and 10 or 12

    -- leader crown / assistant, on the top-left corner
    b.lead:SetSize(s, s)
    b.lead:ClearAllPoints()
    b.lead:SetPoint("CENTER", f, "TOPLEFT", st.edge + 2, -(st.edge + 1))
    if Flag(UnitIsGroupLeader, unit) then
        b.lead:SetTexture(LEADER)
        b.lead:Show()
    elseif IsInRaid() and Flag(UnitIsGroupAssistant, unit) then
        b.lead:SetTexture(ASSIST)
        b.lead:Show()
    else
        b.lead:Hide()
    end

    -- raid marker, on the top edge
    local ms = raid and 12 or 16
    b.mark:SetSize(ms, ms)
    b.mark:ClearAllPoints()
    b.mark:SetPoint("CENTER", f, "TOP", 0, -st.edge)
    local idx = Flag(GetRaidTargetIndex, unit)
    if idx and SetRaidTargetIconTexture and pcall(SetRaidTargetIconTexture, b.mark, idx) then
        b.mark:Show()
    else
        b.mark:Hide()
    end
    b:Show()
end

local function UpdateAll()
    for _, f in ipairs(G.PartyMembers()) do ns.Try("badges", T.UpdateBadges, f) end
    for _, f in ipairs(G.RaidMembers()) do ns.Try("badges", T.UpdateBadges, f) end
end
T.UpdateAll = UpdateAll

-------------------------------------------------------------------------------
--  Incoming heals in the bar texture, colored like your own frame's
-------------------------------------------------------------------------------
local function Color(global, fallback, r, g, b)
    local c = _G[global] or _G[fallback]
    if c and c.GetRGB then return c:GetRGB() end
    return r, g, b
end

function T.StyleHeals(f)
    if not ns.db.healBars then return end
    local pairsOf = {
        { f.myHealPrediction, "HEALTHBAR_MY_HEAL_PREDICTION_COLOR", "CUF_MY_HEAL_PREDICTION_COLOR", 0, 0.83, 0.48 },
        { f.otherHealPrediction, "HEALTHBAR_OTHER_HEAL_PREDICTION_COLOR", "CUF_OTHER_HEAL_PREDICTION_COLOR", 0, 0.63, 0.36 },
    }
    for _, p in ipairs(pairsOf) do
        local tex = p[1]
        if tex and tex.SetTexture then
            tex:SetTexture(L.BAR)
            tex:SetVertexColor(Color(p[2], p[3], p[4], p[5], p[6]))
        end
    end
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
-- a burst of events (roster, marks, leader) runs one update on the next frame
local queued
ev:SetScript("OnEvent", function()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = nil
        UpdateAll()
    end)
end)

local started
local function Start()
    if started or not ns.db.groupIcons or not (ns.db.party or ns.db.raid) then return end
    started = true
    for _, e in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE",
        "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
end

ns.OnLogin(function()
    Start()
    UpdateAll()
end)
ns.OnRefresh(function()
    Start()
    UpdateAll()
end)
