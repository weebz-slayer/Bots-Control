-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Widgets in the classic Blizzard interface style, built from the game's own art.
local PM = Puppetmaster
local UI = {}
PM.UI = UI

local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE

local FONTS = {
    gold = "GameFontNormal", goldsmall = "GameFontNormalSmall", title = "GameFontNormalLarge",
    white = "GameFontHighlight", small = "GameFontHighlightSmall", dim = "GameFontDisableSmall",
}

local C = {
    gold = { 1, 0.82, 0, 1 }, white = { 1, 1, 1, 1 }, dim = { 0.62, 0.58, 0.5, 1 },
    good = { 0.25, 1, 0.25, 1 }, bad = { 1, 0.25, 0.25, 1 },
}
UI.C = C

local BACKDROPS = {
    window = {
        backdrop = {
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        },
        bg = { 1, 1, 1, 1 }, border = { 1, 1, 1, 1 },
    },
    inset = { edge = 14, bg = { 0.04, 0.03, 0.02, 0.88 }, border = { 0.55, 0.5, 0.42, 1 } },
    field = { edge = 10, bg = { 0, 0, 0, 0.9 }, border = { 0.45, 0.42, 0.36, 1 } },
    choice = { edge = 10, bg = { 0.1, 0.08, 0.05, 0.95 }, border = { 0.45, 0.4, 0.3, 1 } },
    chosen = { edge = 10, bg = { 0.36, 0.24, 0.03, 1 }, border = { 1, 0.82, 0, 1 } },
}

function UI.Style(f, kind)
    local s = BACKDROPS[kind or "inset"]
    f:SetBackdrop(s.backdrop or {
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = s.edge,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    f:SetBackdropColor(unpack(s.bg))
    f:SetBackdropBorderColor(unpack(s.border))
end
local Style = UI.Style

function UI.Display(f, v) if v then f:Show() else f:Hide() end end
local Display = UI.Display

function UI.Caption(parent, font)
    local t = parent:CreateFontString(nil, "OVERLAY", FONTS[font or "small"])
    t:SetJustifyH("LEFT")
    return t
end
local Caption = UI.Caption

function UI.Icon(parent, size, texture)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(size, size)
    if texture then t:SetTexture(texture); t:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    return t
end

local CLASS_TEX = "Interface\\TargetingFrame\\UI-Classes-Circles"
function UI.SetClassIcon(tex, token)
    local c = token and CLASS_ICON_TCOORDS[token]
    if c then
        tex:SetTexture(CLASS_TEX); tex:SetTexCoord(unpack(c))
    else
        tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark"); tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

function UI.ClassColor(token, text)
    local c = token and RAID_CLASS_COLORS[token]
    if not c then return text end
    return string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, text)
end

-- title may be a function returning (title, line) so tooltips can follow the data
function UI.Hover(f, title, line)
    f:HookScript("OnEnter", function(self)
        local t, l = title, line
        if type(t) == "function" then t, l = t() end
        if not t then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if t:find("|H") then
            GameTooltip:SetHyperlink(t:match("|H(.-)|h"))
        else
            GameTooltip:AddLine(t, 1, 0.82, 0)
        end
        if l then GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    f:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

local function Clickable(w, h, parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    return b
end

local function Common(b)
    function b:SetCaption(t) self.label:SetText(t) end
    -- width that fits the label
    function b:Fit(pad) self:SetWidth(math.floor(self.label:GetStringWidth() + (pad or self.pad))); return self end
    return b
end

-- Red panel button
local ART = "Interface\\Buttons\\UI-Panel-Button-"
-- style: nil (gold text) | "accent" (white text) | "danger" (red text)
function UI.Push(parent, label, w, h, style, onClick)
    w, h = w or 80, h or 22
    local b = Common(Clickable(w, h, parent))
    b.pad = 20
    local cap = math.min(12, w / 3)
    local left, mid, right = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BACKGROUND")
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(cap); left:SetTexCoord(0, 0.09375, 0, 0.6875)
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(cap); right:SetTexCoord(0.53125, 0.625, 0, 0.6875)
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT"); mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    mid:SetTexCoord(0.09375, 0.53125, 0, 0.6875)
    local function art(name)
        left:SetTexture(ART .. name); mid:SetTexture(ART .. name); right:SetTexture(ART .. name)
    end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetTexture(ART .. "Highlight"); hl:SetTexCoord(0, 0.625, 0, 0.6875); hl:SetBlendMode("ADD")
    b.label = Caption(b, "goldsmall")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetJustifyH("CENTER")
    b.label:SetText(label)
    local function repaint()
        art(b.disabled and "Disabled" or "Up")
        if b.disabled then b.label:SetTextColor(0.5, 0.5, 0.5)
        elseif style == "accent" then b.label:SetTextColor(1, 1, 1)
        elseif style == "danger" then b.label:SetTextColor(1, 0.55, 0.45)
        else b.label:SetTextColor(1, 0.82, 0) end
    end
    b:SetScript("OnMouseDown", function() if not b.disabled then art("Down") end end)
    b:SetScript("OnMouseUp", function() repaint() end)
    b:SetScript("OnClick", function(self, btn) if not b.disabled and onClick then onClick(self, btn) end end)
    function b:SetUsable(on) b.disabled = not on; repaint() end
    repaint()
    return b
end

-- Selectable box (tabs, filters)
function UI.Toggle(parent, label, w, h, onClick)
    local b = Common(Clickable(w or 60, h or 22, parent))
    b.pad = 16
    b.label = Caption(b, "goldsmall")
    b.label:SetPoint("CENTER")
    b.label:SetJustifyH("CENTER")
    b.label:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 2, -2); hl:SetPoint("BOTTOMRIGHT", -2, 2)
    hl:SetTexture(WHITE); hl:SetVertexColor(1, 0.82, 0, 0.12)
    function b:SetSelected(on)
        self.active = on and true or false
        Style(self, self.active and "chosen" or "choice")
        self.label:SetTextColor(unpack(self.active and C.white or self.tint or C.gold))
    end
    b:SetScript("OnClick", function(self, btn) if onClick then onClick(self, btn) end end)
    b:SetSelected(false)
    return b
end

-- Checkbox and radio
local function Mark(parent, label, radio)
    local b = Common(Clickable(20, 19, parent)) -- 19 high so that two rows of 19 never overlap
    b.pad = 24
    local function tex(layer, path, l, r)
        local t = b:CreateTexture(nil, layer)
        t:SetSize(radio and 14 or 20, radio and 14 or 20)
        t:SetPoint("LEFT", radio and 3 or 0, 0)
        t:SetTexture(path)
        if l then t:SetTexCoord(l, r, 0, 1) end
        return t
    end
    local mark
    if radio then
        tex("BACKGROUND", "Interface\\Buttons\\UI-RadioButton", 0, 0.25)
        mark = tex("ARTWORK", "Interface\\Buttons\\UI-RadioButton", 0.25, 0.5)
        tex("HIGHLIGHT", "Interface\\Buttons\\UI-RadioButton", 0.5, 0.75):SetBlendMode("ADD")
    else
        tex("BACKGROUND", "Interface\\Buttons\\UI-CheckBox-Up")
        mark = tex("ARTWORK", "Interface\\Buttons\\UI-CheckBox-Check")
        tex("HIGHLIGHT", "Interface\\Buttons\\UI-CheckBox-Highlight"):SetBlendMode("ADD")
    end
    b.label = Caption(b, "small")
    b.label:SetPoint("LEFT", 21, 0)
    b.label:SetText(label)
    b:Fit()
    function b:Assign(v)
        self.value, self.active = v and true or false, v and true or false
        Display(mark, self.value)
        self.label:SetTextColor(unpack(self.value and C.gold or C.white))
    end
    b.SetSelected = b.Assign
    b:Assign(false)
    return b
end

function UI.Checkbox(parent, label, onClick)
    local b = Mark(parent, label, false)
    b:SetScript("OnClick", function(self) self:Assign(not self.value); if onClick then onClick(self.value) end end)
    return b
end

-- a radio never flips itself: the owner decides what is selected
function UI.Radio(parent, label, onClick)
    local b = Mark(parent, label, true)
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    return b
end

-- Other controls
function UI.Input(parent, w, h, onEnter, placeholder)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(w, h or 22)
    Style(e, "field")
    e:SetFontObject(GameFontHighlightSmall)
    e:SetTextInsets(7, 7, 0, 0)
    e:SetAutoFocus(false)
    e.ph = Caption(e, "dim")
    e.ph:SetPoint("LEFT", 8, 0)
    e.ph:SetText(placeholder or "")
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if onEnter then onEnter(self:GetText()) end end)
    e:SetScript("OnTextChanged", function(self)
        Display(self.ph, self:GetText() == "")
        if self.onChange then self.onChange(self:GetText()) end
    end)
    return e
end

function UI.Divider(parent, text)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(10, 14)
    f.text = Caption(f, "goldsmall")
    f.text:SetPoint("LEFT")
    f.text:SetText(text)
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetTexture(WHITE)
    line:SetVertexColor(0.55, 0.46, 0.2, 0.7)
    line:SetHeight(1)
    line:SetPoint("LEFT", f.text, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    function f:Assign(t) self.text:SetText(t) end
    return f
end

function UI.Panel(parent)
    local f = CreateFrame("Frame", nil, parent)
    Style(f, "inset")
    return f
end

-- Scrollbar
local SCROLL_W = 16
UI.SCROLL_W = SCROLL_W

-- Arrows, draggable thumb and clickable track. onChange(value) fires when the user moves it.
function UI.ScrollBar(parent, step, onChange)
    local f = CreateFrame("Frame", nil, parent)
    f:SetWidth(SCROLL_W)
    local value, maxValue, syncing = 0, 0, false

    local sl = CreateFrame("Slider", nil, f)
    sl:SetOrientation("VERTICAL")
    sl:SetPoint("TOPLEFT", 0, -SCROLL_W)
    sl:SetPoint("BOTTOMRIGHT", 0, SCROLL_W)
    Style(sl, "field")
    sl:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    local thumb = sl:GetThumbTexture()
    thumb:SetSize(SCROLL_W, 24)
    thumb:SetTexCoord(0.2, 0.8, 0.125, 0.875)
    sl:SetMinMaxValues(0, 1)
    sl:SetValueStep(1)
    sl:SetValue(0)
    f.slider = sl

    local function Arrow(name, point, delta)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(SCROLL_W, SCROLL_W)
        b:SetPoint(point)
        local art = "Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-"
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints(); t:SetTexture(art .. "Up"); t:SetTexCoord(0.25, 0.75, 0.25, 0.75)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); hl:SetTexture(art .. "Highlight"); hl:SetTexCoord(0.25, 0.75, 0.25, 0.75); hl:SetBlendMode("ADD")
        b:SetScript("OnClick", function() onChange(math.max(0, math.min(maxValue, value + delta))) end)
        return b
    end
    f.up = Arrow("Up", "TOP", -step)
    f.down = Arrow("Down", "BOTTOM", step)

    sl:SetScript("OnValueChanged", function(_, v)
        if syncing then return end
        v = math.floor(v + 0.5)
        if v ~= value then value = v; onChange(v) end
    end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) onChange(math.max(0, math.min(maxValue, value - d * step))) end)

    -- keeps the thumb in step with the content; hides itself when nothing scrolls
    function f:Update(v, m)
        value, maxValue = math.floor(v + 0.5), math.floor(m + 0.5)
        syncing = true
        sl:SetMinMaxValues(0, math.max(maxValue, 1))
        sl:SetValue(value)
        syncing = false
        Display(self, maxValue > 0)
    end
    f:Hide()
    return f
end

-- Vertical scroll area. Put widgets on .child (.inner wide), then call :SetContentHeight(h).
function UI.ScrollArea(parent, w, h)
    local s = CreateFrame("ScrollFrame", nil, parent)
    local inner = w - SCROLL_W - 2
    s:SetSize(inner, h)
    local child = CreateFrame("Frame", nil, s)
    child:SetSize(inner, h)
    s:SetScrollChild(child)
    s.child, s.inner = child, inner
    local offset, content, view = 0, h, h
    local bar, apply
    -- the 3.3.5 client clips drawing but not mouse input, so switch off buttons that are out of view
    local function Clip(f, top, bottom)
        for _, c in ipairs({ f:GetChildren() }) do
            if c:IsObjectType("Button") then
                local t, b = c:GetTop(), c:GetBottom()
                if t and b then c:EnableMouse(b < top - 4 and t > bottom + 4) end
            end
            Clip(c, top, bottom)
        end
    end
    local function clip()
        local top, bottom = s:GetTop(), s:GetBottom()
        if top and bottom then Clip(child, top, bottom) end
    end
    function apply()
        offset = math.max(0, math.min(offset, content - view))
        s:SetVerticalScroll(offset)
        PM.After(0, clip)
        bar:Update(offset, math.max(0, content - view))
    end
    bar = UI.ScrollBar(s, 40, function(v) offset = v; apply() end)
    bar:SetPoint("TOPLEFT", s, "TOPRIGHT", 2, 0)
    bar:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", 2, 0)
    s.bar = bar
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 40; apply() end)
    s:SetScript("OnShow", function() PM.After(0, clip) end)
    function s:Resize(nw, nh)
        local ni = nw - SCROLL_W - 2
        if ni == inner and nh == view then return end
        inner, view = ni, nh
        self.inner = ni
        self:SetSize(inner, view)
        child:SetSize(inner, math.max(content, view))
        apply()
    end
    function s:SetContentHeight(v)
        content = v
        child:SetHeight(math.max(v, view))
        apply()
    end
    function s:ScrollTop() offset = 0; apply() end
    apply()
    return s
end

-- Virtual list. columns = { { x, width }, ... }; a width of 0 takes the remaining space.
function UI.List(parent, w, rows, rowH, columns, fill, onClick)
    local f = CreateFrame("Frame", nil, parent)
    Style(f, "inset")
    f.items, f.offset, f.rows = {}, 0, {}
    local bar
    f.empty = Caption(f, "dim")
    f.empty:SetPoint("CENTER")
    f.empty:SetJustifyH("CENTER")

    local function repaint()
        local total = #f.items
        f.offset = math.max(0, math.min(f.offset, total - rows))
        for i, row in ipairs(f.rows) do
            local item = i <= rows and f.items[i + f.offset]
            if item then
                row.item = item
                fill(row, item)
                row:Show()
            else
                row.item = nil
                row:Hide()
            end
        end
        Display(f.empty, total == 0)
        bar:Update(f.offset, math.max(0, total - rows))
    end

    local function ScrollTo(v) f.offset = v; repaint() end
    bar = UI.ScrollBar(f, 3, ScrollTo)
    bar:SetPoint("TOPRIGHT", -4, -4)
    bar:SetPoint("BOTTOMRIGHT", -4, 4)
    f.bar = bar

    local function MakeRow(i)
        local row = CreateFrame("Button", nil, f)
        row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * rowH)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.bg:SetBlendMode("ADD")
        row.bg:SetVertexColor(1, 0.75, 0.1)
        row.bg:Hide()
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        row.icon = UI.Icon(row, rowH - 4)
        row.icon:SetPoint("LEFT", 2, 0)
        row.cols = {}
        for n, col in ipairs(columns) do
            local t = Caption(row, "small")
            t:SetPoint("LEFT", col[1], 0)
            row.cols[n] = t
        end
        row:SetScript("OnClick", function(self, btn) if self.item and onClick then onClick(self.item, btn, self) end end)
        f.rows[i] = row
        return row
    end

    function f:Resize(nw, nrows)
        w, rows = nw, math.max(1, nrows)
        self:SetSize(w, rows * rowH + 8)
        self.empty:SetWidth(w - 40)
        local rowW = w - SCROLL_W - 12
        for i = 1, rows do
            local row = self.rows[i] or MakeRow(i)
            row:SetSize(rowW, rowH)
            for n, col in ipairs(columns) do
                row.cols[n]:SetSize(col[2] > 0 and math.min(col[2], rowW - col[1]) or (rowW - col[1]), rowH)
            end
        end
        repaint()
    end

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) ScrollTo(f.offset - d * 3) end)
    function f:Assign(items, emptyText)
        self.items = items
        if emptyText then self.empty:SetText(emptyText) end
        repaint()
    end
    f:Resize(w, rows)
    return f
end

-- Left-to-right layout with wrapping. y grows downward. :Relayout() repeats it at a new width.
function UI.Flow(parent, x, y, width, gap)
    local flow = { x = x, y = y, cx = x, rowH = 0, items = {} }
    local top = y
    gap = gap or 4
    local function place(widget)
        local w, h = widget:GetWidth(), widget:GetHeight()
        if flow.cx > x and flow.cx + w > x + width + 1 then flow:Break() end
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", parent, "TOPLEFT", flow.cx, -flow.y)
        flow.cx = flow.cx + w + gap
        flow.rowH = math.max(flow.rowH, h)
    end
    function flow:Add(widget)
        table.insert(self.items, widget)
        place(widget)
        return widget
    end
    function flow:Break()
        if self.cx > x then self.y = self.y + self.rowH + gap end
        self.cx, self.rowH = x, 0
    end
    -- returns the y just below the last row
    function flow:Relayout(newY, newWidth)
        top, width = newY or top, newWidth or width
        self.y, self.cx, self.rowH = top, x, 0
        for _, widget in ipairs(self.items) do place(widget) end
        return self.y + self.rowH
    end
    return flow
end

-- Rows of "label | widgets in columns". Widgets wider than a column take several.
function UI.Grid(parent, labelWidth)
    local grid = { groups = {}, labelWidth = labelWidth or 96 }

    -- opts: cols (column count), rowH, stretch (widen buttons to the column)
    function grid:Group(label, widgets, opts)
        local g = opts or {}
        g.widgets = widgets
        if label then
            g.label = Caption(parent, "goldsmall")
            g.label:SetText(label)
        end
        table.insert(self.groups, g)
        return g
    end

    function grid:Arrange(width, x, y)
        x, y = x or 6, y or 2
        local area = width - x - self.labelWidth - 8
        for _, g in ipairs(self.groups) do
            if not g.hidden then
                local rowH = g.rowH or 22
                local cols = g.cols or math.max(2, math.floor(area / 92))
                if g.stretch then
                    -- buttons are widened to the column, so never use more columns than their text fits in
                    local need = 0
                    for _, w in ipairs(g.widgets) do
                        if w:IsShown() then
                            need = math.max(need, (w.label and w.label:GetStringWidth() or w:GetWidth()) + 10)
                        end
                    end
                    if need > 0 then cols = math.max(1, math.min(cols, math.floor((area + 3) / need))) end
                end
                local colW = area / cols
                local col, row = 0, 0
                if g.label then
                    g.label:ClearAllPoints()
                    g.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y - 5)
                    g.label:Show()
                end
                for _, w in ipairs(g.widgets) do
                    if w:IsShown() then
                        if g.stretch then w:SetWidth(colW - 3) end
                        local span = math.min(cols, math.max(1, math.ceil((w:GetWidth() - 2) / colW)))
                        if col + span > cols then col, row = 0, row + 1 end
                        w:ClearAllPoints()
                        w:SetPoint("TOPLEFT", parent, "TOPLEFT", x + self.labelWidth + col * colW, -y - row * rowH)
                        col = col + span
                    end
                end
                y = y + (row + 1) * rowH + (g.gap or 5)
            else
                if g.label then g.label:Hide() end
            end
        end
        return y
    end
    return grid
end

function UI.Confirm(text, onAccept)
    StaticPopupDialogs["PUPPETMASTER_CONFIRM"] = {
        text = "%s", button1 = YES, button2 = NO,
        OnAccept = function() onAccept() end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    StaticPopup_Show("PUPPETMASTER_CONFIRM", text)
end
