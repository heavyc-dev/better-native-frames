-------------------------------------------------------------------------------
--  Better Native Frames - small frames: target of target, focus, pet
--
--  Small frames in the native look: gold name and level on a strip, health
--  and power bars in rounded bronze outlines, a class icon for players.
--    * target of target: right of the target frame
--    * pet: its mirror image, left of your own frame
--    * focus: where Blizzard's focus frame is, so you move it in Edit Mode
--      as before; its own cast bar on top
--
--  Each is a secure unit button of our own (click: target it; right-click:
--  its menu), shown by the game whenever its unit exists. Blizzard's frames
--  for them are put away while ours are on (target of target: its setting
--  off; focus and pet: under a hidden parent, out of combat; the focus
--  comes back while Edit Mode is open so you can drag it).
-------------------------------------------------------------------------------
local _, ns = ...

local L = ns.Look
local isSecret = issecretvalue or function() return false end

local W, H = 112, 40
local GAP = 6
local CAST_H = 10

-------------------------------------------------------------------------------
--  Where each one goes (out of combat)
-------------------------------------------------------------------------------
-- dx, dy: the nudge from the options
local function Beside(f, tf, side, fallbackX, dx, dy)
    dx, dy = dx or 0, dy or 0
    f:ClearAllPoints()
    if not tf then
        f:SetPoint("CENTER", UIParent, "CENTER", fallbackX + dx, -150 + dy)
    elseif side > 0 then
        f:SetPoint("LEFT", tf, "RIGHT", GAP + dx, dy)
    else
        f:SetPoint("RIGHT", tf, "LEFT", -GAP + dx, dy)
    end
end

local function PlaceToT(f) Beside(f, TargetFrame, 1, 300, ns.db.totX, ns.db.totY) end
local function PlacePet(f) Beside(f, PlayerFrame, -1, -300, ns.db.petX, ns.db.petY) end
local function PlaceFocus(f)
    f:ClearAllPoints()
    if FocusFrame then
        f:SetPoint("CENTER", FocusFrame, "CENTER", 0, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 250, -60)
    end
end

-------------------------------------------------------------------------------
--  Looks
-------------------------------------------------------------------------------
local function Dress(f)
    local m = L.Metrics(H, L.SMALL)
    L.Decorate(f, m)
    f.hb = CreateFrame("StatusBar", nil, f)
    f.pb = CreateFrame("StatusBar", nil, f)
    L.PlaceBars(f, f.hb, f.pb, m)
    f.hb:SetMinMaxValues(0, 1)
    f.pb:SetMinMaxValues(0, 1)
    f.nameText = f:CreateFontString(nil, "OVERLAY")
    L.StyleName(f.nameText, f, nil, m)
    f.classIcon = L.ClassIcon(f)
    L.PlaceClass(f.classIcon, f, m)
    f.lvl = L.Level(f)
    L.PlaceLevel(f.lvl, f, m)
end

local function Update(f)
    local unit = f and f.unit
    if not (unit and f:IsVisible() and UnitExists(unit)) then return end
    local hb, pb = f.hb, f.pb
    pcall(hb.SetMinMaxValues, hb, 0, UnitHealthMax(unit))
    pcall(hb.SetValue, hb, UnitHealth(unit))

    -- players in class colors, everyone else in the game's hostile / neutral /
    -- friendly color (as their nameplate); grey once dead
    local okP, isPlayer = pcall(UnitIsPlayer, unit)
    isPlayer = okP and not isSecret(isPlayer) and isPlayer
    local okD, dead = pcall(UnitIsDeadOrGhost, unit)
    local class
    if isPlayer then
        local ok, _, token = pcall(UnitClass, unit)
        if ok and not isSecret(token) then class = token end
    end
    local cc = L.ClassColor(class)
    if okD and dead and not isSecret(dead) then
        hb:SetStatusBarColor(0.5, 0.5, 0.5)
    elseif cc then
        hb:SetStatusBarColor(cc.r, cc.g, cc.b)
    elseif not pcall(function() hb:SetStatusBarColor(UnitSelectionColor(unit)) end) then
        hb:SetStatusBarColor(0.9, 0.1, 0.1)
    end
    L.ShowClass(f.classIcon, class)

    local okT, pType, token = pcall(UnitPowerType, unit)
    if okT then
        pcall(pb.SetMinMaxValues, pb, 0, UnitPowerMax(unit, pType))
        pcall(pb.SetValue, pb, UnitPower(unit, pType))
        if not isSecret(token) then pb:SetStatusBarColor(L.PowerColor(token or "MANA")) end
    end

    pcall(f.nameText.SetText, f.nameText, UnitName(unit))
    L.ShowLevel(f.lvl, unit)

    -- faded out of range, as Blizzard fades the party and raid frames. The
    -- game can only tell for your group and pets; anyone else stays solid.
    local alpha = 1
    if ns.db.rangeFade and UnitInRange then
        local ok, inRange, checked = pcall(UnitInRange, unit)
        if ok and checked and not isSecret(checked) and not isSecret(inRange) and not inRange then alpha = 0.55 end
    end
    f:SetAlpha(alpha)
end

-- the focus's cast bar: the game's own small cast bar, given the focus unit
local function CastBar(f, unit)
    for _, tmpl in ipairs({ "SmallCastingBarFrameTemplate", "CastingBarFrameTemplate" }) do
        local ok, bar = pcall(CreateFrame, "StatusBar", nil, f, tmpl)
        if ok and bar and bar.SetUnit then
            bar:SetSize(W - 8, CAST_H)
            bar:SetPoint("BOTTOM", f, "TOP", 0, 6)
            if pcall(bar.SetUnit, bar, unit, false, true) then return bar end
            bar:Hide()
        end
    end
end

-------------------------------------------------------------------------------
--  The frames
-------------------------------------------------------------------------------
-- under UIParent, so a frame put here keeps its size and spot (we anchor to it)
local hidden = CreateFrame("Frame", nil, UIParent)
hidden:Hide()

-- a Blizzard frame under our hidden parent while ours is on; only touched
-- once we have moved it, so turning ours off gives it back
local function Stow(b, on)
    if not b or InCombatLockdown() then return end
    if on then
        if b:GetParent() ~= hidden then
            b.__bnfParent = b:GetParent()
            b:SetParent(hidden)
        end
    elseif b:GetParent() == hidden then
        b:SetParent(b.__bnfParent or UIParent)
    end
end

local SPECS = {
    tot = {
        unit = "targettarget", option = "tot", name = "BetterNativeFramesToT", place = PlaceToT,
        -- Blizzard's own little target-of-target frame: off while ours is on
        quiet = function(on)
            if not InCombatLockdown() then pcall(SetCVar, "showTargetOfTarget", on and "0" or "1") end
            local b = (TargetFrame and TargetFrame.totFrame) or _G.TargetFrameToT
            if not b then return end
            if not b.__bnfQuiet then
                b.__bnfQuiet = true
                b:HookScript("OnShow", function(self) if ns.db.tot then self:SetAlpha(0) end end)
            end
            b:SetAlpha(on and 0 or 1)
        end,
    },
    focus = {
        unit = "focus", option = "focus", name = "BetterNativeFramesFocus", place = PlaceFocus, cast = true,
        quiet = function(on) Stow(FocusFrame, on) end,
    },
    pet = {
        unit = "pet", option = "pet", name = "BetterNativeFramesPet", place = PlacePet,
        quiet = function(on) Stow(PetFrame, on) end,
    },
}
local ORDER = { "tot", "focus", "pet" }
local frames = {}

local function Build(spec)
    local f = CreateFrame("Button", spec.name, UIParent, "SecureUnitButtonTemplate")
    f:SetSize(W, H)
    f.unit = spec.unit
    f:SetAttribute("unit", spec.unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")
    Dress(f)
    if spec.cast then f.castBar = CastBar(f, spec.unit) end
    f:SetScript("OnEnter", function(self) if UnitFrame_OnEnter then UnitFrame_OnEnter(self) end end)
    f:SetScript("OnLeave", function(self) if UnitFrame_OnLeave then UnitFrame_OnLeave(self) end end)
    f:HookScript("OnShow", function(self) ns.Try("small frame", Update, self) end)
    -- a light poll while shown (targettarget sends no events of its own)
    local t = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        t = t + elapsed
        if t < 0.2 then return end
        t = 0
        ns.Try("small frame", Update, self)
    end)
    return f
end

local function Enable(key)
    local spec = SPECS[key]
    if InCombatLockdown() then
        ns.RunOutOfCombat("small:" .. key, function() Enable(key) end)
        return
    end
    local f = frames[key]
    if not ns.db[spec.option] then
        if f then
            UnregisterUnitWatch(f)
            f:Hide()
        end
        if f or key == "tot" then spec.quiet(false) end
        return
    end
    f = f or Build(spec)
    frames[key] = f
    spec.place(f)
    RegisterUnitWatch(f)
    spec.quiet(true)
    ns.Try("small frame", Update, f)
end

local function EnableAll()
    for _, key in ipairs(ORDER) do ns.Try("small frame " .. key, Enable, key) end
end

local function PlaceAll()
    if InCombatLockdown() then return end
    for _, key in ipairs(ORDER) do
        local f = frames[key]
        if f and ns.db[SPECS[key].option] then SPECS[key].place(f) end
    end
end

ns.OnLogin(function()
    EnableAll()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_TARGET", "UNIT_PET",
        "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_TARGET" and unit ~= "target" then return end
        if event == "UNIT_PET" and unit ~= "player" then return end
        if event == "PLAYER_TARGET_CHANGED" or event == "UNIT_TARGET" or event == "PLAYER_FOCUS_CHANGED"
            or event == "UNIT_PET" then
            for _, f in pairs(frames) do ns.Try("small frame", Update, f) end
            return
        end
        C_Timer.After(0.2, PlaceAll)
    end)
    -- Edit Mode: Blizzard's focus frame back while it's open, so it can be dragged
    if EventRegistry then
        EventRegistry:RegisterCallback("EditMode.Enter", function()
            if ns.db.focus then Stow(FocusFrame, false) end
        end, ns)
        EventRegistry:RegisterCallback("EditMode.Exit", function()
            if ns.db.focus then
                Stow(FocusFrame, true)
                C_Timer.After(0.2, PlaceAll)
            end
        end, ns)
    end
end)
ns.OnRefresh(EnableAll)

-------------------------------------------------------------------------------
--  Demo samples (Frames/Demo.lua), where ours go
-------------------------------------------------------------------------------
local function Sample(parent, place, name, level, color, label)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, H)
    Dress(f)
    place(f)
    f.hb:SetValue(0.65)
    f.hb:SetStatusBarColor(color[1], color[2], color[3])
    f.pb:SetValue(0.5)
    f.pb:SetStatusBarColor(L.PowerColor("MANA"))
    f.nameText:SetText(name)
    f.classIcon:Hide()
    f.lvl.text:SetText(level)
    local c = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
    if c then f.lvl.text:SetTextColor(c.r, c.g, c.b) end
    local l = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    l:SetText(label)
    l:SetPoint("BOTTOM", f, "TOP", 0, 4)
    return f, l
end

function ns.BuildSmallDemo(parent)
    if ns.db.tot then Sample(parent, PlaceToT, "Gnoll Brute", 58, { 1, 0, 0 }, "Target of target") end
    if ns.db.pet then Sample(parent, PlacePet, "Wolf", 58, { 0, 0.8, 0 }, "Pet") end
    if ns.db.focus then
        local f, fl = Sample(parent, PlaceFocus, "Gnoll Mystic", 57, { 1, 0, 0 }, "Focus")
        local cb = CreateFrame("StatusBar", nil, f)
        cb:SetSize(W - 8, CAST_H)
        cb:SetPoint("BOTTOM", f, "TOP", 0, 6)
        cb:SetStatusBarTexture(L.BAR)
        cb:SetMinMaxValues(0, 1)
        cb:SetValue(0.6)
        cb:SetStatusBarColor(1, 0.7, 0)
        local bg = cb:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.6)
        local ct = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ct:SetPoint("CENTER")
        ct:SetText("Fireball")
        fl:ClearAllPoints()
        fl:SetPoint("BOTTOM", cb, "TOP", 0, 3)
    end
end

ns.AddStats(function()
    local parts = {}
    for _, key in ipairs(ORDER) do
        local f = frames[key]
        parts[#parts + 1] = ("%s=%s/%s"):format(key, tostring(ns.db[SPECS[key].option]),
            f and (f:IsShown() and "shown" or "hidden") or "none")
    end
    return "small: " .. table.concat(parts, " ") .. (frames.focus and (" focusCast=" .. tostring(frames.focus.castBar ~= nil)) or "")
end)
