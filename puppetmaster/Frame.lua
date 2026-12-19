-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Window shell (full panel + mini pad), minimap button, slash commands and key bindings.
local PM = Puppetmaster
local UI = PM.UI
local C = UI.C

local MIN_W, MAX_W, MIN_H, MAX_H = 600, 1100, 500, 1000
local NAV, TOP, BOTTOM, EDGE = 118, 36, 36, 14

local ORDER, PAGES = {}, {}
function PM.AddPage(key, label, icon, build)
    ORDER[#ORDER + 1] = key
    PAGES[key] = { label = label, icon = icon, build = build }
end

local main, mini, content, minimapButton
local navButtons, sliders = {}, {}
local current

local function ApplyView()
    for _, f in ipairs({ main, mini }) do
        f:SetScale(PM.db.scale); f:SetAlpha(PM.db.alpha)
    end
end

local function MaxHeight()
    return math.max(MIN_H, math.min(MAX_H, math.floor(UIParent:GetHeight() / PM.db.scale) - 16))
end

-- anchors by the top left corner so that resizing grows to the right and downward
local function PinTopLeft()
    local left, top = main:GetLeft(), main:GetTop()
    if not left or not top then return end
    main:ClearAllPoints()
    main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    PM.db.pos = { "TOPLEFT", "BOTTOMLEFT", left, top }
end

-- page area that goes with the current window size
local function Measure(w, h)
    PM.PAGE_W, PM.PAGE_H = math.floor(w - NAV - 2 * EDGE - 4), math.floor(h - TOP - BOTTOM)
    if content then content:SetSize(PM.PAGE_W, PM.PAGE_H) end
    PM.Dirty()
end

function PM.SetWindowSize(w, h)
    w = math.floor(math.max(MIN_W, math.min(MAX_W, w)))
    h = math.floor(math.max(MIN_H, math.min(MaxHeight(), h)))
    PM.db.width, PM.db.height = w, h
    PinTopLeft()
    main:SetSize(w, h)
    Measure(w, h)
    for key, sl in pairs(sliders) do
        if key == "width" or key == "height" then sl:Sync() end
    end
end

local function Movable(f, handle, key)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() f:StartMoving() end)
    handle:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local p, _, rp, x, y = f:GetPoint()
        PM.db[key] = { p, rp, x, y }
    end)
end

local function Anchor(f, key, default)
    local p = PM.db[key] or default
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

function PM.OpenPage(key)
    if not PAGES[key] or (key == "gm" and not PM.gm) then key = ORDER[1] end
    local page = PAGES[key]
    if not page.panel then
        page.panel = CreateFrame("Frame", nil, content)
        page.panel:SetAllPoints()
        page.refresh, page.onShow = page.build(page.panel)
    end
    for k, p in pairs(PAGES) do
        if p.panel then UI.Display(p.panel, k == key) end
    end
    for k, b in pairs(navButtons) do b:SetSelected(k == key) end
    current, PM.db.page = key, key
    if page.onShow then page.onShow() end
    if page.refresh then page.refresh() end
end

function PM.Launch(mode)
    PM.db.mode = mode or PM.db.mode
    if PM.db.mode == "mini" then
        main:Hide(); mini:Show()
    else
        mini:Hide(); main:Show()
        PM.SetWindowSize(PM.db.width, PM.db.height)
        PM.OpenPage(current or PM.db.page)
    end
    PM.db.open = true
    PM.Dirty()
end

function PM.Close() main:Hide(); mini:Hide(); PM.db.open = false end

function PM.Toggle()
    if main:IsShown() or mini:IsShown() then PM.Close() else PM.Launch() end
end

-- Mini pad
local MINI_W = 284
local miniTargets, miniRows = {}, {}
local miniBase -- height of the pad without party rows

local function BuildMini()
    mini = CreateFrame("Frame", "PuppetmasterMini", UIParent)
    mini:SetSize(MINI_W, 114)
    mini:SetFrameStrata("MEDIUM")
    mini:SetToplevel(true)
    mini:EnableMouse(true)
    UI.Style(mini, "inset")
    mini:Hide()

    local head = CreateFrame("Frame", nil, mini)
    head:SetPoint("TOPLEFT", 4, -4); head:SetPoint("TOPRIGHT", -4, -4); head:SetHeight(22)
    Movable(mini, head, "miniPos")
    local title = UI.Caption(head, "gold")
    title:SetPoint("LEFT", 6, 0)
    title:SetText("Puppetmaster")
    local close = CreateFrame("Button", nil, head, "UIPanelCloseButton")
    close:SetSize(28, 28)
    close:SetPoint("RIGHT", 4, 0)
    close:SetScript("OnClick", PM.Close)
    local full = UI.Push(head, "Open panel", 82, 20, nil, function() PM.Launch("full") end)
    full:SetPoint("RIGHT", close, "LEFT", -2, 0)
    mini.hint = UI.Caption(head, "dim")
    mini.hint:SetPoint("LEFT", title, "RIGHT", 6, 0)

    -- seven buttons in a row. They are narrower than the row has room for: a row that fits exactly
    -- can wrap in the client because of rounding, and the last button would land on the orders.
    local labels = { "All", "Tank", "Heal", "DPS", "Melee", "Range", "One" }
    local flow = UI.Flow(mini, 8, 30, MINI_W - 16, 2)
    for i, t in ipairs(PM.TARGETS) do
        local b = UI.Toggle(mini, labels[i], 35, 20, function() PM.db.target = t[1]; PM.Dirty() end)
        UI.Hover(b, "Orders go to: " .. t[2], t[1] == "selected" and "The bot selected on the Roster page." or nil)
        miniTargets[t[1]] = flow:Add(b)
    end

    -- everything below is placed from the real bottom of the target row
    local ordersTop = flow.y + flow.rowH + 6
    local orders = {
        { "Attack", "do attack my target", "accent" }, { "Follow", "follow" }, { "Stay", "stay" }, { "Flee", "flee", "danger" },
        { "Pull", "pull" }, { "Summon", "summon" }, { "Drink", "drink" }, { "Revive", "revive" },
    }
    for i, o in ipairs(orders) do
        local b = UI.Push(mini, o[1], 66, 24, o[3], function() PM.Order(o[2], o[1]) end)
        b:SetPoint("TOPLEFT", 8 + ((i - 1) % 4) * 68, -(ordersTop + math.floor((i - 1) / 4) * 26))
    end
    local partyTop = ordersTop + 2 * 26 + 4
    miniBase = partyTop + 4

    for i = 1, 9 do
        local t = UI.Caption(mini, "small")
        t:SetPoint("TOPLEFT", 10, -(partyTop + (i - 1) * 13))
        t:SetSize(MINI_W - 20, 13)
        miniRows[i] = t
    end
    mini:SetHeight(miniBase)
end

local function RefreshMini()
    for key, b in pairs(miniTargets) do b:SetSelected(PM.db.target == key) end
    mini.hint:SetText(PM.db.target == "selected" and (PM.selected or "none") or "")
    local n = 0
    if PM.db.partyStats then
        for _, m in ipairs(PM.GroupMembers()) do
            local b = PM.bots[m.name]
            if b and b.stats and n < #miniRows then
                n = n + 1
                local s = b.stats
                miniRows[n]:SetText(string.format("%s  |cff9d9480bags|r %s  |cff9d9480dur|r %s%%  |cff9d9480xp|r %s%%",
                    UI.ClassColor(b.class, m.name), s.bags or "?", s.dur or "?", s.xp or "-"))
            end
        end
    end
    for i = 1, #miniRows do UI.Display(miniRows[i], i <= n) end
    mini:SetHeight(miniBase + n * 13)
end

-- Main window
local statusText

function PM.OnNotify(msg, kind)
    if not statusText then return end
    statusText:SetText(msg)
    statusText:SetTextColor(unpack(kind == "err" and C.bad or (kind == "ok" and C.good or C.white)))
end

local function Slider(parent, label, minV, maxV, step, key, y, format, apply)
    local t = UI.Caption(parent, "goldsmall")
    t:SetPoint("BOTTOMLEFT", 10, y + 17)
    t:SetText(label)
    local v = UI.Caption(parent, "small")
    v:SetPoint("BOTTOMRIGHT", -10, y + 17)
    local sl = CreateFrame("Slider", nil, parent)
    sl:SetOrientation("HORIZONTAL")
    sl:SetSize(NAV - 16, 17)
    sl:SetPoint("BOTTOMLEFT", 8, y)
    sl:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    sl:SetMinMaxValues(minV, maxV)
    sl:SetValueStep(step)
    function sl:Sync()
        self.syncing = true
        self:SetValue(PM.db[key])
        v:SetText(format(PM.db[key]))
        self.syncing = false
    end
    sl:SetScript("OnValueChanged", function(self, x)
        if self.syncing then return end
        v:SetText(format(x))
        self.pending = x
        if not self.drag then apply(x) end
    end)
    -- resizing while dragging would move the slider from under the cursor
    sl:SetScript("OnMouseDown", function(self) self.drag = true end)
    sl:SetScript("OnMouseUp", function(self)
        self.drag = false
        if self.pending then apply(self.pending); self.pending = nil end
    end)
    sliders[key] = sl
    sl:Sync()
end

local function Percent(x) return math.floor(x * 100 + 0.5) .. "%" end
local function Pixels(x) return math.floor(x + 0.5) end

local function BuildMain()
    main = CreateFrame("Frame", "PuppetmasterFrame", UIParent)
    main:SetSize(PM.db.width, PM.db.height)
    main:SetFrameStrata("HIGH")
    main:SetToplevel(true)
    main:EnableMouse(true)
    UI.Style(main, "window")
    main:Hide()
    tinsert(UISpecialFrames, "PuppetmasterFrame")

    local drag = CreateFrame("Frame", nil, main)
    -- the drag area stops short of the buttons: a mouse-enabled frame under a button can take its clicks
    drag:SetPoint("TOPLEFT", 92, 10); drag:SetPoint("TOPRIGHT", -124, 10); drag:SetHeight(44)
    Movable(main, drag, "pos")
    local plaque = main:CreateTexture(nil, "ARTWORK")
    plaque:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
    plaque:SetSize(300, 64)
    plaque:SetPoint("TOP", 0, 12)
    local title = UI.Caption(main, "gold")
    title:SetPoint("TOP", plaque, "TOP", 0, -14)
    title:SetText("Puppetmaster")

    local close = CreateFrame("Button", nil, main, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -5, -5)
    close:SetScript("OnClick", PM.Close)
    local small = UI.Push(main, "Mini pad", 72, 21, nil, function() PM.Launch("mini") end)
    small:SetPoint("TOPRIGHT", -42, -11)
    local scan = UI.Push(main, "Refresh", 68, 21, nil, function()
        PM.refreshing = (PM.refreshing or 0) + 1
        local token = PM.refreshing
        PM.ScanRoster()
        if PM.selected then PM.QueryStrategies(PM.selected, true) end
        PM.Notify("Refreshing roster...")
        -- the "Bot roster:" reply normally finishes this (see ParseRoster); this covers a server that stays silent
        PM.After(5, function()
            if PM.refreshing == token then
                PM.refreshing = nil
                PM.Notify("Roster refreshed", "ok")
            end
        end)
    end)
    scan:SetPoint("TOPLEFT", 14, -11)
    local base = main:GetFrameLevel()
    drag:SetFrameLevel(base + 1)
    for _, b in ipairs({ close, small, scan }) do b:SetFrameLevel(base + 8) end

    local nav = UI.Panel(main)
    nav:SetPoint("TOPLEFT", EDGE, -TOP)
    nav:SetPoint("BOTTOMLEFT", EDGE, BOTTOM)
    nav:SetWidth(NAV)

    content = CreateFrame("Frame", nil, main)
    content:SetPoint("TOPLEFT", EDGE + NAV + 4, -TOP)

    local status = CreateFrame("Frame", nil, main)
    status:SetPoint("BOTTOMLEFT", EDGE, 14); status:SetPoint("BOTTOMRIGHT", -30, 14); status:SetHeight(18)
    statusText = UI.Caption(status, "small")
    statusText:SetPoint("LEFT", 4, 0)
    statusText:SetPoint("RIGHT", 0, 0)
    statusText:SetText("Ready")

    for i, key in ipairs(ORDER) do
        local page = PAGES[key]
        local b = CreateFrame("Button", nil, nav)
        b:SetSize(NAV - 10, 27)
        b:SetPoint("TOPLEFT", 5, -6 - (i - 1) * 28)
        local mark = b:CreateTexture(nil, "BACKGROUND")
        mark:SetAllPoints()
        mark:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        mark:SetBlendMode("ADD"); mark:SetVertexColor(1, 0.75, 0.1); mark:Hide()
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight"); hl:SetBlendMode("ADD")
        local ic = UI.Icon(b, 20, page.icon)
        ic:SetPoint("LEFT", 4, 0)
        b.label = UI.Caption(b, "goldsmall")
        b.label:SetPoint("LEFT", ic, "RIGHT", 6, 0)
        b.label:SetText(page.label)
        function b:SetSelected(on)
            UI.Display(mark, on)
            self.label:SetTextColor(unpack(on and C.white or C.gold))
        end
        b:SetScript("OnClick", function() PM.OpenPage(key) end)
        navButtons[key] = b
    end
    if navButtons.gm then navButtons.gm:Hide() end

    Slider(nav, "Width", MIN_W, MAX_W, 10, "width", 110, Pixels, function(x) PM.SetWindowSize(x, PM.db.height) end)
    Slider(nav, "Height", MIN_H, MAX_H, 10, "height", 76, Pixels, function(x) PM.SetWindowSize(PM.db.width, x) end)
    Slider(nav, "Scale", 0.6, 1.5, 0.05, "scale", 42, Percent, function(x)
        PM.db.scale = x; ApplyView(); PM.SetWindowSize(PM.db.width, PM.db.height)
    end)
    Slider(nav, "Opacity", 0.25, 1, 0.05, "alpha", 8, Percent, function(x) PM.db.alpha = x; ApplyView() end)

    -- drag the corner to resize
    main:SetResizable(true)
    main:SetMinResize(MIN_W, MIN_H)
    main:SetMaxResize(MAX_W, MAX_H)
    local grip = CreateFrame("Button", nil, main)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -9, 9)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function()
        PinTopLeft()
        main.sizing = true
        main:SetMaxResize(MAX_W, MaxHeight())
        main:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        main:StopMovingOrSizing()
        main.sizing = false
        PM.SetWindowSize(main:GetWidth(), main:GetHeight())
    end)
    main:SetScript("OnSizeChanged", function(_, w, h)
        if main.sizing then Measure(w, h) end
    end)
    UI.Hover(grip, "Resize", "Drag to change the width and height.")
    Measure(PM.db.width, PM.db.height)
end

-- Minimap button
local function PlaceMinimap()
    local a = math.rad(PM.db.minimapAngle)
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
end

local function BuildMinimap()
    minimapButton = CreateFrame("Button", "PuppetmasterMinimapButton", Minimap)
    minimapButton:SetSize(31, 31)
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetFrameLevel(8)
    minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\Spell_Shadow_ShadowWordDominate")
    icon:SetSize(19, 19); icon:SetPoint("CENTER", 0, 1); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local border = minimapButton:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53); border:SetPoint("TOPLEFT")
    minimapButton:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if mini:IsShown() then PM.Close() else PM.Launch("mini") end
        elseif main:IsShown() then
            PM.Close()
        else
            PM.Launch("full")
        end
    end)
    minimapButton:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local x, y = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            PM.db.minimapAngle = math.deg(math.atan2(y / s - my, x / s - mx))
            PlaceMinimap()
        end)
    end)
    minimapButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    UI.Hover(minimapButton, "Puppetmaster", "Left-click: panel. Right-click: mini pad. Drag to move.")
    PlaceMinimap()
    UI.Display(minimapButton, PM.db.minimap)
end

function PM.ShowMinimap(v) PM.db.minimap = v; UI.Display(minimapButton, v) end

function PM.ResetPosition()
    PM.db.pos, PM.db.miniPos, PM.db.scale, PM.db.alpha = nil, nil, 1, 1
    PM.db.width, PM.db.height = 640, 700
    Anchor(main, "pos", { "CENTER", "CENTER", 0, 0 })
    Anchor(mini, "miniPos", { "CENTER", "CENTER", 0, -180 })
    ApplyView()
    for _, sl in pairs(sliders) do sl:Sync() end
    PM.SetWindowSize(640, 700)
    -- recentre: resizing pins the top left corner
    PM.db.pos = nil
    Anchor(main, "pos", { "CENTER", "CENTER", 0, 0 })
end

function PM.Redraw()
    if not main then return end
    if navButtons.gm then UI.Display(navButtons.gm, PM.gm) end
    if main:IsShown() and current and PAGES[current].refresh then PAGES[current].refresh() end
    if mini:IsShown() then RefreshMini() end
end

function PM.Init()
    BuildMain()
    BuildMini()
    Anchor(main, "pos", { "CENTER", "CENTER", 0, 0 })
    Anchor(mini, "miniPos", { "CENTER", "CENTER", 0, -180 })
    ApplyView()
    BuildMinimap()
    -- the interface scale is only final at login, and the size limit depends on it
    PM.On("PLAYER_LOGIN", function() if PM.db.open then PM.Launch() end end)
end

SLASH_PUPPETMASTER1, SLASH_PUPPETMASTER2 = "/puppetmaster", "/puppet"
SlashCmdList["PUPPETMASTER"] = function(arg)
    arg = strtrim((arg or ""):lower())
    if arg == "mini" then PM.Launch("mini")
    elseif arg == "full" then PM.Launch("full")
    elseif arg == "reset" then PM.ResetPosition(); PM.Launch("full")
    elseif arg == "stop" then PM.ClearQueue(); PM.Print("Pending messages cleared.")
    else PM.Toggle() end
end

BINDING_HEADER_PUPPETMASTER = "Puppetmaster"
BINDING_NAME_PUPPETMASTER_TOGGLE = "Open or close Puppetmaster"
BINDING_NAME_PUPPETMASTER_ATTACK = "Puppetmaster: attack my target"
BINDING_NAME_PUPPETMASTER_FOLLOW = "Puppetmaster: follow"
BINDING_NAME_PUPPETMASTER_STAY = "Puppetmaster: stay"
BINDING_NAME_PUPPETMASTER_FLEE = "Puppetmaster: flee"
