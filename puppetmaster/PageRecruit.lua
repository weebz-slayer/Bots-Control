-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
local PM = Puppetmaster
local UI = PM.UI

local RECRUITS = {
    { "warrior", "WARRIOR" }, { "paladin", "PALADIN" }, { "dk", "DEATHKNIGHT" }, { "hunter", "HUNTER" },
    { "shaman", "SHAMAN" }, { "druid", "DRUID" }, { "rogue", "ROGUE" }, { "priest", "PRIEST" },
    { "mage", "MAGE" }, { "warlock", "WARLOCK" },
}

PM.AddPage("recruit", "Recruit", "Interface\\Icons\\INV_BannerPVP_02", function(page)
    local gender, who = "", "*"
    local genderChips, whoChips, classButtons = {}, {}, {}

    local h = UI.Divider(page, "New class bot (joins your group)")
    h:SetPoint("TOPLEFT", 8, -6)
    local gf = UI.Flow(page, 8, 26, 460, 14)
    for _, g in ipairs({ { "", "Any gender" }, { "male", "Male" }, { "female", "Female" } }) do
        genderChips[g[1]] = gf:Add(UI.Radio(page, g[2], function() gender = g[1]; PM.Dirty() end))
    end
    for i, r in ipairs(RECRUITS) do
        local token = r[2]
        local label = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or r[1]
        local b = UI.Push(page, UI.ClassColor(token, label), 90, 30, "accent", function()
            PM.Bot(strtrim("addclass " .. r[1] .. " " .. gender), 1)
            PM.Notify("Recruiting a " .. label .. "...")
        end)
        local ic = b:CreateTexture(nil, "OVERLAY")
        ic:SetSize(20, 20); ic:SetPoint("LEFT", 5, 0)
        UI.SetClassIcon(ic, token)
        b.label:SetPoint("CENTER", 10, 0)
        classButtons[i] = b
    end

    local h2 = UI.Divider(page, "Level and gear")
    h2:SetPoint("TOPLEFT", 8, -130)
    local note = UI.Caption(page, "dim")
    note:SetPoint("TOPLEFT", 8, -148)
    note:SetText("The server only allows these on recruited (addclass) bots, out of combat.")
    local wf = UI.Flow(page, 8, 162, 460, 14)
    for _, w in ipairs({ { "*", "Whole group" }, { "selected", "Selected bot" } }) do
        whoChips[w[1]] = wf:Add(UI.Radio(page, w[2], function() who = w[1]; PM.Dirty() end))
    end

    local function Init(cmd, label)
        local target = who == "*" and "*" or PM.selected
        if not target then return PM.Notify("Select a bot on the Roster page first", "err") end
        if target == "*" and not PM.GroupChannel() then return PM.Notify("You are not in a group", "err") end
        UI.Confirm(label .. " for " .. (target == "*" and "every recruited bot in your group" or target) .. "?", function()
            PM.Bot(cmd .. " " .. target, 1)
            PM.Notify(label .. " requested")
        end)
    end
    local grid = UI.Grid(page, 88)
    local function Group(name, defs, cols)
        local widgets = {}
        for _, d in ipairs(defs) do
            local b = UI.Push(page, d[1], 40, 22, nil, function() Init(d[2], d[1]) end):Fit()
            if d[3] then UI.Hover(b, d[1], d[3]) end
            widgets[#widgets + 1] = b
        end
        grid:Group(name, widgets, { cols = cols, stretch = true, rowH = 24 })
    end
    local quality = "The module wiki calls quality re-gear unreliable. Autogear on the Bot page is the safer choice."
    Group("Re-gear", {
        { "Auto", "init=auto", "Uses your own gear score as the limit." },
        { "White", "init=white", quality }, { "Green", "init=green", quality }, { "Blue", "init=blue", quality },
        { "Epic", "init=epic", quality }, { "Legendary", "init=legendary", quality },
    }, 3)
    Group("Maintain", {
        { "Level up", "levelup" }, { "Refresh", "refresh" }, { "Randomize", "random" }, { "Class quests", "quests" },
        { "Unbind raids", "refresh=raid" },
    }, 3)

    local foot = CreateFrame("Frame", nil, page)
    foot:SetSize(460, 150)
    local h3 = UI.Divider(foot, "Add characters from an account")
    h3:SetPoint("TOPLEFT", 8, 0)
    local function AddAccount(t)
        t = strtrim(t)
        if t == "" then return PM.Notify("Type an account or character name", "err") end
        PM.Bot("addaccount " .. t, 1)
        PM.After(4, PM.ScanRoster)
    end
    local box = UI.Input(foot, 220, 22, AddAccount, "Account or character name")
    box:SetPoint("TOPLEFT", 8, -20)
    local add = UI.Push(foot, "Log in all", 84, 22, nil, function() AddAccount(box:GetText()) end)
    add:SetPoint("LEFT", box, "RIGHT", 4, 0)
    local n2 = UI.Caption(foot, "dim")
    n2:SetPoint("TOPLEFT", 8, -48)
    n2:SetText("Your account, or one linked with a security key (see Settings).")

    local h4 = UI.Divider(foot, "Your own character")
    h4:SetPoint("TOPLEFT", 8, -76)
    local selfbot = UI.Push(foot, "Toggle selfbot", 116, 22, nil, function() PM.Bot("self") end)
    selfbot:SetPoint("TOPLEFT", 8, -96)
    UI.Hover(selfbot, "Selfbot", "Let the bot AI play your character. Needs permission on the server.")

    return function()
        local w = PM.PAGE_W
        for k, b in pairs(genderChips) do b:Assign(gender == k) end
        for k, b in pairs(whoChips) do b:Assign(who == k) end
        local bw = math.floor((w - 16 - 4 * 4) / 5)
        for i, b in ipairs(classButtons) do
            b:SetWidth(bw)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 8 + ((i - 1) % 5) * (bw + 4), -52 - math.floor((i - 1) / 5) * 34)
        end
        local y = grid:Arrange(w - 8, 8, 188)
        foot:ClearAllPoints()
        foot:SetPoint("TOPLEFT", 0, -(y + 14))
        foot:SetWidth(w)
    end
end)
