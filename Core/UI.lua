local _, ns = ...

local UI = {}
ns.UI = UI

-- Every string on its way to a widget passes through here. See
-- Locales/Locale.lua for why the translation sits at this boundary rather than
-- at the call sites, and why player names deliberately go around it.
local function L(text)
    return ns.L and ns.L(text) or text
end
UI.UIParent = UIParent

-- ─── Skin palette ─────────────────────────────────────────────────────────────

-- Blue-tinted greys since 2.0, taken from the mockup the redesign was agreed
-- on. bgInput is new: fields you type into and boxes you tick sit darker than
-- the window, buttons sit lighter, so the two read apart without a label.
local C = {
    bg        = { 0.055, 0.063, 0.078, 0.98 },
    bgPanel   = { 0.075, 0.086, 0.106, 1.00 },
    bgWidget  = { 0.102, 0.114, 0.141, 1.00 },
    bgHover   = { 0.137, 0.157, 0.200, 1.00 },
    bgInput   = { 0.043, 0.047, 0.059, 1.00 },
    border    = { 0.149, 0.165, 0.196, 1.00 },
    separator = { 0.137, 0.149, 0.176, 1.00 },
    text      = { 0.914, 0.922, 0.933, 1.00 },
    textDim   = { 0.604, 0.631, 0.678, 1.00 },
    white     = { 1.000, 1.000, 1.000, 1.00 },
    gray      = { 0.600, 0.608, 0.624, 1.00 },
    gold      = { 1.000, 0.820, 0.000, 1.00 },
    danger    = { 1.000, 0.350, 0.350, 1.00 },
    accent    = { 0.659, 0.400, 0.961, 1.00 },
    black     = { 0.000, 0.000, 0.000, 1.00 },
    -- The two below belong to the accent and are rewritten whenever it changes,
    -- see UI.SetAddonAccentColor. accentFill is the accent as a surface (a
    -- ticked box, the active tab), onAccent is what is drawn on that surface.
    accentFill = { 0.659, 0.400, 0.961, 1.00 },
    onAccent   = { 1.000, 1.000, 1.000, 1.00 },
}

-- Everything in the palette holds still except the accent and the two entries
-- derived from it. A font string or widget painted in one of these has to be
-- repainted when the specialisation changes; one painted in anything else never
-- does, and should not pay for a listener.
local ACCENT_DERIVED = { accent = true, accentFill = true, onAccent = true }

-- ─── Accent color registry ────────────────────────────────────────────────────

local addonAccent = {}
local openDropdown = nil

-- ─── Color system ─────────────────────────────────────────────────────────────

local function Resolve(name)
    if type(name) == "table" then
        return { name[1], name[2], name[3], name[4] or 1.0 }
    end

    local base    = (type(name) == "string") and name:gsub("_hover$", ""):gsub("_transparent$", "") or "accent"
    local isHover = type(name) == "string" and name:find("_hover$") ~= nil
    local isTrans = type(name) == "string" and name:find("_transparent$") ~= nil

    local entry = addonAccent[base] or C[base] or C.accent

    if isTrans then
        return { entry[1], entry[2], entry[3], 0.0 }
    end
    if isHover then
        local h = (type(entry) == "table" and entry.hover) or entry
        return { h[1], h[2], h[3], h[4] or 0.80 }
    end

    return { entry[1], entry[2], entry[3], entry[4] or 1.0 }
end

function UI.GetColorRGB(name, alpha)
    local t = Resolve(name)
    return t[1], t[2], t[3], alpha or t[4] or 1.0
end

function UI.GetColorTable(name, alpha)
    local t = Resolve(name)
    return { t[1], t[2], t[3], alpha or t[4] or 1.0 }
end

-- ─── Accent listeners ────────────────────────────────────────────────────────
--
-- Until 2.0 the accent was set once, before the first widget existed, and every
-- widget read it at build. It follows the specialisation now, so it can change
-- under a panel that is already on screen, and each widget that drew something
-- in it has to draw it again.
--
-- A list of callbacks rather than a list of widgets: what "again" means differs
-- per widget, and only the widget knows. Never removed from -- nothing in this
-- addon destroys a widget, WoW has no way to.
local accentListeners = {}

function UI.OnAccentChanged(callback)
    accentListeners[#accentListeners + 1] = callback
end

--- @param fillColor table|nil the accent as a filled surface, where that should
---        differ from the accent as a line. Shadow's purple is the case: bright
---        enough for a 3px bar, too bright to put white text on.
function UI.SetAddonAccentColor(addon, color, normalColor, hoverColor, fillColor)
    local base   = Resolve(color       or { 0.659, 0.400, 0.961, 1.0 })
    local normal = Resolve(normalColor or { base[1], base[2], base[3], 0.30 })
    local hover  = Resolve(hoverColor  or { base[1], base[2], base[3], 0.60 })

    addonAccent[addon] = {
        base[1], base[2], base[3], base[4] or 1.0,
        normal = normal,
        hover  = hover,
    }

    -- Only the palette's own accent drives the derived entries and the
    -- repaint. A second addon name registered here is a colour somebody looks
    -- up by that name, and no widget is painted in it by default.
    if addon ~= "accent" then
        return
    end

    local fill = Resolve(fillColor or base)
    C.accentFill[1], C.accentFill[2], C.accentFill[3], C.accentFill[4] = fill[1], fill[2], fill[3], 1.0

    -- Relative luminance, the sRGB weights without the gamma step. Close
    -- enough to pick between two answers: Discipline's cyan, Holy's gold and
    -- plain white land well above the line, Shadow's purple well below.
    local luminance = 0.2126 * fill[1] + 0.7152 * fill[2] + 0.0722 * fill[3]
    local on = (luminance > 0.55) and C.bg or C.white
    C.onAccent[1], C.onAccent[2], C.onAccent[3], C.onAccent[4] = on[1], on[2], on[3], 1.0

    for _, callback in ipairs(accentListeners) do
        callback()
    end
end

function UI.GetAddonAccentColorName(addon)
    return addonAccent[addon] and addon or "accent"
end

--- Whether a colour name resolves to something that moves with the accent.
--- A name the palette does not know falls back to the accent in Resolve, so it
--- counts; a colour table is a fixed colour and does not.
local function FollowsAccent(name)
    if type(name) ~= "string" then
        return false
    end

    local base = name:gsub("_hover$", ""):gsub("_transparent$", "")

    return ACCENT_DERIVED[base] or addonAccent[base] ~= nil or C[base] == nil
end

-- ─── Skin helper ──────────────────────────────────────────────────────────────
--
-- Rounded corners since 2.0. A backdrop cannot round anything -- its edge file
-- is tiled along straight sides -- so every surface is two textures instead: a
-- filled rounded rectangle and a one-pixel ring of the same shape on top of it.
-- Both are white and nine-sliced, so one file serves every size and every
-- colour, and recolouring is SetVertexColor rather than a new backdrop table.
--
-- The files are generated, not drawn: three radii, each as fill and as ring.
-- `margin` is how far the corner reaches into the texture, plus one pixel so
-- the stretched middle starts on a row that is already straight.
local MEDIA = "Interface\\AddOns\\PriestAssist\\Media\\UI\\"

local ROUND = {
    [3] = { file = "round-3", margin = 4 },   -- 16x16: tick boxes, tab pills
    [5] = { file = "round-5", margin = 6 },   -- 32x32: buttons, fields, lists
    [8] = { file = "round-8", margin = 9 },   -- 32x32: windows
}

local function Slice(texture, file, margin)
    texture:SetAllPoints()
    texture:SetTexture(MEDIA .. file .. ".tga")

    -- Guarded for the test harness, whose textures answer every call but whose
    -- Enum table has no slice modes. In the client both exist since 10.2.
    if texture.SetTextureSliceMargins and Enum and Enum.UITextureSliceMode then
        texture:SetTextureSliceMargins(margin, margin, margin, margin)
        texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end
end

-- Which frame has which pair of textures. Kept here rather than as a field on
-- the frame, so nothing outside this file can reach in and nothing here has to
-- trust what a frame answers for a key it was never given. Weak, so the table
-- holds no frame alive -- not that anything in WoW ever lets one go.
local skins = setmetatable({}, { __mode = "k" })

--- Paints a frame as a rounded box. The two textures are created on the first
--- call and only recoloured after that, so this is cheap enough to call from a
--- hover handler, which is where most calls come from.
---
--- The radius counts on the first call only. Nothing changes its corners later.
local function StyleFrame(frame, bg, border, radius)
    local skin = skins[frame]

    if not skin then
        local shape = ROUND[radius or 5] or ROUND[5]

        skin = {
            fill = frame:CreateTexture(nil, "BACKGROUND"),
            edge = frame:CreateTexture(nil, "BORDER"),
        }

        Slice(skin.fill, shape.file, shape.margin)
        Slice(skin.edge, shape.file .. "-border", shape.margin)

        skins[frame] = skin
    end

    bg     = bg     or C.bg
    border = border or C.border
    skin.fill:SetVertexColor(bg[1], bg[2], bg[3], bg[4] or 1.0)
    skin.edge:SetVertexColor(border[1], border[2], border[3], border[4] or 1.0)
end

local CLEAR = { 0, 0, 0, 0 }

--- The same for the tabs, which draw their own boxes and segments. Takes the
--- names the rest of this file's public functions take, or a colour table.
--- @param alpha number|nil for the fill only -- "the accent, but faint"
function UI.SkinFrame(frame, bg, border, radius, alpha)
    local fill = bg and Resolve(bg) or CLEAR

    if alpha then
        fill = { fill[1], fill[2], fill[3], alpha }
    end

    StyleFrame(frame, fill, border and Resolve(border) or CLEAR, radius)
end

--- A filled circle in one colour: the ring behind the addon icon, the dot in
--- front of a specialisation's name, the one that marks the active profile.
--- @param color string|table a palette name or a colour
function UI.CreateDot(parent, size, color, layer)
    local dot = parent:CreateTexture(nil, layer or "ARTWORK")
    dot:SetTexture(MEDIA .. "circle.tga")
    dot:SetSize(size, size)

    function dot:SetColor(value)
        local c = Resolve(value)
        self:SetVertexColor(c[1], c[2], c[3], c[4] or 1.0)
    end

    dot:SetColor(color or "accent")

    return dot
end

--- Cuts a texture to a circle. The mask is the same circle the dots are drawn
--- with; a mask reads its alpha, and outside the file's edges there is none.
function UI.MakeRound(texture, owner)
    if not owner.CreateMaskTexture then
        return
    end

    local mask = owner:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "circle.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end

-- The addon's own font since 2.0: Titillium Web Bold, shipped in Media/Fonts
-- under the SIL Open Font License, whose text sits next to it.
--
-- Latin only. The client's default font is a different file per locale for
-- exactly that reason, so on a client whose language is not written in Latin
-- script the panel keeps the client's font -- there, spell and specialisation
-- names arrive in that script and would draw as empty boxes.
local UI_FONT = "Interface\\AddOns\\PriestAssist\\Media\\Fonts\\TitilliumWeb-Bold.ttf"

local NON_LATIN_LOCALE = { ruRU = true, koKR = true, zhCN = true, zhTW = true }

local function ClientFont()
    return select(1, GameFontNormal:GetFont())
end

local function GetFont()
    if GetLocale and NON_LATIN_LOCALE[GetLocale()] then
        return ClientFont()
    end

    return UI_FONT
end

--- SetFont answers whether it worked, and a font string without a font throws
--- on the first SetText. The file can be missing for an ordinary reason: the
--- client only finds files that existed when it started, so an update unpacked
--- while the game runs has the Lua but not the font until the next restart.
local function ApplyFont(widget, size, flags)
    if not widget:SetFont(GetFont(), size, flags) then
        widget:SetFont(ClientFont(), size, flags)
    end
end

-- The client's default fonts carry no Cyrillic glyphs, so a player from a
-- Russian realm draws as a row of empty boxes on a Western client. The font API
-- has no fallback chain, so the choice has to be made per string: text in a
-- script the panel's font cannot draw switches to Arial Narrow, which does
-- cover Cyrillic and ships with every client. Latin text keeps the panel's own
-- font, so nothing changes for the common case.
local GLYPH_FALLBACK_FONT = "Fonts\\ARIALN.TTF"

-- "Cannot draw" used to mean any byte outside ASCII, and that caught "Jäger"
-- and "Zerstörung" too: on a German client a line changed font for the sake of
-- one umlaut. Latin-1 -- umlauts, accents, the sharp s -- is in the panel's
-- font and in every font the client ships, and so are the dashes and curly
-- quotes, so neither counts as foreign. In UTF-8 Latin-1 starts with \194 or
-- \195 and that punctuation with \226\128; a lead byte from \196 up, once the
-- punctuation is out of the way, is a script that needs the other font.
local function NeedsGlyphFallback(text)
    return text:gsub("\226\128[\128-\191]", ""):find("[\196-\255]") ~= nil
end

-- Arial Narrow covers Latin and Cyrillic and nothing further east. On a Korean
-- or Chinese client the names met are written in Hangul or Han, the client's
-- own font is the one that draws them, and switching away from it is what
-- would turn them into empty boxes.
local CLIENT_FONT_DRAWS_NAMES = { koKR = true, zhCN = true, zhTW = true }

--- The panel's font at another size, for a string made elsewhere: the config
--- panel's title is created by UI.CreateHeaderedFrame at the size every window
--- uses and is larger there.
function UI.SetFontSize(widget, size)
    ApplyFont(widget, size, nil)
end

function UI.ApplyGlyphFallback(widget, text)
    if not (widget and widget.GetFont and widget.SetFont) then
        return text
    end

    if GetLocale and CLIENT_FONT_DRAWS_NAMES[GetLocale()] then
        return text
    end

    local font, size, flags = widget:GetFont()

    if type(text) == "string" and NeedsGlyphFallback(text) then
        if font ~= GLYPH_FALLBACK_FONT then
            widget.paBaseFont = font
            -- EditBox rejects a nil flags argument, unlike FontString.
            widget:SetFont(GLYPH_FALLBACK_FONT, size, flags or "")
        end
    elseif widget.paBaseFont then
        widget:SetFont(widget.paBaseFont, size, flags or "")
        widget.paBaseFont = nil
    end

    return text
end

-- Somebody who wants to know about every piece of text a widget is built with.
-- The config panel sets this while it builds its tabs, to index them for the
-- search, and clears it again. Nil the rest of the time.
local labelSink = nil

function UI.SetLabelSink(callback)
    labelSink = callback
end

local function NewFS(parent, text, color, size, flags, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    ApplyFont(fs, size or 12, flags)
    fs:SetText(L(text) or "")

    if labelSink and type(text) == "string" and text ~= "" then
        labelSink(L(text), parent)
    end

    local listening = false

    --- Remembers the name, not the colour, so a string painted in the accent
    --- can be painted again when the accent changes. The listener is added the
    --- first time that is needed and repaints whatever name is current by then,
    --- which is why a string that went from accent back to "text" stays there.
    function fs:SetColor(n)
        self._color = n

        local ct = Resolve(n)
        self:SetTextColor(ct[1], ct[2], ct[3], ct[4] or 1.0)

        if not listening and FollowsAccent(n) then
            listening = true

            UI.OnAccentChanged(function()
                if FollowsAccent(self._color) then
                    self:SetColor(self._color)
                end
            end)
        end
    end

    fs:SetColor(color or "text")

    -- For anything that can contain a player name.
    function fs:SetTextSafe(value)
        self:SetText(UI.ApplyGlyphFallback(self, value))
    end
    return fs
end

local function BaseColor(colorName)
    local base = (type(colorName) == "string") and colorName:gsub("_transparent$", "") or colorName
    return UI.GetColorRGB(base)
end

-- ─── UI.CreateFrame ───────────────────────────────────────────────────────────

function UI.CreateFrame(parent, name, width, height, template)
    local f = CreateFrame("Frame", name, parent or UIParent, template)
    if width and height then f:SetSize(width, height) end
    f.Raise = f.Raise or function(self)
        self:SetFrameLevel((self:GetFrameLevel() or 1) + 10)
    end
    return f
end

-- ─── UI.CreateFontString ──────────────────────────────────────────────────────

function UI.CreateFontString(parent, text, color, font, layer)
    local size, flags
    -- A number is a size. The names cover what the panel had until 2.0; the
    -- window title, the line under the tabs and the card titles are sizes of
    -- their own and would each need a name used exactly once.
    if     type(font) == "number"                                     then size = font
    elseif font == "FONT_TITLE"  or font == "AF_FONT_TITLE"          then size = 13
    elseif font == "FONT_OUTLINE" or font == "AF_FONT_OUTLINE"        then size, flags = 12, "OUTLINE"
    elseif font == "FONT_SMALL"  or font == "AF_FONT_SMALL"           then size = 11
    elseif font == "FONT_HEADER" or font == "AF_FONT_TOOLTIP_HEADER"  then size, flags = 14, "OUTLINE"
    else                                                                     size = 12
    end
    return NewFS(parent, text, color, size, flags, layer)
end

-- ─── UI.CloseDropdown ─────────────────────────────────────────────────────────

function UI.CloseDropdown()
    if openDropdown and openDropdown.list then
        openDropdown.list:Hide()
    end
    openDropdown = nil
end

-- ─── UI.CreateButton ──────────────────────────────────────────────────────────

function UI.CreateButton(parent, text, color, width, height)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width or 120, height or 22)

    btn.text = NewFS(btn, text, "text", 12)
    btn.text:SetPoint("CENTER")

    btn._hovered = false

    -- One place decides what the button looks like, from the two things that
    -- can differ: whether the mouse is on it, and whether it has a box at all.
    --
    -- Hovering used to turn the label into the accent colour. With a rounded
    -- edge to recolour instead, the label holds still and the outline answers.
    local function Paint(self)
        if self._isTransp then
            StyleFrame(self, self._hovered and C.bgHover or CLEAR, CLEAR)
        elseif self._hovered then
            local r, g, b = BaseColor(self._color)
            StyleFrame(self, C.bgHover, { r, g, b, 1.0 })
        else
            StyleFrame(self, C.bgWidget, C.border)
        end
    end

    --- "<name>_transparent" is a button without a box until it is hovered:
    --- the rows of a dropdown list.
    function btn:SetColor(colorName)
        self._color    = colorName
        self._isTransp = type(colorName) == "string" and colorName:find("_transparent$") ~= nil
        Paint(self)
    end

    function btn:SetOnClick(cb) self:SetScript("OnClick", cb) end

    -- Icon + label stay centred as a pair.
    function btn:SetIcon(texture, size)
        size = size or 16

        if not self.icon then
            self.icon = self:CreateTexture(nil, "ARTWORK")
        end

        self.icon:SetTexture(texture)
        self.icon:SetSize(size, size)

        self.text:ClearAllPoints()
        self.text:SetPoint("CENTER", self, "CENTER", (size + 6) / 2, 0)

        self.icon:ClearAllPoints()
        self.icon:SetPoint("RIGHT", self.text, "LEFT", -6, 0)
        self.icon:Show()
    end

    btn:SetScript("OnEnter", function(self)
        self._hovered = true
        Paint(self)
    end)
    btn:SetScript("OnLeave", function(self)
        self._hovered = false
        Paint(self)
    end)

    -- A button that is hidden while the mouse is on it never gets OnLeave, and
    -- would come back still lit: every row of a dropdown list, on every pick.
    btn:SetScript("OnHide", function(self)
        self._hovered = false
        Paint(self)
    end)

    btn:SetColor(color or "accent")

    return btn
end

-- ─── UI.CreateCheckButton ─────────────────────────────────────────────────────

local CHECK_BOX_W     = 18
local CHECK_LABEL_GAP = 9

function UI.CreateCheckButton(parent, label, onCheck)
    -- Sized to its own label at the end of this function, so the width below is
    -- only what the frame holds until then.
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(240, 22)

    local box = CreateFrame("Frame", nil, container)
    box:SetSize(CHECK_BOX_W, CHECK_BOX_W)
    box:SetPoint("LEFT", 0, 0)

    -- A tick on a filled box since 2.0; it was a smaller square inside an empty
    -- one. Still called `fill` and still what checkedTexture points at, since
    -- "shown means ticked" is what both names promise.
    local fill = box:CreateTexture(nil, "OVERLAY")
    fill:SetPoint("TOPLEFT",     box, "TOPLEFT",     2, -2)
    fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -2,  2)
    fill:SetTexture(MEDIA .. "check.tga")
    fill:Hide()

    container.checkedTexture   = fill
    container.highlightTexture = nil
    container._checked         = false

    local hovered = false

    -- Ticked, the box is the accent and the tick is whatever reads on it.
    -- Unticked, it is an empty field whose outline lights up under the mouse.
    local function Paint()
        if container._checked then
            StyleFrame(box, C.accentFill, C.accentFill, 3)
            fill:SetVertexColor(C.onAccent[1], C.onAccent[2], C.onAccent[3], 1.0)
            fill:Show()
        else
            StyleFrame(box, C.bgInput, hovered and Resolve("accent") or C.border, 3)
            fill:Hide()
        end
    end

    Paint()
    UI.OnAccentChanged(Paint)

    local lbl = NewFS(container, label, "text", 13)
    lbl:SetPoint("LEFT", box, "RIGHT", CHECK_LABEL_GAP, 0)
    lbl:SetJustifyH("LEFT")
    container.label = lbl

    -- For labels that are only known at runtime, such as the name of whichever
    -- racial this character happens to have. Re-measured, or the widget would
    -- keep the clickable area of whatever it said before.
    function container:SetLabel(text)
        self.label:SetText(L(text) or "")
        self:FitToLabel()
    end

    local hit = CreateFrame("Button", nil, container)
    hit:SetPoint("TOPLEFT",     container, "TOPLEFT",     0, 0)
    hit:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)

    local function Apply(v)
        container._checked = v
        Paint()
    end

    function container:SetChecked(v) Apply(v and true or false) end
    function container:GetChecked()  return container._checked   end

    --- The clickable area is the box plus its label, and nothing beyond it.
    ---
    --- Until 1.10 it was a 240px container with the hit rect stretched 180px
    --- further right, so that a long label stayed clickable. Both numbers were
    --- guesses and neither had anything to do with the text, which left every
    --- checkbox 420 pixels wide however short its label. Two of them in columns
    --- 274 apart -- the General tab -- meant the left one swallowed every click
    --- meant for the right one, its box included. Where nothing sat alongside,
    --- the same 420px turned empty panel into a toggle.
    ---
    --- Measuring has no number in it that can be wrong. GetStringWidth is the
    --- rendered width, so it also follows the client's font and locale.
    function container:FitToLabel()
        local text = self.label:GetStringWidth() or 0

        self:SetWidth(CHECK_BOX_W + CHECK_LABEL_GAP + math.max(text, 1))
    end

    --- A deliberately wider target than the label needs, for a checkbox that
    --- should fill its column rather than end where its text does.
    function container:SetClickWidth(width)
        self:SetWidth(width)
    end

    --- Greyed out and unclickable, for a setting that exists but has nothing to
    --- act on. The hit area is a local button, so this is the only way in from
    --- outside; without it a disabled checkbox would still toggle itself.

    function container:SetEnabled(enabled)
        enabled = enabled ~= false
        self._enabled = enabled
        self:SetAlpha(enabled and 1.0 or 0.4)
        hit:EnableMouse(enabled)
    end

    function container:IsEnabled() return self._enabled ~= false end

    hit:SetScript("OnClick", function()
        local s = not container._checked
        Apply(s)
        if onCheck then onCheck(s) end
    end)
    hit:SetScript("OnEnter", function()
        hovered = true
        Paint()

        -- Hooking would mean one more handler per call; the check is cheaper.
        if container._tooltipSpell and GameTooltip and GameTooltip.SetSpellByID then
            GameTooltip:SetOwner(container, "ANCHOR_RIGHT")

            if pcall(GameTooltip.SetSpellByID, GameTooltip, container._tooltipSpell) then
                GameTooltip:Show()
            else
                GameTooltip:Hide()
            end
        end
    end)
    hit:SetScript("OnLeave", function()
        hovered = false
        Paint()

        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    --- Shows the spell's own tooltip while the row is hovered. Pass nil to stop.
    function container:SetTooltipSpell(spellID)
        self._tooltipSpell = spellID
    end

    container:HookScript("OnShow", Paint)

    container:FitToLabel()

    return container
end

-- ─── UI.CreateSlider ──────────────────────────────────────────────────────────

function UI.CreateSlider(parent, text, width, low, high, step, isPercentage, showLowHighText)
    local W   = width or 300
    local s   = (step and step > 0) and step or 1
    local sl  = CreateFrame("Frame", nil, parent)
    sl:SetSize(W, 16)

    local _value = low
    local _cb    = nil

    -- Track bar
    sl.track = sl:CreateTexture(nil, "BACKGROUND")
    sl.track:SetPoint("LEFT",  0, 0)
    sl.track:SetPoint("RIGHT", 0, 0)
    sl.track:SetHeight(5)
    sl.track:SetColorTexture(C.bgInput[1], C.bgInput[2], C.bgInput[3], 1.0)

    -- Filled portion (left of thumb). Solid since 2.0: at the 5% it used to
    -- have, the bar said nothing about where the value sits.
    sl.highlight = sl:CreateTexture(nil, "ARTWORK")
    sl.highlight:SetPoint("LEFT", 0, 0)
    sl.highlight:SetHeight(5)
    sl.highlight.SetColor = function(self, color)
        local ct = type(color) == "table" and color or Resolve(color)
        self:SetColorTexture(ct[1], ct[2], ct[3], ct[4] or 1.0)
    end

    local function PaintHighlight()
        sl.highlight:SetColor("accent")
    end

    PaintHighlight()
    UI.OnAccentChanged(PaintHighlight)

    -- Thumb (visual only). A white disc on every accent: the filled bar
    -- already carries the colour, and white is the one thing that shows on all
    -- four of them.
    sl.thumb = CreateFrame("Frame", nil, sl)
    sl.thumb:SetSize(16, 16)

    local disc = sl.thumb:CreateTexture(nil, "OVERLAY")
    disc:SetAllPoints()
    disc:SetTexture(MEDIA .. "circle.tga")

    sl.thumb.SetColor = function(_, color)
        local ct = type(color) == "table" and color or Resolve(color)
        disc:SetVertexColor(ct[1], ct[2], ct[3], ct[4] or 1.0)
    end

    -- Label left and value right, on one line above the bar. The value sits
    -- in a small field of its own, which is what tells it apart from a label.
    --
    -- The two range ends that stood under the bar until 2.0 are gone, and
    -- `showLowHighText` with them: callers still pass it, nothing reads it.
    -- The thumb's position says where in the range the value is, and the
    -- field says what it is.
    local valueBox = CreateFrame("Frame", nil, sl)
    valueBox:SetSize(46, 22)
    valueBox:SetPoint("BOTTOMRIGHT", sl, "TOPRIGHT", 0, 5)
    StyleFrame(valueBox, C.bgInput, C.border, 5)

    sl.valueText = NewFS(valueBox, "", "text", 12)
    sl.valueText:SetPoint("CENTER", 0, 0)

    -- White since 2.0, like the label above a dropdown. Both were the accent.
    sl.label = UI.CreateFontString(sl, text or "", "text", "FONT_TITLE")
    sl.label:SetPoint("LEFT", sl, "TOPLEFT", 0, 16)

    local function UpdateVisual(v)
        local frac = (high > low) and ((v - low) / (high - low)) or 0
        local px   = W * frac
        sl.highlight:SetWidth(math.max(0, px))
        sl.thumb:ClearAllPoints()
        sl.thumb:SetPoint("CENTER", sl, "LEFT", px, 0)
        sl.valueText:SetText(isPercentage and string.format("%d%%", v) or tostring(v))
    end

    -- Convert cursor screen-pixel X → value, clamped to [low, high] and snapped to step
    local function MouseToValue()
        local curX  = GetCursorPosition() / sl:GetEffectiveScale()
        local left  = sl:GetLeft() or 0
        local frac  = math.max(0, math.min(1, (curX - left) / W))
        local raw   = low + frac * (high - low)
        raw = math.floor((raw / s) + 0.5) * s
        return math.max(low, math.min(high, raw))
    end

    -- Invisible Button covering the whole track (handles all mouse input)
    local hit = CreateFrame("Button", nil, sl)
    hit:SetAllPoints(sl)
    hit:EnableMouse(true)
    hit:EnableMouseWheel(true)

    hit:SetScript("OnMouseDown", function(_, btn)
        if btn ~= "LeftButton" then return end
        _value = MouseToValue()
        UpdateVisual(_value)
        if _cb then _cb(_value) end
        -- Track drag every frame until mouse released
        hit:SetScript("OnUpdate", function()
            local v = MouseToValue()
            if v ~= _value then
                _value = v
                UpdateVisual(_value)
                if _cb then _cb(_value) end
            end
        end)
    end)

    hit:SetScript("OnMouseUp", function(_, btn)
        if btn == "LeftButton" then
            hit:SetScript("OnUpdate", nil)
        end
    end)

    local function WheelStep(delta)
        _value = math.max(low, math.min(high, _value + s * delta))
        UpdateVisual(_value)
        if _cb then _cb(_value) end
    end

    hit:SetScript("OnMouseWheel", function(_, delta) WheelStep(delta) end)
    -- Config.lua calls EnableMouseWheel on the returned frame, so forward it too
    sl:SetScript("OnMouseWheel", function(_, delta) WheelStep(delta) end)

    function sl:SetValue(v)
        _value = math.max(low, math.min(high, v))
        UpdateVisual(_value)
    end
    function sl:GetValue() return _value end
    function sl:SetOnValueChanged(cb) _cb = cb end

    UpdateVisual(_value)
    return sl
end

-- ─── UI.CreateDropdown ────────────────────────────────────────────────────────

function UI.CreateDropdown(parent, width, maxSlots)
    local dd = UI.CreateFrame(parent, nil, width or 300, 28)
    dd.maxSlots     = maxSlots or 8
    dd.items        = {}
    dd.offset       = 0
    dd.selectedValue = nil

    -- Anchored on both sides rather than given a width, so the button is the
    -- dropdown's width by construction and cannot drift from it.
    --
    -- It carried its own copy of `width` until 1.10. Identical at build, and
    -- nothing resized a dropdown afterwards, so the two never disagreed -- but
    -- dd:SetWidth() moved the frame and left the button where it was, which
    -- looks like it worked until you open the list. The spec selector needs a
    -- width that follows its labels, and the dropdown beside it has to give
    -- that width back.
    dd.button = UI.CreateButton(dd, "", "accent_hover", width or 300, 28)
    dd.button:SetPoint("TOPLEFT", 0, 0)
    dd.button:SetPoint("TOPRIGHT", 0, 0)
    dd.button.text:ClearAllPoints()
    dd.button.text:SetPoint("LEFT", 10, 0)
    dd.button.text:SetJustifyH("LEFT")

    do
        local ANG = math.rad(45)
        local AS  = 7
        local XO  = AS * math.cos(ANG) * 0.5  -- ~2.47
        dd.arrowA = dd.button:CreateTexture(nil, "OVERLAY")
        dd.arrowA:SetSize(AS, 1.5)
        dd.arrowA:SetPoint("CENTER", dd.button, "RIGHT", -12 - XO, 0)
        dd.arrowA:SetColorTexture(C.textDim[1], C.textDim[2], C.textDim[3], 1.0)
        dd.arrowA:SetRotation(-ANG)
        dd.arrowB = dd.button:CreateTexture(nil, "OVERLAY")
        dd.arrowB:SetSize(AS, 1.5)
        dd.arrowB:SetPoint("CENTER", dd.button, "RIGHT", -12 + XO, 0)
        dd.arrowB:SetColorTexture(C.textDim[1], C.textDim[2], C.textDim[3], 1.0)
        dd.arrowB:SetRotation(ANG)
    end

    dd.list = UI.CreateFrame(UIParent, nil, width or 300, dd.maxSlots * 22 + 4)
    dd.list:SetFrameStrata("TOOLTIP")
    dd.list:SetClampedToScreen(true)

    -- Parented to UIParent rather than to the panel, so the panel's own mouse
    -- handling does not cover it: an open list can hang past the panel's edge,
    -- and a click on its padding or between two entries would otherwise land in
    -- the world behind it.
    dd.list:EnableMouse(true)

    -- Opaque, unlike the window: the list hangs over whatever is below the
    -- dropdown, and 2% of somebody else's label showing through reads as dirt.
    StyleFrame(dd.list, C.bgPanel, C.border)
    dd.list:Hide()

    dd.buttons = {}

    local function Refresh()
        for i, btn in ipairs(dd.buttons) do
            local item = dd.items[dd.offset + i]
            if item then
                btn.itemValue = item.value
                btn.text:SetText(L(item.text))
                btn:Show()
            else
                btn.itemValue = nil
                btn:Hide()
            end
        end
    end

    for i = 1, dd.maxSlots do
        -- Both sides again, and for the same reason as dd.button: this was the
        -- third place holding a copy of `width`, and the one I missed when the
        -- other two were fixed. The list took its width at open, the rows kept
        -- the one from login, and the highlight under the cursor ran past the
        -- right edge of the list it was inside.
        local itemBtn = UI.CreateButton(dd.list, "", "accent_transparent", (width or 300) - 4, 20)
        itemBtn:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 22)
        itemBtn:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * 22)
        itemBtn.text:ClearAllPoints()
        itemBtn.text:SetPoint("LEFT", 8, 0)
        itemBtn.text:SetJustifyH("LEFT")

        itemBtn:SetOnClick(function(self)
            local value = self.itemValue
            if value == nil then return end
            dd.selectedValue = value
            for _, item in ipairs(dd.items) do
                if item.value == value then
                    dd.button.text:SetText(L(item.text))
                    break
                end
            end
            UI.CloseDropdown()
            if dd._onSelect then dd._onSelect(value) end
        end)

        dd.buttons[i] = itemBtn
    end

    dd.list:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = math.max(0, #dd.items - dd.maxSlots)
        dd.offset = math.max(0, math.min(maxOff, dd.offset - delta))
        Refresh()
    end)
    dd.list:EnableMouseWheel(true)

    function dd:SetLabel(text, colorName)
        if not self.label then
            self.label = UI.CreateFontString(self, text or "", colorName or "text", "FONT_TITLE")
            self.label:SetPoint("BOTTOMLEFT", self.button, "TOPLEFT", 0, 7)
        end
        self.label:SetText(L(text) or "")
        self.label:SetColor(colorName or "text")
    end

    function dd:SetItems(items)
        self.items  = items or {}
        self.offset = 0
        local visible = math.min(#self.items, self.maxSlots)
        self.list:SetHeight(math.max(1, visible) * 22 + 4)
        Refresh()
        if self.selectedValue ~= nil then
            self:SetSelectedValue(self.selectedValue)
        elseif self.items[1] then
            self.button.text:SetText(L(self.items[1].text))
        else
            self.button.text:SetText("")
        end
    end

    function dd:SetOnSelect(cb)      self._onSelect = cb end
    function dd:SetSelectedValue(v)
        self.selectedValue = v
        for _, item in ipairs(self.items) do
            if item.value == v then
                self.button.text:SetText(L(item.text))
                return
            end
        end
    end

    dd.button:SetOnClick(function()
        if openDropdown == dd then
            UI.CloseDropdown()
            return
        end
        UI.CloseDropdown()
        dd.list:ClearAllPoints()
        -- Taken at open rather than at build, for the same reason the button is
        -- anchored instead of sized: the dropdown may be narrower now than it
        -- was at login.
        --
        -- The scale for the same reason the list is not a child: it hangs off
        -- UIParent and inherits nothing from the window. Without this a window
        -- drawn at 80% opens its lists at full size and a quarter too wide.
        local own, screen = dd:GetEffectiveScale(), UIParent:GetEffectiveScale()

        if type(own) == "number" and type(screen) == "number" and own > 0 and screen > 0 then
            dd.list:SetScale(own / screen)
        end

        dd.list:SetWidth(dd:GetWidth())
        dd.list:SetPoint("TOPLEFT", dd.button, "BOTTOMLEFT", 0, -2)
        dd.list:SetFrameLevel((dd:GetFrameLevel() or 1) + 50)
        Refresh()
        dd.list:Show()
        openDropdown = dd
    end)

    return dd
end

-- ─── UI.CreateEditBox ─────────────────────────────────────────────────────────
-- Multi-line, scrollable text field styled like the rest of the panel.
-- Commits on focus loss (Escape clears focus); Enter inserts a newline.

function UI.CreateEditBox(parent, width, height)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(width or 200, height or 100)
    StyleFrame(container, C.bgInput, C.border)

    container._accent = "accent"

    container.label = NewFS(container, "", "text", 12)
    container.label:SetPoint("BOTTOMLEFT", container, "TOPLEFT", 0, 6)
    container.label:Hide()

    local scroll = CreateFrame("ScrollFrame", nil, container)
    scroll:SetPoint("TOPLEFT",     container, "TOPLEFT",      7, -7)
    scroll:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -7,  7)
    scroll:EnableMouseWheel(true)

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    -- EditBox:SetFont rejects a nil flags argument, unlike FontString:SetFont.
    ApplyFont(editBox, 12, "")
    editBox:SetTextColor(C.text[1], C.text[2], C.text[3], 1.0)
    editBox:SetJustifyH("LEFT")
    editBox:SetJustifyV("TOP")
    editBox:SetTextInsets(0, 0, 0, 0)
    editBox:SetSize(math.max(1, (width or 200) - 14), math.max(1, (height or 100) - 14))
    scroll:SetScrollChild(editBox)

    container.editBox = editBox
    container.scroll  = scroll

    -- Keep the edit box as wide as the viewport so text wraps correctly.
    scroll:SetScript("OnSizeChanged", function(self, w)
        if w and w > 0 then
            editBox:SetWidth(w)
        end
    end)

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        local value = (self:GetVerticalScroll() or 0) - delta * 18
        if value < 0 then
            value = 0
        elseif value > range then
            value = range
        end
        self:SetVerticalScroll(value)
    end)

    -- Clicking anywhere in the box focuses the text field.
    container:EnableMouse(true)
    container:SetScript("OnMouseDown", function()
        editBox:SetFocus()
    end)

    editBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    editBox:SetScript("OnEditFocusGained", function()
        local r, g, b = BaseColor(container._accent)
        StyleFrame(container, C.bgInput, { r, g, b, 1.0 })
    end)

    editBox:SetScript("OnEditFocusLost", function(self)
        StyleFrame(container, C.bgInput, C.border)
        if container._onCommit then
            container._onCommit(self:GetText())
        end
    end)

    editBox:SetScript("OnTextChanged", function(self, userInput)
        if container._onTextChanged then
            container._onTextChanged(self:GetText(), userInput)
        end
    end)

    function container:SetAccent(colorName)
        self._accent = colorName or "accent"
    end

    function container:SetLabel(text, color)
        self.label:SetText(L(text) or "")
        if color then self.label:SetColor(color) end
        self.label:SetShown((text or "") ~= "")
    end

    function container:SetText(text)
        editBox:SetText(text or "")
        editBox:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
    end

    function container:GetText()
        return editBox:GetText()
    end

    function container:SetMaxLetters(count)
        editBox:SetMaxLetters(count or 0)
    end

    function container:IsFocused()
        return editBox:HasFocus()
    end

    function container:ClearFocus()
        editBox:ClearFocus()
    end

    function container:SetOnCommit(callback)
        self._onCommit = callback
    end

    function container:SetOnTextChanged(callback)
        self._onTextChanged = callback
    end

    return container
end

-- ─── UI.CreateSearchBox ───────────────────────────────────────────────────────
-- One line you type into, with a hint while it is empty and a cross to empty
-- it again. Reports on every keystroke: a search is a filter, not a form.

function UI.CreateSearchBox(parent, width, height, placeholder)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(width or 200, height or 22)
    StyleFrame(container, C.bgWidget, C.border)

    local editBox = CreateFrame("EditBox", nil, container)
    editBox:SetPoint("TOPLEFT",     container, "TOPLEFT",      8, -1)
    editBox:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -22, 1)
    editBox:SetAutoFocus(false)
    ApplyFont(editBox, 12, "")
    editBox:SetTextColor(C.text[1], C.text[2], C.text[3], 1.0)
    editBox:SetTextInsets(0, 0, 0, 0)
    container.editBox = editBox

    local hint = NewFS(container, placeholder or "Search...", "textDim", 12)
    hint:SetPoint("LEFT", container, "LEFT", 8, 0)

    -- The cross, drawn the way the window's close button is.
    local clear = CreateFrame("Button", nil, container)
    clear:SetSize(18, 18)
    clear:SetPoint("RIGHT", container, "RIGHT", -2, 0)
    clear:Hide()

    for _, angle in ipairs({ math.pi / 4, -math.pi / 4 }) do
        local line = clear:CreateTexture(nil, "OVERLAY")
        line:SetSize(8, 1.5)
        line:SetPoint("CENTER", clear, "CENTER", 0, 0)
        line:SetColorTexture(C.textDim[1], C.textDim[2], C.textDim[3], 1.0)
        line:SetRotation(angle)
    end

    local function Changed(text)
        hint:SetShown(text == "")
        clear:SetShown(text ~= "")

        if container._onChanged then
            container._onChanged(text)
        end
    end

    --- Also for a caller: SetText on an edit box fires OnTextChanged in the
    --- client, so this would run twice there, and Changed is written so that
    --- twice is the same as once.
    function container:SetText(text)
        editBox:SetText(text or "")
        Changed(text or "")
    end

    function container:GetText()
        return editBox:GetText() or ""
    end

    function container:ClearFocus()
        editBox:ClearFocus()
    end

    function container:SetOnTextChanged(callback)
        self._onChanged = callback
    end

    clear:SetScript("OnClick", function()
        container:SetText("")
        editBox:ClearFocus()
    end)

    editBox:SetScript("OnTextChanged", function(self)
        Changed(self:GetText() or "")
    end)

    -- Escape empties the field first and only then lets go of it, so one
    -- press takes you back to the tab you were on.
    editBox:SetScript("OnEscapePressed", function(self)
        container:SetText("")
        self:ClearFocus()
    end)
    editBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    editBox:SetScript("OnEditFocusGained", function()
        local r, g, b = BaseColor("accent")
        StyleFrame(container, C.bgWidget, { r, g, b, 1.0 })
    end)
    editBox:SetScript("OnEditFocusLost", function()
        StyleFrame(container, C.bgWidget, C.border)
    end)

    container:EnableMouse(true)
    container:SetScript("OnMouseDown", function() editBox:SetFocus() end)

    return container
end

-- ─── UI.CreateNotice ──────────────────────────────────────────────────────────
-- Boxed warning with an icon and one or more coloured lines. The height follows
-- the lines actually shown, so hiding one shrinks the box instead of leaving a
-- gap. Callers re-anchor whatever sits below it.

function UI.CreateNotice(parent, width, iconPath)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(width or 200, 40)

    local PAD = 10
    local ICON = 16
    local GAP = 8

    StyleFrame(box,
        { C.gold[1] * 0.12, C.gold[2] * 0.10, 0.04, 0.55 },
        { C.gold[1], C.gold[2], C.gold[3], 0.55 })

    box.icon = box:CreateTexture(nil, "ARTWORK")
    box.icon:SetSize(ICON, ICON)
    box.icon:SetPoint("TOPLEFT", box, "TOPLEFT", PAD, -PAD)

    if iconPath then
        box.icon:SetTexture(iconPath)
    end

    box.lines = {}

    -- entries: { { text = "...", color = "gold" }, ... }
    function box:SetLines(entries)
        local textLeft = PAD + ICON + GAP
        local textWidth = math.max(1, self:GetWidth() - textLeft - PAD)
        local offset = PAD
        local shown = 0

        for index, entry in ipairs(entries or {}) do
            local line = self.lines[index]

            if not line then
                line = NewFS(self, "", "text", 12)
                line:SetJustifyH("LEFT")
                line:SetJustifyV("TOP")
                line:SetSpacing(2)
                self.lines[index] = line
            end

            line:SetWidth(textWidth)
            line:SetText(entry.text or "")
            line:SetColor(entry.color or "gold")
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", self, "TOPLEFT", textLeft, -offset)
            line:Show()

            offset = offset + line:GetStringHeight() + GAP
            shown = index
        end

        for index = shown + 1, #self.lines do
            self.lines[index]:Hide()
        end

        -- Last gap is not needed below the final line.
        local height = (shown > 0) and (offset - GAP + PAD) or 0
        self:SetHeight(math.max(ICON + PAD * 2, height))
        self.icon:SetShown(shown > 0)

        return shown
    end

    return box
end

-- ─── UI.CreateCopyBox ─────────────────────────────────────────────────────────
-- Single-line, read-only text field used to hand out URLs, since WoW addons
-- cannot open a browser. The player selects the text and copies it.

--- A read-only box whose contents can be selected and copied.
--- @param multiline boolean several lines, selected as one block -- for an
---        example somebody is meant to paste somewhere else in full
function UI.CreateCopyBox(parent, width, height, multiline)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(width or 200, height or 24)
    StyleFrame(container, C.bgInput, C.border)

    container._value = ""

    local editBox = CreateFrame("EditBox", nil, container)
    editBox:SetPoint("TOPLEFT",     container, "TOPLEFT",      7, -1)
    editBox:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -7,  1)
    editBox:SetAutoFocus(false)

    if multiline then
        editBox:SetMultiLine(true)
    end

    ApplyFont(editBox, 12, "")
    editBox:SetTextColor(C.text[1], C.text[2], C.text[3], 1.0)
    editBox:SetTextInsets(0, 0, 0, 0)

    container.editBox = editBox

    editBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    -- On a multi-line box Enter would insert a newline, which the read-only
    -- guard below would then snap back -- clearing focus is the sane response.
    editBox:SetScript("OnEnterPressed",  function(self) self:ClearFocus() end)

    -- Read-only: typing snaps the value straight back.
    editBox:SetScript("OnTextChanged", function(self, userInput)
        if userInput and self:GetText() ~= container._value then
            self:SetText(container._value)
            self:HighlightText()
        end
    end)

    function container:SetValue(text)
        self._value = text or ""
        editBox:SetText(self._value)
        editBox:SetCursorPosition(0)
    end

    function container:Focus()
        editBox:SetFocus()
        editBox:HighlightText()
    end

    function container:ClearFocus()
        editBox:ClearFocus()
    end

    container:EnableMouse(true)
    container:SetScript("OnMouseDown", function(self) self:Focus() end)

    return container
end

-- ─── UI.CreateHeaderedFrame ───────────────────────────────────────────────────

function UI.CreateHeaderedFrame(parent, name, title, width, height, frameStrata, frameLevel)
    local TITLE_H = 34

    local frame = CreateFrame("Frame", name, parent or UIParent)
    frame:SetSize(width or 460, height or 700)
    frame:SetFrameStrata(frameStrata or "DIALOG")
    frame:SetFrameLevel(frameLevel or 10)
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)

    -- Without this the window is see-through to the mouse. Being drawn over the
    -- world stops nothing in WoW: a frame that does not take mouse input passes
    -- clicks straight to whatever is behind it, so clicking anywhere that is not
    -- a button targets the mob under the panel. Only the drag handle and the
    -- close button used to take input, which is why the whole body leaked.
    --
    -- Also what makes SetToplevel above do anything: raising on click needs the
    -- click to arrive in the first place.
    frame:EnableMouse(true)

    StyleFrame(frame, C.bg, C.border, 8)

    -- The title bar had its own lighter background and a 2px accent stripe
    -- along the top edge until 2.0. Both were rectangles, and a rectangle drawn
    -- into the corner of a rounded window pokes out of it. The bar is now the
    -- window's own surface, and what separates it is the line below.
    --
    -- Kept on the frame so a window with its own strip directly under the
    -- title -- the config panel and its tabs -- can hide it.
    local sep = frame:CreateTexture(nil, "ARTWORK")
    sep:SetPoint("TOPLEFT",  frame, "TOPLEFT",  1, -(TITLE_H + 1))
    sep:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -(TITLE_H + 1))
    sep:SetHeight(1)
    sep:SetColorTexture(C.separator[1], C.separator[2], C.separator[3], 1.0)
    frame.titleSeparator = sep

    -- Addon icon, left of the title. The title sits at x=36 and always has, so
    -- the gap was already there -- it just had nothing in it on every window
    -- except the config panel, which drew its own copy.
    --
    -- ns.ADDON_ICON_PATH comes from Data.lua, which loads after this file. That
    -- is fine: nothing here runs at load, only when a window is created.
    local icon = frame:CreateTexture(nil, "OVERLAY")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", frame, "TOPLEFT", 11, -(TITLE_H / 2) - 1)
    icon:SetTexture(ns.ADDON_ICON_PATH)
    frame.icon = icon

    -- Title text. White and two sizes up since 2.0; it was the accent colour.
    local titleFS = frame:CreateFontString(nil, "OVERLAY")
    ApplyFont(titleFS, 15, nil)
    titleFS:SetText(title or "")
    titleFS:SetTextColor(C.text[1], C.text[2], C.text[3], 1.0)
    titleFS:SetPoint("LEFT", frame, "TOPLEFT", 39, -(TITLE_H / 2) - 1)
    frame.title  = titleFS
    frame.header = frame

    -- Drag handle: only the title bar area is draggable, not the content
    local dragHandle = CreateFrame("Frame", nil, frame)
    dragHandle:SetPoint("TOPLEFT",  frame, "TOPLEFT",  0, 0)
    dragHandle:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    dragHandle:SetHeight(TITLE_H + 2)
    dragHandle:EnableMouse(true)
    dragHandle:SetFrameLevel((frame:GetFrameLevel() or 10) + 1)
    dragHandle:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" then frame:StartMoving() end
    end)
    dragHandle:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
    end)
    -- On the frame for a window whose title bar is not TITLE_H high.
    frame.dragHandle = dragHandle

    -- Close button: two crossed texture lines (font-independent), on a box
    -- that only appears under the mouse.
    local closeBtn = CreateFrame("Button", nil, frame)
    closeBtn:SetSize(24, 24)
    closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
    closeBtn:EnableMouse(true)
    closeBtn:SetFrameLevel((frame:GetFrameLevel() or 10) + 2)
    StyleFrame(closeBtn, CLEAR, CLEAR)

    local XS = 10
    local xl1 = closeBtn:CreateTexture(nil, "OVERLAY")
    xl1:SetSize(XS, 1.5)
    xl1:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
    xl1:SetColorTexture(C.textDim[1], C.textDim[2], C.textDim[3], 1.0)
    xl1:SetRotation(math.pi / 4)

    local xl2 = closeBtn:CreateTexture(nil, "OVERLAY")
    xl2:SetSize(XS, 1.5)
    xl2:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
    xl2:SetColorTexture(C.textDim[1], C.textDim[2], C.textDim[3], 1.0)
    xl2:SetRotation(-math.pi / 4)

    local xLines = { xl1, xl2 }
    closeBtn:SetScript("OnEnter", function(self)
        StyleFrame(self, C.bgHover, CLEAR)
        for _, t in ipairs(xLines) do t:SetColorTexture(1.0, 0.35, 0.35, 1.0) end
    end)
    closeBtn:SetScript("OnLeave", function(self)
        StyleFrame(self, CLEAR, CLEAR)
        for _, t in ipairs(xLines) do t:SetColorTexture(C.textDim[1], C.textDim[2], C.textDim[3], 1.0) end
    end)
    closeBtn:SetScript("OnClick", function() frame:Hide() end)
    frame.close = closeBtn

    -- frame:SetTitleColor went with 2.0. It painted the title and the stripe
    -- above it in the theme colour; the stripe is gone, and the title is the
    -- palette's text colour on every window. With an accent that follows the
    -- specialisation, a title in it would make the same window gold on one
    -- character and cyan on the next.

    function frame:SetTitleBackgroundColor(_) end

    if not frame.Raise then
        frame.Raise = function(self)
            self:SetFrameLevel((self:GetFrameLevel() or 1) + 10)
        end
    end

    return frame
end
