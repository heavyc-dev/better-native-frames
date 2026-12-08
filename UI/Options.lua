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

-- a number saved in BetterNativeFramesDB
local function Slider(key, name, lo, hi, step, tooltip)
    local setting = Settings.RegisterAddOnSetting(category, "BNF_" .. key, key, ns.db, Settings.VarType.Number,
        name, ns.defaults[key])
    setting:SetValueChangedCallback(function() ns.Refresh() end)
    local opts = Settings.CreateSliderOptions(lo, hi, step)
    if MinimalSliderWithSteppersMixin then opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right) end
    Settings.CreateSlider(category, setting, opts, tooltip)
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

-- a choice saved elsewhere (profiles): its own get / set, choices built when
-- the list opens
local function ProxyChoice(id, name, default, get, set, choices, tooltip)
    local setting = Settings.RegisterProxySetting(category, "BNF_" .. id, Settings.VarType.String, name, default,
        get, set)
    local function Options()
        local c = Settings.CreateControlTextContainer()
        for _, ch in ipairs(choices()) do c:Add(ch[1], ch[2]) end
        return c:GetData()
    end
    Settings.CreateDropdown(category, setting, Options, tooltip)
end

-- show values changed from outside the panel (profiles, Match my frame)
local function Redisplay()
    if SettingsPanel and SettingsPanel:IsShown() and SettingsPanel.DisplayCategory then
        pcall(SettingsPanel.DisplayCategory, SettingsPanel, category)
    end
end
O.Redisplay = Redisplay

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
    Check("deadLook", "Grey when dead or offline",
        "Someone dead or offline gets a grey outline, a grey class crest and name. Blizzard's own \"Dead\" / \"Offline\" text stays.")
    Check("groupIcons", "Leader and raid marker",
        "A leader crown (assistant badge in raids) on the top-left corner, and the raid marker on the top edge, as on the target frame. Role icons, ready checks, summons and resurrections are Blizzard's own and stay as they are.")
    Check("healBars", "Incoming heals like your own frame",
        "Heals on the way are drawn in the bar texture, in your own frame's colors, instead of flat. Show them at all with Blizzard's \"Display Incoming Heals\" (Options > Interface > Raid Frames). Turning off needs a reload.")
    if ToggleClickBindingFrame then
        Button("Click casting", "Open", function() ToggleClickBindingFrame() end,
            "Blizzard's own click casting (the spellbook's Click Casting button) works on every frame here: the party and raid frames, target of target, focus and pet.")
    end

    Header("Buff icons")
    Choice("buffIcons", "Buffs", {
        { "missing", "Missing ones I can cast (click to cast)" },
        { "yours", "Mine on them, with timers" },
        { "off", "Off" },
    }, "Missing: an icon for each of your buffs someone is missing (Fortitude, Mark of the Wild, Arcane Intellect...), click it to cast. Gone once they have it. Mine: the buffs you've put on them, with timers, in combat too." .. (ns.Buffs and ns.Buffs.ClassNote and ("|n|n" .. ns.Buffs.ClassNote()) or ""))
    Check("dispelIcons", "Debuffs I can remove (click to dispel)",
        "An icon for a debuff you can remove, in its type's color; click it to cast your dispel on them.")
    Check("hotIcons", "My heals over time",
        "Your Rejuvenation, Regrowth, Renew or Power Word: Shield on them, with timers. In \"Mine on them\" they're among your buffs already.")
    Check("groupBuffs", "Group version when several need it",
        "When 3 or more in one party are missing the same buff, their icons cast the group version instead (Gift of the Wild, Prayer of Fortitude, Prayer of Spirit, Arcane Brilliance), if you know it and have its reagent.")
    Check("buffGlow", "Pulse on the clickable icons", "A soft gold pulse (dispels: in the debuff's color) so they catch your eye.")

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
        Redisplay()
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
    local NUDGE = "Moves it from its spot beside the frame, in UI units. 0 is where it goes by default."
    Slider("totX", "Target of target: left / right", -200, 200, 1, NUDGE)
    Slider("totY", "Target of target: down / up", -200, 200, 1, NUDGE)
    Slider("petX", "Pet: left / right", -200, 200, 1, NUDGE)
    Slider("petY", "Pet: down / up", -200, 200, 1, NUDGE)
    Check("rangeFade", "Fade out of range",
        "Small frames fade when the unit is out of range, as Blizzard fades the party and raid frames. The game can tell for your group and pets; anyone else stays solid.")

    local P = ns.Profiles
    if P then
        Header("Profiles")
        local function Names(withNone)
            local list = {}
            if withNone then list[1] = { "", "(keep the active one)" } end
            for _, n in ipairs(P.Names()) do list[#list + 1] = { n, n } end
            return list
        end
        ProxyChoice("profile", "Profile", P.DEFAULT,
            function() return P.Active() end,
            function(v) if v ~= P.Active() then P.Use(v) Redisplay() end end,
            function() return Names(false) end,
            "Every setting on this page except size & layout (those are your Edit Mode layout's). Profiles are shared by all your characters; each remembers its own.")
        Button("New profile", "New", function() P.ShowNew() end, "A new profile, starting as a copy of your current settings.")
        Button("Delete profile", "Delete", function() P.ShowDelete() end, "Deletes the active profile (not Default).")
        for g = 1, 2 do
            ProxyChoice("spec" .. g, ("Talent spec %d uses"):format(g), "",
                function() return P.SpecProfile(g) or "" end,
                function(v) P.SetSpecProfile(g, v) Redisplay() end,
                function() return Names(true) end,
                "With dual talent specs: switching spec switches to this profile.")
        end
        Button("Reset to defaults", "Reset", function() P.ShowReset() end,
            "Every setting on this page back to how it comes, in the active profile. Size & layout stay as they are.")
        Button("Export settings", "Export", function() P.ShowExport() end,
            "Your settings and size & layout as one line of text, to keep or share. Same as /bnf export.")
        Button("Import settings", "Import", function() P.ShowImport() end,
            "Paste a line from Export. Size & layout wait for Apply above. Same as /bnf import.")
    end

    Header("Access")
    Check("minimapButton", "Minimap button",
        "A round button on the minimap's edge (drag it around). The addon is always in the minimap's addon menu too.")

    Settings.RegisterAddOnCategory(category)
end

-- The game only lets an addon open Settings out of combat: in a fight,
-- open it once the fight ends.
function ns.OpenOptions()
    if not category then return end
    if InCombatLockdown() then
        ns.Print("Options open when this fight ends.")
        ns.RunOutOfCombat("openOptions", ns.OpenOptions)
        return
    end
    Settings.OpenToCategory(category:GetID())
end

ns.OnLogin(function()
    ns.Try("options", Build)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:SetScript("OnEvent", function() current = nil end)
end)

-------------------------------------------------------------------------------
--  The party look needs Blizzard's raid-style party frames. With the
--  portrait ones in use it would do nothing, silently: offer to switch, once
--  after login, and again whenever the party look is turned on.
-------------------------------------------------------------------------------
StaticPopupDialogs["BETTERNATIVEFRAMES_RAIDSTYLE"] = {
    text = "Better Native Frames' party look works on Blizzard's raid-style party frames, but you're using the portrait ones.\n\nSwitch to raid-style party frames? (saved in your Edit Mode layout; reloads)",
    button1 = "Switch",
    button2 = "Not now",
    OnAccept = function() O.Apply({ raidStyle = true }) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local function PortraitParty()
    local v = O.Values()
    return ns.db.party and v.raidStyle == false
end

local function OfferRaidStyle()
    if InCombatLockdown() or not PortraitParty() then return end
    StaticPopup_Show("BETTERNATIVEFRAMES_RAIDSTYLE")
end

ns.OnLogin(function()
    -- the walkthrough asks this itself; after that, once
    if not ns.db.wizardOffered or ns.db.raidStyleOffered then return end
    C_Timer.After(5, function()
        if PortraitParty() then
            ns.db.raidStyleOffered = true
            OfferRaidStyle()
        end
    end)
end)

local partyWasOn
ns.OnLogin(function() partyWasOn = ns.db.party end)
ns.OnRefresh(function()
    if ns.db.party and not partyWasOn then OfferRaidStyle() end
    partyWasOn = ns.db.party
end)
