-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- PvP: engagement rules, combat style, focus-fire orders and honor / arena stats.
local PM = Puppetmaster
local UI = PM.UI

PM.AddPage("pvp", "PvP", "Interface\\Icons\\Achievement_BG_winWSG", function(page)
    -- who the orders go to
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

    local scroll = UI.ScrollArea(page, 400, 300)
    local v = scroll.child
    local grid = UI.Grid(v, 82)

    local function Buttons(defs)
        local out = {}
        for _, d in ipairs(defs) do
            local b = UI.Push(v, d[1], 40, 20, d[4], d[2]):Fit()
            if d[3] then UI.Hover(b, d[1], d[3]) end
            out[#out + 1] = b
        end
        return out
    end
    local function Group(name, defs, cols)
        return grid:Group(name, Buttons(defs), { cols = cols, stretch = true, rowH = 22, gap = 5 })
    end
    local function O(label_, cmd, tip, style)
        return { label_, function() PM.Order(cmd, label_) end, tip, style }
    end

    -- each rule gets an "on" and an "off" button, two rules to a row
    local RULES = {
        { "Players", "nc", "pvp", "Attack enemy players on sight. On by default." },
        { "Duels", "nc", "duel", "Accept duel challenges and fight them. On by default." },
        { "Aggressive", "nc", "aggressive", "Attack any hostile creature nearby without being told." },
        { "Cooldowns", "co", "boost", "Use the big cooldowns. Death Knights, Hunters and Warriors have none." },
        { "CC", "co", "cc", "Crowd control: sheep, fear, trap and so on." },
        { "Focus", "co", "focus", "One target only: no area spells, no debuffs on other enemies." },
        { "Kite", "co", "kite", "Run away while an enemy is attacking the bot." },
        { "Avoid AoE", "co", "avoid aoe", "Step out of damaging ground effects." },
    }
    local rules = {}
    for _, r in ipairs(RULES) do
        rules[#rules + 1] = { r[1] .. " on", function() PM.Tweak(r[2], "+" .. r[3], r[1] .. " on") end, r[4] }
        rules[#rules + 1] = { r[1] .. " off", function() PM.Tweak(r[2], "-" .. r[3], r[1] .. " off") end, r[4] }
    end
    rules[#rules + 1] = O("PvP flag on", "flag pvp on", "Flag the bots for PvP.")
    rules[#rules + 1] = O("PvP flag off", "flag pvp off", "Remove the PvP flag where the game allows it.")
    Group("Rules", rules, 4)

    Group("Targeting", {
        { "Focus fire", function() PM.Tweak("co", "+dps assist,-dps aoe,-tank assist", "Focus fire") end,
            "Everyone attacks the target you have selected." },
        { "Spread damage", function() PM.Tweak("co", "+dps aoe,-dps assist,-tank assist", "Spread damage") end,
            "Bots pick their own targets and use area damage." },
        { "Peel", function() PM.Tweak("co", "+tank assist,-dps assist,-dps aoe", "Peel") end,
            "Bots pick up enemies that are attacking others." },
    }, 4)
    Group("Orders", {
        O("Attack target", "do attack my target", "Attack what you have selected.", "accent"),
        O("Max DPS", "max dps"),
        O("Flee to me", "flee", "Bots run to you and stop attacking. Press Follow to make them fight again.", "danger"),
        O("Run away", "runaway", "Ranged bots keep their distance from enemies. Untick Keep distance on the Bot page to undo.",
            "danger"),
        O("Follow", "follow"), O("Stay", "stay"), O("Summon", "summon"), O("Drink", "drink"),
        O("Release", "release"), O("Revive", "revive"), O("Rebuff", "rebuff"), O("Ready check", "ready"),
    }, 4)
    Group("Spread out", {
        O("Off", "disperse disable"), O("5 yd", "disperse set 5"), O("10 yd", "disperse set 10"),
        O("15 yd", "disperse set 15"), O("20 yd", "disperse set 20"),
    }, 5)
    Group("Formation", {
        O("Near", "formation near"), O("Circle", "formation circle"), O("Line", "formation line"),
        O("Arrow", "formation arrow"), O("Chaos", "formation chaos"),
    }, 5)
    Group("Healers", {
        { "Focus target", function()
            local n = UnitName("target")
            if n and UnitIsPlayer("target") then PM.Order("focus heal +" .. n, "Focus heal " .. n)
            else PM.Notify("Target a player first", "err") end
        end, "Healers give this player priority, for example your flag carrier." },
        O("Clear focus", "focus heal clear"),
        { "Heal only", function() PM.Tweak("co", "-healer dps", "Heal only") end },
        { "Deal damage", function() PM.Tweak("co", "+healer dps", "Deal damage") end },
        { "Save mana", function() PM.Tweak("co", "+save mana", "Save mana") end },
    }, 5)

    -- honor and arena
    local foot = CreateFrame("Frame", nil, page)
    foot:SetPoint("BOTTOMLEFT", 0, 0)
    foot:SetHeight(196)
    local fh = UI.Divider(foot, "Honor and arena")
    fh:SetPoint("TOPLEFT", 2, 0)
    local refresh = UI.Push(foot, "Refresh stats", 110, 21, nil, function()
        for _, m in ipairs(PM.GroupMembers()) do
            if PM.IsBot(PM.bots[m.name]) then PM.QueryPvp(m.name) end
        end
    end)
    refresh:SetPoint("TOPLEFT", 0, -20)
    local note = UI.Caption(foot, "dim")
    note:SetPoint("LEFT", refresh, "RIGHT", 10, 0)
    note:SetText("Asks every bot in your group.")

    local list = UI.List(foot, 400, 5, 20, { { 24, 120 }, { 150, 70 }, { 224, 70 }, { 300, 0 } },
        function(row, b)
            UI.SetClassIcon(row.icon, b.class)
            row.cols[1]:SetText(UI.ClassColor(b.class, b.name))
            local p = b.pvp
            row.cols[2]:SetText(p and ("|cffffd100" .. p.honor .. "|r honor") or "|cff808080?|r")
            row.cols[3]:SetText(p and (p.arena .. " arena") or "")
            row.cols[4]:SetText(p and #p.teams > 0 and ("|cff9d9480" .. table.concat(p.teams, ", ") .. "|r")
                or (p and "|cff808080no arena team|r" or ""))
        end,
        function(b) PM.Select(b.name); PM.QueryPvp(b.name) end)
    list:SetPoint("TOPLEFT", 0, -46)

    local hint = UI.Caption(foot, "dim")
    hint:SetPoint("BOTTOMLEFT", 2, 2)
    hint:SetText("Bots in your group join a battleground when you queue as a group, accept arena team invites "
        .. "by themselves and switch to battleground tactics once inside.")

    local shownWidth
    return function()
        local w, h = PM.PAGE_W, PM.PAGE_H
        for k, b in pairs(targets) do b:Assign(PM.db.target == k) end
        local bottom = tf:Relayout(5, w - 74)
        card:SetHeight(bottom + 8)

        -- fewer stat rows on a short window, so the rules above keep their room
        local rows = h >= 560 and 5 or 3
        local footer = 96 + rows * 20
        foot:SetSize(w, footer)
        hint:SetWidth(w - 8)
        list:Resize(w, rows)

        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 0, -(bottom + 14))
        scroll:Resize(w, h - (bottom + 14) - footer - 6)
        if shownWidth ~= w then
            shownWidth = w
            scroll.total = grid:Arrange(scroll.inner)
        end
        scroll:SetContentHeight(scroll.total)

        local items = {}
        for _, m in ipairs(PM.GroupMembers()) do
            local b = PM.bots[m.name]
            if PM.IsBot(b) then items[#items + 1] = b end
        end
        list:Assign(items, "No bots in your group.")
    end
end)
