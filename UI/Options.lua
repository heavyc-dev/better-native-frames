-------------------------------------------------------------------------------
--  Better Native Frames - options, in Blizzard's own Settings window
--  (Options > AddOns > Better Native Frames), built with its own controls.
--
--  "Size & layout" are Edit Mode's settings for the party and raid frames
--  (Core/EditMode.lua): changes wait until "Apply", which saves them into
--  your Edit Mode layout and reloads. The demo shows them as you change them.
-------------------------------------------------------------------------------
local _, ns = ...

local O = {}
ns.Options = O

local category
local current       -- the active Edit Mode layout's values (Core/EditMode.lua)
local pending = {}  -- changed here, not applied yet

local function Current()
    if not current then current = ns.EditMode.Read() end
    return current
end

-- current values with pending changes on top
function O.Values()
    local v = {}
    for k, val in pairs(Current() or {}) do v[k] = val end
    for k, val in pairs(pending) do v[k] = val end
    return v
end

function O.HasPending() return next(pending) ~= nil end

local function Changed()
    if ns.DemoShown and ns.DemoShown() then ns.Refresh() end
end

-- an Edit Mode value to apply later (the walkthrough uses this too); nil or
-- the current value clears it
function O.SetPending(key, value)
    local cur = Current()
    if value == nil or (cur and cur[key] == value) then pending[key] = nil else pending[key] = value end
    Changed()
end

-------------------------------------------------------------------------------
--  Building blocks
-------------------------------------------------------------------------------
local function Header(text)
    local layout = SettingsPanel:GetLayout(category)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
end

local function Button(name, text, onClick, tooltip)
    local layout = SettingsPanel:GetLayout(category)
    layout:AddInitializer(CreateSettingsButtonInitializer(name, text, onClick, tooltip, true))
end

-- an option saved in BetterNativeFramesDB
local function Check(key, name, tooltip)
    local setting = Settings.RegisterAddOnSetting(category, "BNF_" .. key, key, ns.db, Settings.VarType.Boolean,
        name, ns.defaults[key])
    setting:SetValueChangedCallback(function() ns.Refresh() end)
    Settings.CreateCheckbox(category, setting, tooltip)
    return setting
end

local function Choice(key, name, choices, tooltip)
    local setting = Settings.RegisterAddOnSetting(category, "BNF_" .. key, key, ns.db, Settings.VarType.String,
        name, ns.defaults[key])
    setting:SetValueChangedCallback(function() ns.Refresh() end)
    local function Options()
        local c = Settings.CreateControlTextContainer()
        for _, ch in ipairs(choices) do c:Add(ch[1], ch[2], ch[3]) end
        return c:GetData()
    end
    Settings.CreateDropdown(category, setting, Options, tooltip)
end

-- an Edit Mode value: shown from your layout, changed here until Apply
local function Proxy(key, name, varType, default)
    return Settings.RegisterProxySetting(category, "BNF_EM_" .. key, varType, name, default,
        function()
            local v = O.Values()[key]
            if v == nil then return default end
            return v
        end,
        function(value) O.SetPending(key, value) end)
end

local function EditModeCheck(key, name, tooltip)
    Settings.CreateCheckbox(category, Proxy(key, name, Settings.VarType.Boolean, false), tooltip)
end

local function EditModeSlider(key, name, lo, hi, step, default, tooltip)
    local setting = Proxy(key, name, Settings.VarType.Number, default)
    local opts = Settings.CreateSliderOptions(lo, hi, step)
    if MinimalSliderWithSteppersMixin then opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right) end
    Settings.CreateSlider(category, setting, opts, tooltip)
end

local function EditModeChoice(key, name, choices, tooltip)
    local setting = Proxy(key, name, Settings.VarType.Number, choices[1][1])
    local function Options()
        local c = Settings.CreateControlTextContainer()
        for _, ch in ipairs(choices) do c:Add(ch[1], ch[2]) end
        return c:GetData()
    end
    Settings.CreateDropdown(category, setting, Options, tooltip)
end

-------------------------------------------------------------------------------
--  Apply the Edit Mode changes (saves your layout and reloads)
-------------------------------------------------------------------------------
function O.Apply(values)
    values = values or pending
    if next(values) == nil then
        ns.Print("Nothing to apply.")
        return true
    end
    local ok, why = ns.EditMode.Apply(values)
    if not ok then
        ns.Print(why)
        return false
    end
    wipe(pending)
    ReloadUI()
    return true
end

-------------------------------------------------------------------------------
--  The page
-------------------------------------------------------------------------------
local function Build()
    category = Settings.RegisterVerticalLayoutCategory(ns.NAME)
    local L = ns.EditMode.LIMITS

    Header("Preview")
    Button("Demo", "Show / hide", function() ns.ToggleDemo() end,
        "Shows every frame where it goes, with made-up teammates: no group needed. Updates as you change options here. Same as /bnf demo.")
    if ns.OpenWizard then
        Button("Setup walkthrough", "Start", function() ns.OpenWizard() end,
            "Step by step through the look, size, layout and extras, with the demo beside it. Same as /bnf setup.")
    end

    Header("The look")
    Check("party", "Party frames",
        "Raid-style party frames in the native look: a name strip with class icon and level, health and power bars in rounded bronze outlines, like your own frame. Needs \"Raid-style party frames\" below. Turning off needs a reload.")
    Check("raid", "Raid frames",
        "Raid frames in the same look, smaller: no name strip, the name stays in the health bar. Turning off needs a reload.")
    Check("dispel", "Dispel color on the outline",
        "When someone has a debuff you can remove, their outline takes its type's color: magic blue, curse purple, poison green, disease brown. White when the game hides the type in combat.")
    Check("threat", "Threat color on the outline",
        "Yellow when someone is about to pull aggro, orange / red when they have it. When the game hides threat in combat, Blizzard's own aggro glow shows it instead.")
    Check("classIcons", "Class icons", "A round class crest at the left end of each party frame's name strip.")
    Check("levels", "Levels", "The level at the right end of each party frame's name strip, colored by difficulty.")
    Check("healthText", "Health as \"961 | 100%\"",
        "When Blizzard's health text is on (Options > Interface > Raid Frames), party frames show it like your own frame.")
    Choice("powerText", "Power numbers", {
        { "always", "Always" },
        { "auto", "In combat and on mouseover" },
        { "off", "Off" },
    }, "Mana, rage or energy as \"961 | 100%\" on the party frames' power bar.")

    Header("Size & layout (saved in Edit Mode)")
    EditModeCheck("raidStyle", "Raid-style party frames",
        "Blizzard's raid-style party frames (needed for the look above) instead of the portrait ones. The same switch as in Edit Mode.")
    EditModeCheck("horizontal", "Party in a row", "Side by side instead of a column. The same switch as in Edit Mode.")
    EditModeSlider("partyW", "Party width", L.minW, L.maxW, 2, 120)
    EditModeSlider("partyH", "Party height", L.minH, L.maxH, 2, 56)
    Button("Match my frame", "Match", function()
        local w, h = ns.EditMode.MatchPlayerSize()
        O.SetPending("partyW", w)
        O.SetPending("partyH", h)
        ns.Print("Party size %dx%d, to match your own frame's bars. Apply to keep it.", w, h)
        if SettingsPanel and SettingsPanel:IsShown() and SettingsPanel.DisplayCategory then
            pcall(SettingsPanel.DisplayCategory, SettingsPanel, category) -- show the new values
        end
    end, "Sets the party size so the bars are as wide and tall as your own frame's.")
    EditModeSlider("raidW", "Raid width", L.minW, L.maxW, 2, 72)
    EditModeSlider("raidH", "Raid height", L.minH, L.maxH, 2, 36)
    EditModeChoice("raidGroups", "Raid groups", {
        { 0, "Separate groups, vertical" },
        { 1, "Separate groups, horizontal" },
        { 2, "Combined, vertical" },
        { 3, "Combined, horizontal" },
    }, "How the raid's groups are laid out. The same choice as in Edit Mode.")
    Button("Apply size & layout", "Apply (reloads)", function() O.Apply() end,
        "Saves these into your Edit Mode layout and reloads. You can keep adjusting them in Edit Mode too.")

    Header("Small frames")
    Check("tot", "Target of target", "Who your target is targeting, right of the target frame. Click it to target them. Replaces Blizzard's small one.")
    Check("focus", "Focus", "Your focus where Blizzard's focus frame is (move it in Edit Mode), with its cast bar on top. Replaces Blizzard's focus frame.")
    Check("pet", "Pet", "Your pet, left of your own frame. Replaces Blizzard's pet frame.")

    Header("Access")
    Check("minimapButton", "Minimap button",
        "A round button on the minimap's edge (drag it around). The addon is always in the minimap's addon menu too.")

    Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
    if category then Settings.OpenToCategory(category:GetID()) end
end

ns.OnLogin(function()
    ns.Try("options", Build)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:SetScript("OnEvent", function() current = nil end)
end)
