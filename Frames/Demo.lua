-------------------------------------------------------------------------------
--  Better Native Frames - the demo (/bnf demo, the options' Demo button, the
--  setup walkthrough)
--
--  Every look where it goes, without a group: the party (you and four made-up
--  teammates, one with threat, one with a debuff you can remove, buff and
--  HoT icons), two raid groups (one teammate dead), and the small frames. Plain frames, nothing clickable; gone when
--  combat starts. Sizes and layout come from the options as you change them
--  (before they're applied), so it's a live preview.
-------------------------------------------------------------------------------
local _, ns = ...

local L = ns.Look
local Abbrev = AbbreviateNumbers or tostring

local SAMPLES = {
    { class = "WARRIOR", level = 60, health = 0.86, power = 0.35, threat = 3, marker = 8, missing = true, hots = true },
    { class = "PRIEST",  level = 60, health = 1.00, power = 0.72 },
    { class = "MAGE",    level = 59, health = 0.54, power = 0.90, threat = 1, missing = true },
    { class = "ROGUE",   level = 58, health = 0.23, power = 1.00, dispel = "Poison", hots = true },
}
local RAID_CLASSES = { "WARRIOR", "PRIEST", "MAGE", "ROGUE", "DRUID", "PALADIN", "HUNTER", "WARLOCK",
    "SHAMAN", "WARRIOR" }

local function ClassName(class)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
end

local function TokenFor(class)
    return (class == "WARRIOR" and "RAGE") or (class == "ROGUE" and "ENERGY") or "MANA"
end

local function BarText(bar, value, pct)
    local t = bar:CreateFontString(nil, "OVERLAY", TextStatusBarText and "TextStatusBarText" or "GameFontHighlightSmall")
    t:SetPoint("CENTER", bar, "CENTER", 0, 0)
    t:SetFormattedText("%s | %d%%", Abbrev(math.floor(value)), math.floor(pct * 100 + 0.5))
end

local function MockBars(parent, s, w, h, st)
    local m = L.Metrics(h, st)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    L.Decorate(f, m)
    local hb = CreateFrame("StatusBar", nil, f)
    local pb = CreateFrame("StatusBar", nil, f)
    L.PlaceBars(f, hb, pb, m)
    hb:SetMinMaxValues(0, 1)
    hb:SetValue(s.health)
    pb:SetMinMaxValues(0, 1)
    pb:SetValue(s.power)
    local c = L.ClassColor(s.class)
    if c then hb:SetStatusBarColor(c.r, c.g, c.b) end
    pb:SetStatusBarColor(L.PowerColor(TokenFor(s.class)))
    if s.dead and ns.db.deadLook then
        L.SetEdgeColor(f, 0.35, 0.35, 0.35)
    elseif s.dispel and ns.db.dispel and ns.Group.DISPEL[s.dispel] then
        L.SetEdgeColor(f, unpack(ns.Group.DISPEL[s.dispel]))
    elseif s.threat and ns.db.threat and GetThreatStatusColor then
        L.SetEdgeColor(f, GetThreatStatusColor(s.threat))
    end
    -- leader crown, raid marker
    if ns.db.groupIcons then
        if s.leader then
            local t = f:CreateTexture(nil, "OVERLAY", nil, 7)
            local sz = st == L.RAID and 10 or 12
            t:SetSize(sz, sz)
            t:SetPoint("CENTER", f, "TOPLEFT", st.edge + 2, -(st.edge + 1))
            t:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
        end
        if s.marker then
            local holder = CreateFrame("Frame", nil, f)
            holder:SetAllPoints(f)
            holder:SetFrameLevel(f:GetFrameLevel() + 9)
            local t = holder:CreateTexture(nil, "OVERLAY")
            local sz = st == L.RAID and 12 or 16
            t:SetSize(sz, sz)
            t:SetPoint("CENTER", f, "TOP", 0, -st.edge)
            t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
            if SetRaidTargetIconTexture then pcall(SetRaidTargetIconTexture, t, s.marker) end
        end
    end
    return f, m, hb, pb
end

local function MockParty(parent, s, w, h, inRow)
    local f, m, hb, pb = MockBars(parent, s, w, h, L.PARTY)
    if ns.Buffs then ns.Try("demo buffs", ns.Buffs.Sample, f, hb, s, false, inRow) end
    local name = f:CreateFontString(nil, "OVERLAY")
    L.StyleName(name, f, nil, m)
    name:SetText(s.name or ClassName(s.class))
    if ns.db.healthText then BarText(hb, (s.maxHealth or 4200) * s.health, s.health) end
    if ns.db.powerText == "always" then
        BarText(pb, (TokenFor(s.class) == "MANA" and 3800 or 100) * s.power, s.power)
    end
    local c = L.ClassIcon(f)
    L.PlaceClass(c, f, m)
    L.ShowClass(c, s.class)
    if ns.db.levels then
        local b = L.Level(f)
        L.PlaceLevel(b, f, m)
        b.text:SetText(s.level)
        local dc = GetQuestDifficultyColor and GetQuestDifficultyColor(s.level)
        if dc then b.text:SetTextColor(dc.r, dc.g, dc.b) end
    end
    return f
end

local function MockRaid(parent, s, w, h)
    local f, _, hb = MockBars(parent, s, w, h, L.RAID)
    if ns.Buffs and not s.dead then ns.Try("demo buffs", ns.Buffs.Sample, f, hb, s, true) end
    local name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("TOPLEFT", f, "TOPLEFT", L.RAID.edge + 2, -(L.RAID.edge + 1))
    name:SetPoint("RIGHT", f, "RIGHT", -(L.RAID.edge + 2), 0)
    name:SetJustifyH("LEFT")
    name:SetText(ClassName(s.class))
    if s.dead then
        hb:SetValue(0)
        name:SetTextColor(0.5, 0.5, 0.5)
        local d = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        d:SetPoint("CENTER", hb, "CENTER", 0, -3)
        d:SetText(DEAD or "Dead")
    end
    return f
end

local function Label(p, text)
    local l = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    l:SetPoint("BOTTOM", p, "TOP", 0, 4)
    l:SetText(text)
end

-- a frame's spot in UI units, by its top-left corner
local function TopLeftOf(f)
    if not (f and f:GetLeft() and f:GetTop()) then return nil end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return f:GetLeft() * k, f:GetTop() * k
end

local function BuildParty(p, v)
    local _, myClass = UnitClass("player")
    local list = { {
        class = myClass, level = UnitLevel("player"), health = 1, power = 0.8,
        name = UnitName("player"), maxHealth = UnitHealthMax("player"), leader = true,
    } }
    for _, s in ipairs(SAMPLES) do list[#list + 1] = s end
    local w, h = v.partyW, v.partyH
    local box = CreateFrame("Frame", nil, p)
    for i, s in ipairs(list) do
        local ok, f = pcall(MockParty, box, s, w, h, v.horizontal and true or false)
        if ok and f then
            if v.horizontal then
                f:SetPoint("TOPLEFT", box, "TOPLEFT", (i - 1) * w, 0)
            else
                f:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * h)
            end
        end
    end
    if v.horizontal then box:SetSize(#list * w, h) else box:SetSize(w, #list * h) end
    Label(box, ns.db.party and "Party" or "Party (this look is off)")
    local x, y = TopLeftOf(PartyFrame)
    if x then
        box:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    else
        box:SetPoint("LEFT", UIParent, "LEFT", 40, 120)
    end
end

local function BuildRaid(p, v)
    local w, h = v.raidW, v.raidH
    local perRow = 5
    local horizontalGroups = v.raidGroups == 1 or v.raidGroups == 3
    local box = CreateFrame("Frame", nil, p)
    for i, class in ipairs(RAID_CLASSES) do
        local s = { class = class, health = ({ 1, 0.9, 0.62, 0.35, 1 })[(i - 1) % 5 + 1], power = 0.7,
            threat = (i == 1) and 3 or nil, dispel = (i == 6) and "Magic" or nil,
            hots = i == 2 or i == 7, missing = i == 3, dead = i == 9, marker = (i == 1) and 8 or nil,
            leader = i == 1 }
        local ok, f = pcall(MockRaid, box, s, w, h)
        if ok and f then
            local slot, group = (i - 1) % perRow, math.floor((i - 1) / perRow)
            if horizontalGroups then
                f:SetPoint("TOPLEFT", box, "TOPLEFT", slot * w, -group * h)
            else
                f:SetPoint("TOPLEFT", box, "TOPLEFT", group * w, -slot * h)
            end
        end
    end
    if horizontalGroups then box:SetSize(perRow * w, 2 * h) else box:SetSize(2 * w, perRow * h) end
    Label(box, ns.db.raid and "Raid" or "Raid (this look is off)")
    local x, y = TopLeftOf(CompactRaidFrameContainer)
    if x and CompactRaidFrameContainer:IsShown() then
        box:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    else
        box:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -200)
    end
end

local demo

local function Build()
    if demo then demo:Hide() end
    demo = CreateFrame("Frame", nil, UIParent)
    demo:SetAllPoints(UIParent)
    demo:SetFrameStrata("MEDIUM")
    demo:EnableMouse(false)
    demo:RegisterEvent("PLAYER_REGEN_DISABLED")
    demo:SetScript("OnEvent", demo.Hide)
    local v = ns.Options and ns.Options.Values() or ns.EditMode.Read() or {}
    v.partyW, v.partyH = v.partyW or 120, v.partyH or 56
    v.raidW, v.raidH = v.raidW or 90, v.raidH or 46
    ns.Try("demo party", BuildParty, demo, v)
    ns.Try("demo raid", BuildRaid, demo, v)
    if ns.BuildSmallDemo then ns.Try("demo small", ns.BuildSmallDemo, demo) end
end

function ns.ToggleDemo(show)
    if show == nil then show = not (demo and demo:IsShown()) end
    if not show then
        if demo then demo:Hide() end
        return
    end
    if InCombatLockdown() then
        ns.Print("Not in combat, please.")
        return
    end
    Build()
    demo:Show()
end

function ns.DemoShown() return demo and demo:IsShown() end

-- an option changed while the demo is up: redraw it
ns.OnRefresh(function()
    if ns.DemoShown() then Build() end
end)
