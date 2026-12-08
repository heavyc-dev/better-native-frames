-------------------------------------------------------------------------------
--  Better Native Frames - other frame addons
--
--  Two kinds can get in the way:
--    * ones that also change Blizzard's party / raid frames: both change the
--      same frames, and whichever runs last wins, frame by frame
--    * ones with their own party / raid frames: Blizzard's are hidden, so the
--      look and icons here (which go on Blizzard's) don't show
--  Said once in chat for each set of them found, and always in /bnf debug.
--  Ironbark UI isn't here: it steps aside by itself.
-------------------------------------------------------------------------------
local _, ns = ...

-- addon folder names
local CHANGES_BLIZZARDS = { "RaidFrameSettings", "Buzzard", "Claw", "mshFrames" }
local OWN_FRAMES = { "ElvUI", "Cell", "VuhDo", "Grid2", "Healbot", "HealBot" }

local function Loaded(list)
    local found = {}
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not isLoaded then return found end
    for _, name in ipairs(list) do
        local ok, on = pcall(isLoaded, name)
        if ok and on then found[#found + 1] = name end
    end
    return found
end

local function Found()
    return Loaded(CHANGES_BLIZZARDS), Loaded(OWN_FRAMES)
end
ns.FindConflicts = Found

ns.OnLogin(function()
    local changes, own = Found()
    if #changes + #own == 0 then return end
    local key = table.concat(changes, ",") .. "|" .. table.concat(own, ",")
    if ns.db.conflictsSeen == key then return end
    ns.db.conflictsSeen = key
    C_Timer.After(6, function()
        if #changes > 0 then
            ns.Print("%s also changes Blizzard's party and raid frames. Running both, they undo each other's changes: turn one of them off, or turn off Better Native Frames' party and raid looks (/bnf).",
                table.concat(changes, ", "))
        end
        if #own > 0 then
            ns.Print("%s has its own party and raid frames. Better Native Frames draws on Blizzard's, so you'll only see its look and icons where Blizzard's frames are in use. The small frames work either way.",
                table.concat(own, ", "))
        end
    end)
end)

ns.AddStats(function()
    local changes, own = Found()
    return ("other frame addons: change Blizzard's=[%s] own frames=[%s]"):format(
        table.concat(changes, ","), table.concat(own, ","))
end)
