-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
local PM = Puppetmaster
local UI = PM.UI

local CLASSES = { "WARRIOR", "PALADIN", "DEATHKNIGHT", "HUNTER", "SHAMAN", "DRUID", "ROGUE", "PRIEST", "MAGE", "WARLOCK" }
local source, classFilter, search = "all", nil, ""

local function Matches(b)
    if source == "group" and not b.src.group then return false end
    if source == "alts" and not b.src.alt then return false end
    if source == "guild" and not b.src.guild then return false end
    if source == "friends" and not b.src.friend then return false end
    if classFilter and b.class ~= classFilter then return false end
    if search ~= "" and not b.name:lower():find(search, 1, true) then return false end
    return b.src.group or b.src.alt or b.src.guild or b.src.friend
end

local function Listed()
    local out = {}
    for _, b in pairs(PM.bots) do
        if Matches(b) then out[#out + 1] = b end
    end
    table.sort(out, function(a, b)
        if (a.src.group or false) ~= (b.src.group or false) then return a.src.group == true end
        if (a.online or false) ~= (b.online or false) then return a.online == true end
        return a.name < b.name
    end)
    return out
end

local function Info(b)
    local s = b.stats
    if PM.db.partyStats and s and b.src.group then
        return string.format("bags %s  dur %s%%", s.bags or "?", s.dur or "?")
    end
    local t = {}
    if b.src.alt then t[#t + 1] = "my bot" end
    if b.src.guild then t[#t + 1] = "guild" end
    if b.src.friend then t[#t + 1] = "friend" end
    return table.concat(t, ", ")
end

local function Login(name) PM.Bot("add " .. name, 0.6) end
local function Logout(name)
    UI.Confirm("Disconnect " .. name .. " from the game?", function() PM.Bot("remove " .. name, 0.3) end)
end

local function FillTo(size)
    local have = 1 + #PM.GroupMembers()
    local picks = {}
    -- your own bots first: guild members and friends may be real people
    for _, wantBot in ipairs({ true, false }) do
        for _, b in ipairs(Listed()) do
            if have + #picks >= size then break end
            if not b.src.group and PM.IsBot(b) == wantBot then picks[#picks + 1] = b end
        end
    end
    if #picks == 0 then
        return PM.Notify(have >= size and "The group is already that big" or "No matching bots left to add", "err")
    end
    UI.Confirm("Bring " .. #picks .. " bot(s) from the current list into the group?", function()
        local invite = {}
        for _, b in ipairs(picks) do
            if b.online then invite[#invite + 1] = b.name else PM.Bot("add " .. b.name, 1) end
        end
        PM.InviteAll(invite)
        PM.Notify("Adding " .. #picks .. " bot(s)...", "ok")
    end)
end

PM.AddPage("roster", "Roster", "Interface\\Icons\\INV_Misc_Book_11", function(page)
    local sourceChips, classChips = {}, {}

    local flow = UI.Flow(page, 0, 0, 460, 2)
    for _, s in ipairs({ { "all", "All" }, { "group", "In group" }, { "alts", "My bots" }, { "guild", "Guild" }, { "friends", "Friends" } }) do
        sourceChips[s[1]] = flow:Add(UI.Toggle(page, s[2], 40, 23, function() source = s[1]; PM.Dirty() end):Fit())
    end
    local box = UI.Input(page, 110, 23, nil, "Search name")
    box:SetPoint("TOPRIGHT", 0, 0)
    box.onChange = function(t) search = t:lower(); PM.Dirty() end

    local cf = UI.Flow(page, 0, 27, 460, 3)
    local all = cf:Add(UI.Toggle(page, "All classes", 82, 26, function() classFilter = nil; PM.Dirty() end))
    for _, token in ipairs(CLASSES) do
        local b = UI.Toggle(page, "", 26, 26, function() classFilter = token; PM.Dirty() end)
        local ic = b:CreateTexture(nil, "OVERLAY")
        ic:SetSize(20, 20); ic:SetPoint("CENTER")
        UI.SetClassIcon(ic, token)
        UI.Hover(b, LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token] or token)
        classChips[token] = cf:Add(b)
    end

    local count = UI.Caption(page, "dim")

    local list = UI.List(page, 460, 12, 20, { { 24, 130 }, { 160, 26 }, { 192, 66 }, { 266, 0 } },
        function(row, b)
            UI.SetClassIcon(row.icon, b.class)
            row.cols[1]:SetText(UI.ClassColor(b.class, b.name))
            row.cols[2]:SetText(b.level or "")
            if b.src.group then
                row.cols[3]:SetText("|cffffd100in group|r")
            elseif b.online then
                row.cols[3]:SetText("|cff40ff40online|r")
            else
                row.cols[3]:SetText("|cff808080offline|r")
            end
            row.cols[4]:SetText("|cff9d9480" .. Info(b) .. "|r")
            UI.Display(row.bg, PM.selected == b.name)
        end,
        function(b, button)
            if button == "RightButton" then
                if not (b.online or b.src.group) then Login(b.name) end
            elseif PM.selected == b.name then
                PM.OpenPage("bot")
            else
                PM.Select(b.name)
            end
        end)

    local foot = CreateFrame("Frame", nil, page)
    foot:SetPoint("BOTTOMLEFT", 0, 0)
    foot:SetSize(460, 100)
    local function WithSelected(fn)
        return function()
            local b = PM.Selected()
            if b then fn(b) else PM.Notify("Select a bot in the list first", "err") end
        end
    end
    local act = UI.Flow(foot, 0, 0, 460, 2)
    for _, d in ipairs({
        { "Log in", WithSelected(function(b) Login(b.name) end) },
        { "Log out", WithSelected(function(b) Logout(b.name) end) },
        { "Invite", WithSelected(function(b) PM.InviteAll({ b.name }) end) },
        { "Uninvite", WithSelected(function(b) UninviteUnit(b.name) end) },
        { "Summon", WithSelected(function(b) PM.Whisper(b.name, "summon") end) },
    }) do
        act:Add(UI.Push(foot, d[1], 40, 22, nil, d[2]):Fit(18))
    end
    local open = UI.Push(foot, "Manage bot", 92, 22, "accent", WithSelected(function() PM.OpenPage("bot") end))
    open:SetPoint("TOPRIGHT", 0, 0)

    local head = UI.Divider(foot, "Build a group from this list")
    head:SetPoint("TOPLEFT", 2, -30)
    local build = {}
    for _, d in ipairs({
        { "Party of 5", function() FillTo(5) end },
        { "Raid of 10", function() FillTo(10) end },
        { "Raid of 25", function() FillTo(25) end },
        { "Raid of 40", function() FillTo(40) end },
        { "Log in group", function() PM.Bot("add *") end, "Log the bot AI in for everyone in your group." },
        { "Log out all", function()
            UI.Confirm("Log out every bot in your group?", function() PM.Bot("remove *") end)
        end, nil, "danger" },
    }) do
        local b = UI.Push(foot, d[1], 40, 22, d[4], d[2])
        if d[3] then UI.Hover(b, d[1], d[3]) end
        build[#build + 1] = b
    end

    local hint = UI.Caption(foot, "dim")
    hint:SetPoint("BOTTOMLEFT", 2, 2)
    hint:SetText("Click: select. Click again: manage. Right-click: log in an offline bot.")

    local function refresh()
        local w, h = PM.PAGE_W, PM.PAGE_H
        for k, b in pairs(sourceChips) do b:SetSelected(source == k) end
        all:SetSelected(not classFilter)
        for k, b in pairs(classChips) do b:SetSelected(classFilter == k) end
        box:SetWidth(math.max(90, math.min(180, w - 350)))

        -- class icons wrap on a narrow window
        local top = cf:Relayout(27, w) + 6
        count:ClearAllPoints()
        count:SetPoint("TOPLEFT", 2, -top)

        foot:SetWidth(w)
        local bw = math.floor((w - 5 * 2) / 6)
        for i, b in ipairs(build) do
            b:SetWidth(bw)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", (i - 1) * (bw + 2), -48)
        end

        local items = Listed()
        count:SetText(#items .. " character(s)")
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", 0, -(top + 14))
        list:Resize(w, math.floor((h - top - 14 - 108) / 20))
        list:Assign(items, "Nothing here yet. Press Refresh, or recruit bots on the Recruit page.")
    end
    return refresh, PM.ScanGroup
end)
