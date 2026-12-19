-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- GM tools: item browser, icon browser, graveyard list and teleport helpers.
local PM = Puppetmaster
local UI = PM.UI

local RARITY = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Artifact", "Heirloom" }
local SLOTS = {
    { "Head", { 1 } }, { "Neck", { 2 } }, { "Shoulder", { 3 } }, { "Back", { 16 } }, { "Chest", { 5, 20 } },
    { "Wrist", { 9 } }, { "Hands", { 10 } }, { "Waist", { 6 } }, { "Legs", { 7 } }, { "Feet", { 8 } },
    { "Ring", { 11 } }, { "Trinket", { 12 } }, { "1H", { 13, 21 } }, { "2H", { 17 } }, { "Off hand", { 14, 22, 23 } },
    { "Ranged", { 15, 25, 26, 28 } }, { "Bag", { 18, 27 } }, { "Shirt", { 4, 19 } }, { "Other", { 0, 24 } },
}
local MAPS = { [0] = "Eastern Kingdoms", [1] = "Kalimdor", [530] = "Outland", [571] = "Northrend" }

-- Teleport memory (.gps)
local capture
PM.On("CHAT_MSG_SYSTEM", function(msg)
    if not capture or GetTime() > capture.untilTime then return end
    local plain = PM.Plain(msg)
    local map = plain:match("Map:%s*(%d+)")
    if map then capture.map = map end
    local x, y, z = plain:match("X:%s*(%-?[%d%.]+)%s+Y:%s*(%-?[%d%.]+)%s+Z:%s*(%-?[%d%.]+)")
    if x and capture.map then
        PM.db.memory[capture.slot] = { map = capture.map, x = x, y = y, z = z, zone = GetRealZoneText() }
        capture = nil
        PM.Notify("Position saved", "ok")
        PM.Dirty()
    end
end)

-- Item browser
-- PM.itemData rows: { id, required level, quality, slot, name, item level, monster or test item }
local function ItemPane(p)
    local level, rarity, slot, search, hidden = nil, nil, nil, "", false
    local results, stale = {}, true
    local levelChips, rarityChips, slotChips = {}, {}, {}
    local function Changed() stale = true; PM.Dirty() end

    local function Chip(flow, chips, key, label, pick)
        local b = UI.Toggle(p, label, 20, 19, function() pick(); Changed() end):Fit(10)
        chips[key] = flow:Add(b)
    end

    local lf = UI.Flow(p, 0, 0, 460, 2)
    Chip(lf, levelChips, 0, "Any level", function() level = nil end)
    for i = 1, 8 do Chip(lf, levelChips, i, tostring(i * 10), function() level = i * 10 end) end
    local rf = UI.Flow(p, 0, 21, 460, 2)
    Chip(rf, rarityChips, -1, "Any", function() rarity = nil end)
    for i = 0, 7 do
        local r, g, b = GetItemQualityColor(i)
        Chip(rf, rarityChips, i, RARITY[i], function() rarity = i end)
        rarityChips[i].tint = { r, g, b }
        rarityChips[i]:SetSelected(false)
    end
    local sf = UI.Flow(p, 0, 42, 460, 2)
    Chip(sf, slotChips, 0, "Any slot", function() slot = nil end)
    for i, s in ipairs(SLOTS) do Chip(sf, slotChips, i, s[1], function() slot = i end) end

    local box = UI.Input(p, 220, 20, nil, "Search by name or item ID")
    box.onChange = function(t) search = t:lower(); Changed() end
    local qty = UI.Input(p, 56, 20, nil, "Qty 1")
    qty:SetPoint("LEFT", box, "RIGHT", 4, 0)
    local check = UI.Checkbox(p, "Monster and test items", function(v) hidden = v; Changed() end)
    check:SetPoint("LEFT", qty, "RIGHT", 8, 0)

    local function Lookup()
        local slots
        if slot then
            slots = {}
            for _, id in ipairs(SLOTS[slot][2]) do slots[id] = true end
        end
        results = {}
        local id = tonumber(search)
        for _, v in ipairs(PM.itemData) do
            if (not level or (v[2] <= level and (level == 10 or v[2] > level - 10)))
                and (not rarity or v[3] == rarity)
                and (not slots or slots[v[4]])
                and (hidden or not v[7])
                and (search == "" or (id and v[1] == id) or v[5]:lower():find(search, 1, true)) then
                results[#results + 1] = v
            end
        end
        stale = false
    end

    local count = UI.Caption(p, "dim")
    count:SetPoint("BOTTOMLEFT", 2, 2)
    local list = UI.List(p, 460, 9, 20, { { 24, 250 }, { 280, 44 }, { 328, 54 }, { 386, 0 } },
        function(row, v)
            row.icon:SetTexture(GetItemIcon(v[1]) or "Interface\\Icons\\INV_Misc_QuestionMark")
            local _, _, _, hex = GetItemQualityColor(v[3])
            row.cols[1]:SetText(hex .. v[5] .. "|r")
            row.cols[2]:SetText("|cff9d9480lvl " .. v[2] .. "|r")
            row.cols[3]:SetText("|cff9d9480ilvl " .. v[6] .. "|r")
            row.cols[4]:SetText("|cff9d9480" .. v[1] .. "|r")
        end,
        function(v)
            local _, link = GetItemInfo(v[1])
            if IsModifiedClick() and link then return HandleModifiedItemClick(link) end
            local n = tonumber(qty:GetText())
            PM.Say(".additem " .. v[1] .. (n and n > 1 and (" " .. math.floor(n)) or ""))
            PM.Notify("Added " .. v[5] .. " to your target (or you)", "ok")
        end)

    local tipped = 0
    return function(w, h)
        for k, b in pairs(levelChips) do b:SetSelected((level and level / 10 or 0) == k) end
        for k, b in pairs(rarityChips) do b:SetSelected((rarity or -1) == k) end
        for k, b in pairs(slotChips) do b:SetSelected((slot or 0) == k) end
        if stale then
            Lookup()
            list.offset = 0
        end
        lf:Relayout(0, w)
        local y = rf:Relayout(lf.y + lf.rowH + 2, w)
        y = sf:Relayout(y + 2, w) + 4
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", 0, -y)
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", 0, -(y + 24))
        list:Resize(w, math.floor((h - y - 24 - 24) / 20))
        for i = tipped + 1, #list.rows do
            local row = list.rows[i]
            UI.Hover(row, function() return row.item and ("|Hitem:" .. row.item[1] .. "|h"), "Click to add it." end)
            tipped = i
        end
        list:Assign(results, "No item matches.")
        count:SetText(#results .. " item(s). Drag the scrollbar or use the mouse wheel.")
    end
end

-- Icon browser
-- the list comes from the game client itself
local function ClientIcons()
    local out, seen = {}, {}
    local function add(path)
        if not path then return end
        if not path:find("\\") then path = "Interface\\Icons\\" .. path end
        if not seen[path] then seen[path] = true; out[#out + 1] = path end
    end
    for i = 1, (GetNumMacroIcons and GetNumMacroIcons() or 0) do add(GetMacroIconInfo(i)) end
    for i = 1, (GetNumMacroItemIcons and GetNumMacroItemIcons() or 0) do add(GetMacroItemIconInfo(i)) end
    table.sort(out)
    return out
end

local function IconPane(p)
    local all
    local cols, rows = 13, 8
    local page_, search, results = 1, "", nil
    local box = UI.Input(p, 220, 21, nil, "Search icons")
    box:SetPoint("TOPLEFT", 0, 0)
    box.onChange = function(t) search = t:lower(); results = nil; page_ = 1; PM.Dirty() end
    local path = UI.Input(p, 460, 22, nil, "Click an icon to get its path (Ctrl+C to copy)")
    path:SetPoint("BOTTOMLEFT", 0, 2)
    local prev = UI.Push(p, "<", 28, 21, nil, function() page_ = page_ - 1; PM.Dirty() end)
    prev:SetPoint("LEFT", box, "RIGHT", 8, 0)
    local label = UI.Caption(p, "small")
    label:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    label:SetSize(70, 20)
    local nxt = UI.Push(p, ">", 28, 21, nil, function() page_ = page_ + 1; PM.Dirty() end)
    nxt:SetPoint("LEFT", label, "RIGHT", 4, 0)

    local cells = {}
    local function Cell(i)
        local b = CreateFrame("Button", nil, p)
        b:SetSize(32, 32)
        b.t = b:CreateTexture(nil, "ARTWORK")
        b.t:SetAllPoints()
        b:SetScript("OnClick", function(self)
            path:SetText(self.icon)
            path:SetFocus()
            path:HighlightText()
        end)
        UI.Hover(b, function() return b.icon and b.icon:match("[^\\]+$") end)
        cells[i] = b
        return b
    end

    return function(w, h)
        all = all or ClientIcons()
        if not results then
            results = {}
            for _, icon in ipairs(all) do
                if search == "" or icon:match("[^\\]+$"):lower():find(search, 1, true) then results[#results + 1] = icon end
            end
        end
        path:SetWidth(w)
        cols, rows = math.floor((w + 3) / 35), math.floor((h - 56) / 35)
        local per = math.max(1, cols * rows)
        local pages = math.max(1, math.ceil(#results / per))
        page_ = math.max(1, math.min(page_, pages))
        label:SetText(page_ .. " / " .. pages)
        prev:SetUsable(page_ > 1)
        nxt:SetUsable(page_ < pages)
        for i = 1, math.max(per, #cells) do
            local b = cells[i] or Cell(i)
            b.icon = i <= per and results[(page_ - 1) * per + i] or nil
            if b.icon then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", ((i - 1) % cols) * 35, -28 - math.floor((i - 1) / cols) * 35)
                b.t:SetTexture(b.icon)
                b:Show()
            else
                b:Hide()
            end
        end
    end
end

-- Graveyards
-- PM.graveyardData rows: { id, map, name }
local function GraveyardPane(p)
    local map, search, results = nil, "", nil
    local chips = {}
    local flow = UI.Flow(p, 0, 0, 460, 2)
    for _, m in ipairs({ { "all", "All" }, { 0, "Eastern Kingdoms" }, { 1, "Kalimdor" }, { 530, "Outland" },
        { 571, "Northrend" }, { "other", "Other" } }) do
        chips[m[1]] = flow:Add(UI.Toggle(p, m[2], 40, 21, function()
            map = m[1] ~= "all" and m[1] or nil
            results = nil
            PM.Dirty()
        end):Fit())
    end
    local box = UI.Input(p, 260, 20, nil, "Search by place name")
    box.onChange = function(t) search = t:lower(); results = nil; PM.Dirty() end
    local list = UI.List(p, 460, 10, 20, { { 6, 290 }, { 300, 110 }, { 414, 0 } },
        function(row, g)
            row.icon:SetTexture(nil)
            row.cols[1]:SetText(g[3])
            row.cols[2]:SetText("|cff9d9480" .. (MAPS[g[2]] or ("map " .. g[2])) .. "|r")
            row.cols[3]:SetText("|cff9d9480" .. g[1] .. "|r")
        end,
        function(g)
            PM.Say(".go graveyard " .. g[1])
            PM.Notify("Teleporting to " .. g[3], "ok")
        end)

    return function(w, h)
        for k, b in pairs(chips) do b:SetSelected((map or "all") == k) end
        if not results then
            results = {}
            for _, g in ipairs(PM.graveyardData) do
                local onMap = not map or g[2] == map or (map == "other" and not MAPS[g[2]])
                if onMap and (search == "" or g[3]:lower():find(search, 1, true)) then results[#results + 1] = g end
            end
            list.offset = 0
        end
        local y = flow:Relayout(0, w) + 4
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", 0, -y)
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", 0, -(y + 24))
        list:Resize(w, math.floor((h - y - 24 - 10) / 20))
        list:Assign(results, "No graveyard matches.")
    end
end

-- World tools
local function WorldPane(p)
    local th = UI.Divider(p, "Target")
    th:SetPoint("TOPLEFT", 2, -4)
    local tf = UI.Flow(p, 0, 22, 460, 2)
    for _, d in ipairs({ { "Summon", ".summon" }, { "Appear", ".appear" }, { "Revive", ".revive" }, { "Repair items", ".repairitems" } }) do
        tf:Add(UI.Push(p, d[1], 40, 22, nil, function() PM.Say(d[2]) end):Fit(24))
    end

    local rows = {}
    local ph = UI.Divider(p, "Remembered positions")
    ph:SetPoint("TOPLEFT", 2, -56)
    for i = 1, 3 do
        local save = UI.Push(p, "Save here", 84, 22, nil, function()
            capture = { slot = i, untilTime = GetTime() + 5 }
            PM.Say(".gps")
        end)
        save:SetPoint("TOPLEFT", 0, -74 - (i - 1) * 26)
        local go = UI.Push(p, "Go", 44, 22, "accent", function()
            local m = PM.db.memory[i]
            if m then PM.Say(string.format(".go xyz %s %s %s %s", m.x, m.y, m.z, m.map)) end
        end)
        go:SetPoint("LEFT", save, "RIGHT", 4, 0)
        local text = UI.Caption(p, "small")
        text:SetPoint("LEFT", go, "RIGHT", 8, 0)
        rows[i] = { go = go, text = text }
    end

    local gh = UI.Divider(p, "Gear up your own character")
    gh:SetPoint("TOPLEFT", 2, -160)
    local flow = UI.Flow(p, 0, 178, 460, 2)
    for _, q in ipairs({ "uncommon", "rare", "epic", "legendary" }) do
        flow:Add(UI.Push(p, (q:gsub("^%l", string.upper)), 40, 22, "danger", function()
            UI.Confirm("Re-gear YOUR OWN character (" .. q .. ")? Current gear and talents are replaced.", function()
                PM.Bot("initself=" .. q)
            end)
        end):Fit(20))
    end

    local sh = UI.Divider(p, "Server")
    sh:SetPoint("TOPLEFT", 2, -212)
    local reload = UI.Push(p, "Reload bot config", 140, 22, nil, function() PM.Bot("reload") end)
    reload:SetPoint("TOPLEFT", 0, -230)
    UI.Hover(reload, "Reload bot config", "Re-reads playerbots.conf.")

    return function(w)
        flow:Relayout(178, w)
        for i, r in ipairs(rows) do
            local m = PM.db.memory[i]
            r.go:SetUsable(m ~= nil)
            r.text:SetText(m and string.format("%s  (map %s: %d, %d, %d)", m.zone or "?", m.map, m.x, m.y, m.z) or "empty")
        end
    end
end

PM.AddPage("gm", "GM tools", "Interface\\Icons\\INV_Crown_01", function(page)
    local tab = "items"
    local panes, updaters, chips = {}, {}, {}
    local flow = UI.Flow(page, 0, 0, 460, 2)
    for _, t in ipairs({ { "items", "Items", ItemPane }, { "icons", "Icons", IconPane },
        { "grave", "Graveyards", GraveyardPane }, { "world", "World", WorldPane } }) do
        local key = t[1]
        chips[key] = flow:Add(UI.Toggle(page, t[2], 90, 24, function() tab = key; PM.Dirty() end))
        local pane = CreateFrame("Frame", nil, page)
        pane:SetPoint("TOPLEFT", 0, -30)
        panes[key] = pane
        updaters[key] = t[3](pane)
    end
    return function()
        local w, h = PM.PAGE_W, PM.PAGE_H - 30
        for k, c in pairs(chips) do
            c:SetSelected(tab == k)
            panes[k]:SetSize(w, h)
            UI.Display(panes[k], tab == k)
        end
        updaters[tab](w, h)
    end
end)
