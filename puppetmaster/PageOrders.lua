-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
local PM = Puppetmaster
local UI = PM.UI

local ICONS = { "star", "circle", "diamond", "triangle", "moon", "square", "cross", "skull" }

PM.AddPage("orders", "Orders", "Interface\\Icons\\Ability_Warrior_BattleShout", function(page)
    local card = UI.Panel(page)
    card:SetPoint("TOPLEFT", 0, 0)
    card:SetPoint("TOPRIGHT", 0, 0)

    local label = UI.Caption(card, "gold")
    label:SetPoint("TOPLEFT", 8, -9)
    label:SetText("Send to")
    local targets = {}
    local tf = UI.Flow(card, 66, 5, 400, 6)
    for _, t in ipairs(PM.TARGETS) do
        targets[t[1]] = tf:Add(UI.Radio(card, t[2], function() PM.db.target = t[1]; PM.Dirty() end))
    end
    local groups = UI.Input(card, 130, 20, nil, "Raid groups: 1,2")
    groups.onChange = function(t) PM.raidGroups = t:gsub("[^%d,%-]", "") end
    local gHint = UI.Caption(card, "dim")
    gHint:SetPoint("LEFT", groups, "RIGHT", 8, 0)
    gHint:SetText("Limits \"Group\" orders to these.")

    local scroll = UI.ScrollArea(page, 400, 400)
    local v = scroll.child
    local grid = UI.Grid(v, 88)

    local function O(label_, cmd, tip, style)
        return { label_, function() PM.Order(cmd, label_) end, tip, style }
    end
    local function Strat(label_, change, tip)
        return { label_, function()
            PM.Order("co " .. change, label_)
            local b = PM.Selected()
            if b then PM.After(2.5, function() PM.QueryStrategies(b.name, true) end) end
        end, tip }
    end
    local function Group(name, defs, cols)
        local widgets = {}
        for _, d in ipairs(defs) do
            local b = UI.Push(v, d[1], 40, 20, d[4], d[2]):Fit()
            if d[3] then UI.Hover(b, d[1], d[3]) end
            widgets[#widgets + 1] = b
        end
        return grid:Group(name, widgets, { cols = cols, stretch = true, rowH = 21, gap = 4 })
    end

    Group("Combat", {
        O("Attack target", "do attack my target", "Everyone targeted attacks what you have selected.", "accent"),
        O("Tank attack", "tank attack", "Only tanks engage your target."),
        O("Pull", "pull", "The puller uses its pull spell on your target."),
        O("Pull raid icon", "pull rti"),
        O("Max DPS", "max dps"),
        O("Flee to me", "flee", "Bots run to you and stop attacking. Press Follow to make them fight again.", "danger"),
        O("Run away", "runaway", "Ranged bots keep their distance from enemies. Untick Keep distance on the Bot page to undo.",
            "danger"),
        Strat("Hold fire", "+passive", "Adds the passive strategy."),
        Strat("Weapons free", "-passive"),
    }, 4)
    Group("Move", {
        O("Follow", "follow"), O("Stay", "stay"), O("Grind", "grind"), O("Summon", "summon"),
        O("Release", "release"), O("Revive", "revive"), O("Drink", "drink"), O("Rebuff", "rebuff"),
        O("Ready check", "ready"),
    }, 5)
    local forms = {}
    for _, f in ipairs({ "near", "far", "melee", "queue", "circle", "line", "shield", "arrow", "chaos" }) do
        forms[#forms + 1] = O((f:gsub("^%l", string.upper)), "formation " .. f)
    end
    Group("Formation", forms, 5)
    Group("Spread out", {
        O("Off", "disperse disable"), O("5 yd", "disperse set 5"), O("10 yd", "disperse set 10"),
        O("15 yd", "disperse set 15"), O("20 yd", "disperse set 20"),
    }, 5)
    Group("Attack delay", {
        Strat("Off", "-wait for attack"),
        Strat("On", "+wait for attack", "Damage dealers wait after the pull."),
        O("3 s", "wait for attack time 3"), O("5 s", "wait for attack time 5"), O("10 s", "wait for attack time 10"),
    }, 5)

    -- raid target icons: assign the kill target or the crowd-control target
    for _, set in ipairs({ { "Kill icon", "rti " }, { "CC icon", "rti cc " } }) do
        local widgets = {}
        for i, name in ipairs(ICONS) do
            local b = UI.Toggle(v, "", 22, 22, function() PM.Order(set[2] .. name, set[1] .. " " .. name) end)
            local t = b:CreateTexture(nil, "OVERLAY")
            t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
            t:SetSize(16, 16); t:SetPoint("CENTER")
            UI.Hover(b, set[1] .. ": " .. name)
            widgets[#widgets + 1] = b
        end
        grid:Group(set[1], widgets, { cols = 12, rowH = 22, gap = 3 })
    end

    Group("Healers", {
        { "Focus target", function()
            local n = UnitName("target")
            if n and UnitIsPlayer("target") then PM.Order("focus heal +" .. n, "Focus heal " .. n)
            else PM.Notify("Target a player first", "err") end
        end, "Healers give this player priority." },
        O("Clear focus", "focus heal clear"),
        Strat("Save mana", "+save mana"),
        Strat("Deal damage", "+healer dps"),
        Strat("Heal only", "-healer dps"),
    }, 5)
    Group("Loot", {
        O("Loot all", "ll all"), O("Grey only", "ll gray"), O("Normal", "ll normal"), O("Disenchant", "ll disenchant"),
        O("Sell grey", "s gray"), O("Open boxes", "open items", "Open containers in the bags."),
    }, 4)
    Group("Errands", {
        O("Accept quests", "accept *"), O("Talk to target", "talk"), O("Set hearth", "home"),
        O("Repair", "repair"), O("Flight path", "taxi"), O("Maintenance", "maintenance"),
        O("Leave group", "leave", nil, "danger"),
        { "Reset bot AI", function()
            UI.Confirm("Reset the AI settings of every targeted bot?", function() PM.Order("reset botAI", "Reset AI") end)
        end, nil, "danger" },
    }, 4)
    Group("RTS marker", {
        O("Enable", "rtsc", "Teaches you the Aedm marker spell."),
        { "Macro", function()
            if InCombatLockdown() then return PM.Notify("Not while in combat", "err") end
            if GetMacroIndexByName("BotMarker") == 0 then
                local account = GetNumMacros()
                if account >= 36 then return PM.Notify("Your macro list is full", "err") end
                CreateMacro("BotMarker", 1, "/cast Aedm", nil)
            end
            PickupMacro("BotMarker")
            PM.Notify("Drop the macro on an action bar", "ok")
        end, "Puts an /cast Aedm macro on your cursor." },
        O("Select", "rtsc select", "Selected bots move to where you place the marker."),
        O("Deselect", "rtsc cancel"),
        O("Remove", "rtsc reset", "Removes the marker spell and saved spots."),
    }, 5)
    local saves, gos = {}, {}
    for i = 1, 9 do
        saves[i] = O(tostring(i), "rtsc save " .. i, "Then cast the marker where spot " .. i .. " should be.")
        gos[i] = O(tostring(i), "rtsc go " .. i, "Send the selected bots to spot " .. i .. ".")
    end
    Group("Save spot", saves, 9)
    Group("Go to spot", gos, 9)

    local shownWidth
    return function()
        local w, h = PM.PAGE_W, PM.PAGE_H
        for k, b in pairs(targets) do b:Assign(PM.db.target == k) end
        -- the target row may wrap on a narrow window
        local bottom = tf:Relayout(5, w - 74)
        groups:ClearAllPoints()
        groups:SetPoint("TOPLEFT", 66, -(bottom + 2))
        local top = bottom + 30
        card:SetHeight(top)
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 0, -(top + 6))
        scroll:Resize(w, h - top - 6)
        if shownWidth ~= w then
            shownWidth = w
            scroll.total = grid:Arrange(scroll.inner)
        end
        scroll:SetContentHeight(scroll.total)
    end
end)
