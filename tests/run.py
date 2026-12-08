"""Checks that run without the game (python tests/run.py; needs `pip install lupa`).

1. every Lua file parses
2. the toc lists every Lua file once, and nothing that isn't there
3. a load test: every file runs in the toc's order against a stand-in for the
   game's API (any frame method or unknown global is a harmless stub), then
   ADDON_LOADED and PLAYER_LOGIN fire, the options page is built, the demo
   opens and closes, the walkthrough opens and steps through. Catches typos,
   nil globals and wrong load order; it can't tell how anything looks.
"""
import glob
import os
import re
import sys

import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOC = os.path.join(ROOT, "BetterNativeFrames.toc")
failures = []


def check(ok, message):
    if not ok:
        failures.append(message)


def read(path):
    return open(path, encoding="utf-8").read().replace("\r\n", "\n")


lua_files = [f for f in glob.glob(os.path.join(ROOT, "*", "*.lua"))
             if os.path.basename(os.path.dirname(f)) != "tests"]
sources = {os.path.relpath(f, ROOT).replace("/", "\\"): read(f) for f in lua_files}

# 1. parse
rt = lupa.LuaRuntime(unpack_returned_tuples=True)
load = rt.eval("function(s, n) local f, e = load(s, '@' .. n) return e end")
for name, src in sorted(sources.items()):
    err = load(src, name)
    check(err is None, f"parse: {err}")

# 2. toc
toc_files = [l.strip() for l in read(TOC).splitlines() if l.strip() and not l.startswith("#")]
check(len(toc_files) == len(set(toc_files)), "toc: a file is listed twice")
for f in toc_files:
    check(f in sources, f"toc: lists {f}, which doesn't exist")
for f in sources:
    check(f in toc_files, f"toc: {f} isn't listed")

# 3. load test
STUBS = r"""
local function Stub(name)
    local t = {}
    return setmetatable(t, {
        __index = function(self, k)
            local v = Stub(name .. "." .. tostring(k))
            rawset(self, k, v)
            return v
        end,
        __call = function() return nil end,
    })
end

-- frames: every method is a no-op that returns nil, except the few the
-- addon reads back
local frameCount = 0
local function NewFrame(kind, name, parent)
    frameCount = frameCount + 1
    local f = { __kind = kind, __shown = true, __scripts = {}, __events = {} }
    local m = {}
    function m:GetName() return name end
    function m:GetParent() return parent end
    function m:SetParent(p) parent = p end
    function m:IsShown() return self.__shown end
    function m:IsVisible() return self.__shown end
    function m:Show() self.__shown = true end
    function m:Hide() self.__shown = false end
    function m:SetShown(v) self.__shown = v and true or false end
    function m:GetWidth() return 100 end
    function m:GetHeight() return 40 end
    function m:GetLeft() return 10 end
    function m:GetTop() return 500 end
    function m:GetCenter() return 400, 300 end
    function m:GetEffectiveScale() return 1 end
    function m:GetScale() return 1 end
    function m:GetFrameLevel() return 1 end
    function m:GetChecked() return false end
    function m:IsMouseOver() return false end
    function m:SetScript(k, fn) self.__scripts[k] = fn end
    function m:GetScript(k) return self.__scripts[k] end
    function m:HookScript(k, fn) self.__scripts[k] = fn end
    function m:RegisterEvent(e) self.__events[e] = true end
    function m:CreateTexture() return NewFrame("Texture") end
    function m:CreateFontString() return NewFrame("FontString") end
    function m:CreateAnimationGroup() return NewFrame("AnimationGroup") end
    function m:CreateAnimation() return NewFrame("Animation") end
    function m:GetID() return 1 end
    if name then _G[name] = f end
    -- methods (capitalized) are no-ops; other fields are nil, as in the game
    return setmetatable(f, { __index = function(_, k)
        if m[k] then return m[k] end
        if type(k) == "string" and k:match("^%u") then return function() end end
    end })
end
CreateFrame = function(kind, name, parent) return NewFrame(kind, name, parent) end
FRAMES_MADE = function() return frameCount end

UIParent = NewFrame("Frame", "UIParent")
Minimap = NewFrame("Frame", "Minimap")
PlayerFrame = NewFrame("Frame", "PlayerFrame")
PlayerFrame.healthbar = NewFrame("StatusBar")
PlayerFrame.manabar = NewFrame("StatusBar")
TargetFrame = NewFrame("Frame", "TargetFrame")
FocusFrame = NewFrame("Frame", "FocusFrame")
PetFrame = NewFrame("Frame", "PetFrame")
PartyFrame = NewFrame("Frame", "PartyFrame")
CompactPartyFrame = NewFrame("Frame", "CompactPartyFrame")
CompactRaidFrameContainer = NewFrame("Frame", "CompactRaidFrameContainer")
for i = 1, 5 do
    local f = NewFrame("Button", "CompactPartyFrameMember" .. i)
    f.healthBar, f.powerBar, f.name, f.statusText, f.roleIcon =
        NewFrame("StatusBar"), NewFrame("StatusBar"), NewFrame("FontString"), NewFrame("FontString"), NewFrame("Texture")
    f.unit = i == 1 and "player" or ("party" .. (i - 1))
end
SettingsPanel = NewFrame("Frame", "SettingsPanel")
function SettingsPanel:GetLayout() return { AddInitializer = function() end } end
GameTooltip = NewFrame("GameTooltip", "GameTooltip")

Settings = {
    VarType = { Boolean = "boolean", Number = "number", String = "string" },
    RegisterVerticalLayoutCategory = function(n) return { GetID = function() return 1 end } end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function() end,
    RegisterAddOnSetting = function(cat, var, key, tbl, typ, name, default)
        assert(type(tbl) == "table" and tbl[key] ~= nil, "setting " .. key .. " has no default")
        return { SetValueChangedCallback = function() end }
    end,
    RegisterProxySetting = function(cat, var, typ, name, default, get, set)
        assert(type(get) == "function" and type(set) == "function")
        get()
        return { SetValueChangedCallback = function() end }
    end,
    CreateCheckbox = function() end,
    CreateSlider = function() end,
    CreateDropdown = function(cat, setting, options) options() end,
    CreateSliderOptions = function() return { SetLabelFormatter = function() end } end,
    CreateControlTextContainer = function()
        local d = {}
        return { Add = function(_, v, l) d[#d + 1] = { value = v, label = l } end, GetData = function() return d end }
    end,
}
CreateSettingsListSectionHeaderInitializer = function() return {} end
CreateSettingsButtonInitializer = function(name, text, click, tip, tags) assert(tags ~= nil) return {} end

Enum = {
    EditModeSystem = { UnitFrame = 3 },
    EditModeUnitFrameSystemIndices = { Party = 5, Raid = 6 },
    EditModeUnitFrameSetting = { UseRaidStylePartyFrames = 4, UseHorizontalGroups = 6, FrameWidth = 10,
        FrameHeight = 11, RaidGroupDisplayType = 13, RowSize = 15 },
    EditModeLayoutType = { Account = 0, Character = 1 },
}
local function Sys(index, settings) return { system = 3, systemIndex = index, settings = settings } end
SAVED = nil
C_EditMode = {
    GetLayouts = function()
        return { activeLayout = ACTIVE or 3, layouts = { { layoutName = "Mine", layoutType = 0, systems = {
            Sys(5, { { setting = 4, value = 1 }, { setting = 10, value = 48 }, { setting = 11, value = 20 } }),
            Sys(6, { { setting = 10, value = 18 }, { setting = 11, value = 10 } }),
        } } } }
    end,
    SaveLayouts = function(info) SAVED = info end,
    SetActiveLayout = function() end,
}
local function PresetSystems()
    return { Sys(5, { { setting = 4, value = 1 } }), Sys(6, {}) }
end
EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function()
    return { { layoutName = "Modern", systems = PresetSystems() }, { layoutName = "Classic", systems = PresetSystems() } }
end }

C_Timer = { After = function(_, fn) fn() end }
C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
EventRegistry = { RegisterCallback = function() end }
StaticPopupDialogs = {}
StaticPopup_Show = function() end
UISpecialFrames = {}
SlashCmdList = {}
CLASS_ICON_TCOORDS = { WARRIOR = { 0, 0.25, 0, 0.25 }, PRIEST = { 0, 1, 0, 1 }, MAGE = { 0, 1, 0, 1 },
    ROGUE = { 0, 1, 0, 1 }, DRUID = { 0, 1, 0, 1 }, PALADIN = { 0, 1, 0, 1 }, HUNTER = { 0, 1, 0, 1 },
    WARLOCK = { 0, 1, 0, 1 }, SHAMAN = { 0, 1, 0, 1 } }
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
PowerBarColor = setmetatable({}, { __index = function() return { r = 0, g = 0, b = 1 } end })
GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
GetThreatStatusColor = function() return 1, 0, 0 end
InCombatLockdown = function() return false end
UnitExists = function(u) return u == "player" or u == "party1" or u == "party2" or u == "party3" end
UnitClass = function() return "Priest", "PRIEST" end
UnitName = function() return "Tester" end
UnitLevel = function() return 60 end
UnitHealth = function() return 100 end
UnitHealthMax = function() return 100 end
UnitPower = function() return 50 end
UnitPowerMax = function() return 100 end
UnitPowerType = function() return 0, "MANA" end
UnitIsConnected = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitIsPlayer = function() return true end
UnitIsUnit = function(a, b) return a == b end
UnitThreatSituation = function() return 2 end
UnitSelectionColor = function() return 1, 0, 0 end
RegisterUnitWatch = function() end
UnregisterUnitWatch = function() end
SetCVar = function() end
ReloadUI = function() RELOADED = true end
hooksecurefunc = function() end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
print = function() end
GetCursorPosition = function() return 0, 0 end
issecretvalue = function() return false end
CompactUnitFrame_UpdateName = function() end
IsInRaid = function() return false end
UnitIsFriend = function() return true end
UnitGroupRolesAssigned = function() return "NONE" end
UnitIsGroupLeader = function(u) return u == "player" end
UnitIsGroupAssistant = function() return false end
UnitInRange = function() return false, true end
UnitCastingInfo = function() return nil end
GetRaidTargetIndex = function(u) return u == "party1" and 8 or nil end
SetRaidTargetIconTexture = function() end
GetRealmName = function() return "Realm" end
GetTime = function() return 100 end
GetWeaponEnchantInfo = function() return false end
GameTooltip_Hide = function() end
-- a priest with Fortitude and Prayer of Fortitude
IsPlayerSpell = function(id) return id == 1243 or id == 21562 end
GetItemCount = function(id) return id == 2892 and 3 or 0 end -- Deadly Poison in the bags
GetInventoryItemID = function() return nil end
C_Spell = {
    IsSpellUsable = function() return true end,
    GetSpellName = function(id) return "Spell" .. id end,
    GetSpellTexture = function() return 136000 end,
    GetSpellInfo = function() return nil end,
}
C_AddOns = {
    IsAddOnLoaded = function(name) return name == "Blizzard_AuraContainer" or name == "RaidFrameSettings" end,
    LoadAddOn = function() end,
    GetAddOnMetadata = function() return "@project-version@" end,
}
C_SpecializationInfo = { GetActiveSpecGroup = function() return SPEC or 1 end }
"""

steps = r"""
local ns = ...
local core
-- the core's event frame is the first one with ADDON_LOADED registered;
-- CreateFrame keeps no list, so look in the globals the addon set up
local frames = {}
local mt = getmetatable
local function try(what, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then error(what .. ": " .. tostring(err), 0) end
end
return function(fireLoaded, fireLogin)
    try("ADDON_LOADED", fireLoaded)
    try("PLAYER_LOGIN", fireLogin)
    assert(ns.db and ns.db.party == true, "defaults not applied")
    assert(ns.db.schema == 1, "schema not set")
    try("refresh", ns.Refresh)
    try("demo on", ns.ToggleDemo, true)
    assert(ns.DemoShown(), "demo didn't show")
    try("demo off", ns.ToggleDemo, false)
    try("options open", ns.OpenOptions)
    local v = ns.Options.Values()
    assert(v.partyW == 120 and v.partyH == 56, "read party size " .. tostring(v.partyW) .. "x" .. tostring(v.partyH))
    assert(v.raidW == 90 and v.raidH == 46, "read raid size")
    assert(v.raidStyle == true, "read raid-style")
    try("walkthrough", ns.OpenWizard)
    try("pending", ns.Options.SetPending, "partyW", 130)
    assert(ns.Options.Values().partyW == 130, "pending not shown")
    try("apply", ns.Options.Apply)
    assert(RELOADED, "apply didn't reload")
    assert(SAVED, "apply didn't save")
    local party
    for _, s in ipairs(SAVED.layouts[3].systems) do if s.systemIndex == 5 then party = s end end
    local w
    for _, s in ipairs(party.settings) do if s.setting == 10 then w = s.value end end
    assert(w == 58, "party width stored as " .. tostring(w) .. ", wanted 130 - 72 = 58")
    -- buff icons in each mode, and combat's fixed slots
    for _, mode in ipairs({ "missing", "yours", "off", "missing" }) do
        ns.db.buffIcons = mode
        try("buff mode " .. mode, ns.Refresh)
    end
    assert(ns.Buffs.stats.shown >= 4, "missing Fortitude on 4 people showed " .. ns.Buffs.stats.shown)
    assert(ns.Buffs.stats.group == 4, "4 in a party missing Fortitude: group version on " .. ns.Buffs.stats.group)
    ns.db.groupBuffs = false
    try("no group buffs", ns.Refresh)
    assert(ns.Buffs.stats.group == 0, "group version with the option off")
    ns.db.groupBuffs = true
    try("group buffs", ns.Refresh)
    -- a rogue's off-hand poison: Deadly, from the bags, onto slot 17
    local a = ns.Buffs.ActionFor("player", { poison = true, weapon = 17 })
    assert(a.macro == "/use item:2892\n/use 17", "poison macro: " .. tostring(a.macro))
    -- nudging the target of target and pet
    ns.db.totX, ns.db.petY = 12, -8
    try("nudge", ns.Refresh)
    FIRE("UNIT_AURA", "party1")
    FIRE("PLAYER_REGEN_DISABLED")
    FIRE("PLAYER_REGEN_ENABLED")
    -- profiles: a new one is a copy, switching loads, deleting goes back to Default
    local P = ns.Profiles
    assert(P.Active() == "Default", "starts on " .. tostring(P.Active()))
    assert(P.New("Healing"), "new profile")
    assert(P.Active() == "Healing", "new profile not active")
    ns.db.threat = false
    ns.Refresh()
    assert(P.Use("Default") and ns.db.threat == true, "Default didn't come back")
    assert(P.Use("Healing") and ns.db.threat == false, "Healing didn't keep its change")
    P.SetSpecProfile(2, "Default")
    SPEC = 2
    FIRE("ACTIVE_TALENT_GROUP_CHANGED")
    assert(P.Active() == "Default", "spec 2 didn't switch profile")
    assert(P.Delete("Healing") and not ns.db.profiles.Healing, "delete")
    assert(not P.Delete("Default"), "Default can't be deleted")
    -- export / import round trip
    local text = P.Export()
    assert(text:find("^BNF1:") and text:find("em.partyW="), "export: " .. text)
    ns.db.powerText = "off"
    ns.db.levels = false
    local got = P.Import(text:gsub("powerText=%w+", "powerText=always"))
    assert(got and got > 10, "import took " .. tostring(got))
    assert(ns.db.powerText == "always" and ns.db.levels == true, "import didn't set values")
    assert(P.Import("hello") == nil, "junk imported")
    -- reset: everything back to defaults
    ns.db.threat, ns.db.buffIcons = false, "off"
    try("reset", P.Reset)
    assert(ns.db.threat == true and ns.db.buffIcons == "missing", "reset didn't restore defaults")
    -- a Blizzard preset layout active: apply copies it into a layout of yours
    ACTIVE, SAVED, RELOADED = 1, nil, nil
    assert(ns.EditMode.Apply({ partyW = 100 }), "apply on a preset refused")
    local copy = SAVED.layouts[SAVED.activeLayout]
    assert(copy.layoutName == "Better Native Frames" and copy.layoutType == 0, "preset not copied: " .. tostring(copy.layoutName))
    assert(SAVED.layouts[1].layoutName == "Modern", "preset itself changed place")
    assert(ns.db.layoutNotice == "Better Native Frames", "no notice for after the reload")
    ACTIVE = nil
    -- unit events go to the right frame through the cache, and roster changes forget it
    FIRE("UNIT_AURA", "party1")
    FIRE("GROUP_ROSTER_UPDATE")
    FIRE("UNIT_HEALTH", "party1")
    assert(ns.VERSION == "dev", "unpackaged version shows as " .. tostring(ns.VERSION))
    local changes = ns.FindConflicts()
    assert(#changes == 1 and changes[1] == "RaidFrameSettings", "conflict not found")
    assert(ns.db.conflictsSeen, "conflict not remembered")
    try("debug", SlashCmdList.BETTERNATIVEFRAMES, "debug")
    try("slash", SlashCmdList.BETTERNATIVEFRAMES, "help")
    try("stats", ns.Stats)
    return #ns.errorOrder == 0 or table.concat(ns.errorOrder, "; ")
end
"""

# load in toc order with a CreateFrame that records frames, so events can be fired
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
lua.execute(STUBS)
lua.execute(r"""
local orig = CreateFrame
ALL = {}
CreateFrame = function(...) local f = orig(...) ALL[#ALL + 1] = f return f end
function FIRE(event, ...)
    for _, f in ipairs(ALL) do
        if f.__events[event] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
    end
end
""")
ns = lua.eval("{}")
BNF = lua.globals()
loaded = True
for f in toc_files:
    fn = lua.eval("function(src, name, ns) local chunk, err = load(src, '@' .. name) if not chunk then error(err) end return chunk('BetterNativeFrames', ns) end")
    try:
        fn(sources[f], f, ns)
    except Exception as e:  # noqa: BLE001
        check(False, f"load {f}: {e}")
        loaded = False
        break
if loaded:
    BNF.BNF_NS = ns
    script = steps.replace("local ns = ...", "local ns = BNF_NS")
    runner = lua.execute(script)
    try:
        result = runner(lua.eval("function() FIRE('ADDON_LOADED', 'BetterNativeFrames') end"),
                        lua.eval("function() FIRE('PLAYER_LOGIN') end"))
        check(result is True, f"caught errors while running: {result}")
    except Exception as e:  # noqa: BLE001
        check(False, f"run: {e}")

if failures:
    print("FAILED")
    for f in failures:
        print("  " + f)
    sys.exit(1)
print(f"ok: {len(sources)} files parse, toc complete, load + login + options + demo + walkthrough + buff icons + combat + profiles + import/export + reset + preset copy + conflicts + apply run clean")
