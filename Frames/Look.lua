-------------------------------------------------------------------------------
--  Better Native Frames - the look
--
--  How every frame here is drawn, the way your own player and target frames
--  draw their bars: the unit frame bar texture, each piece (name strip,
--  health, power) in its own rounded bronze outline on a dark fill, a gold
--  name, a round class crest. Shared by the party and raid frames, the small
--  frames and the demo.
-------------------------------------------------------------------------------
local _, ns = ...

local isSecret = issecretvalue or function() return false end

local L = {}
ns.Look = L

L.BAR    = "Interface\\TargetingFrame\\UI-StatusBar"
L.ROUND  = "Interface\\Tooltips\\UI-Tooltip-Border"
L.BRONZE = { 0.62, 0.5, 0.3 }        -- the edge of your own frame's bars
L.DARK   = { 0.06, 0.05, 0.03, 0.95 }
L.STRIP  = { 0.42, 0.34, 0.22 }      -- the name strip: tinted bar texture
L.GOLD   = { 1, 0.82, 0 }            -- GameFontNormal's gold
L.CLASS_CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
L.LEVEL_W = 18                         -- room for the level at the strip's right end

-- edge: frame edge to the pieces (room for the outline); seam: between
-- pieces, so their outlines just meet; outline: its weight
L.PARTY = { edge = 3, seam = 5, outline = 12, strip = true, powerShare = 0.26 }
L.RAID  = { edge = 2, seam = 3, outline = 8, strip = false, powerShare = 0.2 }
L.SMALL = { edge = 2, seam = 3, outline = 8, strip = true, powerShare = 0.26 }

-- where everything goes inside a frame of height h
function L.Metrics(h, st)
    local seams = st.strip and 2 or 1
    local inner = h - 2 * st.edge - seams * st.seam
    local power = math.max(3, math.floor(inner * st.powerShare + 0.5))
    local strip = st.strip and math.floor((inner - power) / 2 + 0.5) or 0
    return { st = st, edge = st.edge, seam = st.seam, strip = strip, health = inner - power - strip, power = power }
end

function L.BadgeSize(m) return m.strip + 4 end

-- A rounded bronze outline around one piece, over it so the piece's square
-- corners sit under the curve.
local function Outline(f, d, key, piece, m)
    local o = d[key]
    if not o then
        o = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        o:EnableMouse(false)
        d[key] = o
    end
    if o.SetBackdrop and o.__weight ~= m.st.outline then
        o.__weight = m.st.outline
        o:SetBackdrop({ edgeFile = L.ROUND, edgeSize = m.st.outline })
        local c = d.color or L.BRONZE
        o:SetBackdropBorderColor(c[1], c[2], c[3])
    end
    o:SetFrameLevel(f:GetFrameLevel() + 6) -- over the bars, under icons and text
    o:ClearAllPoints()
    o:SetPoint("TOPLEFT", piece, "TOPLEFT", -m.edge, m.edge)
    o:SetPoint("BOTTOMRIGHT", piece, "BOTTOMRIGHT", m.edge, -m.edge)
    o:Show()
    return o
end

-- every outline of a frame in one color (threat, dispel), or bronze (nil)
function L.SetEdgeColor(f, r, g, b)
    local d = f.__bnfDeco
    if not d then return end
    if r then d.color = { r, g, b } else d.color = nil end
    local c = d.color or L.BRONZE
    for _, k in ipairs({ "stripEdge", "healthEdge", "powerEdge" }) do
        local o = d[k]
        if o and o.SetBackdropBorderColor then o:SetBackdropBorderColor(c[1], c[2], c[3]) end
    end
end

function L.Decorate(f, m)
    local d = f.__bnfDeco
    if not d then
        d = {}
        d.fill = f:CreateTexture(nil, "BACKGROUND", nil, -7)
        d.fill:SetColorTexture(L.DARK[1], L.DARK[2], L.DARK[3], L.DARK[4])
        d.strip = f:CreateTexture(nil, "BORDER", nil, 1)
        d.strip:SetTexture(L.BAR)
        d.strip:SetVertexColor(L.STRIP[1], L.STRIP[2], L.STRIP[3])
        f.__bnfDeco = d
    end
    d.fill:ClearAllPoints()
    d.fill:SetPoint("TOPLEFT", f, "TOPLEFT", m.edge, -m.edge)
    d.fill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -m.edge, m.edge)
    d.fill:Show()
    if m.strip > 0 then
        d.strip:ClearAllPoints()
        d.strip:SetPoint("TOPLEFT", f, "TOPLEFT", m.edge, -m.edge)
        d.strip:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -m.edge, -(m.edge + m.strip))
        d.strip:Show()
        Outline(f, d, "stripEdge", d.strip, m)
    else
        d.strip:Hide()
        if d.stripEdge then d.stripEdge:Hide() end
    end
    return d
end

function L.PlaceBars(f, health, power, m)
    local d = f.__bnfDeco
    local top = m.edge + (m.strip > 0 and m.strip + m.seam or 0)
    health:ClearAllPoints()
    health:SetPoint("TOPLEFT", f, "TOPLEFT", m.edge, -top)
    health:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -m.edge, m.edge + m.power + m.seam)
    health:SetStatusBarTexture(L.BAR)
    if d then Outline(f, d, "healthEdge", health, m) end
    if power then
        power:ClearAllPoints()
        power:SetPoint("TOPLEFT", f, "BOTTOMLEFT", m.edge, m.edge + m.power)
        power:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -m.edge, m.edge)
        power:SetStatusBarTexture(L.BAR)
        if d then
            Outline(f, d, "powerEdge", power, m)
            d.powerEdge:SetShown(power:IsShown()) -- no power bar, no outline
        end
    end
end

-- the name in gold on the strip, between the class icon (or `after`) and the level
function L.StyleName(fs, f, after, m)
    fs:SetFontObject(GameFontNormalSmall)
    fs:SetTextColor(L.GOLD[1], L.GOLD[2], L.GOLD[3])
    fs:SetJustifyH("LEFT")
    fs:SetShadowOffset(1, -1)
    fs:ClearAllPoints()
    local y = -(m.edge + m.strip / 2)
    if after then
        fs:SetPoint("LEFT", after, "RIGHT", 2, 0)
    else
        fs:SetPoint("LEFT", f, "TOPLEFT", m.edge + L.BadgeSize(m) + 1, y)
    end
    fs:SetPoint("RIGHT", f, "TOPRIGHT", -(m.edge + 2 + L.LEVEL_W), y)
end

-- a round class crest at the strip's left end, where classic frames have a portrait
function L.ClassIcon(f)
    local c = f.__bnfClass
    if c then return c end
    c = CreateFrame("Frame", nil, f)
    c:SetFrameLevel(f:GetFrameLevel() + 8)
    c:EnableMouse(false)
    c.tex = c:CreateTexture(nil, "ARTWORK")
    c.tex:SetAllPoints()
    c.tex:SetTexture(L.CLASS_CIRCLES)
    f.__bnfClass = c
    return c
end

function L.ShowClass(c, class)
    local tc = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if tc and ns.db.classIcons then
        c.tex:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        c:Show()
    else
        c:Hide()
    end
end

function L.PlaceClass(c, f, m)
    local s = L.BadgeSize(m)
    c:SetSize(s, s)
    c:ClearAllPoints()
    c:SetPoint("CENTER", f, "TOPLEFT", m.edge + s / 2 - 1, -(m.edge + m.strip / 2))
end

-- the level: plain text at the strip's right end
function L.Level(f)
    local b = f.__bnfLevel
    if b then return b end
    b = CreateFrame("Frame", nil, f)
    b:SetFrameLevel(f:GetFrameLevel() + 8)
    b:EnableMouse(false)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    b.text:SetJustifyH("RIGHT")
    f.__bnfLevel = b
    return b
end

function L.PlaceLevel(b, f, m)
    b:SetSize(L.LEVEL_W, m.strip)
    b:ClearAllPoints()
    b:SetPoint("RIGHT", f, "TOPRIGHT", -(m.edge + 1), -(m.edge + m.strip / 2))
end

-- level text, colored by difficulty; never compares a hidden value
function L.ShowLevel(b, unit)
    local t = b.text
    if not ns.db.levels then b:Hide() return end
    local ok, lvl = pcall(UnitLevel, unit)
    if not ok then b:Hide() return end
    if not isSecret(lvl) and lvl == nil then b:Hide() return end
    if isSecret(lvl) then
        pcall(t.SetFormattedText, t, "%d", lvl)
        t:SetTextColor(L.GOLD[1], L.GOLD[2], L.GOLD[3])
    elseif lvl > 0 then
        t:SetText(lvl)
        local c = GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
        if c then t:SetTextColor(c.r, c.g, c.b) else t:SetTextColor(L.GOLD[1], L.GOLD[2], L.GOLD[3]) end
    else
        t:SetText("??")
        t:SetTextColor(1, 0.1, 0.1)
    end
    b:Show()
end

function L.PowerColor(token)
    local c = PowerBarColor and PowerBarColor[token]
    if c then return c.r, c.g, c.b end
    return 0, 0, 1
end

function L.ClassColor(class)
    return class and ((C_ClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
end

-- "961 | 100%": the numbers your own frame shows. Hidden values are only
-- handed to the text, never compared.
local Abbrev = AbbreviateNumbers or tostring
local SCALE100 = CurveConstants and CurveConstants.ScaleTo100

function L.HealthText(fs, unit)
    if UnitHealthPercent and SCALE100 then
        fs:SetFormattedText("%s | %d%%", Abbrev(UnitHealth(unit)), UnitHealthPercent(unit, true, SCALE100))
    else
        local cur, max = UnitHealth(unit), UnitHealthMax(unit)
        fs:SetFormattedText("%s | %d%%", Abbrev(cur), max > 0 and cur / max * 100 or 0)
    end
end

function L.PowerText(fs, unit)
    local pType = UnitPowerType(unit)
    if UnitPowerPercent and SCALE100 then
        fs:SetFormattedText("%s | %d%%", Abbrev(UnitPower(unit, pType)), UnitPowerPercent(unit, pType, true, SCALE100))
    else
        local cur, max = UnitPower(unit, pType), UnitPowerMax(unit, pType)
        fs:SetFormattedText("%s | %d%%", Abbrev(cur), max > 0 and cur / max * 100 or 0)
    end
end
