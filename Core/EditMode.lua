-------------------------------------------------------------------------------
--  Better Native Frames - Edit Mode settings for the party and raid frames
--
--  Size and layout (raid-style party frames, width, height, horizontal, the
--  raid's groups) are Edit Mode's own settings: this reads and writes the
--  same data Edit Mode saves, in your active layout, so Edit Mode shows the
--  same values afterwards and you can keep adjusting there.
--
--  Never calls into Blizzard's Edit Mode window (that taints it): only
--  C_EditMode.GetLayouts / SaveLayouts / SetActiveLayout, then a reload so
--  Edit Mode picks the change up cleanly. Blizzard's own layouts (Modern,
--  Classic) can't be changed: copy one in Edit Mode first.
--
--  Stored values (Blizzard_EditMode/Shared/EditModeSettingDisplayInfo.lua):
--  width = value - 72, height = value - 36 (ConvertValueDiffFromMin),
--  row size = value - 2, the rest as is.
-------------------------------------------------------------------------------
local _, ns = ...

local E = {}
ns.EditMode = E

E.LIMITS = { minW = 72, maxW = 144, minH = 36, maxH = 72, minRow = 2, maxRow = 10 }

local function Enum_(tbl, key)
    local t = Enum and Enum[tbl]
    return t and t[key]
end

local function S(key) return Enum_("EditModeUnitFrameSetting", key) end

-- Presets first, then saved layouts: the shape SaveLayouts expects.
local function LayoutsForSave()
    if not (C_EditMode and C_EditMode.GetLayouts) then return nil end
    local ok, info = pcall(C_EditMode.GetLayouts)
    if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" then return nil end
    local mgr = EditModePresetLayoutManager
    local presets = mgr and mgr.GetCopyOfPresetLayouts and mgr:GetCopyOfPresetLayouts()
    if type(presets) ~= "table" or #presets == 0 then return nil end
    local n = #presets
    for i = 1, #info.layouts do presets[n + i] = info.layouts[i] end
    info.layouts = presets
    return info, n
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = Copy(v) end
    return c
end

-- "Better Native Frames", or "... 2" and up if you have that name already
local function CopyName(layouts)
    local taken = {}
    for _, l in ipairs(layouts) do if l.layoutName then taken[l.layoutName] = true end end
    local name, n = ns.NAME, 1
    while taken[name] do
        n = n + 1
        name = ("%s %d"):format(ns.NAME, n)
    end
    return name
end

local function FindSystem(layout, which)
    local system = Enum_("EditModeSystem", "UnitFrame")
    local index = Enum_("EditModeUnitFrameSystemIndices", which)
    if not (layout and system and index) then return nil end
    for _, sys in ipairs(layout.systems or {}) do
        if sys.system == system and sys.systemIndex == index then return sys end
    end
end

local function Raw(sys, setting)
    for _, s in ipairs(sys.settings or {}) do
        if s.setting == setting then return s.value end
    end
end

local function Write(sys, setting, value)
    for _, s in ipairs(sys.settings) do
        if s.setting == setting then
            s.value = value
            return
        end
    end
    sys.settings[#sys.settings + 1] = { setting = setting, value = value }
end

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function Even(v) return math.floor(v / 2 + 0.5) * 2 end

-- The active layout's party and raid settings, in display units, or nil and why
function E.Read()
    local info, presetCount = LayoutsForSave()
    if not info then return nil, "Edit Mode isn't ready yet." end
    local layout = info.layouts[info.activeLayout]
    local party, raid = FindSystem(layout, "Party"), FindSystem(layout, "Raid")
    if not (party and raid) then return nil, "Couldn't find the party and raid frames in your Edit Mode layout." end
    local L = E.LIMITS
    local function num(sys, key, offset, default)
        local v = S(key) and Raw(sys, S(key))
        return type(v) == "number" and (v + offset) or default
    end
    return {
        preset       = info.activeLayout <= presetCount,
        layoutName   = layout.layoutName,
        raidStyle    = num(party, "UseRaidStylePartyFrames", 0, 0) == 1,
        horizontal   = num(party, "UseHorizontalGroups", 0, 0) == 1,
        partyW       = num(party, "FrameWidth", L.minW, L.minW),
        partyH       = num(party, "FrameHeight", L.minH, L.minH),
        raidW        = num(raid, "FrameWidth", L.minW, L.minW),
        raidH        = num(raid, "FrameHeight", L.minH, L.minH),
        raidGroups   = num(raid, "RaidGroupDisplayType", 0, 0),
        raidRow      = num(raid, "RowSize", L.minRow, 5),
    }
end

-- Write changed values (same keys as E.Read) into the active layout and
-- reload. Returns false and why when it can't.
function E.Apply(v)
    if InCombatLockdown() then return false, "Not in combat." end
    local emf = EditModeManagerFrame
    if emf and (emf.editModeActive or emf:IsShown()) then return false, "Close Edit Mode first." end
    local info, presetCount = LayoutsForSave()
    if not info then return false, "Edit Mode isn't ready yet; try again in a moment." end
    local active = info.activeLayout
    if active <= presetCount then
        -- one of Blizzard's own layouts, which can't be changed: make a copy
        -- of it yours (as Edit Mode's Copy Layout does) and change that
        local copy = Copy(info.layouts[active])
        copy.layoutName = CopyName(info.layouts)
        copy.layoutType = Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account or 0
        local layouts = info.layouts
        -- with the account layouts (before the first character one)
        local slot = #layouts + 1
        for i = presetCount + 1, #layouts do
            if Enum.EditModeLayoutType and layouts[i].layoutType == Enum.EditModeLayoutType.Character then
                slot = i
                break
            end
        end
        table.insert(layouts, slot, copy)
        info.activeLayout = slot
        active = slot
        ns.db.layoutNotice = copy.layoutName -- said after the reload
    end
    local layout = info.layouts[active]
    local party, raid = FindSystem(layout, "Party"), FindSystem(layout, "Raid")
    if not (party and raid) then return false, "Couldn't find the party and raid frames in your Edit Mode layout." end
    local L = E.LIMITS
    local function set(sys, key, value)
        local s = S(key)
        if s and value ~= nil then Write(sys, s, value) end
    end
    if v.raidStyle ~= nil then set(party, "UseRaidStylePartyFrames", v.raidStyle and 1 or 0) end
    if v.horizontal ~= nil then set(party, "UseHorizontalGroups", v.horizontal and 1 or 0) end
    if v.partyW then set(party, "FrameWidth", Clamp(Even(v.partyW), L.minW, L.maxW) - L.minW) end
    if v.partyH then set(party, "FrameHeight", Clamp(Even(v.partyH), L.minH, L.maxH) - L.minH) end
    if v.raidW then set(raid, "FrameWidth", Clamp(Even(v.raidW), L.minW, L.maxW) - L.minW) end
    if v.raidH then set(raid, "FrameHeight", Clamp(Even(v.raidH), L.minH, L.maxH) - L.minH) end
    if v.raidGroups then set(raid, "RaidGroupDisplayType", Clamp(v.raidGroups, 0, 3)) end
    if v.raidRow then set(raid, "RowSize", Clamp(math.floor(v.raidRow + 0.5), L.minRow, L.maxRow) - L.minRow) end
    -- the game shows raid-style party frames only with this on
    if v.raidStyle ~= nil then pcall(SetCVar, "useCompactPartyFrames", v.raidStyle and "1" or "0") end
    local ok, err = pcall(C_EditMode.SaveLayouts, info)
    if not ok then return false, "Edit Mode wouldn't save: " .. tostring(err) end
    pcall(C_EditMode.SetActiveLayout, active)
    return true
end

-- A party frame size that matches your own frame's bars (UI units): as wide
-- as your health bar, a name strip, health and power as tall as yours.
function E.MatchPlayerSize()
    local w, health, power = 140, 14, 10
    local p = PlayerFrame
    local hb, mb = p and p.healthbar, p and p.manabar
    local ui = UIParent:GetEffectiveScale()
    if hb and (hb:GetWidth() or 0) > 0 then
        local k = hb:GetEffectiveScale() / ui
        w, health = hb:GetWidth() * k, hb:GetHeight() * k
        if mb and (mb:GetHeight() or 0) > 0 then power = mb:GetHeight() * mb:GetEffectiveScale() / ui end
    end
    local st = ns.Look and ns.Look.PARTY or { edge = 3, seam = 5 }
    local L = E.LIMITS
    local h = 2 * st.edge + 2 * st.seam + health * 2 + power
    return Clamp(Even(w + 2 * st.edge), L.minW, L.maxW), Clamp(Even(h), L.minH, L.maxH)
end

-- after a reload that copied one of Blizzard's layouts: say so once
ns.OnLogin(function()
    local name = ns.db.layoutNotice
    if not name then return end
    ns.db.layoutNotice = nil
    ns.Print("Blizzard's own Edit Mode layouts can't be changed, so your size and layout went into a copy, \"%s\". It's your active layout now; switch back any time in Edit Mode.", name)
end)
