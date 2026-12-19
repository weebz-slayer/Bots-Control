-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
local PM = Puppetmaster
local UI = PM.UI

PM.AddPage("settings", "Settings", "Interface\\Icons\\Trade_Engineering", function(page)
    local checks = {}
    local function Option(y, key, label, onChange)
        local c = UI.Checkbox(page, label, function(v)
            PM.db[key] = v
            if onChange then onChange(v) end
            PM.Dirty()
        end)
        c:SetPoint("TOPLEFT", 8, -y)
        checks[key] = c
    end
    local h = UI.Divider(page, "Behaviour")
    h:SetPoint("TOPLEFT", 8, -6)
    Option(24, "hideChatter", "Hide the addon's queries and replies from chat")
    Option(46, "partyStats", "Poll bags, durability and XP every 45 s (shown on the mini pad)")
    Option(68, "autoRelease", "Dead bots release after 8 s and are summoned back")
    Option(90, "rewardPicker", "Offer to choose the bots' quest rewards")
    Option(112, "minimap", "Show the minimap button", function(v) PM.ShowMinimap(v) end)

    local lh = UI.Divider(page, "When a bot leaves your group (it stays logged in)")
    lh:SetPoint("TOPLEFT", 8, -150)
    local leave = {}
    for i, o in ipairs({
        { "stay", "Make it stay where it is (it follows again when re-invited)" },
        { "keep", "Let it keep following you" },
    }) do
        leave[o[1]] = UI.Radio(page, o[2], function() PM.db.onLeave = o[1]; PM.Dirty() end)
        leave[o[1]]:SetPoint("TOPLEFT", 8, -148 - i * 20)
    end

    local h2 = UI.Divider(page, "Linked accounts")
    h2:SetPoint("TOPLEFT", 8, -240)
    local function Account(args) PM.Say(".playerbots account " .. args) end
    local key = UI.Input(page, 232, 22, nil, "Security key for this account")
    key:SetPoint("TOPLEFT", 8, -260)
    local setKey = UI.Push(page, "Set key", 74, 22, nil, function()
        local t = strtrim(key:GetText())
        if t ~= "" then Account("setKey " .. t); key:SetText("") end
    end)
    setKey:SetPoint("LEFT", key, "RIGHT", 4, 0)

    local acc = UI.Input(page, 140, 22, nil, "Other account name")
    acc:SetPoint("TOPLEFT", 8, -288)
    local accKey = UI.Input(page, 140, 22, nil, "Its security key")
    accKey:SetPoint("LEFT", acc, "RIGHT", 4, 0)
    local link = UI.Push(page, "Link", 58, 22, nil, function()
        local a, k = strtrim(acc:GetText()), strtrim(accKey:GetText())
        if a == "" or k == "" then return PM.Notify("Enter the account name and its key", "err") end
        Account("link " .. a .. " " .. k)
        accKey:SetText("")
    end)
    link:SetPoint("LEFT", accKey, "RIGHT", 4, 0)
    local unlink = UI.Push(page, "Unlink", 70, 22, "danger", function()
        local a = strtrim(acc:GetText())
        if a ~= "" then Account("unlink " .. a) end
    end)
    unlink:SetPoint("LEFT", link, "RIGHT", 4, 0)
    local show = UI.Push(page, "Show linked accounts", 160, 22, nil, function() Account("linkedAccounts") end)
    show:SetPoint("TOPLEFT", 8, -316)

    local h3 = UI.Divider(page, "Window")
    h3:SetPoint("TOPLEFT", 8, -350)
    local reset = UI.Push(page, "Reset size and position", 170, 22, nil, PM.ResetPosition)
    reset:SetPoint("TOPLEFT", 8, -370)
    local stop = UI.Push(page, "Cancel pending messages", 180, 22, nil, function()
        PM.ClearQueue(); PM.Notify("Pending messages cleared")
    end)
    stop:SetPoint("LEFT", reset, "RIGHT", 4, 0)

    local help = UI.Caption(page, "dim")
    help:SetPoint("TOPLEFT", 8, -408)
    help:SetText("Resize with the Width and Height sliders, or drag the bottom right corner.\n"
        .. "/puppet opens or closes the window. /puppet mini, /puppet full, /puppet reset, /puppet stop.\n"
        .. "Key bindings: Game Menu > Key Bindings > Puppetmaster.\n\n"
        .. "Puppetmaster by weebz-slayer, 2026.")

    return function()
        help:SetWidth(PM.PAGE_W - 16)
        for k, c in pairs(checks) do c:Assign(PM.db[k]) end
        for k, r in pairs(leave) do r:Assign(PM.db.onLeave == k) end
    end
end)

-- Quest reward picker
local popup
local function ShowRewards()
    if not PM.db.rewardPicker then return end
    local choices = GetNumQuestChoices()
    if choices < 2 then return end
    local bots = {}
    for _, m in ipairs(PM.GroupMembers()) do
        local b = PM.bots[m.name]
        if PM.IsBot(b) then bots[#bots + 1] = b end
    end
    if #bots == 0 then return end

    if not popup then
        popup = CreateFrame("Frame", "PuppetmasterRewards", UIParent)
        popup:SetWidth(348)
        popup:SetPoint("CENTER", 320, 0)
        popup:SetFrameStrata("DIALOG")
        popup:SetMovable(true)
        popup:EnableMouse(true)
        popup:RegisterForDrag("LeftButton")
        popup:SetScript("OnDragStart", popup.StartMoving)
        popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
        UI.Style(popup, "window")
        local t = UI.Caption(popup, "gold")
        t:SetPoint("TOPLEFT", 18, -18)
        t:SetText("Choose the bots' rewards")
        local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -5, -5)
        popup.rows, popup.page = {}, 1
        popup.prev = UI.Push(popup, "<", 24, 18, nil, function() popup.page = popup.page - 1; popup.repaint() end)
        popup.prev:SetPoint("BOTTOMLEFT", 16, 14)
        popup.next = UI.Push(popup, ">", 24, 18, nil, function() popup.page = popup.page + 1; popup.repaint() end)
        popup.next:SetPoint("BOTTOMRIGHT", -16, 14)
        tinsert(UISpecialFrames, "PuppetmasterRewards")
    end

    local PER = 10
    popup.repaint = function()
        local pages = math.ceil(#popup.bots / PER)
        popup.page = math.max(1, math.min(popup.page, pages))
        local shown = 0
        for i = 1, PER do
            local row = popup.rows[i]
            if not row then
                row = CreateFrame("Frame", nil, popup)
                row:SetSize(310, 30)
                row:SetPoint("TOPLEFT", 18, -40 - (i - 1) * 32)
                row.name = UI.Caption(row, "small")
                row.name:SetPoint("LEFT")
                row.items = {}
                for c = 1, 6 do
                    local b = CreateFrame("Button", nil, row)
                    b:SetSize(28, 28)
                    b:SetPoint("LEFT", 110 + (c - 1) * 32, 0)
                    b.t = b:CreateTexture(nil, "ARTWORK")
                    b.t:SetAllPoints()
                    b:SetScript("OnClick", function(self)
                        PM.Whisper(self.bot, "r " .. self.link)
                        for _, other in ipairs(row.items) do other.t:SetAlpha(other == self and 1 or 0.25) end
                    end)
                    UI.Hover(b, function() return b.link end)
                    row.items[c] = b
                end
                popup.rows[i] = row
            end
            local bot = popup.bots[(popup.page - 1) * PER + i]
            if bot then
                shown = shown + 1
                row.name:SetText(UI.ClassColor(bot.class, bot.name))
                for c, b in ipairs(row.items) do
                    local link = popup.links[c]
                    if link then
                        b.bot, b.link = bot.name, link
                        b.t:SetTexture(popup.textures[c])
                        b.t:SetAlpha(1)
                        b:Show()
                    else
                        b:Hide()
                    end
                end
                row:Show()
            else
                row:Hide()
            end
        end
        UI.Display(popup.prev, popup.page > 1)
        UI.Display(popup.next, popup.page < pages)
        popup:SetHeight(40 + shown * 32 + 40)
    end

    popup.bots, popup.page, popup.links, popup.textures = bots, 1, {}, {}
    for c = 1, math.min(choices, 6) do
        popup.links[c] = GetQuestItemLink("choice", c)
        local _, texture = GetQuestItemInfo("choice", c)
        popup.textures[c] = texture
    end
    popup.repaint()
    popup:Show()
end
PM.On("QUEST_COMPLETE", ShowRewards)
