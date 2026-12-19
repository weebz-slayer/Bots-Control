-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Strategy names as registered by mod-playerbots (checked against commit 43b4ac6, 2026-12-15).
-- state: "co" combat engine, "nc" out-of-combat engine, "both".
-- one = true: picking an entry removes its siblings.
local PM = Puppetmaster

local function MakeGroup(label, state, one, items)
    local list = {}
    for i, it in ipairs(items) do
        list[i] = { name = it[1], label = it[2] or (it[1]:gsub("^%l", string.upper)), tip = it[3] }
    end
    return { label = label, state = state, one = one, items = list }
end

local ASSIST = MakeGroup("Targeting", "co", true, {
    { "dps assist", "DPS assist", "Attack one target at a time with the group." },
    { "dps aoe", "DPS AoE", "Spread damage over several targets." },
    { "tank assist", "Tank assist", "Pick up loose enemies." },
})

local CLASS = {
    DEATHKNIGHT = {
        MakeGroup("Spec", "co", true, { { "blood", "Blood (tank)" }, { "frost" }, { "unholy" } }),
        MakeGroup("Options", "co", false, { { "frost aoe", "Frost AoE" }, { "unholy aoe", "Unholy AoE" } }),
    },
    DRUID = {
        MakeGroup("Spec", "co", true, { { "bear", "Bear (tank)" }, { "cat", "Cat" }, { "balance" }, { "resto", "Restoration" } }),
        MakeGroup("Options", "co", false, {
            { "aoe", "AoE" }, { "cc", "Crowd control" }, { "cure" }, { "buff" }, { "offheal", "Off-heal" },
            { "blanketing", nil, "Keep heal-over-time effects rolling on the group." }, { "tranquility" },
            { "feral charge", "Feral charge" },
        }),
    },
    HUNTER = {
        MakeGroup("Spec", "co", true, { { "bm", "Beast Mastery" }, { "mm", "Marksmanship" }, { "surv", "Survival" } }),
        MakeGroup("Aspect", "both", true, { { "bdps", "Damage aspect" }, { "bspeed", "Speed aspect" }, { "rnature", "Nature resist" } }),
        MakeGroup("Options", "co", false, { { "aoe", "AoE" }, { "cc", "Crowd control" }, { "trap weave", "Trap weaving" } }),
        MakeGroup("Pet", "nc", false, { { "pet", "Manage pet" } }),
    },
    MAGE = {
        MakeGroup("Spec", "co", true, { { "arcane" }, { "fire" }, { "frostfire", "Frostfire" }, { "frost" } }),
        MakeGroup("Armor", "both", true, { { "bdps", "Damage armor" }, { "bmana", "Mana armor" } }),
        MakeGroup("Options", "co", false, {
            { "aoe", "AoE" }, { "cc", "Crowd control" }, { "cure" }, { "buff" }, { "firestarter" },
        }),
    },
    PALADIN = {
        MakeGroup("Spec", "co", true, { { "prot", "Protection" }, { "holy" }, { "ret", "Retribution" }, { "offheal", "Off-heal" } }),
        MakeGroup("Blessing", "both", true, {
            { "bkings", "Kings" }, { "bmight", "Might" }, { "bwisdom", "Wisdom" }, { "bsanc", "Sanctuary" },
        }),
        MakeGroup("Aura", "both", true, {
            { "barmor", "Devotion" }, { "baoe", "Retribution" }, { "bcast", "Concentration" }, { "bspeed", "Crusader" },
            { "rfire", "Fire resist" }, { "rfrost", "Frost resist" }, { "rshadow", "Shadow resist" },
        }),
        MakeGroup("Options", "co", false, { { "bthreat", "Threat buff" }, { "cc", "Crowd control" }, { "cure" } }),
    },
    PRIEST = {
        MakeGroup("Spec", "co", true, {
            { "disc", "Discipline" }, { "holy heal", "Holy (heal)" }, { "holy dps", "Holy (damage)" }, { "shadow" },
        }),
        MakeGroup("Options", "co", false, {
            { "shadow aoe", "Shadow AoE" }, { "shadow debuff", "Shadow debuffs" }, { "cc", "Crowd control" },
            { "cure" }, { "buff" }, { "rshadow", "Shadow resist" },
        }),
    },
    ROGUE = {
        MakeGroup("Spec", "co", true, { { "assassin", "Assassination" }, { "combat" }, { "subtlety" } }),
        MakeGroup("Options", "co", false, { { "aoe", "AoE" }, { "cc", "Crowd control" } }),
        MakeGroup("Stealth", "nc", false, { { "stealth", "Stealth" } }),
    },
    SHAMAN = {
        MakeGroup("Spec", "co", true, { { "ele", "Elemental" }, { "enh", "Enhancement" }, { "resto", "Restoration" }, { "offheal", "Off-heal" } }),
        MakeGroup("Earth totem", "co", true, { { "strength of earth", "Strength" }, { "stoneskin" }, { "tremor" }, { "earthbind" } }),
        MakeGroup("Fire totem", "co", true, {
            { "searing" }, { "magma" }, { "flametongue" }, { "wrath", "Wrath" }, { "frost resistance", "Frost resist" },
        }),
        MakeGroup("Water totem", "co", true, {
            { "healing stream", "Healing" }, { "mana spring", "Mana" }, { "cleansing" }, { "fire resistance", "Fire resist" },
        }),
        MakeGroup("Air totem", "co", true, {
            { "windfury" }, { "wrath of air", "Wrath of air" }, { "grounding" }, { "nature resistance", "Nature resist" },
        }),
        MakeGroup("Options", "co", false, { { "aoe", "AoE" }, { "cure" } }),
    },
    WARLOCK = {
        MakeGroup("Spec", "co", true, { { "affli", "Affliction" }, { "demo", "Demonology" }, { "destro", "Destruction" } }),
        MakeGroup("Demon", "nc", true, { { "imp" }, { "voidwalker" }, { "succubus" }, { "felhunter" }, { "felguard" } }),
        MakeGroup("Curse", "co", true, {
            { "curse of agony", "Agony" }, { "curse of elements", "Elements" }, { "curse of doom", "Doom" },
            { "curse of weakness", "Weakness" }, { "curse of tongues", "Tongues" }, { "curse of exhaustion", "Exhaustion" },
        }),
        MakeGroup("Weapon stone", "nc", true, { { "firestone" }, { "spellstone" } }),
        MakeGroup("Soulstone on", "nc", true, {
            { "ss self", "Self" }, { "ss master", "Me" }, { "ss tank", "Tank" }, { "ss healer", "Healer" },
        }),
        MakeGroup("Options", "co", false, { { "aoe", "AoE" }, { "cc", "Crowd control" }, { "meta melee", "Meta melee" }, { "tank" } }),
    },
    WARRIOR = {
        MakeGroup("Spec", "co", true, { { "arms" }, { "fury" }, { "prot", "Protection" } }),
        MakeGroup("Options", "co", false, { { "aoe", "AoE" } }),
    },
}

local COMMON = {
    ASSIST,
    MakeGroup("Combat", "co", false, {
        { "boost", "Cooldowns", "Use big cooldowns." },
        { "potions" }, { "racials" },
        { "threat", "Threat" },
        { "avoid aoe", "Avoid AoE", "Move out of damaging areas." },
        { "behind", "Stay behind", "Melee attack from behind." },
        { "tank face", "Face away" },
        { "pull", "Can pull" }, { "pull back", "Pull back" },
        { "mark rti", "Mark targets" },
        { "wait for attack", "Wait to attack", "Hold damage for a few seconds after the pull (set the delay on Orders)." },
        { "passive", nil, "Do not attack." },
        { "focus", "Single target", "Stick to one enemy: no area spells and no debuffs on others." },
        { "kite", "Kite", "Run while an enemy is attacking the bot." },
        { "runaway", "Keep distance", "Back away from enemies that get close. The Run away order turns this on." },
        { "move from group", "Move away", "Keep away from the others, e.g. for bomb debuffs. Untick afterwards." },
    }),
    MakeGroup("Healing", "co", false, {
        { "save mana", "Save mana" }, { "healer dps", "Healer damage" },
    }),
    MakeGroup("Movement", "nc", true, { { "follow" }, { "stay" }, { "guard" } }),
    MakeGroup("Out of combat", "nc", false, {
        { "food", "Eat and drink" }, { "loot" }, { "gather" }, { "mount" }, { "quest" },
        { "accept all quests", "Accept all" }, { "emote" }, { "reveal", "Reveal" }, { "master fishing", "Fish with me" },
        { "collision", nil, "Do not stand inside other characters." },
        { "sit", nil, "Sit down when idle." },
        { "worldbuff", "World buffs", "Apply the world buffs configured on the server." },
    }),
    MakeGroup("On its own", "nc", false, {
        { "grind", nil, "Kill nearby enemies for experience." },
        { "aggressive", nil, "Attack nearby enemies without being told." },
        { "attack tagged", "Tagged mobs", "Also attack enemies other players have already tagged." },
        { "new rpg", "Roam", "Wander and quest independently. Untick Follow first." },
        { "pvp", "Attack players", "Attack enemy players on sight. On by default." },
        { "duel", "Duels", "Accept duel challenges and fight them." },
        { "lfg", "Dungeons" },
    }),
}

-- Shared entries that the module does not register for some classes
local MISSING = {
    boost = { DEATHKNIGHT = true, HUNTER = true, WARRIOR = true },
    pull = { HUNTER = true, SHAMAN = true },
    ["healer dps"] = { DEATHKNIGHT = true, HUNTER = true, MAGE = true, ROGUE = true, WARLOCK = true, WARRIOR = true },
}

local cache = {}

function PM.StrategyGroups(class)
    if cache[class or ""] then return cache[class or ""] end
    local out = {}
    for _, g in ipairs(CLASS[class] or {}) do out[#out + 1] = g end
    for _, g in ipairs(COMMON) do
        local items = {}
        for _, it in ipairs(g.items) do
            if not (MISSING[it.name] and MISSING[it.name][class]) then items[#items + 1] = it end
        end
        out[#out + 1] = { label = g.label, state = g.state, one = g.one, items = items }
    end
    cache[class or ""] = out
    return out
end

-- state ("co"/"nc"/"both") of a group, and whether a bot currently runs an entry
function PM.HasStrategy(bot, group, name)
    if group.state == "co" then return bot.co and bot.co[name] end
    if group.state == "nc" then return bot.nc and bot.nc[name] end
    return (bot.co and bot.co[name]) or (bot.nc and bot.nc[name])
end

function PM.ToggleStrategy(bot, group, name)
    local on = not PM.HasStrategy(bot, group, name)
    local parts = {}
    if on and group.one then
        for _, it in ipairs(group.items) do
            if it.name ~= name and PM.HasStrategy(bot, group, it.name) then parts[#parts + 1] = "-" .. it.name end
        end
    end
    parts[#parts + 1] = (on and "+" or "-") .. name
    local change = table.concat(parts, ",") .. ",?"
    local states = group.state == "both" and { "co", "nc" } or { group.state }
    for _, s in ipairs(states) do PM.Query(bot.name, s, s .. " " .. change) end
end

-- Saved setups
-- A setup records, for every strategy of the class, whether it is on in each engine.
function PM.GetSetup(bot)
    local setup = { co = {}, nc = {} }
    for _, g in ipairs(PM.StrategyGroups(bot.class)) do
        for _, it in ipairs(g.items) do
            for _, state in ipairs({ "co", "nc" }) do
                if (g.state == state or g.state == "both") and bot[state] and bot[state][it.name] then
                    setup[state][it.name] = true
                end
            end
        end
    end
    return setup
end

-- sends a bot only what differs from the setup, in messages short enough for a whisper
function PM.ApplySetup(name, class, setup)
    local bot = PM.Get(name)
    for _, state in ipairs({ "co", "nc" }) do
        local off, on = {}, {}
        local known = bot[state]
        for _, g in ipairs(PM.StrategyGroups(class)) do
            if g.state == state or g.state == "both" then
                for _, it in ipairs(g.items) do
                    local want = setup[state][it.name] and true or false
                    if not known or (known[it.name] and true or false) ~= want then
                        table.insert(want and on or off, (want and "+" or "-") .. it.name)
                    end
                end
            end
        end
        for _, change in ipairs(on) do off[#off + 1] = change end -- removals first
        local msg = ""
        for _, change in ipairs(off) do
            if #msg + #change > 230 then PM.Whisper(name, state .. " " .. msg); msg = "" end
            msg = msg == "" and change or (msg .. "," .. change)
        end
        if msg ~= "" then PM.Query(name, state, state .. " " .. msg .. ",?") end
    end
end
