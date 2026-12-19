-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Raid layout builder: click a name, then click a slot.
local PM = Puppetmaster
local UI = PM.UI

local layout = {} -- layout[group][slot] = name
for g = 1, 8 do layout[g] = {} end
local held, slotIndex = nil, 1
local sorting = 0

local function Find(name)
    for g = 1, 8 do
        for s = 1, 5 do
            if layout[g][s] == name then return g, s end
        end
    end
end

local function Names()
    local out = {}
    for g = 1, 8 do
        for s = 1, 5 do
            if layout[g][s] then out[#out + 1] = { name = layout[g][s], group = g } end
        end
    end
    return out
end

local function Clear() for g = 1, 8 do wipe(layout[g]) end; held = nil end

local function Anchor(g, s, name)
    local og, os = Find(name)
    local previous = layout[g][s]
    if og then layout[og][os] = previous end
    layout[g][s] = name
end

local TANK = { prot = true, blood = true, bear = true }
local HEAL = { holy = true, disc = true, resto = true, ["holy heal"] = true }
local function Role(name)
    local b = PM.bots[name]
    if b and b.co then
        for k in pairs(TANK) do if b.co[k] then return 1 end end
        for k in pairs(HEAL) do if b.co[k] then return 2 end end
    end
    return 3
end

-- tanks first in group 1, then healers and damage dealers spread across the groups by class
local function AutoFill()
    local names = { UnitName("player") }
    for _, m in ipairs(PM.GroupMembers()) do names[#names + 1] = m.name end
    if #names == 1 then return PM.Notify("Invite your bots first, or place them by hand", "err") end
    table.sort(names, function(a, b)
        local ra, rb = Role(a), Role(b)
        if ra ~= rb then return ra < rb end
        local ca = (PM.bots[a] and PM.bots[a].class) or ""
        local cb = (PM.bots[b] and PM.bots[b].class) or ""
        if ca ~= cb then return ca < cb end
        return a < b
    end)
    Clear()
    local groups = math.min(8, math.ceil(#names / 5))
    local g = 1
    for _, name in ipairs(names) do
        if Role(name) == 1 then g = 1 end
        local tries = 0
        while #layout[g] >= 5 and tries < groups do g = g % groups + 1; tries = tries + 1 end
        table.insert(layout[g], name)
        g = g % groups + 1
    end
    PM.Dirty()
end

local function FromRaid()
    Clear()
    if GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do
            local name, _, group = GetRaidRosterInfo(i)
            if name then table.insert(layout[group], name) end
        end
    else
        table.insert(layout[1], UnitName("player"))
        for _, m in ipairs(PM.GroupMembers()) do table.insert(layout[1], m.name) end
    end
    PM.Dirty()
end

-- one subgroup move per tick until the raid matches the layout
local function SortStep(run)
    if run ~= sorting then return end
    sorting = sorting - 1
    if sorting <= 0 then return PM.Notify("Sorting stopped: some bots never joined", "err") end
    local wanted = Names()
    local run2 = sorting
    local function Again() PM.After(1, function() SortStep(run2) end) end

    if GetNumRaidMembers() == 0 then
        if GetNumPartyMembers() > 0 and #wanted > 5 and IsPartyLeader() then ConvertToRaid() end
        if #wanted > 5 then return Again() end
        sorting = 0
        return
    end
    if not (IsRaidLeader() or IsRaidOfficer()) then
        sorting = 0
        return PM.Notify("You need raid lead or assist to move players", "err")
    end

    local members, sizes = {}, {}
    for g = 1, 8 do sizes[g] = 0 end
    for i = 1, GetNumRaidMembers() do
        local name, _, group = GetRaidRosterInfo(i)
        if name then members[name] = { index = i, group = group }; sizes[group] = sizes[group] + 1 end
    end
    local target = {}
    for _, w in ipairs(wanted) do target[w.name] = w.group end

    local missing = false
    for _, w in ipairs(wanted) do
        local m = members[w.name]
        if not m then
            missing = true
        elseif m.group ~= w.group then
            if sizes[w.group] < 5 then
                SetRaidSubgroup(m.index, w.group)
            else
                for name, other in pairs(members) do
                    if other.group == w.group and target[name] ~= w.group then
                        SwapRaidSubgroup(m.index, other.index)
                        break
                    end
                end
            end
            return Again()
        end
    end
    if missing then return Again() end
    sorting = 0
    PM.Notify("Raid groups are sorted", "ok")
end

local function InviteAndSort()
    local wanted = Names()
    if #wanted == 0 then return PM.Notify("The layout is empty", "err") end
    local joined, invite = 0, {}
    for _, w in ipairs(wanted) do
        if w.name ~= UnitName("player") and not PM.UnitOf(w.name) then
            local b = PM.bots[w.name]
            if b and b.online then invite[#invite + 1] = w.name else PM.Bot("add " .. w.name, 1) end
            joined = joined + 1
        end
    end
    PM.InviteAll(invite)
    sorting = 30 + joined * 2
    PM.Notify("Building the raid...")
    local run = sorting
    PM.After(joined > 0 and 3 or 0, function() SortStep(run) end)
end

PM.AddPage("raid", "Raid", "Interface\\Icons\\Achievement_Dungeon_GloryoftheRaider", function(page)
    local pool = UI.List(page, 128, 17, 18, { { 20, 0 } },
        function(row, name)
            local b = PM.bots[name]
            UI.SetClassIcon(row.icon, b and b.class or (name == UnitName("player") and select(2, UnitClass("player"))))
            row.cols[1]:SetText(Find(name) and ("|cff6f7280" .. name .. "|r")
                or UI.ClassColor(b and b.class, name))
            UI.Display(row.bg, held == name)
        end,
        function(name) held = held ~= name and name or nil; PM.Dirty() end)
    pool:SetPoint("TOPLEFT", 0, 0)

    local slots, titles = {}, {}
    for g = 1, 8 do
        titles[g] = UI.Caption(page, "goldsmall")
        titles[g]:SetText("Group " .. g)
        for s = 1, 5 do
            local b = UI.Toggle(page, "", 70, 22, function(_, button)
                if button == "RightButton" then
                    layout[g][s] = nil
                elseif held then
                    Anchor(g, s, held); held = nil
                else
                    held = layout[g][s]
                end
                PM.Dirty()
            end)
            slots[#slots + 1] = { b = b, g = g, s = s }
        end
    end

    local side = CreateFrame("Frame", nil, page)
    side:SetSize(320, 130)
    local help = UI.Caption(side, "dim")
    help:SetPoint("TOPLEFT", 2, 0)
    help:SetText("Click a name, then a slot. Right-click empties it.")

    local flow = UI.Flow(side, 0, 18, 320, 2)
    for _, d in ipairs({
        { "From group", FromRaid },
        { "Balance", AutoFill },
        { "Clear", function() Clear(); PM.Dirty() end },
    }) do
        flow:Add(UI.Push(side, d[1], 40, 22, nil, d[2]):Fit(18))
    end
    flow:Add(UI.Push(side, "Invite and sort", 40, 22, "accent", InviteAndSort):Fit(18))

    local lh = UI.Divider(side, "Saved layouts")
    lh:SetPoint("TOPLEFT", 2, -54)
    local chips = {}
    for i = 1, 10 do
        chips[i] = UI.Toggle(side, tostring(i), 26, 22, function() slotIndex = i; PM.Dirty() end)
        chips[i]:SetPoint("TOPLEFT", (i - 1) * 27, -74)
    end
    local save = UI.Push(side, "Save", 64, 22, nil, function()
        local copy = {}
        for g = 1, 8 do
            copy[g] = {}
            for s = 1, 5 do copy[g][s] = layout[g][s] end
        end
        PM.db.layouts[slotIndex] = copy
        PM.Notify("Layout " .. slotIndex .. " saved", "ok")
        PM.Dirty()
    end)
    save:SetPoint("TOPLEFT", 0, -102)
    local load = UI.Push(side, "Load", 64, 22, nil, function()
        local saved = PM.db.layouts[slotIndex]
        if not saved then return end
        Clear()
        for g = 1, 8 do
            for s = 1, 5 do layout[g][s] = saved[g][s] end
        end
        PM.Dirty()
    end)
    load:SetPoint("LEFT", save, "RIGHT", 4, 0)

    return function()
        local names, seen = { UnitName("player") }, { [UnitName("player")] = true }
        for name, b in pairs(PM.bots) do
            if not seen[name] and (b.src.group or b.src.alt or b.src.guild or b.src.friend) then
                names[#names + 1] = name
            end
        end
        local w, h = PM.PAGE_W, PM.PAGE_H
        pool:Resize(128, math.floor((h - 8) / 18))
        local colW = math.floor((w - 134) / 4)
        local slotH = math.max(21, math.min(30, math.floor((h - 180) / 10)))
        for g = 1, 8 do
            local x = 134 + ((g - 1) % 4) * colW
            local y = math.floor((g - 1) / 4) * (20 + 5 * slotH)
            titles[g]:ClearAllPoints()
            titles[g]:SetPoint("TOPLEFT", x + 3, -(y + 2))
            for s = 1, 5 do
                local sl = slots[(g - 1) * 5 + s]
                sl.b:SetSize(colW - 2, slotH - 1)
                sl.b:ClearAllPoints()
                sl.b:SetPoint("TOPLEFT", x, -(y + 16 + (s - 1) * slotH))
            end
        end
        side:ClearAllPoints()
        side:SetPoint("TOPLEFT", 134, -(40 + 10 * slotH + 10))
        side:SetWidth(w - 134)
        flow:Relayout(18, w - 134)
        table.sort(names, function(a, b)
            local ba, bb = PM.bots[a], PM.bots[b]
            local oa = (ba and (ba.src.group or ba.online)) and 1 or 0
            local ob = (bb and (bb.src.group or bb.online)) and 1 or 0
            if oa ~= ob then return oa > ob end
            return a < b
        end)
        pool:Assign(names)
        for _, sl in ipairs(slots) do
            local name = layout[sl.g][sl.s]
            local b = name and PM.bots[name]
            sl.b:SetCaption(name and UI.ClassColor(b and b.class, name) or "|cff808080empty|r")
            sl.b:SetSelected(name ~= nil and held == name)
        end
        for i, chip in ipairs(chips) do
            chip.tint = PM.db.layouts[i] and UI.C.gold or UI.C.dim
            chip:SetSelected(slotIndex == i)
        end
        load:SetUsable(PM.db.layouts[slotIndex] ~= nil)
    end
end)
