-------------------------------------------------------------------------------
--  Better Native Frames - buff icons on the party and raid frames
--
--  Three things, each its own option:
--    * buffs (one of two ways):
--        missing - a clickable icon for each buff YOU can cast that someone
--                  is missing (group versions count too); click casts it
--        yours   - the buffs you have on them right now, with timers
--    * dispels - a clickable icon for each debuff on them that you can
--      remove, in its type's color; click casts your dispel
--    * HoTs - your heals over time on them, with timers (in "yours" they're
--      among your buffs already)
--
--  Party frames: the icons sit just outside the frame (under it when the
--  party is in a row, right of it in a column). Raid frames: inside the
--  health bar's corners, smaller.
--
--  The clickable icons are our own secure spell buttons, set up only out of
--  combat; Blizzard's frames are never changed by them. In combat the game
--  hides aura data from addons, so (see "Combat") the buttons sit in fixed
--  slots and only their looks change, and the timers are drawn by the game's
--  own aura display, which still sees them.
-------------------------------------------------------------------------------
local _, ns = ...

local isSecret = issecretvalue or function() return false end
local G = ns.Group

local B = {}
ns.Buffs = B

local _, CLASS = UnitClass("player")
local PAD = 2
local PARTY_ICON = 18 -- about the size of the target frame's auras
local RAID_ICON = 14

local MANA_CLASSES = {
    DRUID = true, HUNTER = true, MAGE = true, PALADIN = true,
    PRIEST = true, SHAMAN = true, WARLOCK = true,
}

-- ids: every spell that satisfies the buff (matched by name, so all ranks
-- count). cast: what the icon casts, best first (the first one you know); by
-- default the first id. castMana: what mana users get instead (Blessings).
-- group: the version for a whole party, cast when several in one need it.
-- weapon: a temporary enchant on that weapon slot of yours instead of an
-- aura; poison: put on from an item in your bags (rogues).
-- who: all | mana | tank (and you) | self (only you)
local BUFFS = {
    DRUID   = { { ids = { 1126, 21849 }, group = { 21849 }, who = "all" },  -- Mark / Gift of the Wild
                { ids = { 467 }, who = "tank" } },                          -- Thorns: the tank and you
    PRIEST  = { { ids = { 1243, 21562 }, group = { 21562 }, who = "all" },  -- Fortitude / Prayer of Fortitude
                { ids = { 14752, 27681 }, group = { 27681 }, who = "mana" }, -- Divine Spirit / Prayer of Spirit
                { ids = { 588 }, who = "self" } },                          -- Inner Fire
    MAGE    = { { ids = { 1459, 23028 }, group = { 23028 }, who = "mana" }, -- Arcane Intellect / Brilliance
                { ids = { 168, 7302, 6117 }, cast = { 6117, 7302, 168 }, who = "self" } }, -- Mage / Ice / Frost Armor
    WARLOCK = { { ids = { 687, 706 }, cast = { 706, 687 }, who = "self" } },  -- Demon Armor / Demon Skin
    PALADIN = { { ids = { 19740, 19742, 20217, 1038, 19977, 20911,          -- any Blessing (and Greater ones)
                          25782, 25894, 25898, 25895, 25890, 25899 },
                  cast = { 19740 }, castMana = { 19742 }, who = "all" },    -- Might / Wisdom for mana users
                { ids = { 465, 7294, 19746, 19876, 19888, 19891, 20218 },   -- any Aura
                  cast = { 465 }, who = "self" } },                         -- Devotion Aura
    SHAMAN  = { { ids = { 324 }, who = "self" },                            -- Lightning Shield
                { weapon = 16, cast = { 8232, 8024, 8033, 8017 }, who = "self" } }, -- weapon imbues
    HUNTER  = { { ids = { 13165, 13163, 5118, 13159, 20043, 13161 },        -- any Aspect
                  cast = { 13165, 13163 }, who = "self" },                  -- Hawk, else Monkey
                { ids = { 19506 }, who = "self" } },                        -- Trueshot Aura
    WARRIOR = { { ids = { 6673 }, who = "self" } },                         -- Battle Shout
    ROGUE   = { { weapon = 16, poison = true, who = "self" },               -- a poison on each weapon
                { weapon = 17, poison = true, who = "self" } },
}

-- several in one party missing a buff with a group version: cast that
local GROUP_AT = 3

-- poisons by item id, best first: Instant on the main hand, Deadly on the
-- off hand, then whatever else you carry
local INSTANT = { 8928, 8927, 8926, 6950, 6949, 6947 }
local DEADLY = { 20844, 8985, 8984, 2893, 2892 }
local OTHER_POISONS = { 10922, 10921, 10920, 10918, 3776, 3775, 9186, 6951, 5237 }
local POISON_ICON = "Interface\\Icons\\Ability_Poisons"
local POISON_SKILL = 2842

-- debuff type -> your spells that remove it, best first
local DISPELS = {
    DRUID   = { Curse = { 2782 }, Poison = { 2893, 8946 } },                -- Remove Curse; Abolish / Cure Poison
    PRIEST  = { Magic = { 527 }, Disease = { 552, 528 } },                  -- Dispel Magic; Abolish / Cure Disease
    PALADIN = { Magic = { 4987 }, Poison = { 4987, 1152 }, Disease = { 4987, 1152 } }, -- Cleanse / Purify
    SHAMAN  = { Poison = { 526 }, Disease = { 2870 } },                     -- Cure Poison / Cure Disease
    MAGE    = { Curse = { 475 } },                                          -- Remove Lesser Curse
}

-- your HoTs: the spell (by rank 1 id) and every rank (the game's aura display
-- matches by spell id)
local HOTS = {
    DRUID  = { 774, 8936 },   -- Rejuvenation, Regrowth
    PRIEST = { 139, 17 },     -- Renew, Power Word: Shield
}
local HOT_RANKS = {
    DRUID  = { 774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299,
               8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858 },
    PRIEST = { 139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315,
               17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 },
}

-- what each class gets, for the options and the walkthrough
local CLASS_NOTE = {
    DRUID   = "Mark of the Wild on everyone, Thorns on the tank and you; curses and poisons to remove; Rejuvenation and Regrowth timers.",
    PRIEST  = "Fortitude on everyone, Divine Spirit on mana users, Inner Fire on you; magic and diseases to remove; Renew and Power Word: Shield timers.",
    MAGE    = "Arcane Intellect on mana users, your armor on you; curses to remove.",
    PALADIN = "A Blessing on everyone (Wisdom for mana users, Might for the rest), your aura on you; magic, poisons and diseases to remove.",
    SHAMAN  = "Lightning Shield and a weapon imbue on you; poisons and diseases to remove.",
    HUNTER  = "An Aspect and Trueshot Aura on you.",
    WARLOCK = "Demon Armor on you.",
    WARRIOR = "Battle Shout on you.",
    ROGUE   = "A poison on each weapon: click to put on the best one in your bags.",
}

function B.ClassNote()
    local name = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[CLASS]) or CLASS or "Your class"
    return ("%s: %s"):format(name, CLASS_NOTE[CLASS] or "nothing tracked for your class yet.")
end

local KIND_ORDER = { "Magic", "Curse", "Poison", "Disease" }
local function KindColor(kind) return G.DISPEL[kind] or { 1, 0, 0 } end

-------------------------------------------------------------------------------
--  What you know
-------------------------------------------------------------------------------
local function Known(id)
    return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) or false
end

local myBuffs, myDispels, myHots -- resolved from the tables above

local function Resolve()
    myDispels = {}
    for kind, ids in pairs(DISPELS[CLASS] or {}) do
        for _, id in ipairs(ids) do
            if Known(id) then
                myDispels[kind] = { spellID = id, cast = C_Spell.GetSpellName(id) }
                break
            end
        end
    end
    local function FirstKnown(list)
        for _, id in ipairs(list or {}) do
            if Known(id) then return id end
        end
    end
    myBuffs = {}
    for _, b in ipairs(BUFFS[CLASS] or {}) do
        if b.poison then
            -- poisons come at level 20
            if Known(POISON_SKILL) or (UnitLevel("player") or 0) >= 20 then
                myBuffs[#myBuffs + 1] = { poison = true, weapon = b.weapon, who = "self", names = {},
                    icon = POISON_ICON, key = "poison" .. b.weapon }
            end
        end
        local id = not b.poison and FirstKnown(b.cast or { b.ids[1] })
        if id then
            local names = {}
            for _, aid in ipairs(b.ids or {}) do
                local n = C_Spell.GetSpellName(aid)
                if n then names[n] = true end
            end
            local entry = {
                names = names, who = b.who, weapon = b.weapon,
                spellID = id, icon = C_Spell.GetSpellTexture(id),
                cast = C_Spell.GetSpellName(id), -- by name = highest rank
            }
            local manaID = b.castMana and FirstKnown(b.castMana)
            if manaID then
                entry.manaID = manaID
                entry.manaIcon = C_Spell.GetSpellTexture(manaID)
                entry.manaCast = C_Spell.GetSpellName(manaID)
            end
            local groupID = b.group and FirstKnown(b.group)
            if groupID then
                entry.groupID = groupID
                entry.groupIcon = C_Spell.GetSpellTexture(groupID)
                entry.groupCast = C_Spell.GetSpellName(groupID)
            end
            entry.key = entry.cast
            myBuffs[#myBuffs + 1] = entry
        end
    end
    myHots = {}
    for _, id in ipairs(HOTS[CLASS] or {}) do
        -- known by rank-1 id, or by name (your current rank may have another id)
        local name = C_Spell.GetSpellName(id)
        local info = name and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
        local known = Known(id) or (info and info.spellID and Known(info.spellID))
        if name and known then
            myHots[#myHots + 1] = { name = name, icon = C_Spell.GetSpellTexture(id) }
        end
    end
end

-------------------------------------------------------------------------------
--  Reading auras (out of combat; in combat these come back "can't tell")
-------------------------------------------------------------------------------
local function AurasHidden()
    local cs = C_Secrets
    if not (cs and cs.ShouldAurasBeSecret) then return false end
    local ok, secret = pcall(cs.ShouldAurasBeSecret)
    return not ok or isSecret(secret) or secret == true
end

-- debuffs on unit that you can remove: { [type] = { icon } }, and whether
-- some couldn't be read
local function Dispellable(unit)
    local found = {}
    if not (myDispels and next(myDispels) and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return found, false end
    if not UnitIsFriend("player", unit) then return found, false end
    local unknown = AurasHidden()
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
        if not ok or not aura then break end
        local kind = aura.dispelName
        if isSecret(kind) then
            unknown = true
        elseif kind and myDispels[kind] and not found[kind] then
            found[kind] = { icon = aura.icon }
        end
    end
    return found, unknown
end

-- true / false, or nil when the auras can't be read right now
local function HasBuff(unit, names)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    if AurasHidden() then return nil end
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
        if not ok then return nil end
        if not aura then
            -- in combat an empty list can mean "hidden" rather than "no buffs"
            if i == 1 and InCombatLockdown() then return nil end
            return false
        end
        local name = aura.name
        if isSecret(name) then return nil end
        if names[name] then return true end
    end
    return false
end

local function GroupHasTank()
    if not UnitGroupRolesAssigned then return false end
    if UnitGroupRolesAssigned("player") == "TANK" then return true end
    for i = 1, 4 do
        if UnitExists("party" .. i) and UnitGroupRolesAssigned("party" .. i) == "TANK" then return true end
    end
    return false
end

local function Wants(unit, who, tankAssigned)
    if who == "all" then return true end
    local isMe = UnitIsUnit(unit, "player")
    if who == "self" then return isMe end
    local _, class = UnitClass(unit)
    if who == "mana" then return MANA_CLASSES[class] or false end
    if who == "tank" then
        if isMe then return true end
        if tankAssigned then return UnitGroupRolesAssigned(unit) == "TANK" end
        return class == "WARRIOR"
    end
end

-- what each unit had the last time its buffs could be read (out of combat);
-- auras are already hidden by the time combat is announced, so the combat
-- slots start from this
local lastHad = {}

-- itemID, type, subtype, equip spot, icon, class id (errors when missing)
local function ItemInfo(id)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    return fn(id)
end

-- a weapon in that slot of yours (the off hand: a weapon, not a shield)
local function WeaponIn(slot)
    local id = GetInventoryItemID and GetInventoryItemID("player", slot)
    if not id then return false end
    if slot == 16 then return true end
    local ok, _, _, _, _, _, classID = pcall(ItemInfo, id)
    return ok and classID == 2
end

local function WeaponMissing(slot)
    if not (GetWeaponEnchantInfo and WeaponIn(slot)) then return false end
    local ok, hasMain, _, _, _, hasOff = pcall(GetWeaponEnchantInfo)
    if not ok then return false end
    if slot == 17 then return not hasOff end
    return not hasMain
end

local function Missing(unit, b, tankAssigned)
    if b.weapon then
        if not UnitIsUnit(unit, "player") then return false end
        return WeaponMissing(b.weapon)
    end
    if not Wants(unit, b.who, tankAssigned) then return false end
    local has = HasBuff(unit, b.names)
    if has ~= nil and b.cast then
        lastHad[unit] = lastHad[unit] or {}
        lastHad[unit][b.key] = has
    end
    return has == false
end

local function BestPoison(slot)
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not count then return nil end
    local lists = slot == 17 and { DEADLY, INSTANT, OTHER_POISONS } or { INSTANT, DEADLY, OTHER_POISONS }
    for _, list in ipairs(lists) do
        for _, id in ipairs(list) do
            local ok, n = pcall(count, id)
            if ok and type(n) == "number" and n > 0 then return id end
        end
    end
end

-- What an icon does: { spell, spellID, icon } to cast on its unit, or
-- { macro, itemID, icon } (a poison onto a weapon), or { none, icon } (no
-- poison in your bags). The group version when `group`, the mana version for
-- mana users (Wisdom).
local function ActionFor(unit, b, group)
    if b.poison then
        local id = BestPoison(b.weapon)
        if not id then return { none = true, icon = POISON_ICON } end
        local ok, _, _, _, _, icon = pcall(ItemInfo, id)
        return { macro = ("/use item:%d\n/use %d"):format(id, b.weapon), itemID = id,
            icon = (ok and icon) or POISON_ICON }
    end
    if group and b.groupID then
        return { spell = b.groupCast, spellID = b.groupID, icon = b.groupIcon }
    end
    if b.manaID then
        local _, class = UnitClass(unit)
        if MANA_CLASSES[class] then return { spell = b.manaCast, spellID = b.manaID, icon = b.manaIcon } end
    end
    return { spell = b.cast, spellID = b.spellID, icon = b.icon }
end

B.ActionFor = ActionFor

-- set a secure icon up to do `a` (out of combat only)
local function Arm(f, unit, a)
    f.spellID, f.itemID, f.none = a.spellID, a.itemID, a.none
    if a.macro then
        f:SetAttribute("type1", "macro")
        f:SetAttribute("macrotext1", a.macro)
        f:SetAttribute("spell1", nil)
    elseif a.spell then
        f:SetAttribute("type1", "spell")
        f:SetAttribute("spell1", a.spell)
        f:SetAttribute("macrotext1", nil)
    else
        f:SetAttribute("type1", nil)
    end
    f:SetAttribute("unit", unit)
end

-------------------------------------------------------------------------------
--  Group versions: which party each unit is in (a raid's subgroup), and
--  which buffs enough of one party are missing to cast the group version
-------------------------------------------------------------------------------
local function PartyOf(unit)
    if not IsInRaid() then return "party" end
    local n = unit and tonumber(unit:match("^raid(%d+)$") or "")
    if not (n and GetRaidRosterInfo) then return nil end
    local ok, _, _, sub = pcall(GetRaidRosterInfo, n)
    if ok and not isSecret(sub) then return sub end
end

local function GroupUsable(b)
    if not (ns.db.groupBuffs and b.groupID) then return false end
    if not (C_Spell and C_Spell.IsSpellUsable) then return true end
    local ok, usable = pcall(C_Spell.IsSpellUsable, b.groupID) -- false without the reagent
    return ok and not isSecret(usable) and usable == true
end

-- needs: list of { unit, sub, b } that are missing b; returns the set of
-- "sub|key" that get the group version
local function GroupPlan(needs)
    local count, plan = {}, {}
    for _, x in ipairs(needs) do
        if x.sub and x.b.groupID then
            local k = tostring(x.sub) .. "|" .. x.b.key
            count[k] = (count[k] or 0) + 1
            if count[k] >= GROUP_AT and GroupUsable(x.b) then plan[k] = true end
        end
    end
    return plan
end

local function UsesGroup(plan, sub, b)
    return sub ~= nil and plan[tostring(sub) .. "|" .. b.key] or false
end

-------------------------------------------------------------------------------
--  Where the icons go
-------------------------------------------------------------------------------
local function PartyInRow()
    local a, b = _G.CompactPartyFrameMember1, _G.CompactPartyFrameMember2
    local at, bt = a and a:GetTop(), b and b:GetTop()
    if at and bt and b:IsShown() then return math.abs(at - bt) < 2 end
    local v = ns.EditMode and ns.EditMode.Read()
    return v and v.horizontal or false
end

-- kind: "remind" (the clickable ones) or "timers" (HoTs / your buffs).
-- Returns point, relative frame, relative point, x, y, growth ("LEFT"/"RIGHT").
-- `inRow` is passed for the demo; real party frames work it out.
function B.Spot(m, hb, kind, raid, inRow)
    if raid then
        if kind == "remind" then return "BOTTOMRIGHT", hb, "BOTTOMRIGHT", -1, 1, "LEFT" end
        return "TOPRIGHT", hb, "TOPRIGHT", -1, -1, "LEFT"
    end
    if inRow == nil then inRow = PartyInRow() end
    if inRow then
        if kind == "remind" then return "TOPRIGHT", m, "BOTTOMRIGHT", 0, -2, "LEFT" end
        return "TOPLEFT", m, "BOTTOMLEFT", 0, -2, "RIGHT"
    end
    if kind == "remind" then return "BOTTOMLEFT", m, "BOTTOMRIGHT", 2, 0, "RIGHT" end
    return "TOPLEFT", m, "TOPRIGHT", 2, 0, "RIGHT"
end

local function SizeFor(raid) return raid and RAID_ICON or PARTY_ICON end

-- place n icons (frames or textures) in a row from the first one's spot
local function Row(icons, holder, grow)
    for i, f in ipairs(icons) do
        f:ClearAllPoints()
        if i == 1 then
            f:SetPoint("CENTER", holder, "CENTER")
        elseif grow == "LEFT" then
            f:SetPoint("RIGHT", icons[i - 1], "LEFT", -PAD, 0)
        else
            f:SetPoint("LEFT", icons[i - 1], "RIGHT", PAD, 0)
        end
    end
end

-------------------------------------------------------------------------------
--  Glow: a soft gold pulse (dispels: in the debuff's color). Our own, never
--  Blizzard's spell-alert glow: that one is shared with the action buttons,
--  and an addon touching it gets Blizzard's later use of it blocked in combat.
-------------------------------------------------------------------------------
local GLOW_TEX = "Interface\\Buttons\\UI-ActionButton-Border"

local function Glow(f)
    if f.glow then return f.glow end
    local g = CreateFrame("Frame", nil, f)
    g:SetPoint("CENTER")
    g:EnableMouse(false)
    local t = g:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints()
    t:SetTexture(GLOW_TEX)
    t:SetBlendMode("ADD")
    g.tex = t
    local ag = g:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.35)
    a:SetDuration(0.7)
    a:SetSmoothing("IN_OUT")
    g.pulse = ag
    g:Hide()
    f.glow = g
    return g
end

local function GlowOn(f, color)
    if not ns.db.buffGlow then return end
    local g = Glow(f)
    g:SetSize(f:GetWidth() * 1.9, f:GetHeight() * 1.9)
    local c = color or { 1, 0.82, 0.25 }
    g.tex:SetVertexColor(c[1], c[2], c[3])
    if not g:IsShown() then
        g:Show()
        g.pulse:Play()
    end
end

local function GlowOff(f)
    local g = f.glow
    if g and g:IsShown() then
        g.pulse:Stop()
        g:Hide()
    end
end

-------------------------------------------------------------------------------
--  The clickable icons
-------------------------------------------------------------------------------
local holders = {} -- [member frame] = holder with .icons
B.stats = { shown = 0, group = 0, engine = "untried" }

local function Holder(m)
    local h = holders[m]
    if not h then
        h = CreateFrame("Frame", nil, m)
        h:EnableMouse(false)
        h.icons = {}
        holders[m] = h
    end
    local raid = G.IsRaid(m)
    local p, rel, rp, x, y, grow = B.Spot(m, m.healthBar or m, "remind", raid)
    h.size, h.grow = SizeFor(raid), grow
    h:SetSize(h.size, h.size)
    h:ClearAllPoints()
    h:SetPoint(p, rel, rp, x, y)
    h:SetFrameLevel(m:GetFrameLevel() + 10) -- over the outlines
    return h
end

local Clicked -- further down: an icon was clicked in combat

local function Icon(h, i)
    local f = h.icons[i]
    if not f then
        f = CreateFrame("Button", nil, h, "SecureActionButtonTemplate")
        f:RegisterForClicks("AnyUp", "AnyDown") -- works with either "cast on key down" setting
        f:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        f:SetScript("OnEnter", function(self)
            if self:GetAlpha() == 0 then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.itemID then
                GameTooltip:SetItemByID(self.itemID)
                GameTooltip:AddLine("Click to put it on your weapon", 0.4, 1, 0.4)
            elseif self.none then
                GameTooltip:SetText("No poison on this weapon")
                GameTooltip:AddLine("You have none in your bags.", 1, 1, 1)
            elseif self.spellID then
                GameTooltip:SetSpellByID(self.spellID)
                local ok, name = pcall(UnitName, self:GetAttribute("unit") or "")
                if not ok or isSecret(name) or not name then name = "them" end
                GameTooltip:AddLine("Click to cast on " .. name, 0.4, 1, 0.4)
            else
                return
            end
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", GameTooltip_Hide)
        f.tex = f:CreateTexture(nil, "ARTWORK")
        f.tex:SetAllPoints()
        f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        -- debuff-type border (dispel icons)
        f.border = f:CreateTexture(nil, "BACKGROUND")
        f.border:SetPoint("TOPLEFT", -1, 1)
        f.border:SetPoint("BOTTOMRIGHT", 1, -1)
        f.border:SetColorTexture(1, 1, 1, 1)
        f.border:Hide()
        f:HookScript("OnHide", GlowOff)
        f:SetScript("PostClick", function(self) if Clicked then Clicked(self) end end)
        h.icons[i] = f
    end
    f:SetSize(h.size, h.size)
    return f
end

local function Lay(h, n)
    local shown = {}
    for k = 1, n do shown[k] = h.icons[k] end
    Row(shown, h, h.grow)
end

-- secure buttons: their holders can only be shown or hidden out of combat
-- (PLAYER_REGEN_DISABLED still counts: lockdown starts after it)
local function HideAll()
    if InCombatLockdown() then return end
    for _, h in pairs(holders) do h:Hide() end
end

-- every party / raid frame that can show someone
local function Members()
    local list = {}
    for _, f in ipairs(G.PartyMembers()) do list[#list + 1] = f end
    if IsInRaid() then
        for _, f in ipairs(G.RaidMembers()) do list[#list + 1] = f end
    end
    return list
end

local function UnitOf(m)
    local u = m.unit or (m.GetAttribute and m:GetAttribute("unit"))
    if isSecret(u) then return nil end
    return u
end

local function Alive(unit)
    return unit and UnitExists(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit)
end

local function Reminders() return ns.db.buffIcons == "missing" end

local HideDispelEngines -- the combat displays for dispels (below)

local function Update()
    if InCombatLockdown() then return end -- combat has its own pass (below)
    HideDispelEngines()
    local remind = Reminders() and myBuffs and #myBuffs > 0
    local dispel = ns.db.dispelIcons and myDispels and next(myDispels)
    if not (remind or dispel) then
        HideAll()
        B.stats.shown = 0
        return
    end
    local tankAssigned = GroupHasTank()
    -- first who is missing what, so a party missing the same buff gets the group version
    local rows, needs = {}, {}
    for _, m in ipairs(Members()) do
        local unit = UnitOf(m)
        local row = { m = m, unit = unit, missing = {} }
        rows[#rows + 1] = row
        if remind and unit and m:IsVisible() and Alive(unit) then
            row.sub = PartyOf(unit)
            for _, b in ipairs(myBuffs) do
                if Missing(unit, b, tankAssigned) then
                    row.missing[#row.missing + 1] = b
                    needs[#needs + 1] = { sub = row.sub, b = b }
                end
            end
        end
    end
    local plan = GroupPlan(needs)
    local total, group = 0, 0
    for _, row in ipairs(rows) do
        local m, unit = row.m, row.unit
        local h = Holder(m)
        h.combat = nil
        local n = 0
        if unit and m:IsVisible() and Alive(unit) then
            for _, b in ipairs(row.missing) do
                local useGroup = UsesGroup(plan, row.sub, b)
                if useGroup then group = group + 1 end
                local a = ActionFor(unit, b, useGroup)
                n = n + 1
                local f = Icon(h, n)
                f.tex:SetTexture(a.icon)
                f.border:Hide()
                f.slot = nil
                Arm(f, unit, a)
                f:SetAlpha(a.none and 0.5 or 1)
                f:Show()
                if a.none then GlowOff(f) else GlowOn(f, nil) end
            end
            if dispel then
                for kind, d in pairs(Dispellable(unit)) do
                    n = n + 1
                    local f = Icon(h, n)
                    local c = KindColor(kind)
                    f.tex:SetTexture(d.icon)
                    f.border:SetVertexColor(c[1], c[2], c[3])
                    f.border:Show()
                    f.slot = nil
                    Arm(f, unit, { spell = myDispels[kind].cast, spellID = myDispels[kind].spellID })
                    f:SetAlpha(1)
                    f:Show()
                    GlowOn(f, c)
                end
            end
        end
        for k = n + 1, #h.icons do h.icons[k]:Hide() end
        Lay(h, n)
        h:SetShown(n > 0)
        total = total + n
    end
    B.stats.shown, B.stats.group = total, group
end

-------------------------------------------------------------------------------
--  Combat. Secure buttons can't be shown, hidden or re-aimed once combat
--  starts, so just before it does each member gets a full set in fixed slots:
--  each buff they should have from you, then each dispel you know. From then
--  on only looks change (always allowed): bright and glowing while needed,
--  invisible while not (an invisible slot still casts if clicked).
--
--  Buffs go by what was missing at the pull, minus what you've cast since.
--  Dispels are handed to the game's own aura display (an AuraContainer): one
--  per dispel slot, drawing debuffs of that slot's types on that unit, right
--  on top of our (then invisible) button; clicks fall through to it. Party
--  only; in a raid, or without that display, dispel slots just sit dim.
-------------------------------------------------------------------------------
local function LoadAuraContainer()
    if C_AddOns and C_AddOns.LoadAddOn and C_AddOns.IsAddOnLoaded
        and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
        pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    end
end

local function NewContainer(host, corner)
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, host, "CustomAuraContainerTemplate")
    if not ok or not c or not c.AddAuraGroup then return nil end
    c:SetPoint(corner, host, corner)
    c:SetSize(1, 1)
    local anchorFn = c.SetFlowLayoutAnchorPoint or c.SetAuraLayoutAnchorPoint
    if anchorFn then pcall(anchorFn, c, corner) end
    return c
end

local dispelEngines = {} -- [button] = { [kinds] = { host, container, unit } }
local dispelEngineOK     -- nil = not tried, false = unavailable

local function DispelEngine(f, kinds, size)
    if dispelEngineOK == false then return nil end
    local key = table.concat(kinds, ",")
    dispelEngines[f] = dispelEngines[f] or {}
    local e = dispelEngines[f][key]
    if e then return e end
    LoadAuraContainer()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(size, size)
    host:EnableMouse(false)
    host:Hide()
    local c = NewContainer(host, "TOPLEFT")
    if not c then
        dispelEngineOK = false
        return nil
    end
    local types = {}
    for _, kind in ipairs(kinds) do types[kind] = true end
    local color = KindColor(kinds[1])
    local okGroup = pcall(c.AddAuraGroup, c, "dispel", "HARMFUL", {
        maxFrameCount = 1,
        candidateFilters = { includeDispelTypes = types },
        initializeFrame = function(button)
            pcall(button.SetMouseClickEnabled, button, false)
            if button.SetMouseMotionEnabled then pcall(button.SetMouseMotionEnabled, button, false) end
            button:SetSize(size, size)
            local border = button:CreateTexture(nil, "BACKGROUND")
            border:SetPoint("TOPLEFT", -1, 1)
            border:SetPoint("BOTTOMRIGHT", 1, -1)
            border:SetColorTexture(color[1], color[2], color[3], 1)
            local icon = button:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints(button)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            button:SetIcon(icon)
        end,
    })
    if not okGroup then
        dispelEngineOK = false
        return nil
    end
    dispelEngineOK = true
    e = { host = host, container = c }
    dispelEngines[f][key] = e
    return e
end

function HideDispelEngines()
    for _, byKey in pairs(dispelEngines) do
        for _, e in pairs(byKey) do e.host:Hide() end
    end
end

-- out of combat: sit the display exactly on its dispel button
local function PlaceDispelEngine(f, unit)
    local s = f.slot
    s.engine = nil
    local x, y = f:GetLeft(), f:GetTop()
    if not (x and y) then return end
    local e = DispelEngine(f, s.kinds, f:GetWidth())
    if not e then return end
    local host = e.host
    host:SetScale(f:GetEffectiveScale() / UIParent:GetEffectiveScale())
    host:SetFrameStrata(f:GetFrameStrata())
    host:SetFrameLevel(f:GetFrameLevel() + 5)
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y) -- same effective scale as the button
    if e.unit ~= unit then
        e.container:SetUnit(unit)
        e.unit = unit
    end
    host:Show()
    if e.container.UpdateAllAuras then e.container:UpdateAllAuras() end
    s.engine = true
end

-- state: true = needed, false = not, nil = can't tell right now
local function Paint(f, state, icon, color)
    if state == false then
        f:SetAlpha(0)
        GlowOff(f)
        return
    end
    f.tex:SetTexture(icon)
    f.border:SetShown(color ~= nil)
    if color then f.border:SetVertexColor(color[1], color[2], color[3]) end
    f:SetAlpha(state and 1 or 0.35)
    if state then GlowOn(f, color) else GlowOff(f) end
end

local function PaintCombat()
    for _, h in pairs(holders) do
        if h.combat then
            local unit = h.unit
            local alive = Alive(unit)
            local found, unknown
            for _, f in ipairs(h.icons) do
                local s = f.slot
                if s and not alive then
                    Paint(f, false)
                elseif s and s.buff then
                    local state
                    if s.buff.weapon then
                        state = WeaponMissing(s.buff.weapon)
                    else
                        local has = HasBuff(unit, s.buff.names)
                        if has ~= nil then state = not has end
                    end
                    if state == nil then state = s.missing end -- as of the pull
                    Paint(f, state, s.icon)
                elseif s then
                    if not found then found, unknown = Dispellable(unit) end
                    local hit
                    for _, kind in ipairs(s.kinds) do
                        if found[kind] then hit = kind break end
                    end
                    local state = false
                    -- unreadable: the game's display on top shows it (or dim without one)
                    if hit then state = true elseif unknown and not s.engine then state = nil end
                    Paint(f, state, hit and found[hit].icon or s.icon, KindColor(hit or s.kinds[1]))
                end
            end
        end
    end
end

-- on PLAYER_REGEN_DISABLED: lockdown starts right after this event
local function PrepareCombat()
    if InCombatLockdown() then return end
    local remind = Reminders() and myBuffs and #myBuffs > 0
    local dispel = ns.db.dispelIcons and myDispels and next(myDispels)
    if not (remind or dispel) then
        HideAll()
        return
    end
    local tankAssigned = GroupHasTank()
    HideDispelEngines()
    -- each member's slots, and who is missing what (for the group versions)
    local rows, needs = {}, {}
    for _, m in ipairs(Members()) do
        local unit = UnitOf(m)
        local row = { m = m, unit = unit, slots = {} }
        rows[#rows + 1] = row
        if remind and unit and m:IsVisible() and UnitExists(unit) then
            row.sub = PartyOf(unit)
            for _, b in ipairs(myBuffs) do
                local applies
                if b.weapon then applies = UnitIsUnit(unit, "player") else applies = Wants(unit, b.who, tankAssigned) end
                if applies then
                    -- unreadable here (combat is already on): go by the last
                    -- out-of-combat look; never seen = assume they have it
                    local missing = false
                    if b.weapon then
                        missing = WeaponMissing(b.weapon)
                    else
                        local has = HasBuff(unit, b.names)
                        if has == nil then has = lastHad[unit] and lastHad[unit][b.key] end
                        if has ~= nil then missing = not has end
                    end
                    row.slots[#row.slots + 1] = { b = b, missing = missing }
                    if missing then needs[#needs + 1] = { sub = row.sub, b = b } end
                end
            end
        end
    end
    local plan = GroupPlan(needs)
    for _, row in ipairs(rows) do
        local m, unit = row.m, row.unit
        local h = Holder(m)
        local n = 0
        local function Slot(a, slot)
            n = n + 1
            local f = Icon(h, n)
            f.slot = slot
            Arm(f, unit, a)
            f:Show()
        end
        if unit and m:IsVisible() and UnitExists(unit) then
            for _, x in ipairs(row.slots) do
                local group = UsesGroup(plan, row.sub, x.b)
                local a = ActionFor(unit, x.b, group)
                Slot(a, { buff = x.b, icon = a.icon, cast = a.spell, missing = x.missing,
                    group = group, sub = row.sub })
            end
            if dispel then
                -- one slot per dispel spell (Cleanse covers three debuff types)
                local bySpell = {}
                for _, kind in ipairs(KIND_ORDER) do
                    local d = myDispels[kind]
                    if d then
                        local s = bySpell[d.cast]
                        if s then
                            s.kinds[#s.kinds + 1] = kind
                        else
                            s = { kinds = { kind }, icon = C_Spell.GetSpellTexture(d.spellID) }
                            bySpell[d.cast] = s
                            Slot({ spell = d.cast, spellID = d.spellID }, s)
                        end
                    end
                end
            end
        end
        for k = n + 1, #h.icons do h.icons[k]:Hide() end
        Lay(h, n)
        h.unit, h.sub = unit, row.sub
        h.combat = n > 0
        h:SetShown(n > 0)
        if n > 0 and not IsInRaid() then
            for k = 1, n do
                local f = h.icons[k]
                if f.slot and f.slot.kinds then pcall(PlaceDispelEngine, f, unit) end
            end
        end
    end
    pcall(PaintCombat)
end

-- you cast one of your buffs in combat: that slot is done. A group version
-- covers the whole party of whoever it went on (everyone, if that can't be told).
local sentTo = {}
local function OnBuffCast(spell)
    local target = sentTo[spell]
    sentTo[spell] = nil
    local names, targetSub = {}, nil
    for _, hh in pairs(holders) do
        if hh.combat then
            local ok, name = pcall(UnitName, hh.unit)
            if ok and name and not isSecret(name) then
                names[hh] = name
                if name == target then targetSub = hh.sub end
            end
        end
    end
    for _, h in pairs(holders) do
        if h.combat then
            local same = names[h] ~= nil and names[h] == target
            for _, f in ipairs(h.icons) do
                local s = f.slot
                local b = s and s.buff
                if b and (b.names and b.names[spell] or s.cast == spell) then
                    if b.groupCast == spell then
                        if targetSub == nil or h.sub == targetSub then s.missing = false end
                    elseif same or s.cast ~= spell then
                        s.missing = false
                    end
                end
            end
        end
    end
end

-- a slot cleared by a click; a group version clears its whole party
local function ClearSlot(slot)
    slot.missing = false
    if not slot.group then return end
    for _, h in pairs(holders) do
        if h.combat and h.sub == slot.sub then
            for _, f in ipairs(h.icons) do
                if f.slot and f.slot.buff == slot.buff then f.slot.missing = false end
            end
        end
    end
end

-- You clicked a buff icon in combat. The cast that follows can come with its
-- spell and target hidden, so the click itself says which slot it was: your
-- next successful cast within a few seconds clears it. A failed cast doesn't.
local CLICK_WINDOW = 4
local clicked -- { slot, at }

Clicked = function(f)
    local s = f.slot
    if not (s and s.buff) or not InCombatLockdown() then return end
    clicked = { slot = s, at = GetTime() }
end

local Queue -- below

local function ClickLanded(id)
    local c = clicked
    if not c then return end
    if GetTime() - c.at > CLICK_WINDOW then clicked = nil return end
    -- a spell that can be read and isn't this slot's: something else you cast
    if id and not isSecret(id) then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok and name and not isSecret(name) and name ~= c.slot.cast
            and not (c.slot.buff.names and c.slot.buff.names[name]) then
            return
        end
    end
    clicked = nil
    ClearSlot(c.slot)
    Queue()
end

local function ClickFailed()
    if not clicked then return end
    if UnitCastingInfo and UnitCastingInfo("player") then return end -- still casting
    clicked = nil
end

-------------------------------------------------------------------------------
--  Timers: your HoTs, or (in "yours") every buff you have on them. Drawn by
--  the game's own aura display (one per frame, on a host tied to UIParent,
--  placed by numbers out of combat), so they keep working in combat. Without
--  that display, a plain lookup out of combat instead.
-------------------------------------------------------------------------------
local engines = {} -- [member frame] = { host, container, unit, size }
local engineOK     -- nil = not tried, false = unavailable

local function TimerMode()
    if ns.db.buffIcons == "yours" then return "yours" end
    if ns.db.hotIcons and myHots and #myHots > 0 then return "hots" end
end

local function HotIDs()
    local ids = {}
    for _, id in ipairs(HOT_RANKS[CLASS] or {}) do ids[id] = true end
    for _, hot in ipairs(myHots or {}) do
        local info = C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(hot.name)
        if info and info.spellID then ids[info.spellID] = true end
    end
    return ids
end

local function InitTimerButton(button, size)
    pcall(button.SetMouseClickEnabled, button, false)
    button:SetSize(size, size)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(button)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cd:SetAllPoints(button)
    cd:SetReverse(true)
    cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
    button:SetIcon(icon)
    button:SetDurationCooldown(cd)
end

local function EngineFor(m, raid, grow)
    local e = engines[m]
    if e then return e end
    if engineOK == false then return nil end
    LoadAuraContainer()
    local size = SizeFor(raid)
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(size, size)
    host:SetFrameStrata("MEDIUM")
    host:EnableMouse(false)
    host:Hide()
    local corner = grow == "LEFT" and "TOPRIGHT" or "TOPLEFT"
    local c = NewContainer(host, corner)
    if not c then
        engineOK = false
        B.stats.engine = "unavailable"
        return nil
    end
    local dir = AnchorUtil and AnchorUtil.FlowDirection
    local growFn = c.SetFlowLayoutGrowthDirection or c.SetAuraLayoutGrowthDirection
    if dir and growFn then pcall(growFn, c, grow == "LEFT" and dir.Left or dir.Right, dir.Down) end
    local init = function(button) InitTimerButton(button, size) end
    local okH = pcall(c.AddAuraGroup, c, "hots", "HELPFUL|PLAYER", {
        maxFrameCount = raid and 2 or 3,
        candidateFilters = { includeSpellIDs = HotIDs() },
        initializeFrame = init,
    })
    local okY = pcall(c.AddAuraGroup, c, "yours", "HELPFUL|PLAYER", {
        maxFrameCount = raid and 3 or 5,
        initializeFrame = init,
    })
    if not (okH and okY) then
        engineOK = false
        B.stats.engine = "unavailable"
        return nil
    end
    engineOK = true
    B.stats.engine = "game"
    e = { host = host, container = c, size = size, corner = corner }
    engines[m] = e
    return e
end

-- the spot's corner on screen, in the member frame's own units
local function Corner(rel, rp, x, y)
    local l, r, t, b = rel:GetLeft(), rel:GetRight(), rel:GetTop(), rel:GetBottom()
    if not (l and r and t and b) then return nil end
    local px = rp:find("LEFT") and l or (rp:find("RIGHT") and r) or (l + r) / 2
    local py = rp:find("TOP") and t or (rp:find("BOTTOM") and b) or (t + b) / 2
    return px + x, py + y
end

local function PlaceEngines(mode)
    for _, m in ipairs(Members()) do
        local raid = G.IsRaid(m)
        local p, rel, rp, x, y, grow = B.Spot(m, m.healthBar or m, "timers", raid)
        local e = EngineFor(m, raid, grow)
        if not e then return false end
        local unit = UnitOf(m)
        local cx, cy = Corner(rel, rp, x, y)
        if mode and unit and m:IsVisible() and cx then
            -- the host shares the frame's effective scale, so its numbers work as-is
            e.host:SetScale(m:GetEffectiveScale() / UIParent:GetEffectiveScale())
            -- the first icon's top corner: a bottom spot moves up by an icon
            if p:find("BOTTOM") then cy = cy + e.size end
            e.host:ClearAllPoints()
            e.host:SetPoint(e.corner, UIParent, "BOTTOMLEFT", cx, cy)
            pcall(e.container.SetAuraGroupEnabled, e.container, "hots", mode == "hots")
            pcall(e.container.SetAuraGroupEnabled, e.container, "yours", mode == "yours")
            if e.unit ~= unit then
                e.container:SetUnit(unit)
                e.unit = unit
            end
            e.host:Show()
            if e.container.UpdateAllAuras then e.container:UpdateAllAuras() end
        else
            e.host:Hide()
        end
    end
    return true
end

-- without the game's display: plain icons, read out of combat
local plain = {} -- [member frame] = holder
local function PlainTimers(mode)
    for _, m in ipairs(Members()) do
        local h = plain[m]
        if not h then
            h = CreateFrame("Frame", nil, m)
            h:EnableMouse(false)
            h.icons = {}
            plain[m] = h
        end
        local raid = G.IsRaid(m)
        local p, rel, rp, x, y, grow = B.Spot(m, m.healthBar or m, "timers", raid)
        local size = SizeFor(raid)
        h:SetSize(size, size)
        h:ClearAllPoints()
        h:SetPoint(p, rel, rp, x, y)
        h:SetFrameLevel(m:GetFrameLevel() + 10)
        local unit = UnitOf(m)
        local n, max = 0, raid and 3 or 5
        if mode and unit and m:IsVisible() and UnitExists(unit) and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local hot = {}
            for _, x2 in ipairs(myHots or {}) do hot[x2.name] = true end
            for i = 1, 40 do
                local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL|PLAYER")
                if not ok or not aura or isSecret(aura.name) or n >= max then break end
                if mode == "yours" or hot[aura.name] then
                    n = n + 1
                    local f = h.icons[n]
                    if not f then
                        f = CreateFrame("Frame", nil, h)
                        f.tex = f:CreateTexture(nil, "ARTWORK")
                        f.tex:SetAllPoints()
                        f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                        f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
                        f.cd:SetAllPoints()
                        f.cd:SetReverse(true)
                        f.cd:SetDrawEdge(false)
                        if f.cd.SetHideCountdownNumbers then f.cd:SetHideCountdownNumbers(true) end
                        h.icons[n] = f
                    end
                    f:SetSize(size, size)
                    f.tex:SetTexture(aura.icon)
                    local dur, exp = aura.duration, aura.expirationTime
                    if dur and exp and not isSecret(dur) and not isSecret(exp) and dur > 0 then
                        f.cd:SetCooldown(exp - dur, dur)
                    else
                        f.cd:Clear()
                    end
                    f:Show()
                end
            end
        end
        for k = n + 1, #h.icons do h.icons[k]:Hide() end
        local shown = {}
        for k = 1, n do shown[k] = h.icons[k] end
        Row(shown, h, grow)
        h:SetShown(n > 0)
    end
end

local function UpdateTimers()
    local mode = TimerMode()
    if engineOK ~= false then
        if InCombatLockdown() then return end -- placed before the fight; the game draws from there
        if mode == nil and not next(engines) then return end
        if PlaceEngines(mode) and engineOK then return end
    end
    if InCombatLockdown() then return end -- the plain ones can't be read in combat anyway
    PlainTimers(mode)
end

-------------------------------------------------------------------------------
--  Updating
-------------------------------------------------------------------------------
local queued = false
function Queue()
    if queued then return end
    queued = true
    -- each pass reads every member's auras: in a raid, at most twice a second
    C_Timer.After(IsInRaid() and 0.5 or 0.2, function()
        queued = false
        if InCombatLockdown() then ns.Try("buff icons", PaintCombat) else ns.Try("buff icons", Update) end
        ns.Try("timers", UpdateTimers)
    end)
end
B.Queue = Queue

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, unit, a2, a3, a4)
    if event == "UNIT_SPELLCAST_SENT" or event == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit ~= "player" then return end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            -- the aura can land a moment after the cast
            C_Timer.After(0.1, function() ns.Try("timers", UpdateTimers) end)
        end
        if not InCombatLockdown() then return end
        local id = event == "UNIT_SPELLCAST_SENT" and a4 or a3
        if event == "UNIT_SPELLCAST_SUCCEEDED" then ClickLanded(id) end
        if not id or isSecret(id) then return end
        local spell = C_Spell.GetSpellName(id)
        if not spell then return end
        if event == "UNIT_SPELLCAST_SENT" then
            local target = a2
            if isSecret(target) or not target or target == "" then target = UnitName("player") end
            sentTo[spell] = target
            return
        end
        if sentTo[spell] == nil then return end
        ns.Try("buff cast", OnBuffCast, spell)
        return
    end
    if event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_FAILED_QUIET"
        or event == "UNIT_SPELLCAST_INTERRUPTED" then
        if unit == "player" then ClickFailed() end
        return
    end
    if event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB" then Resolve() end
    if event == "GROUP_ROSTER_UPDATE" and not InCombatLockdown() then wipe(lastHad) end
    if event == "PLAYER_REGEN_DISABLED" then
        ns.Try("buff icons (combat)", PrepareCombat)
        return
    end
    if event == "UNIT_AURA" and not (unit == "player" or (unit and (unit:match("^party%d$") or unit:match("^raid%d+$")))) then
        return
    end
    Queue()
end)

local EVENTS = { "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED", "SPELLS_CHANGED", "UNIT_CONNECTION", "UNIT_FLAGS", "PLAYER_ROLES_ASSIGNED",
    "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_DELAYED", "EDIT_MODE_LAYOUTS_UPDATED", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED" }

local function Anything()
    return ns.db.buffIcons ~= "off" or ns.db.dispelIcons or ns.db.hotIcons
end

local started
local function Start()
    if started or not Anything() then return end
    started = true
    Resolve()
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    if CompactPartyFrame then CompactPartyFrame:HookScript("OnShow", Queue) end
    if CompactRaidFrameContainer then CompactRaidFrameContainer:HookScript("OnShow", Queue) end
end

ns.OnLogin(function()
    Start()
    if started then Queue() end
end)
ns.OnRefresh(function()
    Start()
    if started then
        Queue()
        -- the queue waits a moment; an option turned off should go now
        if not InCombatLockdown() then
            ns.Try("buff icons", Update)
            ns.Try("timers", UpdateTimers)
        end
    end
end)

-------------------------------------------------------------------------------
--  Demo samples (Frames/Demo.lua): plain icons where the real ones go
-------------------------------------------------------------------------------
local function SampleIcon(parent, size, texture, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f:SetFrameLevel(parent:GetFrameLevel() + 10)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints()
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:SetTexture(texture)
    if color then
        local b = f:CreateTexture(nil, "BACKGROUND")
        b:SetPoint("TOPLEFT", -1, 1)
        b:SetPoint("BOTTOMRIGHT", 1, -1)
        b:SetColorTexture(color[1], color[2], color[3], 1)
    end
    return f
end

local function SampleRow(f, hb, kind, raid, inRow, list)
    if #list == 0 then return end
    local size = SizeFor(raid)
    local p, rel, rp, x, y, grow = B.Spot(f, hb, kind, raid, inRow)
    local holder = CreateFrame("Frame", nil, f)
    holder:SetSize(size, size)
    holder:SetPoint(p, rel, rp, x, y)
    local icons = {}
    for i, s in ipairs(list) do icons[i] = SampleIcon(f, size, s[1], s[2]) end
    Row(icons, holder, grow)
end

-- your own icons where possible, else typical ones
local function Tex(id, fallback)
    local t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
    return t or fallback
end

-- what sample `s` shows: s.missing (reminders), s.hots, s.dispel (a type)
function B.Sample(f, hb, s, raid, inRow)
    if not myBuffs then Resolve() end
    local remind, timers = {}, {}
    if ns.db.buffIcons == "missing" and s.missing then
        local b = myBuffs[1]
        remind[#remind + 1] = { b and b.icon or Tex(1126, "Interface\\Icons\\Spell_Nature_Regeneration") }
    end
    if ns.db.dispelIcons and s.dispel then
        remind[#remind + 1] = { "Interface\\Icons\\Spell_Nature_CorrosiveBreath", KindColor(s.dispel) }
    end
    if ns.db.buffIcons == "yours" and s.hots then
        for i = 1, math.max(1, math.min(2, #myBuffs)) do
            local b = myBuffs[i]
            timers[#timers + 1] = { b and b.icon or Tex(1126, "Interface\\Icons\\Spell_Nature_Regeneration") }
        end
        timers[#timers + 1] = { Tex(774, "Interface\\Icons\\Spell_Nature_Rejuvenation") }
    elseif ns.db.hotIcons and s.hots then
        timers[#timers + 1] = { Tex(774, "Interface\\Icons\\Spell_Nature_Rejuvenation") }
        timers[#timers + 1] = { Tex(139, "Interface\\Icons\\Spell_Holy_Renew") }
    end
    SampleRow(f, hb, "remind", raid, inRow, remind)
    SampleRow(f, hb, "timers", raid, inRow, timers)
end

ns.AddStats(function()
    local parts = { "class=" .. tostring(CLASS), "mode=" .. tostring(ns.db.buffIcons),
        "buffs=" .. tostring(myBuffs and #myBuffs or 0), "hots=" .. tostring(myHots and #myHots or 0) }
    local d = {}
    for kind in pairs(myDispels or {}) do d[#d + 1] = kind end
    parts[#parts + 1] = "dispels=[" .. table.concat(d, ",") .. "]"
    parts[#parts + 1] = "icons shown=" .. B.stats.shown .. " (group " .. B.stats.group .. ")"
    parts[#parts + 1] = "timers by=" .. B.stats.engine
    parts[#parts + 1] = "dispel display=" .. tostring(dispelEngineOK)
    return "buffs: " .. table.concat(parts, " ")
end)
