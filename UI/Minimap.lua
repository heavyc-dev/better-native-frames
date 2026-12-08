-------------------------------------------------------------------------------
--  Better Native Frames - minimap access
--    * always: an entry in Blizzard's addon compartment (the minimap's addon
--      menu), from the TOC's AddonCompartmentFunc
--    * optional: a round minimap button in Blizzard's own minimap-button art,
--      dragged around the minimap's edge
--  Left click: options; right click: the demo.
-------------------------------------------------------------------------------
local _, ns = ...

local function Click(button)
    if button == "RightButton" then
        ns.ToggleDemo()
    else
        ns.OpenOptions()
    end
end

local function Tooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText(ns.NAME)
    GameTooltip:AddLine("Left click: options", 1, 1, 1)
    GameTooltip:AddLine("Right click: demo", 1, 1, 1)
    GameTooltip:Show()
end

-- the addon compartment (names come from the TOC)
function BetterNativeFrames_OnCompartmentClick(_, button) Click(button) end
function BetterNativeFrames_OnCompartmentEnter(_, frame) Tooltip(frame) end
function BetterNativeFrames_OnCompartmentLeave() GameTooltip:Hide() end

-------------------------------------------------------------------------------
--  The round button
-------------------------------------------------------------------------------
local ICON = "Interface\\Icons\\Spell_Holy_PrayerOfHealing"
local button

local function Place()
    local a = math.rad(ns.db.minimapAngle or 200)
    local r = (Minimap:GetWidth() / 2) + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function Build()
    local b = CreateFrame("Button", "BetterNativeFramesMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local overlay = b:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture(ICON)
    icon:SetPoint("TOPLEFT", 7, -6)
    b:SetScript("OnClick", function(_, btn) Click(btn) end)
    b:SetScript("OnEnter", Tooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            ns.db.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
            Place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    return b
end

local function Update()
    if ns.db.minimapButton then
        button = button or Build()
        Place()
        button:Show()
    elseif button then
        button:Hide()
    end
end

ns.OnLogin(Update)
ns.OnRefresh(Update)
