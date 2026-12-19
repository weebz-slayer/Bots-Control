-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Roster model: who the bots are, what they reported and how their replies are parsed.
local PM = Puppetmaster
PM.bots = {}
PM.selected = nil

local CLASS_BY_NAME = {} -- English (module output) and localized (client API) -> class token
do
    for _, t in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
        CLASS_BY_NAME[t] = t
    end
    for _, list in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
        for token, name in pairs(list) do CLASS_BY_NAME[name] = token end
    end
end

function PM.ClassToken(name)
    if not name then return nil end
    return CLASS_BY_NAME[name] or CLASS_BY_NAME[(name:upper():gsub(" ", ""))]
end

local function Get(name)
    local b = PM.bots[name]
    if not b then
        b = { name = name, src = {}, pending = {}, expect = 0 }
        PM.bots[name] = b
    end
    return b
end
PM.Get = Get

function PM.Selected() return PM.selected and PM.bots[PM.selected] end

-- Only characters the server lists as bots, or that already answered like one, are queried
-- automatically. Guild members and friends may be real people.
function PM.IsBot(b)
    return b and (b.src.listed or b.co or b.nc or b.stats) and true or false
end

local listAsked = 0
local function AskList()
    if GetTime() - listAsked < 10 then return end
    listAsked = GetTime()
    PM.After(2, function() PM.Bot("list") end)
end

-- Units and group
function PM.UnitOf(name)
    if name == UnitName("player") then return "player" end
    for i = 1, GetNumRaidMembers() do
        if UnitName("raid" .. i) == name then return "raid" .. i end
    end
    for i = 1, GetNumPartyMembers() do
        if UnitName("party" .. i) == name then return "party" .. i end
    end
end

function PM.GroupMembers()
    local out, raid = {}, GetNumRaidMembers()
    local n, prefix = GetNumPartyMembers(), "party"
    if raid > 0 then n, prefix = raid, "raid" end
    for i = 1, n do
        local name = UnitName(prefix .. i)
        if name and name ~= UnitName("player") and name ~= UNKNOWN then
            out[#out + 1] = { name = name, unit = prefix .. i }
        end
    end
    return out
end

-- The module keeps you as master of your own bots after they leave the group, so they would
-- keep following. They are told to stay instead (or left alone, see Settings). The addon never
-- disconnects a bot on its own.
local previous, pvpUntil, loadedAt = {}, 0, 0
PM.On("PLAYER_ENTERING_WORLD", function() loadedAt = GetTime() end)

local function InBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp" or kind == "arena"
end

local function Dismiss(name)
    if not PM.bots[name] or PM.UnitOf(name) or InBattleground() or GetTime() < pvpUntil then return end
    -- the group list is not reliable right after a loading screen
    if GetTime() - loadedAt < 6 then return PM.After(6, function() Dismiss(name) end) end
    PM.db.parked[name] = true -- remembered across /reload, so it follows again when re-invited
    PM.Query(name, "nc", "nc +stay,-follow,?")
    PM.Notify(name .. " left the group: told to stay")
end

local function Unpark(name)
    if PM.db.parked[name] and PM.UnitOf(name) then
        PM.db.parked[name] = nil
        PM.Query(name, "nc", "nc +follow,-stay,?")
    end
end

local function Departures(current)
    if InBattleground() then
        pvpUntil = GetTime() + 15 -- the battleground raid hides your own group
        return
    end
    for name in pairs(previous) do
        if not current[name] and PM.db and PM.db.onLeave ~= "keep" then
            local b = PM.bots[name]
            if b and b.src.listed then
                -- wait: the module resets the bot's strategies right after it leaves
                PM.After(3, function() Dismiss(name) end)
            end
        end
    end
    previous = current
end

local function ScanGroup()
    local current = {}
    for _, b in pairs(PM.bots) do b.src.group = nil end
    for _, m in ipairs(PM.GroupMembers()) do
        local b = Get(m.name)
        local _, token = UnitClass(m.unit)
        b.src.group = true
        b.class = token or b.class
        b.level = UnitLevel(m.unit) > 0 and UnitLevel(m.unit) or b.level
        if UnitIsConnected(m.unit) then b.online = true end
        if not b.src.listed then AskList() end
        current[m.name] = true
        if PM.db and PM.db.parked[m.name] and not previous[m.name] then
            PM.After(2, function() Unpark(m.name) end)
        end
    end
    Departures(current)
    PM.Dirty()
end
PM.ScanGroup = ScanGroup

local function ScanGuild()
    for i = 1, GetNumGuildMembers(true) do
        local name, _, _, level, class, _, _, _, _, _, token = GetGuildRosterInfo(i)
        if name and name ~= UnitName("player") then
            local b = Get(name)
            b.src.guild = true
            b.class = token or PM.ClassToken(class) or b.class
            b.level = level
        end
    end
    PM.Dirty()
end

local function ScanFriends()
    for i = 1, GetNumFriends() do
        local name, level, class = GetFriendInfo(i)
        if name then
            local b = Get(name)
            b.src.friend = true
            b.class = PM.ClassToken(class) or b.class
            if level and level > 0 then b.level = level end
        end
    end
    PM.Dirty()
end

function PM.ScanRoster()
    PM.Bot("list")
    if IsInGuild() then GuildRoster() end
    ShowFriends()
    ScanGroup()
end

-- ".playerbots bot list" -> "Bot roster: +Name Class, -Name Class"
local function ParseRoster(msg)
    for _, b in pairs(PM.bots) do
        -- a bot that dropped off the list is no longer logged in
        if b.src.listed then b.online = false end
        b.src.alt, b.src.listed = nil, nil
    end
    for state, name, class in msg:sub(13):gmatch("([%+%-])([^%s,]+) ([^,]+)") do
        local b = Get(name)
        b.class = PM.ClassToken(strtrim(class)) or b.class
        b.online = state == "+"
        b.src.alt, b.src.listed = true, true
    end
    if PM.refreshing then
        PM.refreshing = nil
        PM.Notify("Roster refreshed", "ok")
    end
    PM.Dirty()
end

-- Queries
local function Expect(b, seconds)
    b.expect = math.max(b.expect, GetTime() + (seconds or 8) + PM.QueueSize() * 0.2)
end

-- kind "co"/"nc" queries are remembered so an ambiguous reply can still be assigned
function PM.Query(name, kind, msg)
    local b = Get(name)
    Expect(b)
    b.noReply = nil
    if kind == "co" or kind == "nc" then
        table.insert(b.pending, { kind = kind, t = GetTime() })
    end
    PM.Whisper(name, msg)
end

function PM.QueryStrategies(name, force)
    local b = Get(name)
    if not force and b.asked and GetTime() - b.asked < 10 then return end
    b.asked = GetTime()
    PM.Query(name, "co", "co ?")
    PM.Query(name, "nc", "nc ?")
    PM.Query(name, "who", "who")
    PM.After(6, function()
        if not b.co and not b.nc then b.noReply = true; PM.Dirty() end
    end)
end

function PM.Select(name)
    PM.selected = name
    if name then
        local b = Get(name)
        if PM.IsBot(b) and (b.online or b.src.group) then PM.QueryStrategies(name) end
    end
    PM.Dirty()
end

-- The server drops a reply identical to one sent less than 2 s earlier, so lists are
-- never re-requested faster than that.
local function Throttled(b, key, fn)
    local now = GetTime()
    local last = b[key] or -10
    if now - last < 2.5 then
        if not b[key .. "Later"] then
            b[key .. "Later"] = true
            PM.After(2.5 - (now - last), function() b[key .. "Later"] = nil; Throttled(b, key, fn) end)
        end
        return
    end
    b[key] = now
    fn()
end

function PM.QueryBags(name)
    local b = Get(name)
    Throttled(b, "bagsAt", function()
        PM.Query(name, "items", "items")
        PM.Query(name, "stats", "stats")
    end)
end

function PM.QuerySpells(name)
    local b = Get(name)
    Throttled(b, "spellsAt", function()
        b.skip = b.skip or {}
        PM.Query(name, "spells", "spells")
        PM.Query(name, "stats", "stats")
        PM.Query(name, "ss", "ss ?")
    end)
end

function PM.QueryPvp(name)
    local b = Get(name)
    Throttled(b, "pvpAt", function() PM.Query(name, "pvp", "pvp stats") end)
end

function PM.QuerySpecs(name)
    local b = Get(name)
    Throttled(b, "specsAt", function()
        b.specs = {}
        PM.Query(name, "specs", "talents spec list")
    end)
end

function PM.SetSkipped(name, id, skipped)
    local b = Get(name)
    b.skip = b.skip or {}
    local wasSkipped = b.skip[id]
    b.skip[id] = skipped or nil
    local ids = {}
    for k in pairs(b.skip) do ids[#ids + 1] = k end
    table.sort(ids)
    -- "ss <ids>" replaces the whole list, which is more reliable than +/- edits
    local cmd = #ids > 0 and ("ss " .. table.concat(ids, ",")) or "ss reset"
    if #cmd > 250 then
        b.skip[id] = wasSkipped
        return PM.Notify("Skip list is full", "err")
    end
    PM.Query(name, "ss", cmd)
    PM.Dirty()
end

-- Reply parsing
local NC_MARKS = { "nc", "food", "loot", "mount" }
local CO_MARKS = { "cast time", "potions", "racials", "avoid aoe" }

local function Has(set, marks)
    for _, m in ipairs(marks) do
        if set[m] then return true end
    end
end

local function ParseStrategies(b, list)
    local set = {}
    for s in list:gmatch("[^,]+") do set[strtrim(s)] = true end
    while b.pending[1] and GetTime() - b.pending[1].t > 8 do table.remove(b.pending, 1) end
    local kind = (Has(set, NC_MARKS) and "nc") or (Has(set, CO_MARKS) and "co") or (b.pending[1] and b.pending[1].kind)
    if not kind then return end
    for i, p in ipairs(b.pending) do
        if p.kind == kind then table.remove(b.pending, i) break end
    end
    b[kind] = set
end

local function ParseStats(b, plain)
    -- The module averages the damaged items only, so undamaged gear comes back as "0% (0)".
    local dur, cost = plain:match("(%d+)%% %((.-)%) Dur")
    dur = tonumber(dur)
    if dur and (cost == "0" or dur > 100) then dur = 100 end
    b.stats = {
        money = plain:match("^%s*(.-), "),
        bags = plain:match("(%d+/%d+) Bag"),
        dur = dur,
        xp = tonumber(plain:match("(%d+)/%d+%%%s*XP")),
    }
end

local function IsStats(plain) return plain:find("%d+/%d+ Bag") and plain:find("Dur") end

-- true when the whisper is data the addon asked for (used to keep the chat clean)
function PM.IsDataReply(msg)
    local plain = PM.Plain(msg)
    return msg:find("^Strategies: ") or msg:find("^=== ") or msg:find("|Hitem:") or msg:find("|Hspell:")
        or msg:find("^Ignored spell list") or IsStats(plain) or plain:find("playing with")
        or plain:find("^%d+%. .+%(%d+%-%d+%-%d+%)") or plain:find("^Total %d+ specs") or plain:find("^%[PVP%]")
        or plain:find("^%-%-%- .+ %-%-%-$")
end

local function OnWhisper(msg, name)
    local b = PM.bots[name]
    if not b then return end
    local plain = PM.Plain(msg)
    local expected = GetTime() < b.expect

    if msg:find("^Strategies: ") then
        ParseStrategies(b, msg:sub(13))
        b.online, b.noReply = true, nil
    elseif msg == "=== Inventory ===" then
        b.items, b.collect = {}, "items"
    elseif msg == "=== Spells ===" then
        b.spells, b.collect = {}, "spells"
    elseif msg:find("^Ignored spell list") then
        b.skip = {}
        for id in msg:gmatch("|Hspell:(%d+)") do b.skip[tonumber(id)] = true end
    elseif IsStats(plain) then
        ParseStats(b, plain)
        b.collect, b.online = nil, true
    elseif b.collect == "items" and msg:find("^|c%x+|Hitem:") then
        local id = tonumber(msg:match("|Hitem:(%d+)"))
        table.insert(b.items, {
            id = id,
            link = msg:match("|c%x+|Hitem:.-|h|r"),
            count = tonumber(msg:match("|h|rx(%d+)")) or 1,
            bound = plain:find("soulbound") ~= nil,
        })
    elseif b.collect == "spells" and msg:find("|Hspell:%d+") then
        table.insert(b.spells, { id = tonumber(msg:match("|Hspell:(%d+)")) })
    elseif plain:find("playing with") then
        b.spec = plain:match("%] (.-) %(%d+/%d+/%d+%)")
        b.tabs = plain:match("%((%d+/%d+/%d+)%)")
        b.level = tonumber(plain:match("%((%d+) lvl%)")) or b.level
        b.gs = plain:match("(%d+) GS")
    elseif b.specs and plain:find("^%d+%. .+%(%d+%-%d+%-%d+%)") then
        local spec, tabs = plain:match("^%d+%. (.-) %((%d+%-%d+%-%d+)%)")
        if spec then table.insert(b.specs, { name = spec, tabs = tabs }) end
    elseif plain:find("^%[PVP%]") then
        local arena, honor = plain:match("Arena points:%s*(%d+)"), plain:match("Honor Points:%s*(%d+)")
        if arena and honor then
            b.pvp = { arena = tonumber(arena), honor = tonumber(honor), teams = {} }
        elseif b.pvp then
            local bracket, team, rating = plain:match("^%[PVP%] (%dv%d): <(.-)> %(rating (%d+)%)")
            if bracket then table.insert(b.pvp.teams, bracket .. " " .. team .. " (" .. rating .. ")") end
        end
    elseif plain:find("^Total %d+ specs") or plain:find("^%-%-%- .+ %-%-%-$") then
        -- end of the spec list, or an item category header inside the inventory list
    elseif plain:find("^Goodbye") then
        -- said on logout and also on leaving the group, so ask the server which it was
        b.co, b.nc, b.asked = nil, nil, nil
        AskList()
    elseif plain:find("^Hello") then
        b.online, b.asked = true, nil
    elseif (expected or PM.IsBot(b)) and not plain:find("ignored spells") then
        -- any other answer (formation, range, wait time, errors...) is shown in the status bar
        PM.Notify(name .. ": " .. plain)
    end
    PM.Dirty()
end
PM.OnWhisper = OnWhisper

-- Commands whose result comes back as "command: Name - result"
local BOT_COMMANDS = {
    add = true, remove = true, addaccount = true, levelup = true, refresh = true, random = true, quests = true,
}

-- One-line answers of the module to the rest of the ".playerbots" commands
local FAILURES = {
    "^ERROR", "^Error", "^Failure", "^Add class failed", "^Unknown gender", "^Your level is too low",
    "^You do not have permission", "^Neither account", "^Could not find", "^Character '.-' not found",
    "^you must be in group", "^addclass:", "^usage:", "^bot system is disabled",
    "^SelfBot is disabled", "^SelfBot is restricted",
}
local NOTICES = { "^SelfBot is now", "^Add class", "^initself ok", "^Config reloaded" }

local function OnSystem(msg)
    if msg:find("^Bot roster: ") then return ParseRoster(msg) end

    local lower = msg:lower()
    if lower:find("account level") or lower:find("access level") or lower:find("niveau de compte") then
        local level = tonumber(msg:match("(%d+)%D*$"))
        if level then PM.gm = level > 0; PM.Dirty() end
        return
    end

    -- "add: Name - ok", "init=epic: Name - ..." and similar result lines
    local verb, name, result = msg:match("^([%a=]+): (%S+) %- (.+)$")
    if verb and (BOT_COMMANDS[verb] or verb:find("^init=") or verb:find("^refresh=")) then
        local b = PM.bots[name]
        if b and (verb == "add" or verb == "addaccount") then
            if result:find("already logged in") then
                b.online = true
                if not b.src.group then PM.InviteAll({ name }) end
            elseif result == "ok" then
                b.online = true
            end
        elseif b and verb == "remove" and (result == "ok" or result == "player is offline") then
            b.online, b.co, b.nc = false, nil, nil
        end
        local kind
        if result:find("^ok") or result == "Initialization quests" then
            kind = "ok"
        elseif not result:find("already logged in") then
            kind = "err"
        end
        PM.Notify(name .. ": " .. verb .. " " .. result, kind)
        PM.Dirty()
        return
    end

    for _, pattern in ipairs(FAILURES) do
        if msg:find(pattern) then return PM.Notify(msg, "err") end
    end
    for _, pattern in ipairs(NOTICES) do
        if msg:find(pattern) then
            PM.Notify(msg)
            if msg:find("^Add class") then PM.After(3, PM.ScanRoster) end
            return
        end
    end
end
PM.OnSystem = OnSystem

-- Chat filters
ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", function(_, _, msg, author)
    local b = PM.bots[author]
    if PM.db and PM.db.hideChatter and b and GetTime() < b.expect and PM.IsDataReply(msg) then return true end
    return false
end)

ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", function(_, _, msg, target)
    local t = PM.echo[target .. "\001" .. msg]
    if PM.db and PM.db.hideChatter and t and GetTime() < t then return true end
    return false
end)

-- Automation
local released = {}

-- A hunter that feigns death reads as dead, and must not be released
local function IsFeigning(unit)
    if UnitIsFeignDeath and UnitIsFeignDeath(unit) then return true end
    return UnitBuff(unit, (GetSpellInfo(5384))) ~= nil
end

PM.On("UNIT_HEALTH", function(unit)
    if not PM.db or not PM.db.autoRelease then return end
    if not unit:find("^raid%d") and not unit:find("^party%d") then return end
    local name = UnitName(unit)
    local b = name and PM.bots[name]
    if not b then return end
    if UnitIsDead(unit) and not IsFeigning(unit) then
        if not released[name] then
            released[name] = true
            -- leave a few seconds for a combat resurrection
            PM.After(8, function()
                local now = PM.UnitOf(name)
                if now and UnitIsDead(now) and not IsFeigning(now) then
                    PM.Whisper(name, "release")
                    PM.After(4, function() PM.Whisper(name, "summon") end)
                end
            end)
        end
    elseif not UnitIsDeadOrGhost(unit) then
        released[name] = nil
    end
end)

local function PollStats()
    if PM.db.partyStats then
        for _, m in ipairs(PM.GroupMembers()) do
            local b = PM.bots[m.name]
            if PM.IsBot(b) then PM.Query(m.name, "stats", "stats") end
        end
    end
    PM.After(45, PollStats)
end

PM.On("CHAT_MSG_WHISPER", function(msg, author) OnWhisper(msg, author) end)
PM.On("CHAT_MSG_SYSTEM", OnSystem)
PM.On("PARTY_MEMBERS_CHANGED", ScanGroup)
PM.On("RAID_ROSTER_UPDATE", ScanGroup)
PM.On("GUILD_ROSTER_UPDATE", ScanGuild)
PM.On("FRIENDLIST_UPDATE", ScanFriends)
PM.On("PLAYER_ENTERING_WORLD", function()
    if PM.scanned then return end
    PM.scanned = true
    PM.After(5, function()
        PM.ScanRoster()
        PM.Say(".account")
    end)
    PM.After(10, PollStats)
end)
