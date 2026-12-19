-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Puppetmaster: control panel for the AzerothCore module mod-playerbots (WotLK 3.3.5a).
Puppetmaster = Puppetmaster or {}
local PM = Puppetmaster

local DEFAULTS = {
    scale = 1, alpha = 1, mode = "full", page = "roster", hideChatter = true,
    autoRelease = false, rewardPicker = true, partyStats = false, minimap = true,
    minimapAngle = 200, target = "", width = 640, height = 700, onLeave = "stay",
}

-- Small helpers
function PM.Plain(s)
    return ((s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|h", ""))
end

function PM.Notify(msg, kind)
    if PM.OnNotify then PM.OnNotify(msg, kind) end
    if kind == "err" then DEFAULT_CHAT_FRAME:AddMessage("|cffff5555[Puppetmaster]|r " .. msg) end
end

function PM.Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[Puppetmaster]|r " .. msg) end

-- Events and timers
local frame = CreateFrame("Frame")
local handlers, timers = {}, {}

function PM.On(event, fn)
    if not handlers[event] then handlers[event] = {}; frame:RegisterEvent(event) end
    table.insert(handlers[event], fn)
end

frame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event]) do fn(...) end
end)

function PM.After(delay, fn) table.insert(timers, { t = delay, fn = fn }) end

-- Outgoing messages
-- The server mutes players who send many messages at once, so everything goes through a queue.
local queue, cooldown, pruneAt = {}, 0, 0
local INTERVAL = 0.2
PM.echo = {} -- whispers we sent, so the chat filter can hide them

local function Push(msg, channel, target, gap)
    table.insert(queue, { msg = msg, channel = channel, target = target, gap = gap })
end

function PM.QueueSize() return #queue end
function PM.ClearQueue() wipe(queue) end

function PM.Say(cmd, gap) Push(cmd, "SAY", nil, gap) end
function PM.Bot(args, gap) PM.Say(".playerbots bot " .. args, gap) end

function PM.Whisper(name, msg)
    if not name then return PM.Notify("Pick a bot first", "err") end
    if #msg > 250 then return PM.Notify("Command is too long to send", "err") end
    Push(msg, "WHISPER", name)
    return true
end

function PM.GroupChannel()
    if GetNumRaidMembers() > 0 then return "RAID" end
    if GetNumPartyMembers() > 0 then return "PARTY" end
end

function PM.Group(msg)
    local ch = PM.GroupChannel()
    if not ch then PM.Notify("You are not in a group", "err") return false end
    Push(msg, ch)
    return true
end

frame:SetScript("OnUpdate", function(_, elapsed)
    for i = #timers, 1, -1 do
        local t = timers[i]
        t.t = t.t - elapsed
        if t.t <= 0 then table.remove(timers, i); t.fn() end
    end
    cooldown = cooldown - elapsed
    if GetTime() >= pruneAt then
        pruneAt = GetTime() + 30
        for key, expires in pairs(PM.echo) do
            if expires < GetTime() then PM.echo[key] = nil end
        end
    end
    if cooldown <= 0 and queue[1] then
        local m = table.remove(queue, 1)
        if m.channel == "WHISPER" then PM.echo[m.target .. "\001" .. m.msg] = GetTime() + 8 end
        SendChatMessage(m.msg, m.channel, nil, m.target)
        cooldown = m.gap or INTERVAL
    end
    if PM.dirty then
        PM.dirty = false
        if PM.Redraw then PM.Redraw() end
    end
end)

-- coalesces many model changes into one redraw
function PM.Dirty() PM.dirty = true end

-- Orders
-- Targets use the module's chat filters. "selected" whispers only the selected bot.
PM.TARGETS = {
    { "", "Group" }, { "@tank", "Tanks" }, { "@heal", "Healers" }, { "@dps", "DPS" },
    { "@melee", "Melee" }, { "@ranged", "Ranged" }, { "selected", "Selected" },
}
PM.raidGroups = "" -- e.g. "1,2": limits group orders to those raid subgroups

function PM.Order(cmd, label)
    local target = PM.db.target
    local ok
    if target == "selected" then
        ok = PM.selected and PM.Whisper(PM.selected, cmd)
        if not PM.selected then PM.Notify("Pick a bot on the Roster page first", "err") end
    else
        if target ~= "" then
            cmd = target .. " " .. cmd
        elseif PM.raidGroups ~= "" then
            cmd = "@group" .. PM.raidGroups .. " " .. cmd
        end
        ok = PM.Group(cmd)
    end
    if ok then PM.Notify((label or cmd) .. " sent", "ok") end
    return ok
end

-- Invites bots one at a time. A party holds five, so it is turned into a raid before the sixth
-- invite; sending them all at once makes everyone past the fifth fail.
local inviteList, inviteBusy, convertedAt = {}, false, -10

local function InviteNext()
    local name = table.remove(inviteList, 1)
    if not name then inviteBusy = false return end
    if not PM.UnitOf(name) then
        if GetNumRaidMembers() == 0 and GetNumPartyMembers() >= 4 and IsPartyLeader()
            and GetTime() - convertedAt > 5 then
            convertedAt = GetTime()
            ConvertToRaid()
            table.insert(inviteList, 1, name)
            return PM.After(1, InviteNext)
        end
        InviteUnit(name)
    end
    PM.After(0.6, InviteNext)
end

function PM.InviteAll(names)
    for _, name in ipairs(names) do
        if not PM.UnitOf(name) then table.insert(inviteList, name) end
    end
    if not inviteBusy and #inviteList > 0 then
        inviteBusy = true
        InviteNext()
    end
end

-- Changes a strategy for whoever the orders go to, then re-reads the selected bot.
function PM.Tweak(state, change, label)
    if PM.Order(state .. " " .. change, label) then
        local b = PM.Selected()
        if b then PM.After(2.5, function() PM.QueryStrategies(b.name, true) end) end
        return true
    end
end

-- Init
PM.On("ADDON_LOADED", function(name)
    if name ~= "Puppetmaster" then return end
    PuppetmasterDB = PuppetmasterDB or {}
    PM.db = PuppetmasterDB
    for k, v in pairs(DEFAULTS) do
        if PM.db[k] == nil then PM.db[k] = v end
    end
    PM.db.layouts = PM.db.layouts or {}
    PM.db.memory = PM.db.memory or {}
    PM.db.parked = PM.db.parked or {} -- bots told to stay because they left the group
    PM.db.presets = PM.db.presets or {} -- saved strategy setups per class
    -- version 2.1 could log bots out when they left the group; that no longer exists
    if PM.db.onLeave == "logout" then PM.db.onLeave = "stay" end
    PM.db.graveyards, PM.db.graveyardMap = nil, nil
    if PM.Init then PM.Init() end
end)
