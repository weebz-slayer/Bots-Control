-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
local PM = Puppetmaster
local UI = PM.UI

local tab = "strat"

local function Say(cmd, label)
    local b = PM.Selected()
    if b and PM.Whisper(b.name, cmd) then PM.Notify((label or cmd) .. " sent to " .. b.name, "ok") end
end

local function Pane(page)
    local p = CreateFrame("Frame", nil, page)
    p:SetPoint("TOPLEFT", 0, -88)
    p:Hide()
    return p
end

-- Strategies
local function StrategyPane(p)
    local reload = UI.Push(p, "Reload from bot", 112, 21, nil, function()
        if PM.selected then PM.QueryStrategies(PM.selected, true) end
    end)
    reload:SetPoint("TOPLEFT", 8, 0)
    local reset = UI.Push(p, "Reset bot AI", 94, 21, "danger", function()
        local b = PM.Selected()
        if not b then return end
        UI.Confirm("Reset all of " .. b.name .. "'s AI settings to default?", function()
            PM.Whisper(b.name, "reset botAI")
            b.co, b.nc = nil, nil
            PM.After(2.5, function() PM.QueryStrategies(b.name, true) end)
        end)
    end)
    reset:SetPoint("LEFT", reload, "RIGHT", 4, 0)
    local state = UI.Caption(p, "dim")
    state:SetPoint("LEFT", reset, "RIGHT", 10, 0)

    local scroll = UI.ScrollArea(p, 400, 300)
    scroll:SetPoint("TOPLEFT", 2, -26)

    -- setups: copy to the rest of the class, or remember per class
    local function Ready()
        local b = PM.Selected()
        if b and b.class and b.co and b.nc then return b end
        PM.Notify("Wait until the bot has answered", "err")
    end
    local copy = UI.Push(p, "Copy to same class", 140, 21, nil, function()
        local b = Ready()
        if not b then return end
        local others = {}
        for _, m in ipairs(PM.GroupMembers()) do
            local o = PM.bots[m.name]
            if o and o ~= b and o.class == b.class and PM.IsBot(o) then others[#others + 1] = o.name end
        end
        if #others == 0 then return PM.Notify("No other bot of this class in your group", "err") end
        local setup = PM.GetSetup(b)
        UI.Confirm("Copy " .. b.name .. "'s strategies to " .. table.concat(others, ", ") .. "?", function()
            for _, name in ipairs(others) do PM.ApplySetup(name, b.class, setup) end
            PM.Notify("Strategies copied", "ok")
        end)
    end)
    copy:SetPoint("BOTTOMLEFT", 8, 2)
    UI.Hover(copy, "Copy to same class", "Give every other bot of this class in your group the same ticks.")
    local save = UI.Push(p, "Save setup", 100, 21, nil, function()
        local b = Ready()
        if not b then return end
        PM.db.presets[b.class] = PM.GetSetup(b)
        PM.Notify("Setup saved for this class", "ok")
        PM.Dirty()
    end)
    save:SetPoint("LEFT", copy, "RIGHT", 4, 0)
    UI.Hover(save, "Save setup", "Remember these ticks for this class.")
    local load = UI.Push(p, "Load setup", 100, 21, nil, function()
        local b = Ready()
        if not b then return end
        local setup = PM.db.presets[b.class]
        if setup then PM.ApplySetup(b.name, b.class, setup) end
    end)
    load:SetPoint("LEFT", save, "RIGHT", 4, 0)
    UI.Hover(load, "Load setup", "Apply the setup saved for this class to this bot.")

    local views = {} -- one set of boxes per class
    local function Build(class)
        local v = CreateFrame("Frame", nil, scroll.child)
        v:SetAllPoints()
        v.boxes = {}
        v.grid = UI.Grid(v, 82)
        for _, g in ipairs(PM.StrategyGroups(class)) do
            local list = {}
            for _, it in ipairs(g.items) do
                local function toggle(box)
                    local b = PM.Selected()
                    if not b then return end
                    if not (b.co or b.nc) then
                        PM.Notify("Waiting for " .. b.name .. " to answer", "err")
                        PM.Dirty()
                        return
                    end
                    PM.ToggleStrategy(b, g, it.name)
                end
                local box
                if g.one then box = UI.Radio(v, it.label, toggle)
                else box = UI.Checkbox(v, it.label, function() toggle() end) end
                UI.Hover(box, it.label, it.tip or ("Strategy: " .. it.name))
                list[#list + 1] = box
                v.boxes[#v.boxes + 1] = { box = box, group = g, name = it.name }
            end
            v.grid:Group(g.label, list, { rowH = 19, gap = 4 })
        end
        return v
    end

    local shownClass, shownWidth
    return function(b, w, h)
        scroll:Resize(w - 4, h - 52)
        load:SetUsable(b.class ~= nil and PM.db.presets[b.class] ~= nil)
        local class = b.class
        if not class then
            state:SetText("Class unknown. Press Refresh.")
            return
        end
        if not views[class] then views[class] = Build(class) end
        local view = views[class]
        for k, v in pairs(views) do UI.Display(v, k == class) end
        if shownClass ~= class or shownWidth ~= w then
            if shownClass ~= class then scroll:ScrollTop() end
            shownClass, shownWidth = class, w
            view.height = view.grid:Arrange(scroll.inner - 2)
        end
        scroll:SetContentHeight(view.height)
        for _, c in ipairs(view.boxes) do c.box:Assign(PM.HasStrategy(b, c.group, c.name)) end
        if b.co or b.nc then
            state:SetText("Ticked = active on the bot")
        elseif b.noReply then
            state:SetText("|cffff4040No answer. Is it logged in and yours?|r")
        elseif not b.asked then
            state:SetText("Not asked yet. Press Reload.")
        else
            state:SetText("Asking the bot...")
        end
    end
end

-- Commands
local function CommandPane(p)
    local scroll = UI.ScrollArea(p, 400, 300)
    scroll:SetPoint("TOPLEFT", 2, 0)
    local v = scroll.child
    local grid = UI.Grid(v, 88)
    local function Buttons(defs)
        local out = {}
        for _, d in ipairs(defs) do
            local b = UI.Push(v, d[1], 40, 21, d[4], function()
                if d[5] then UI.Confirm(d[5], function() Say(d[2], d[1]) end) else Say(d[2], d[1]) end
            end):Fit()
            if d[3] then UI.Hover(b, d[1], d[3]) end
            out[#out + 1] = b
        end
        return out
    end
    local function Group(label, defs, cols)
        return grid:Group(label, Buttons(defs), { rowH = 23, stretch = true, cols = cols or 4 })
    end
    Group("Gear", {
        { "Maintenance", "maintenance", "Restock, repair, learn spells and more (server settings apply)." },
        { "Upgrades", "equip upgrade", "Equip better items from the bags." },
        { "Repair", "repair", "Needs a repair vendor nearby." },
        { "Train", "trainer learn", "Target a class trainer first." },
        { "Autogear", "autogear", "Gear up to the server's limit." },
        { "Gear: green", "autogear green" },
        { "Gear: blue", "autogear blue" },
        { "Gear: epic", "autogear epic" },
        { "Gear: BiS", "autogear bis", "Best-in-slot gear, if the server allows it." },
        { "Match ilvl", "autogear match", "Gear to match your own item level." },
        { "Regear from scratch", "autogear reset", "Strip every item first, then gear up again.", "danger",
            "Strip all of the bot's gear and regear it from scratch?" },
    })
    local sets = {}
    for _, verb in ipairs({ { "Save", "update", "Remember what the bot wears now as the %s set." },
        { "Wear", "equip", "Put the %s set back on." } }) do
        for _, set in ipairs({ "tank", "heal", "dps" }) do
            sets[#sets + 1] = { verb[1] .. " " .. set, "outfit " .. set .. " " .. verb[2], verb[3]:format(set) }
        end
    end
    Group("Gear sets", sets, 3)
    Group("Movement", {
        { "Follow", "follow" }, { "Stay", "stay" }, { "Summon", "summon" }, { "Release", "release" },
        { "Revive", "revive" }, { "Rebuff", "rebuff" }, { "Leave group", "leave", nil, "danger" },
    })
    Group("Group", {
        { "Give me lead", "give leader" }, { "Get on", "enter vehicle", "Board the vehicle you are using." },
        { "Get off", "leave vehicle", "Leave the vehicle." }, { "Loot area", "add all loot", "Loot every corpse nearby." },
    })
    local function SetRange(yards)
        local b = PM.Selected()
        if not b then return end
        PM.Whisper(b.name, "range spell " .. yards)
        PM.Whisper(b.name, "range heal " .. yards)
        PM.Notify("Cast and heal range set to " .. yards .. " yd for " .. b.name, "ok")
    end
    local ranges = {}
    for _, yards in ipairs({ 15, 20, 25, 30 }) do
        local b = UI.Push(v, yards .. " yd", 40, 21, nil, function() SetRange(yards) end):Fit()
        UI.Hover(b, "Cast range", "Stay about this far from the target when casting or healing.")
        ranges[#ranges + 1] = b
    end
    grid:Group("Cast range", ranges, { rowH = 23, stretch = true, cols = 4 })
    Group("Errands", {
        { "Talk", "talk", "Talk to your target." }, { "Set hearth", "home", "Target an innkeeper first." },
        { "Flight path", "taxi" }, { "Accept quests", "accept *" },
    })
    Group("Look", {
        { "Helm", "flag helm toggle", "Show or hide the helm." }, { "Cloak", "flag cloak toggle", "Show or hide the cloak." },
        { "PvP flag", "flag pvp toggle" },
    })
    Group("Report", {
        { "Who", "who" }, { "Stats", "stats" }, { "Quests", "quests" }, { "Attackers", "attackers" },
        { "Formation", "formation ?" }, { "Ranges", "range ?" }, { "Gear sets", "outfit ?" },
        { "Reputation", "reputation" }, { "Emblems", "emblems" }, { "Glyphs", "glyphs" },
    })
    local pet = Group("Pet", {
        { "Passive", "pet passive" }, { "Defensive", "pet defensive" }, { "Aggressive", "pet aggressive" },
        { "Attack", "pet attack" }, { "Follow", "pet follow" }, { "Stay", "pet stay" },
    })
    local hunter = Group("Hunter pet", {
        { "Call pet", "cast 883" }, { "Revive pet", "cast 982" }, { "Mend pet", "cast 48990" },
        { "Feed pet", "cast 6991" }, { "Dismiss", "cast 2641" },
    })

    local box = UI.Input(p, 300, 22, function(t)
        if t ~= "" then Say(t) end
    end, "Any bot command, e.g. autogear 200")
    box:SetPoint("BOTTOMLEFT", 8, 4)
    local send = UI.Push(p, "Send", 62, 22, "accent", function()
        if box:GetText() ~= "" then Say(box:GetText()) end
    end)
    send:SetPoint("LEFT", box, "RIGHT", 4, 0)

    return function(b, w, h)
        scroll:Resize(w - 4, h - 34)
        box:SetWidth(w - 84)
        pet.hidden = not (b.class == "HUNTER" or b.class == "WARLOCK" or b.class == "DEATHKNIGHT" or b.class == "MAGE")
        hunter.hidden = b.class ~= "HUNTER"
        for _, g in ipairs({ pet, hunter }) do
            for _, btn in ipairs(g.widgets) do UI.Display(btn, not g.hidden) end
        end
        scroll:SetContentHeight(grid:Arrange(scroll.inner - 2))
    end
end

-- Bags
local BAG_MODES = {
    { "u", "Use" }, { "e", "Equip" }, { "s", "Sell" }, { "t", "Trade" }, { "bank", "Bank" }, { "gb", "Guild bank" },
    { "sendmail", "Mail me" }, { "destroy", "Destroy" },
}
local HEARTHSTONE = 6948

local function BagPane(p)
    local mode = "u"
    local chips = {}
    local flow = UI.Flow(p, 8, 0, 440)
    for _, m in ipairs(BAG_MODES) do
        local b = UI.Toggle(p, m[2], 40, 21, function() mode = m[1]; PM.Dirty() end):Fit()
        if m[1] == "s" then UI.Hover(b, "Sell", "The bot needs a vendor nearby.") end
        if m[1] == "bank" then UI.Hover(b, "Bank", "The bot needs a banker nearby.") end
        if m[1] == "gb" then UI.Hover(b, "Guild bank", "The bot needs a guild bank nearby.") end
        if m[1] == "sendmail" then UI.Hover(b, "Mail me", "The bot posts the item to you. It needs a mailbox nearby.") end
        chips[m[1]] = flow:Add(b)
    end
    flow:Break()
    local function Reload(delay)
        local name = PM.selected
        if name then PM.After(delay or 0, function() PM.QueryBags(name) end) end
    end
    for _, d in ipairs({
        { "Refresh", function() Reload() end },
        { "Sell grey", function() Say("s gray", "Sell grey"); Reload(2) end },
        { "Sell vendor trash", function() Say("s vendor", "Sell vendor trash"); Reload(2) end },
        { "Open containers", function() Say("open items", "Open containers"); Reload(2) end },
    }) do
        flow:Add(UI.Push(p, d[1], 40, 21, nil, d[2]):Fit())
    end

    local scroll = UI.ScrollArea(p, 400, 200)
    scroll:SetPoint("TOPLEFT", 8, -52)
    local info = UI.Caption(p, "dim")
    info:SetPoint("BOTTOMLEFT", 10, 6)
    local buttons = {}
    local columns = 12

    local function Act(item)
        local b = PM.Selected()
        if not b or not item.link then return end
        if mode == "destroy" then
            local _, _, quality = GetItemInfo(item.id)
            if item.id == HEARTHSTONE or (quality or 0) >= 4 then
                return PM.Notify("Epic items and hearthstones are protected", "err")
            end
            UI.Confirm("Destroy " .. item.link .. " on " .. b.name .. "?", function()
                PM.Whisper(b.name, "destroy " .. item.link); Reload(1)
            end)
            return
        end
        if mode == "t" then
            local unit = PM.UnitOf(b.name)
            if not unit then return PM.Notify("The bot must be in your group to trade", "err") end
            local open = TradeFrame and TradeFrame:IsShown()
            if not open then InitiateTrade(unit) end
            PM.After(open and 0 or 1, function() PM.Whisper(b.name, "t " .. item.link) end)
            return
        end
        Say(mode .. " " .. item.link, PM.Plain(item.link))
        Reload(2)
    end

    local function Button(i)
        local btn = CreateFrame("Button", nil, scroll.child)
        btn:SetSize(34, 34)
        UI.Style(btn, "field")
        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetPoint("TOPLEFT", 2, -2); btn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.count = UI.Caption(btn, "small")
        btn.count:SetPoint("BOTTOMRIGHT", -2, 3)
        btn:SetScript("OnClick", function(self)
            if IsModifiedClick() then HandleModifiedItemClick(self.item.link) else Act(self.item) end
        end)
        UI.Hover(btn, function() return btn.item and btn.item.link end)
        buttons[i] = btn
        return btn
    end

    return function(b, w, h)
        for k, c in pairs(chips) do c:SetSelected(mode == k) end
        local top = flow:Relayout(0, w - 16) + 6 -- the toolbar wraps on a narrow window
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 8, -top)
        scroll:Resize(w - 16, h - top - 24)
        columns = math.max(1, math.floor(scroll.inner / 38))
        local items = b.items or {}
        for i, item in ipairs(items) do
            local btn = buttons[i] or Button(i)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", ((i - 1) % columns) * 38, -math.floor((i - 1) / columns) * 38)
            btn.item = item
            btn.icon:SetTexture(GetItemIcon(item.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            btn.count:SetText(item.count > 1 and item.count or "")
            local _, _, quality = GetItemInfo(item.id)
            if quality and quality > 1 then
                local r, g, bl = GetItemQualityColor(quality)
                btn:SetBackdropBorderColor(r, g, bl, 1)
            else
                btn:SetBackdropBorderColor(0.45, 0.42, 0.36, 1)
            end
            btn:Show()
        end
        for i = #items + 1, #buttons do buttons[i]:Hide() end
        scroll:SetContentHeight(math.ceil(#items / columns) * 38)
        local s = b.stats
        if not b.items then
            info:SetText("Press Refresh to list the bags.")
        else
            info:SetText(string.format("%d stack(s)    free %s    %s    Click an item to %s it",
                #items, s and s.bags or "?", s and s.money or "", ({ u = "use", e = "equip", s = "sell",
                    t = "trade", bank = "bank", gb = "deposit", sendmail = "mail", destroy = "destroy" })[mode]))
        end
    end
end

-- Spells
local function SpellPane(p)
    local reload = UI.Push(p, "Refresh", 74, 21, nil, function()
        if PM.selected then PM.QuerySpells(PM.selected) end
    end)
    reload:SetPoint("TOPLEFT", 8, 0)
    local reset = UI.Push(p, "Allow all", 74, 21, nil, function()
        local b = PM.Selected()
        if b then b.skip = {}; PM.Query(b.name, "ss", "ss reset"); PM.Dirty() end
    end)
    reset:SetPoint("LEFT", reload, "RIGHT", 4, 0)
    local hint = UI.Caption(p, "dim")
    hint:SetPoint("LEFT", reset, "RIGHT", 10, 0)
    hint:SetText("Click: allow or forbid. Right-click: cast macro.")

    local function Macro(spell)
        local name = GetSpellInfo(spell.id)
        local b = PM.Selected()
        if not name or not b then return end
        if InCombatLockdown() then return PM.Notify("Not while in combat", "err") end
        local macro = (b.name:sub(1, 4) .. " " .. name):sub(1, 16)
        local body = "/w " .. b.name .. " cast " .. spell.id
        local index = GetMacroIndexByName(macro)
        if index == 0 then
            local _, perChar = GetNumMacros()
            if perChar >= 18 then return PM.Notify("Your character macro list is full", "err") end
            CreateMacro(macro, 1, body, 1, 1)
        else
            local _, _, existing = GetMacroInfo(index)
            if existing ~= body then EditMacro(index, nil, nil, body) end
        end
        PickupMacro(macro)
    end

    local list = UI.List(p, 400, 10, 20, { { 26, 200 }, { 232, 80 }, { 318, 0 } },
        function(row, s)
            local name, rank, icon = GetSpellInfo(s.id)
            row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.cols[1]:SetText(name or ("Spell " .. s.id))
            row.cols[2]:SetText("|cff9d9480" .. (rank or "") .. "|r")
            local b = PM.Selected()
            row.cols[3]:SetText(b and b.skip and b.skip[s.id] and "|cffff4040forbidden|r" or "|cff40ff40allowed|r")
        end,
        function(s, button)
            if button == "RightButton" then return Macro(s) end
            local b = PM.Selected()
            if b then PM.SetSkipped(b.name, s.id, not (b.skip and b.skip[s.id])) end
        end)
    list:SetPoint("TOPLEFT", 8, -26)

    return function(b, w, h)
        list:Resize(w - 16, math.floor((h - 36) / 20))
        list:Assign(b.spells or {}, "Press Refresh to list the spells.")
    end
end

-- Talents
-- Built from the client's inspect data, so it follows whatever talent files the server uses.
local function TalentPane(p)
    local data -- { name, unit, free, tabs = { { name, list = { {tier,col,rank,max,icon,name,req} } } } }
    local pending
    local cells, heads = {}, {}

    local function Points(t, maxTier)
        local n = 0
        for _, x in ipairs(t.list) do
            if not maxTier or x.tier < maxTier then n = n + x.rank end
        end
        return n
    end

    local function Valid()
        for _, t in ipairs(data.tabs) do
            for _, x in ipairs(t.list) do
                if x.rank > 0 then
                    if Points(t, x.tier) < (x.tier - 1) * 5 then return false end
                    if x.req and x.req.rank < x.req.max then return false end
                end
            end
        end
        return true
    end

    local function Spent()
        local n = 0
        for _, t in ipairs(data.tabs) do n = n + Points(t) end
        return n
    end

    local function Change(x, delta)
        if delta > 0 and (x.rank >= x.max or Spent() >= data.total) then return end
        if delta < 0 and x.rank <= 0 then return end
        x.rank = x.rank + delta
        if not Valid() then x.rank = x.rank - delta end
        data.changed = true
        PM.Dirty()
    end

    local function Read(name)
        local group = GetActiveTalentGroup(true) or 1
        data = { name = name, tabs = {}, total = GetUnspentTalentPoints(true, false, group) or 0 }
        for tab_ = 1, GetNumTalentTabs(true) do
            local tabName = GetTalentTabInfo(tab_, true, false, group)
            local t = { name = tabName, list = {} }
            local at = {}
            for i = 1, GetNumTalents(tab_, true) do
                local tName, icon, tier, col, rank, max = GetTalentInfo(tab_, i, true, false, group)
                local x = { index = i, name = tName, icon = icon, tier = tier, col = col, rank = rank, max = max }
                t.list[#t.list + 1] = x
                at[tier * 10 + col] = x
                data.total = data.total + rank
            end
            for _, x in ipairs(t.list) do
                local tier, col = GetTalentPrereqs(tab_, x.index, true, false, group)
                if tier then x.req = at[tier * 10 + col] end
            end
            data.tabs[tab_] = t
        end
    end

    PM.On("INSPECT_TALENT_READY", function()
        if not pending then return end
        local request = pending
        pending = nil
        -- an old request would pick up whoever was inspected last
        if GetTime() - request.t > 10 then return end
        Read(request.name)
        PM.Dirty()
    end)

    local function StartInspect()
        local b = PM.Selected()
        if not b then return end
        local unit = PM.UnitOf(b.name)
        if not unit or not CanInspect(unit) or not CheckInteractDistance(unit, 1) then
            return PM.Notify("Stand next to the bot (it must be grouped) to read its talents", "err")
        end
        pending, data = { name = b.name, t = GetTime() }, nil
        NotifyInspect(unit)
        PM.Notify("Reading " .. b.name .. "'s talents...")
    end

    -- the module expects ranks ordered by row then column, one string per tree
    local function Code()
        local parts = {}
        for i, t in ipairs(data.tabs) do
            local sorted = {}
            for _, x in ipairs(t.list) do sorted[#sorted + 1] = x end
            table.sort(sorted, function(a, c)
                if a.tier ~= c.tier then return a.tier < c.tier end
                return a.col < c.col
            end)
            local s = ""
            for _, x in ipairs(sorted) do s = s .. x.rank end
            parts[i] = (s:gsub("0+$", ""))
        end
        return table.concat(parts, "-")
    end

    local flow = UI.Flow(p, 8, 0, 460)
    flow:Add(UI.Push(p, "Read talents", 40, 21, "accent", StartInspect):Fit(18))
    local apply = flow:Add(UI.Push(p, "Apply changes", 40, 21, nil, function()
        if data and data.name == PM.selected then
            Say("talents apply " .. Code(), "Talents")
            data.changed = false
            PM.Dirty()
        end
    end):Fit(18))
    flow:Add(UI.Push(p, "Premade builds", 40, 21, nil, function()
        if PM.selected then PM.QuerySpecs(PM.selected) end
    end):Fit(18))
    flow:Add(UI.Push(p, "Auto pick", 40, 21, nil, function() Say("talents autopick", "Auto pick") end):Fit(18))
    flow:Add(UI.Push(p, "Spec 1", 40, 21, nil, function() data = nil; Say("talents switch 1", "Spec 1") end):Fit(18))
    flow:Add(UI.Push(p, "Spec 2", 40, 21, nil, function() data = nil; Say("talents switch 2", "Spec 2") end):Fit(18))

    local specRow = CreateFrame("Frame", nil, p)
    specRow:SetSize(10, 10)
    specRow:SetPoint("TOPLEFT", 0, -24)
    local specChips = {}
    local points = UI.Caption(p, "goldsmall")
    points:SetPoint("BOTTOMLEFT", 10, 4)

    local treeScroll = UI.ScrollArea(p, 400, 270)
    local tree = CreateFrame("Frame", nil, treeScroll.child)
    tree:SetSize(400, 270)
    tree:SetPoint("TOPLEFT", 0, 0)

    local function Cell(n)
        local c = CreateFrame("Button", nil, tree)
        c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        UI.Style(c, "field")
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetPoint("TOPLEFT", 2, -2); c.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.rank = UI.Caption(c, "small")
        c.rank:SetPoint("BOTTOMRIGHT", 4, -2)
        c:SetScript("OnClick", function(self, btn) Change(self.talent, btn == "RightButton" and -1 or 1) end)
        UI.Hover(c, function()
            local x = c.talent
            return x.name, "Rank " .. x.rank .. "/" .. x.max .. (x.req and ("\nRequires " .. x.req.name) or "")
                .. "\nLeft-click adds, right-click removes."
        end)
        cells[n] = c
        return c
    end

    return function(b, w, h)
        local toolbar = flow:Relayout(0, w - 16)
        specRow:ClearAllPoints()
        specRow:SetPoint("TOPLEFT", 0, -(toolbar + 4))
        local specs = b.specs or {}
        local sf = UI.Flow(specRow, 8, 0, w - 16)
        for i, s in ipairs(specs) do
            local chip = specChips[i]
            if not chip then
                chip = UI.Push(specRow, "", 40, 19, "accent", function(self)
                    data = nil
                    Say("talents spec " .. self.spec, self.spec)
                end)
                specChips[i] = chip
            end
            chip.spec = s.name
            chip:SetCaption(s.name .. " " .. s.tabs)
            sf:Add(chip:Fit(16))
            chip:Show()
        end
        for i = #specs + 1, #specChips do specChips[i]:Hide() end
        local top = toolbar + 4 + (#specs > 0 and (sf.y + sf.rowH + 6) or 2)
        treeScroll:ClearAllPoints()
        treeScroll:SetPoint("TOPLEFT", 0, -top)
        treeScroll:Resize(w - 4, h - top - 22)

        local mine = data and data.name == b.name
        UI.Display(tree, mine)
        apply:SetUsable(mine and data.changed and true or false)
        if not mine then
            points:SetText("Read talents to edit them, or pick a premade build.")
            return
        end
        points:SetText("Unspent points: " .. (data.total - Spent()))

        -- icons grow with the window
        local treeW = math.floor((treeScroll.inner - 8) / 3)
        local pitchY = math.max(25, math.min(40, math.floor((h - top - 42) / 11)))
        local pitchX = math.min(44, math.floor((treeW - 6) / 4))
        local size = math.min(pitchY, pitchX) - 4
        tree:SetSize(treeScroll.inner, 20 + 11 * pitchY)
        treeScroll:SetContentHeight(20 + 11 * pitchY)

        local n = 0
        for ti, t in ipairs(data.tabs) do
            local ox = 8 + (ti - 1) * treeW + math.floor((treeW - 4 * pitchX) / 2)
            if not heads[ti] then heads[ti] = UI.Caption(tree, "goldsmall") end
            heads[ti]:ClearAllPoints()
            heads[ti]:SetPoint("TOPLEFT", ox, -2)
            heads[ti]:SetText(t.name .. "  " .. Points(t))
            for _, x in ipairs(t.list) do
                n = n + 1
                local c = cells[n] or Cell(n)
                c.talent = x
                c:SetSize(size, size)
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", ox + (x.col - 1) * pitchX, -18 - (x.tier - 1) * pitchY)
                c.icon:SetTexture(x.icon)
                c.icon:SetDesaturated(x.rank == 0)
                c.rank:SetText(x.rank > 0 and x.rank or "")
                if x.rank == x.max then c:SetBackdropBorderColor(1, 0.82, 0, 1)
                elseif x.rank > 0 then c:SetBackdropBorderColor(0.25, 1, 0.25, 1)
                else c:SetBackdropBorderColor(0.45, 0.42, 0.36, 1) end
                c:Show()
            end
        end
        for i = n + 1, #cells do cells[i]:Hide() end
    end
end

-- Page
PM.AddPage("bot", "Bot", "Interface\\Icons\\Ability_Mount_MechaStrider", function(page)
    local card = UI.Panel(page)
    card:SetPoint("TOPLEFT", 0, 0)
    card:SetPoint("TOPRIGHT", 0, 0)
    card:SetHeight(56)
    local icon = card:CreateTexture(nil, "ARTWORK")
    icon:SetSize(38, 38); icon:SetPoint("LEFT", 8, 0)
    local name = UI.Caption(card, "title")
    name:SetPoint("TOPLEFT", 52, -10)
    local info = UI.Caption(card, "small")
    info:SetPoint("TOPLEFT", 52, -34)

    local logout = UI.Push(card, "Log out", 68, 22, nil, function()
        local b = PM.Selected()
        if not b then return end
        if b.online or b.src.group then
            UI.Confirm("Disconnect " .. b.name .. " from the game?", function() PM.Bot("remove " .. b.name) end)
        else
            PM.Bot("add " .. b.name)
        end
    end)
    logout:SetPoint("TOPRIGHT", -8, -8)
    local summon = UI.Push(card, "Summon", 72, 22, "accent", function() Say("summon", "Summon") end)
    summon:SetPoint("RIGHT", logout, "LEFT", -3, 0)
    local invite = UI.Push(card, "Invite", 74, 22, nil, function()
        local b = PM.Selected()
        if not b then return end
        if b.src.group then UninviteUnit(b.name) else PM.InviteAll({ b.name }) end
    end)
    invite:SetPoint("RIGHT", summon, "LEFT", -3, 0)

    local panes, updaters, tabs = {}, {}, {}
    local order = { "strat", "cmd", "bags", "spells", "talents" }
    for _, t in ipairs({
        { "strat", "Strategies", StrategyPane }, { "cmd", "Commands", CommandPane }, { "bags", "Bags", BagPane },
        { "spells", "Spells", SpellPane }, { "talents", "Talents", TalentPane },
    }) do
        local key = t[1]
        tabs[key] = UI.Toggle(page, t[2], 80, 24, function()
            tab = key
            local b = PM.Selected()
            if PM.IsBot(b) and key == "bags" and not b.items then PM.QueryBags(b.name) end
            if PM.IsBot(b) and key == "spells" and not b.spells then PM.QuerySpells(b.name) end
            PM.Dirty()
        end)
        panes[key] = Pane(page)
        updaters[key] = t[3](panes[key])
    end

    local none = UI.Caption(page, "white")
    none:SetPoint("CENTER", 0, 0)
    none:SetText("No bot selected. Pick one on the Roster page.")

    local function refresh()
        local w, h = PM.PAGE_W, PM.PAGE_H
        local b = PM.Selected()
        UI.Display(card, b)
        UI.Display(none, not b)
        local tabW = math.floor((w - 4 * 2) / 5)
        for i, k in ipairs(order) do
            tabs[k]:SetWidth(tabW)
            tabs[k]:ClearAllPoints()
            tabs[k]:SetPoint("TOPLEFT", (i - 1) * (tabW + 2), -60)
            UI.Display(tabs[k], b)
            tabs[k]:SetSelected(tab == k)
            panes[k]:SetSize(w, h - 88)
            UI.Display(panes[k], b and tab == k)
        end
        if not b then return end
        UI.SetClassIcon(icon, b.class)
        name:SetText(UI.ClassColor(b.class, b.name))
        local parts = {}
        if b.spec then parts[#parts + 1] = b.spec .. (b.tabs and (" " .. b.tabs) or "") end
        if b.level then parts[#parts + 1] = "level " .. b.level end
        if b.gs then parts[#parts + 1] = "GS " .. b.gs end
        parts[#parts + 1] = b.src.group and "in group" or (b.online and "online" or "offline")
        info:SetText(table.concat(parts, ", "))
        invite:SetCaption(b.src.group and "Uninvite" or "Invite")
        logout:SetCaption((b.online or b.src.group) and "Log out" or "Log in")
        updaters[tab](b, w, h - 88)
    end
    return refresh, function()
        local b = PM.Selected()
        if PM.IsBot(b) and (b.online or b.src.group) then PM.QueryStrategies(b.name) end
    end
end)
