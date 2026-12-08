-------------------------------------------------------------------------------
--  Better Native Frames - the setup walkthrough (/bnf setup, or the options)
--
--  A Blizzard-style window (ButtonFrameTemplate: portrait, title, Back /
--  Next) that walks through the look, size and layout, the outline colors
--  and the small frames, with the demo showing each choice. Optional: the
--  defaults look right without it. Offered once, on the first login.
--  Choices take effect as they're made; size and layout (Edit Mode's) are
--  saved at the end, with a reload.
-------------------------------------------------------------------------------
local _, ns = ...

local ICON = "Interface\\Icons\\Spell_Holy_PrayerOfHealing"
local W, H = 380, 330

local wizard
local step = 1
local finished
local sizeChoice = "match"

-- Edit Mode choices go to the options' pending changes (the demo shows them),
-- applied at Finish; closing the walkthrough before that drops them
local EDIT_KEYS = { "raidStyle", "horizontal", "partyW", "partyH" }
local function Pending(key, value) ns.Options.SetPending(key, value) end
local function Value(key) return ns.Options.Values()[key] end

local function SetSize(choice)
    sizeChoice = choice
    if choice == "match" then
        local w, h = ns.EditMode.MatchPlayerSize()
        Pending("partyW", w)
        Pending("partyH", h)
    else
        Pending("partyW", nil)
        Pending("partyH", nil)
    end
end

local function Set(key, value)
    ns.db[key] = value
    ns.Refresh()
end

-------------------------------------------------------------------------------
--  Controls (Blizzard's own templates)
-------------------------------------------------------------------------------
local function Text(parent, text, template, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    fs:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function Check(parent, y, label, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", -4, y)
    local t = cb.Text or cb.text
    if type(t) == "table" and t.SetText then
        t:SetText(label)
        t:SetFontObject(GameFontHighlight)
    else
        local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        fs:SetText(label)
    end
    cb:SetScript("OnShow", function(self) self:SetChecked(get() and true or false) end)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    cb:SetChecked(get() and true or false)
    return cb
end

-- a choice among a few: radio-style buttons
local function Radio(parent, y, choices, get, set)
    local buttons = {}
    local function Refresh()
        for _, b in ipairs(buttons) do b:SetChecked(get() == b.value) end
    end
    for i, ch in ipairs(choices) do
        local b = CreateFrame("CheckButton", nil, parent, "UIRadioButtonTemplate")
        b:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y - (i - 1) * 24)
        b.value = ch[1]
        local t = b.text or b.Text
        if not (type(t) == "table" and t.SetText) then
            t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            t:SetPoint("LEFT", b, "RIGHT", 4, 0)
        end
        t:SetText(ch[2])
        b:SetScript("OnClick", function(self)
            set(self.value)
            Refresh()
        end)
        buttons[#buttons + 1] = b
    end
    parent:HookScript("OnShow", Refresh)
    Refresh()
end

-------------------------------------------------------------------------------
--  The steps
-------------------------------------------------------------------------------
local STEPS = {
    {
        title = "Welcome",
        build = function(p)
            Text(p, "Better Native Frames draws your party and raid frames like your own player frame: the same bars, rounded bronze outlines and gold names, with clickable icons for missing buffs and debuffs you can remove. Plus small frames for your target's target, focus and pet.", nil, 0)
            Text(p, "This walkthrough takes a minute. Every step shows on the demo around your screen. You can change anything later in Options > AddOns, or with /bnf.", "GameFontNormal", -90)
        end,
    },
    {
        title = "The look",
        build = function(p)
            Text(p, "Which frames get the native look?", "GameFontNormal", 0)
            Check(p, -24, "Party frames", function() return ns.db.party end, function(v) Set("party", v) end)
            Check(p, -52, "Raid frames", function() return ns.db.raid end, function(v) Set("raid", v) end)
            Text(p, "The party look needs Blizzard's raid-style party frames:", "GameFontNormal", -96)
            Check(p, -118, "Use raid-style party frames",
                function() return Value("raidStyle") end,
                function(v) Pending("raidStyle", v) end)
        end,
    },
    {
        title = "Size and layout",
        build = function(p)
            Text(p, "Party frame size", "GameFontNormal", 0)
            Radio(p, -22, {
                { "match", "Match my own frame's bars (recommended)" },
                { "keep", "Keep the size I have" },
            }, function() return sizeChoice end, SetSize)
            Text(p, "Party layout", "GameFontNormal", -84)
            Radio(p, -106, {
                { true, "In a row" },
                { false, "In a column" },
            }, function() return Value("horizontal") and true or false end,
            function(v) Pending("horizontal", v) end)
            Text(p, "Fine-tune widths, heights and the raid's groups later in the options, or in Edit Mode.", "GameFontDisableSmall", -170)
        end,
    },
    {
        title = "Outline colors",
        build = function(p)
            Text(p, "The outline around each frame can tell you things at a glance:", "GameFontNormal", 0)
            Check(p, -24, "A debuff you can remove (in its type's color)", function() return ns.db.dispel end, function(v) Set("dispel", v) end)
            Check(p, -52, "Threat (yellow about to pull, red has aggro)", function() return ns.db.threat end, function(v) Set("threat", v) end)
        end,
    },
    {
        title = "Buff icons",
        build = function(p)
            Text(p, "Your buffs on the party and raid frames:", "GameFontNormal", 0)
            Radio(p, -22, {
                { "missing", "Only the missing ones I can cast (click to cast)" },
                { "yours", "Mine on them, with timers" },
                { "off", "None" },
            }, function() return ns.db.buffIcons end, function(v) Set("buffIcons", v) end)
            Text(p, "Also:", "GameFontNormal", -104)
            Check(p, -126, "Debuffs I can remove (click to dispel)", function() return ns.db.dispelIcons end, function(v) Set("dispelIcons", v) end)
            Check(p, -154, "My heals over time, with timers", function() return ns.db.hotIcons end, function(v) Set("hotIcons", v) end)
            if ns.Buffs and ns.Buffs.ClassNote then Text(p, ns.Buffs.ClassNote(), "GameFontDisableSmall", -188) end
        end,
    },
    {
        title = "Small frames",
        build = function(p)
            Text(p, "Small frames in the same look, replacing Blizzard's:", "GameFontNormal", 0)
            Check(p, -24, "Target of target (right of the target frame)", function() return ns.db.tot end, function(v) Set("tot", v) end)
            Check(p, -52, "Focus (where your focus frame is now)", function() return ns.db.focus end, function(v) Set("focus", v) end)
            Check(p, -80, "Pet (left of your own frame)", function() return ns.db.pet end, function(v) Set("pet", v) end)
            Check(p, -124, "A minimap button for these options", function() return ns.db.minimapButton end, function(v) Set("minimapButton", v) end)
        end,
    },
    {
        title = "Done",
        build = function(p)
            Text(p, "That's it. Finish saves the size and layout into your Edit Mode layout and reloads, if anything there changed.", nil, 0)
            Text(p, "Change any of this later: Options > AddOns > Better Native Frames, the minimap's addon menu, or /bnf.", "GameFontNormal", -70)
        end,
    },
}

local function Show(i)
    step = i
    for n, s in ipairs(STEPS) do s.page:SetShown(n == i) end
    local s = STEPS[i]
    if wizard.SetTitle then wizard:SetTitle(ns.NAME .. " - " .. s.title) end
    wizard.step:SetFormattedText("Step %d of %d", i, #STEPS)
    wizard.back:SetEnabled(i > 1)
    wizard.next:SetText(i == #STEPS and "Finish" or "Next")
end

local function Finish()
    finished = true
    wizard:Hide()
    if ns.Options.HasPending() then
        if not ns.Options.Apply() then
            ns.Print("Your other choices are kept. Size and layout can be set later in the options.")
        end
    else
        ns.Print("All set. /bnf opens the options.")
    end
end

local function Build()
    local f = CreateFrame("Frame", "BetterNativeFramesWizard", UIParent, "ButtonFrameTemplate")
    f:SetSize(W, H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    if f.SetPortraitToAsset then pcall(f.SetPortraitToAsset, f, ICON)
    elseif ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
    if ButtonFrameTemplate_HideAttic then pcall(ButtonFrameTemplate_HideAttic, f) end
    tinsert(UISpecialFrames, f:GetName()) -- Escape closes it
    f:SetScript("OnHide", function()
        ns.ToggleDemo(false)
        if not finished then
            for _, k in ipairs(EDIT_KEYS) do Pending(k, nil) end
        end
    end)

    local inset = f.Inset or f
    for _, s in ipairs(STEPS) do
        local p = CreateFrame("Frame", nil, inset)
        p:SetPoint("TOPLEFT", inset, "TOPLEFT", 16, -14)
        p:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -16, 14)
        s.build(p)
        s.page = p
    end

    f.next = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.next:SetSize(96, 22)
    f.next:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 4)
    f.next:SetScript("OnClick", function()
        if step == #STEPS then Finish() else Show(step + 1) end
    end)
    f.back = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.back:SetSize(96, 22)
    f.back:SetPoint("RIGHT", f.next, "LEFT", -4, 0)
    f.back:SetText("Back")
    f.back:SetScript("OnClick", function() Show(math.max(1, step - 1)) end)
    f.step = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.step:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 10)
    return f
end

function ns.OpenWizard()
    if InCombatLockdown() then
        ns.Print("Not in combat, please.")
        return
    end
    finished = nil
    wizard = wizard or Build()
    Show(1)
    wizard:Show()
    ns.ToggleDemo(true)
    SetSize("match") -- the recommended size, shown on the demo from the start
    ns.db.wizardOffered = true
end

-------------------------------------------------------------------------------
--  Offered once, on the first login
-------------------------------------------------------------------------------
StaticPopupDialogs["BETTERNATIVEFRAMES_WIZARD"] = {
    text = "Better Native Frames is on, with its usual settings.\n\nWalk through the options now? (/bnf setup any time)",
    button1 = "Walk me through",
    button2 = "Not now",
    OnAccept = function() ns.OpenWizard() end,
    OnCancel = function() ns.db.wizardOffered = true end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

ns.OnLogin(function()
    if ns.db.wizardOffered then return end
    C_Timer.After(4, function()
        if not ns.db.wizardOffered and not InCombatLockdown() then StaticPopup_Show("BETTERNATIVEFRAMES_WIZARD") end
    end)
end)
