local _, ns = ...
local UI = ns.UI
local frames = ns.frames
local state = ns.state
local configControls = frames.configControls

-- ─── Panel layout constants ───────────────────────────────────────────────────
-- These mirror the measurements in UI.lua's CreateHeaderedFrame (TITLE_H=34).
-- Accent line (2px) + title bar (34px) + separator (1px) = content starts at y=-37.

-- Widened in 1.6 so the General tab's checkboxes fit in two columns without
-- shortening their labels. The Damage Gain table gets the difference too, which
-- gives the player column back the width the absolute-gain column cost it.
-- Raised from 600 in 1.10. The macro factory put one row per macro in the Macro
-- tab, and the widest of them -- Evangelism on a Discipline priest whose race
-- has an on-use racial -- carries a trinket dropdown plus "Power Infusion",
-- "Mouseover" and the racial's own name. That last one ran off the edge.
--
-- 670 rather than 620, because 620 was measured against the wrong row. That row
-- needs 632px of content and had 590. It is also the worst case that exists:
-- ns.RACIAL_SPELL_IDS holds four spells and "Ancestral Call" is the longest of
-- them, so nothing wider can appear -- in English. A locale whose translation
-- runs longer would clip again, and the fix then is the racial's icon alone
-- with the name in the tooltip, which it already has.
--
-- 960 since 2.0. The tabs are laid out as cards in two columns now, and a
-- column has to hold the longest checkbox label on the General tab with the
-- card's padding around it. Wider and lower rather than narrower and taller:
-- the old panel was within a few rows of the screen height at a UI scale of 1.
local W          = 960
-- Raised in 1.2: the Macro tab gained the profile selector and the announce
-- checkbox, which left the text field without usable height at 490.
-- Raised again in 1.6 for the current-target preview, then brought back down
-- once the General tab's checkboxes moved into two columns.
-- Raised from 640 in 1.8. The General tab gained the !pa top row and the Macro
-- tab the potion ordering checkbox, and both were already within a few pixels
-- of the footer. Two rows is 32px, so that is what the window grew by rather
-- than squeezing the macro text field a second time.
-- 728 in 2.0, where the window also went from 670 to 960 wide. The title bar,
-- the tab strip and the footer are each taller than they were, and the line
-- that says what a tab's settings apply to is new; together that is 60 more
-- than the old chrome before a tab has drawn anything. The Macro tab decides
-- the rest: three macro rows with the Voidform warning under them, and the
-- two cards below.
local H          = 728
local HEADER_END = 52   -- y-offset where header ends (px from panel top)
local TAB_H      = 34
-- The line under the tabs: "All profiles", "Profile: Raid / Shadow", or how
-- many cards a search found.
local SCOPE_H    = 32
local FOOTER_H   = 52
local PAD        = 16
-- The comment here read "488px" until 1.10, which was the answer for a panel
-- 518 wide. Everything since has been reasoned against a number that was two
-- window widths out of date.
local CONTENT_W  = W - 2 - PAD * 2   -- 926px

-- Cards. Two to a row with COL_GAP between them, or one across the whole
-- content; CARD_PAD is what a card keeps free around what it holds.
local COL_GAP    = 14
local CARD_PAD   = 14
local COL_W      = (CONTENT_W - COL_GAP) / 2   -- 456px
-- Above the title a card keeps a little less free than at its sides: the
-- title's own height already reads as space.
local CARD_TOP   = CARD_PAD - 2
-- Between two rows in a card, and what a row adds for the text a widget draws
-- above its own frame. See card:Row.
local ROW_GAPS   = { plain = 12, label = 33, slider = 40 }

-- y-offset of content frames from panel TOPLEFT
local CONTENT_Y = -(HEADER_END + TAB_H + SCOPE_H + 12)   -- -130

-- ─── Helpers ─────────────────────────────────────────────────────────────────

-- Spell icons have a border baked in; without this one sits inside ours.
local SPELL_ICON_TRIM = { 0.07, 0.93, 0.07, 0.93 }

-- Three answers in descending order of how much they say about the player:
-- their specialisation, their class, and -- when neither is known -- Power
-- Infusion itself, which at least says what the row is about.
--
-- The class icons live in one sheet addressed by texture coordinates, so this
-- has to set both the texture and the coords every time, or a class icon would
-- keep the trim from a spell icon shown a moment earlier.
local function SetPreviewIcon(texture, specIcon, classFile)
    if specIcon then
        texture:SetTexture(specIcon)
        texture:SetTexCoord(unpack(SPELL_ICON_TRIM))
        return
    end

    local coords = classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]

    if coords then
        texture:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        texture:SetTexCoord(unpack(coords))
        return
    end

    texture:SetTexture(ns.MACRO_ICON_ID)
    texture:SetTexCoord(unpack(SPELL_ICON_TRIM))
end

--- A short bar in the accent colour, the section's name, and a line to the
--- right edge.
---
--- The name was upper-cased until 2.0, and the locale file is keyed that way
--- because of it: L["GENERAL"] = "Allgemein". The key is still built the same
--- way, so no translation moved. What changed is what an untranslated header
--- shows: the text as the tab wrote it, "General", not the key.
local function SectionHeader(parent, text, anchorTo, offsetY)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(14)
    if anchorTo then
        f:SetPoint("TOPLEFT",  anchorTo, "BOTTOMLEFT",  0, offsetY or -12)
        f:SetPoint("TOPRIGHT", parent,   "TOPRIGHT",     0, 0)
    else
        f:SetPoint("TOPLEFT",  parent, "TOPLEFT",  0, 0)
        f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    end

    local key = (text or ""):upper()
    local shown = ns.L and ns.L(key) or key

    if shown == key then
        shown = text or ""
    end

    local bar = f:CreateTexture(nil, "ARTWORK")
    bar:SetSize(3, 12)
    bar:SetPoint("LEFT", 0, 0)

    local function PaintBar()
        bar:SetColorTexture(UI.GetColorRGB("accent"))
    end

    PaintBar()
    UI.OnAccentChanged(PaintBar)

    local lbl = UI.CreateFontString(f, shown, "text", "FONT_TITLE")
    lbl:SetPoint("LEFT", bar, "RIGHT", 7, 0)

    local r, g, b = UI.GetColorRGB("separator")
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("LEFT",  lbl,  "RIGHT", 8, 0)
    line:SetPoint("RIGHT", f,    "RIGHT", 0, 0)
    line:SetColorTexture(r, g, b, 0.8)

    return f
end

--- A header's text: the section name through the catalogue, see SectionHeader.
local function HeaderText(text)
    local key = (text or ""):upper()
    local shown = ns.L and ns.L(key) or key

    if shown == key then
        shown = text or ""
    end

    return shown
end

-- Every card of every tab in build order, for the search, and the tab being
-- built while its Build runs, so a card knows where it lives.
local cards = {}
local cardOf = {}
local buildingTab = nil

--- A titled box that is as tall as what is put into it.
---
--- Two frames, and the split is the point. `card.head` is the title row; it is
--- what the card is positioned by and what everything inside anchors to. The
--- card itself is the box, and it is anchored *to* the head and to the last
--- thing inside. Were the box positioned and the contents anchored to it, its
--- bottom edge would depend on a widget that depends on the box, and the client
--- refuses that with "cannot anchor to a region dependent on it".
---
--- Widgets are parented to the card and anchored to card.head. Parented, so
--- the search can lift a whole card out of its tab by moving one frame.
---
--- opts.column  1 or 2 for half width, nil for the full content width
--- opts.below   the card this one sits under; nil for the top of the tab
--- opts.info    function, for an "Info" button at the right end of the title
local function Card(parent, title, opts)
    opts = opts or {}

    local outer = opts.column and COL_W or CONTENT_W
    local inner = outer - CARD_PAD * 2

    local card = CreateFrame("Frame", nil, parent)
    UI.SkinFrame(card, "bgPanel", "separator", 8)

    -- The title row and the line under it. 18 for the title, 8 clear, and the
    -- line on the last pixel -- so whatever is anchored to the head's bottom
    -- edge starts below the line without knowing there is one.
    local head = CreateFrame("Frame", nil, card)
    head:SetSize(inner, 27)

    card.head = head
    card.width = inner
    card.outer = outer
    card.homeX = (opts.column == 2) and (COL_W + COL_GAP) or 0
    card.x = card.homeX
    card.homeParent = parent
    card.homeBelow = opts.below or false
    card.tab = buildingTab
    card.words = { HeaderText(title):lower() }

    card:SetPoint("TOPLEFT",  head, "TOPLEFT",  -CARD_PAD, CARD_TOP)
    card:SetPoint("TOPRIGHT", head, "TOPRIGHT",  CARD_PAD, CARD_TOP)

    local bar = head:CreateTexture(nil, "ARTWORK")
    bar:SetSize(4, 16)
    bar:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -1)

    local function PaintBar()
        bar:SetColorTexture(UI.GetColorRGB("accent"))
    end

    PaintBar()
    UI.OnAccentChanged(PaintBar)

    card.label = UI.CreateFontString(head, HeaderText(title), "text", 14)
    card.label:SetPoint("LEFT", bar, "RIGHT", 8, 0)

    do
        local r, g, b = UI.GetColorRGB("separator")
        local line = head:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("BOTTOMLEFT",  head, "BOTTOMLEFT",  0, 0)
        line:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 0)
        line:SetColorTexture(r, g, b, 1)
    end

    if opts.info then
        card.info = UI.CreateButton(head, "Info", ns.GetThemeAccentName(), 64, 22)
        card.info:SetIcon(ns.INFO_ICON_PATH, 14)
        card.info:SetPoint("RIGHT", head, "TOPRIGHT", 0, -9)
        card.info:SetOnClick(opts.info)
    end

    -- Which tab the card is from, in a small outlined box at the right end of
    -- the title. Only shown among search results, where cards from several
    -- tabs sit side by side.
    local tag = CreateFrame("Frame", nil, head)
    tag:SetHeight(18)
    tag:Hide()
    tag.text = UI.CreateFontString(tag, "", "accent", "FONT_SMALL")
    tag.text:SetPoint("CENTER", 0, 0)

    if opts.info then
        tag:SetPoint("RIGHT", card.info, "LEFT", -8, 0)
    else
        tag:SetPoint("RIGHT", head, "TOPRIGHT", 0, -9)
    end

    card.tag = tag

    --- nil takes the tag away again.
    function card:SetTag(text)
        if not text then
            tag:Hide()
            return
        end

        tag.text:SetText(text)
        tag:SetWidth(math.ceil((tag.text:GetStringWidth() or 0) + 16))

        -- The edge is the accent thinned out, read when the tag is put up. A
        -- tag lives as long as one search does, so it has no listener.
        local r, g, b = UI.GetColorRGB("accent")
        UI.SkinFrame(tag, nil, { r, g, b, 0.45 }, 3)
        tag:Show()
    end

    --- Where the card goes: under another card, or at the top of a frame.
    --- `x` is the left edge within that frame and defaults to the card's own
    --- column, which is what every call outside the search wants.
    function card:Place(newParent, below, x, top)
        self:SetParent(newParent)
        self.x = x or self.homeX

        head:ClearAllPoints()

        if below then
            head:SetPoint("TOPLEFT", below, "BOTTOMLEFT",
                self.x - below.x + CARD_PAD, -(COL_GAP + CARD_TOP))
        else
            head:SetPoint("TOPLEFT", newParent, "TOPLEFT",
                self.x + CARD_PAD, -(CARD_TOP + (top or 0)))
        end
    end

    --- Back to where the tab put it.
    function card:Home()
        self:SetTag(nil)
        self:Place(self.homeParent, self.homeBelow)
    end

    --- The card ends `pad` below this region. Called again, it moves the end.
    function card:FitTo(region, pad)
        self:SetPoint("BOTTOM", region, "BOTTOM", 0, -(pad or CARD_PAD))
    end

    --- Stacks a widget under the previous one, or under the title for the
    --- first, and ends the card below it. `x` shifts it right of the card's
    --- left edge; the next row starts at that edge again.
    ---
    --- `gap` is the distance in pixels, or what the widget carries above its
    --- own frame: "label" for a dropdown with its name over it, "slider" for a
    --- slider with name and value over it. Those draw outside the frame they
    --- are anchored by, so the row has to leave room the frame does not ask
    --- for, and that room is the same number in every tab.
    function card:Row(widget, gap, x)
        widget:ClearAllPoints()

        gap = ROW_GAPS[gap] or gap or ROW_GAPS.plain

        if self.lastRow then
            widget:SetPoint("TOPLEFT", self.lastRow, "BOTTOMLEFT", (x or 0) - (self.lastRowX or 0), -gap)
        else
            widget:SetPoint("TOPLEFT", head, "BOTTOMLEFT", x or 0, -gap)
        end

        self.lastRow, self.lastRowX = widget, x or 0
        self:FitTo(widget)

        return widget
    end

    -- Set rather than left unset: Row asks whether there is a previous row.
    card.lastRow, card.lastRowX = false, 0

    card:Home()
    card:FitTo(head)

    cards[#cards + 1] = card
    cardOf[card] = card

    return card
end

-- ─── Window scale ─────────────────────────────────────────────────────────────
--
-- The settings window and the windows it opens -- the Info windows, What's New,
-- the raid note lines -- are drawn at one scale, set from the title bar and
-- kept for every character. The reminder and the buddy frame are not part of
-- it; each has a size of its own in its tab.

local SCALE_MIN, SCALE_MAX, SCALE_STEP = 0.70, 1.30, 0.05

local scaledWindows = {}

--- The largest step at which the settings window still fits the screen. Never
--- below the smallest step: a screen that small cannot hold the window at any
--- setting, and refusing to draw it would help nobody.
local function ScaleLimit()
    local limit = SCALE_MAX
    local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()

    if type(screenW) == "number" and type(screenH) == "number" and screenW > 0 and screenH > 0 then
        limit = math.min(limit, screenW / W, screenH / H)
    end

    -- Down to a whole step. The small nudge is for 1.30 / 0.05 arriving as
    -- 25.999 and losing a step that fits.
    limit = math.floor(limit / SCALE_STEP + 0.0001) * SCALE_STEP

    return math.max(SCALE_MIN, limit)
end

--- The scale in use: the saved one, on a whole step and inside what fits.
function ns.GetConfigScale()
    local db = ns.GetDB()
    local scale = tonumber(db and db.configScale) or 1

    scale = math.floor(scale / SCALE_STEP + 0.5) * SCALE_STEP

    return math.max(SCALE_MIN, math.min(ScaleLimit(), scale))
end

--- A window that follows the scale from now on. Called once per window, when
--- it is built and still sits on the anchor it was given.
local function RegisterScaledWindow(frame)
    scaledWindows[#scaledWindows + 1] = frame
    frame:SetScale(ns.GetConfigScale())
end

--- Changes the scale of a window that may have been dragged. A frame's offsets
--- are measured in its own scale, so the scale alone would slide it across the
--- screen; one point of it is noted before and put back after.
---
--- That point is the window's centre, or the middle of `pivot` when one is
--- given: the button that was clicked. Scaled around its centre, the settings
--- window moves its title bar some 17 pixels a step, and the button would be
--- gone from under the mouse after the first click of several.
local function RescaleInPlace(frame, scale, pivot)
    local x, y = frame:GetCenter()
    local before = frame:GetEffectiveScale()
    local pivotX, pivotY

    if pivot then
        pivotX, pivotY = pivot:GetCenter()
    end

    frame:SetScale(scale)

    local after = frame:GetEffectiveScale()

    if type(x) ~= "number" or type(y) ~= "number"
        or type(before) ~= "number" or type(after) ~= "number"
        or before <= 0 or after <= 0 then
        return
    end

    -- On the screen, the centre ends up as far from the fixed point as the
    -- window grew; without a pivot the fixed point is the centre itself. The
    -- pivot is a child at the window's own scale, so `before` converts both.
    local grown = after / before

    if type(pivotX) ~= "number" or type(pivotY) ~= "number" then
        pivotX, pivotY = x, y
    end

    local screenX = (pivotX + (x - pivotX) * grown) * before
    local screenY = (pivotY + (y - pivotY) * grown) * before

    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", screenX / after, screenY / after)
end

--- `pivot` is optional: a part of the settings window that should stay where
--- it is on the screen. Every other window is scaled around its centre.
function ns.SetConfigScale(scale, pivot)
    local db = ns.GetDB()

    db.configScale = scale

    -- Read back rather than used as given: that is where it lands on a step
    -- and inside the limit, and the saved value should be the one in use.
    scale = ns.GetConfigScale()
    db.configScale = scale

    -- An open list was sized for the old scale.
    UI.CloseDropdown()

    for _, frame in ipairs(scaledWindows) do
        RescaleInPlace(frame, scale, frame == frames.configPanel and pivot or nil)
    end

    if configControls.scaleValue then
        configControls.scaleValue.Update()
    end
end

local function Elevate(dd, panel)
    if dd and dd.list then
        dd.list:SetFrameStrata("TOOLTIP")
        dd.list:SetFrameLevel((panel:GetFrameLevel() or 1) + 50)
    end
end

local function UpdateMacroTextCounter(text)
    local counter = configControls.macroTextCounter
    if not counter then return end

    local length = string.len(text or "")
    counter:SetText(length .. " / " .. ns.MACRO_MAX_LENGTH)
    counter:SetColor(length >= ns.MACRO_MAX_LENGTH and "gold" or "textDim")
end

-- ─── RefreshConfigPanel ───────────────────────────────────────────────────────

-- Spec reports arrive one per player, so a raid pull can fire twenty of them in
-- a moment and a roster change fires more. Nothing here is time critical, so
-- they are coalesced into a single refresh.
--
-- In combat nothing is refreshed at all. The macro cannot be rebuilt under
-- lockdown either, so a fresher panel would buy nothing, and the pending
-- refresh runs once the fight is over.
local REFRESH_DELAY = 0.5
local refreshScheduled = false
local refreshAfterCombat = false

function ns.RequestConfigRefresh()
    if InCombatLockdown and InCombatLockdown() then
        refreshAfterCombat = true
        return
    end

    if refreshScheduled then return end
    refreshScheduled = true

    C_Timer.After(REFRESH_DELAY, function()
        refreshScheduled = false

        -- Combat may have started while this was waiting.
        if InCombatLockdown and InCombatLockdown() then
            refreshAfterCombat = true
            return
        end

        -- The same debounce that keeps the panel cheap is exactly the tick the
        -- assignment wants: everything that could change the best target lands
        -- here. Before the panel, so it shows the result rather than the state
        -- half a second ago.
        ns.MaintainAssignment()
        ns.RefreshConfigPanel()
    end)
end

function ns.FlushPendingConfigRefresh()
    if not refreshAfterCombat then return end

    refreshAfterCombat = false
    ns.RequestConfigRefresh()
end

function ns.RefreshConfigPanel()
    -- A closed panel has nothing to update, and the show path refreshes before
    -- anyone sees it. This is what keeps the Damage Gain sorting off the hot
    -- path while people are reporting their specs.
    if not frames.configPanel or not frames.configPanel:IsShown() then return end
    local db = ns.GetDB()
    local cc = configControls
    -- What the panel shows is what the panel edits: the specialisation the
    -- segments point at, which is your own unless you moved them. Reading the
    -- active profile here instead would display Shadow's settings while the
    -- controls below write Holy's.
    local profile = ns.GetEditedProfile()
    local profileKey = ns.GetActiveProfileKey()

    -- Both segment rows read one value, so they cannot drift apart. Hidden on
    -- anything that is not a priest: those have a single fallback set and
    -- nothing to choose between.
    do
        local editedSpec = ns.GetEditedSpecKey()
        local shown = ns.SPEC_PROFILE_NAMES[editedSpec] ~= nil

        for _, segments in ipairs({ cc.macroSpecSegments, cc.profileSpecSegments }) do
            if segments then
                segments:SetShown(shown)
                segments:SetActive(editedSpec)
            end
        end
    end

    if cc.footerProfiles then
        cc.footerProfiles:SetActive(profileKey)
    end

    -- Names the active profile on two tabs, so it follows a profile change.
    if cc.scope then
        cc.scope.Update()
    end

    if ns.UpdateConfigSpec then
        ns.UpdateConfigSpec()
    end

    -- Each module refreshes its own controls. Anything above this line touches
    -- more than one tab and therefore belongs to none of them.
    --
    -- Named `view` rather than `state`: every file already has a `local state =
    -- ns.state` meaning something else entirely.
    local view = {
        db = db,
        cc = cc,
        profile = profile,
        profileKey = profileKey,
        -- Already on the build context. Here too because a refresh that
        -- re-sizes anything needs the same number, and reading it from a
        -- second place is how two answers start to exist.
        CONTENT_W = CONTENT_W,
        SetPreviewIcon = SetPreviewIcon,
        UpdateMacroTextCounter = UpdateMacroTextCounter,
    }

    for _, def in ipairs(ns.GetConfigModules()) do
        if def.Refresh then
            def.Refresh(view)
        end
    end
end

-- ─── Info windows ─────────────────────────────────────────────────────────────

local INFO_PAD = 16

-- The shell both info windows share: title bar in the addon's theme colour,
-- close button, and a cursor that content is stacked beneath.
-- The plan in raid note format, in a box you can select and copy.
--
-- Deliberately not a button that writes the note: MRT's note is shared raid
-- state that a lead curates, and an addon editing it behind their back is the
-- kind of help nobody asked for. Pasting is one keystroke more and stays their
-- decision.

function ns.ShowPlanAsNote()
    local lines = ns.BuildNoteLines()

    if not lines or #lines == 0 then
        ns.Print("No assignment to write out yet -- /pa top shows why.", "F8C300")
        return
    end

    local W, H = 380, 210
    local frame = frames.planNote

    if not frame then
        local accent = ns.GetThemeAccentName()

        frame = UI.CreateHeaderedFrame(UIParent, "PriestAssistPlanNote",
            "Raid Note Lines", W, H, "FULLSCREEN_DIALOG", 30)
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)

        local hint = UI.CreateFontString(frame,
            "Paste these into the raid note. Priests with the addon pick them up " ..
            "automatically; everyone else reads them like any other assignment.",
            "textDim", "FONT_SMALL")
        hint:SetPoint("TOPLEFT", frame, "TOPLEFT", INFO_PAD, -44)
        hint:SetWidth(W - INFO_PAD * 2)
        hint:SetJustifyH("LEFT")
        hint:SetSpacing(4)

        frame.box = UI.CreateCopyBox(frame, W - INFO_PAD * 2, 90, true)
        frame.box:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)

        local close = UI.CreateButton(frame, "Close", accent, 100, 24)
        close:SetPoint("BOTTOM", frame, "BOTTOM", 0, INFO_PAD)
        close:SetOnClick(function() frame:Hide() end)

        frames.planNote = frame
        RegisterScaledWindow(frame)
    end

    frame.box:SetValue(table.concat(lines, "\n"))
    frame:Show()
    frame:Raise()
end

--- The shell every info window shares: title bar in the theme colour, a close
--- button, and a scrolling body that content is stacked into.
---
--- Public since 1.10, so a window does not have to live in this file to use it.
--- Config.lua is the panel's shell -- the tabs moved into Modules/ under 6.7 and
--- a window that merely borrows a frame has no more business here than they did.
--- The three below have not moved yet; they can, one at a time, and nothing
--- about them needs to change when they do.
---
--- Returns the frame, and a builder **only on the first call**. Afterwards the
--- window already exists and the second return is nil -- callers put their whole
--- layout behind `if build then`.
local function InfoWindow(key, title, width, height)
    local frame = frames[key]

    if frame then
        return frame, nil
    end

    local accent = ns.GetThemeAccentName()

    frame = UI.CreateHeaderedFrame(UIParent, "PriestAssist" .. key, title,
        width, height, "FULLSCREEN_DIALOG", 30)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)

    local close = UI.CreateButton(frame, "Close", accent, 100, 24)
    close:SetPoint("BOTTOM", frame, "BOTTOM", 0, INFO_PAD)
    close:SetOnClick(function() frame:Hide() end)

    frames[key] = frame
    RegisterScaledWindow(frame)

    -- The content scrolls rather than the window growing to fit it. Text this
    -- long otherwise sets the window height, and the window that explains the
    -- Damage Gain tab had grown taller than the tab it explains.
    local BAR_W = 6
    local inner = width - INFO_PAD * 2 - BAR_W - 4

    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", INFO_PAD, -44)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT",
        -(INFO_PAD + BAR_W + 4), INFO_PAD + 24 + 10)

    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(inner, 1)
    scroll:SetScrollChild(child)

    local track = CreateFrame("Frame", nil, frame)
    track:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", BAR_W + 4, 0)
    track:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", BAR_W + 4, 0)
    track:SetWidth(BAR_W)

    local tr, tg, tb = UI.GetColorRGB("separator")
    local trackTex = track:CreateTexture(nil, "BACKGROUND")
    trackTex:SetAllPoints()
    trackTex:SetColorTexture(tr, tg, tb, 0.35)

    local thumb = track:CreateTexture(nil, "ARTWORK")

    -- These windows are built once and kept, so one opened before a
    -- specialisation change would otherwise scroll in the old colour for the
    -- rest of the session.
    local function PaintThumb()
        local acr, acg, acb = UI.GetColorRGB(accent)
        thumb:SetColorTexture(acr, acg, acb, 0.65)
    end

    PaintThumb()
    UI.OnAccentChanged(PaintThumb)
    thumb:SetPoint("TOPRIGHT", track, "TOPRIGHT", 0, 0)
    thumb:SetWidth(BAR_W)

    local contentHeight = 0

    local function UpdateScroll()
        local visible = scroll:GetHeight()
        local overflow = math.max(0, contentHeight - visible)

        track:SetShown(overflow > 0)

        if overflow <= 0 then
            scroll:SetVerticalScroll(0)
            return
        end

        local current = math.min(scroll:GetVerticalScroll(), overflow)
        scroll:SetVerticalScroll(current)

        local ratio = visible / contentHeight
        local thumbHeight = math.max(20, visible * ratio)
        thumb:SetHeight(thumbHeight)
        thumb:SetPoint("TOPRIGHT", track, "TOPRIGHT", 0,
            -((visible - thumbHeight) * (current / overflow)))
    end

    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        local overflow = math.max(0, contentHeight - scroll:GetHeight())
        scroll:SetVerticalScroll(
            math.max(0, math.min(overflow, scroll:GetVerticalScroll() - delta * 28)))
        UpdateScroll()
    end)

    -- Sizes are only real once the frame has been laid out, so the first
    -- measurement happens on show rather than while building.
    frame:HookScript("OnShow", function()
        scroll:SetVerticalScroll(0)
        UpdateScroll()
    end)

    local previous, gap = nil, 0

    -- Stacks a paragraph under the last one. `color` doubles as the heading
    -- marker: an accent-coloured line reads as a heading without a second font.
    local function add(text, color, spacing)
        local fs = UI.CreateFontString(child, text, color or "textDim", "FONT_SMALL")

        if previous then
            fs:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -(spacing or gap))
        else
            fs:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
        end

        fs:SetWidth(inner)
        fs:SetJustifyH("LEFT")
        -- Line spacing is the single biggest lever on how readable a block of
        -- text this narrow is. 3px read as one grey slab.
        fs:SetSpacing(5)
        previous, gap = fs, 9

        contentHeight = contentHeight + (spacing or gap) + fs:GetStringHeight()
        child:SetHeight(contentHeight)
        return fs
    end

    -- More space above a heading than below it, so it belongs to the paragraph
    -- that follows rather than floating between two. Uppercase because at this
    -- size a colour change alone does not read as a level change.
    local function heading(text)
        local fs = add((text or ""):upper(), accent, previous and 20 or 0)
        fs:SetSpacing(2)
        return fs
    end

    return frame, { add = add, heading = heading,
                    inner = inner, accent = accent, parent = child,
                    anchor = function() return previous end,
                    setAnchor = function(widget, extraHeight)
                        previous = widget
                        contentHeight = contentHeight + (extraHeight or widget:GetHeight() or 0) + 9
                        child:SetHeight(contentHeight)
                    end }
end

ns.InfoWindow = InfoWindow

-- The exact shape of the line is the one thing about the note feature that
-- cannot be guessed, so it is offered as copyable text rather than described.
local NOTE_EXAMPLE = "Power Infusion\nPI: PriestName TargetName"

-- Which classes appear in which order. Specialisation IDs sort numerically into
-- nonsense, and grouping by class is how anybody reading this thinks about it.
local BUDDY_HELP_ORDER = {
    62, 63,                 -- Mage
    102, 103,               -- Druid
    251, 252,               -- Death Knight
    577, 1480,              -- Demon Hunter
    1467, 1473,             -- Evoker
    253, 254, 255,          -- Hunter
    269,                    -- Monk
    70,                     -- Paladin
    259, 260, 261,          -- Rogue
    262, 263,               -- Shaman
    265, 266, 267,          -- Warlock
    71, 72,                 -- Warrior
}

--- One line per specialisation: its icon and name in class colour on the left,
--- the aura being watched on the right, with the game's own tooltip on hover.
---
--- The spell name comes from the client rather than from a string in the table,
--- so it cannot drift out of date and it arrives in the player's language. Where
--- the watched aura is not the cooldown anybody would name -- Assassination is
--- read from a talent buff, not from Deathmark -- the entry carries a note and
--- it is printed underneath.
local function BuildBuddyHelpRow(build, specID, entry)
    local specName, specIcon, classFile = ns.GetSpecDisplay(specID)
    local row = CreateFrame("Frame", nil, build.parent)
    row:SetSize(build.inner, 22)

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", 0, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:SetTexture(specIcon)

    local name = UI.CreateFontString(row, specName, "text", "FONT_SMALL")
    name:SetPoint("LEFT", icon, "RIGHT", 6, 0)

    local classColor = classFile and C_ClassColor and C_ClassColor.GetClassColor
        and C_ClassColor.GetClassColor(classFile)

    if classColor then
        name:SetTextColor(classColor.r, classColor.g, classColor.b, 1)
    end

    -- The right half is a button purely so it can own a tooltip. Anchored from
    -- the right edge, so long spell names grow towards the middle instead of
    -- pushing anything off the row.
    local spellID = entry[1]
    local info = spellID and C_Spell and C_Spell.GetSpellInfo
        and C_Spell.GetSpellInfo(spellID)

    local hit = CreateFrame("Button", nil, row)
    hit:SetPoint("RIGHT", 0, 0)
    hit:SetSize(math.floor(build.inner * 0.52), 20)

    local spellIcon = hit:CreateTexture(nil, "ARTWORK")
    spellIcon:SetSize(18, 18)
    spellIcon:SetPoint("LEFT", 0, 0)
    spellIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    spellIcon:SetTexture(info and info.iconID or ns.MACRO_ICON_ID)

    local spellName = UI.CreateFontString(hit,
        info and info.name or ("Spell " .. tostring(spellID)), "textDim", "FONT_SMALL")
    spellName:SetPoint("LEFT", spellIcon, "RIGHT", 6, 0)
    spellName:SetPoint("RIGHT", 0, 0)
    spellName:SetJustifyH("LEFT")
    spellName:SetWordWrap(false)

    hit:SetScript("OnEnter", function(self)
        if not spellID then return end

        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(spellID)

        -- The second entry is the talent alternative, and it is the answer to
        -- "why does this never light up for me".
        if entry[2] then
            local other = C_Spell.GetSpellInfo(entry[2])
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(ns.Lf("Also watched: %s", other and other.name or entry[2]),
                0.65, 0.65, 0.67, true)
        end

        GameTooltip:Show()
    end)

    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)

    return row
end

function ns.ShowBuddySpellHelp()
    local frame, build = InfoWindow("buddySpellHelp", "Tracked cooldowns", 520, 560)

    if build then
        build.add("The right icon watches for one aura on the player you are set "
            .. "to infuse. These are the auras it knows, one per specialisation.", "text")

        local previous = build.anchor()

        -- Each element is anchored to the one above it, so an indent is
        -- inherited by everything that follows unless it is cancelled here. The
        -- notes sit 24 in; without this the list walked steadily to the right.
        local NOTE_INDENT = 24
        local indent = 0

        for _, specID in ipairs(BUDDY_HELP_ORDER) do
            local entry = ns.BUDDY_COOLDOWNS[specID]

            if entry then
                local row = BuildBuddyHelpRow(build, specID, entry)
                row:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", -indent, -6)
                build.setAnchor(row, 22)
                previous, indent = row, 0

                if entry.note then
                    local note = build.add(entry.note, "textDim", 2)
                    note:SetPoint("TOPLEFT", row, "BOTTOMLEFT", NOTE_INDENT, -2)

                    -- build.add sizes to the full width, which overflows the
                    -- window by exactly the indent.
                    note:SetWidth(build.inner - NOTE_INDENT)
                    previous, indent = note, NOTE_INDENT
                end
            end
        end

        -- heading() anchors to whatever came last, so the indent has to be gone
        -- before it runs or the whole closing section inherits it.
        if indent > 0 then
            local spacer = build.add(" ", "textDim", 0)
            spacer:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", -indent, 0)
        end

        build.heading("Not tracked")
        build.add("Frost Mage has no cooldown to watch. Since Icy Veins was "
            .. "removed its damage comes from Shatter procs rather than from a "
            .. "window, so there is no moment to line an infusion up with.")
        build.add("Anyone whose specialisation the addon has not heard yet shows "
            .. "an empty box. That arrives over the addon channel, so it only "
            .. "works for group members running an addon that broadcasts it.")
    end

    frame:Show()
    frame:Raise()
end

function ns.ShowNoteHelp()
    local frame, build = InfoWindow("noteHelp", "Raid note format", 450, 300)

    if build then
        build.add("PriestAssist reads Power Infusion assignments out of the raid note in " ..
            "MRT or NorthernSkyRaidTools. One line per priest:", "text")

        local example = UI.CreateCopyBox(build.parent, build.inner, 40, true)
        example:SetPoint("TOPLEFT", build.anchor(), "BOTTOMLEFT", 0, -12)
        example:SetValue(NOTE_EXAMPLE)
        build.setAnchor(example, 52)

        build.add("The first name is the priest, the second is the player they infuse.", "text", 4)
        build.add("Only the line naming you is used, the rest of the note is ignored, and " ..
            "realm suffixes make no difference.")
        build.add("Use /pa note to see what the parser reads.")

        -- A focused edit box would keep swallowing Escape otherwise.
        frame:SetScript("OnHide", function() example:ClearFocus() end)
    end

    frame:Show()
    frame:Raise()
end

function ns.ShowDamageGainHelp()
    -- The content scrolls, so this is a comfortable reading size rather than
    -- whatever the text happens to need.
    local frame, build = InfoWindow("damageGainHelp", "Damage Gain", 500, 480)

    if build then
        build.heading("What the list shows")
        build.add("How much your Power Infusion is worth on each specialisation, both as a " ..
            "percentage of that player's damage and as the damage itself.", "text", 7)
        build.add("Discipline and Holy read different numbers than Shadow, so the list " ..
            "follows your own specialisation.")

        build.heading("Percentage or damage")
        build.add("The two rank differently for most rows, and neither is simply right.", "text", 7)
        build.add("Power Infusion adds that player's damage times the percentage. The " ..
            "absolute figure is therefore what decides how much your raid actually " ..
            "gains, and a specialisation that hits harder can gain more from a smaller " ..
            "percentage.")
        build.add("But those numbers come from the sheet's own gear. The percentage is " ..
            "normalised per specialisation and survives the trip to a group geared " ..
            "differently, which is why it stays the default.")
        build.add("The checkbox under the table switches which one counts, both for the " ..
            "order and for /pa auto. Whichever it is shows bright, the other dimmed.")

        build.heading("Where the numbers come from")
        build.add("Simulation results at 4-piece tier, from Ulria's public sheet. The date " ..
            "they were run is shown above the table. If it looks old, it is.", "text", 7)

        build.heading("How your group is read")
        build.add("Specialisations and talent loadouts arrive over addon communication from " ..
            "players running BigWigs, WeakAuras or NorthernSkyRaidTools. Nobody is " ..
            "inspected and there is no range limit.", "text", 7)
        build.add("Where the loadout can be read, the hero talent is decoded and its exact " ..
            "value used. Where it cannot, the weaker of the two variants is assumed and " ..
            "the row says \"unknown\".")
        build.add("Players whose specialisation never arrives are counted, not hidden.")

        build.heading("How a target is picked")
        build.add("/pa auto assigns the best available player once. With the option in the " ..
            "General tab on, that happens by itself and follows the group.", "text", 7)
        build.add("Your own /pa holds until the note's Power Infusion assignment changes, " ..
            "and the automatic pick only fills what is left. Editing an unrelated line of " ..
            "the note does not take your target away.")
        build.add("A target does not carry into the next session. A fresh login clears it, " ..
            "while /reload and reconnects keep it.")

        build.heading("Other priests")
        build.add("Priests running PriestAssist tell each other who they have assigned, so " ..
            "two of you do not infuse the same player.", "text", 7)
        build.add("Whoever gains more keeps the target and the other picks again, but only " ..
            "automatic picks ever move. What you set yourself stays. /pa comm lists who " ..
            "is infusing whom.")
        build.add("Priests without the addon are invisible to this. Against those, the raid " ..
            "note is still the only coordination there is.")
    end

    frame:Show()
    frame:Raise()
end

-- ─── Specialisation segments ──────────────────────────────────────────────────
-- A row of segments, each holding one or more specialisation icons, of which
-- exactly one is lit. Used for "whose profiles am I editing"; the Damage Gain
-- tab still carries its own older copy of the same idea.
--
-- @param groups a list of { value = any, specs = { specID, … } }
-- @param onSelect called with the chosen value
-- @return the frame, with :SetActive(value), :Layout() and a `width` field.
--         `width` is only true as of the last Layout -- a group of one spec
--         carries that spec's name, and the client answers with a placeholder
--         until it has the data. Anything sharing the row has to re-read it.
local function MakeSpecSegments(parent, groups, onSelect, height)
    local SEG_H, ICON, SEG_PAD, ICON_GAP, GROUP_GAP = height or 26, 18, 7, 3, 6
    -- Between the last icon of a group and that group's name.
    local LABEL_GAP = 5

    --- Icons, their gaps, the padding, and the name if there is one.
    ---
    --- Only a group of exactly one specialisation gets a name: with two, the
    --- honest label is whatever the two have in common, and this control has no
    --- notion of that. Both callers pass one spec per group.
    local function GroupWidth(specs, labelWidth)
        local width = #specs * ICON + (#specs - 1) * ICON_GAP + SEG_PAD * 2

        if labelWidth and labelWidth > 0 then
            width = width + LABEL_GAP + labelWidth
        end

        return width
    end

    local segments = CreateFrame("Frame", nil, parent)
    segments:SetSize(GroupWidth({ 1 }) * #groups, SEG_H)
    -- A starting value, not the answer. Layout() below sets the real one as
    -- soon as there is a name to measure, which is usually after login rather
    -- than during it.
    segments.width = GroupWidth({ 1 }) * #groups

    local buttons = {}
    local previous

    for _, group in ipairs(groups) do
        local btn = CreateFrame("Button", nil, segments)
        btn:SetSize(GroupWidth(group.specs), SEG_H)

        if previous then
            btn:SetPoint("LEFT", previous, "RIGHT", GROUP_GAP, 0)
        else
            btn:SetPoint("LEFT", segments, "LEFT", 0, 0)
        end

        btn.icons, btn.specs, btn.value = {}, group.specs, group.value

        local previousIcon

        for index = 1, #group.specs do
            local tex = btn:CreateTexture(nil, "ARTWORK")
            tex:SetSize(ICON, ICON)
            tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)

            if previousIcon then
                tex:SetPoint("LEFT", previousIcon, "RIGHT", ICON_GAP, 0)
            else
                tex:SetPoint("LEFT", btn, "LEFT", SEG_PAD, 0)
            end

            previousIcon = tex
            btn.icons[index] = tex
        end

        -- The name is data from the client, not interface text, so it is set
        -- through SetTextSafe rather than through the widget builders --
        -- Locale.lua's rule is to translate the pixels and never the data, and
        -- GetSpecializationInfoByID already answers in the client's language.
        if #group.specs == 1 then
            -- Built empty and filled in Layout: at login the client often has
            -- no specialisation data yet, and what it hands back then is a
            -- placeholder, not a name.
            btn.label = UI.CreateFontString(btn, "", "text", "FONT_SMALL")
            btn.label:SetPoint("LEFT", previousIcon, "RIGHT", LABEL_GAP, 0)
            btn.label:SetJustifyH("LEFT")
        end

        btn:SetScript("OnClick", function()
            onSelect(btn.value)
        end)

        previous = btn
        buttons[#buttons + 1] = btn
    end

    --- Names, widths and the total, from what the client can answer right now.
    ---
    --- Separate from the icons for one reason: a name changes the width and an
    --- icon does not. `GetSpecDisplay` returns "Spec 256" until the client has
    --- specialisation data, which is usually a moment after the panel is built,
    --- so a width measured once at build is measured off a placeholder. Running
    --- this on every refresh means the strip follows whatever is on it, and the
    --- placeholder stops being a special case and becomes a passing state.
    ---
    --- Returns whether the total changed, so a caller that has to give the room
    --- back knows to do it.
    function segments:Layout()
        local total = 0

        for index, btn in ipairs(buttons) do
            local labelWidth = 0

            if btn.label then
                local name = ns.GetSpecDisplay(btn.specs[1])
                btn.label:SetTextSafe(name or "")
                labelWidth = btn.label:GetStringWidth() or 0
            end

            local width = GroupWidth(btn.specs, labelWidth)
            btn:SetSize(width, SEG_H)

            total = total + width + (index > 1 and GROUP_GAP or 0)
        end

        local changed = total ~= self.width

        self:SetSize(total, SEG_H)
        self.width = total

        return changed
    end

    function segments:SetActive(value)
        self:Layout()

        for _, btn in ipairs(buttons) do
            local on = btn.value == value

            -- Resolved on every refresh, not once at creation. The panel is
            -- built at login, and GetSpecDisplay hands back a placeholder while
            -- the client has no specialisation data yet -- set once, that
            -- placeholder would stay for the rest of the session.
            for index, specID in ipairs(btn.specs) do
                local _, icon = ns.GetSpecDisplay(specID)
                btn.icons[index]:SetTexture(icon)
            end

            -- The accent is looked up here as well, for the same reason: it
            -- was read once at build until 2.0, which was right while it could
            -- not change. The panel refreshes when it does.
            if on then
                UI.SkinFrame(btn, "accent", "accent", 5, 0.25)
            else
                UI.SkinFrame(btn, "bgWidget", "separator", 5)
            end
        end
    end

    return segments
end

-- One segment per priest specialisation, in the client's own order.
local function EditedSpecGroups()
    local groups = {}

    for _, specID in ipairs(ns.SPEC_PROFILE_ORDER) do
        groups[#groups + 1] = { value = specID, specs = { specID } }
    end

    return groups
end

-- ─── Config modules ──────────────────────────────────────────────────────────
-- 6.7 in docs/ARCHITECTURE.md. A tab registers itself at load; the panel builder
-- and the refresh iterate the registry instead of naming seven frames each.
--
-- Migrated one tab at a time rather than in one edit, because until
-- tests/test_config_panel.py existed a broken tab did not show up in a green
-- run at all. That file now builds the panel and names the module that failed.

local modules = {}

--- Register one tab. `order` decides the position in the strip and must be
--- unique; `title` stays English, because UI.CreateFontString translates it.
function ns.RegisterConfigModule(def)
    for _, existing in ipairs(modules) do
        if existing.id == def.id then
            ns.Print("Two config modules claim the id \"" .. tostring(def.id) ..
                "\". The second was ignored.", "F82C00")
            return false
        end

        if existing.order == def.order then
            ns.Print("Config modules \"" .. tostring(existing.id) .. "\" and \"" ..
                tostring(def.id) .. "\" both claim order " .. tostring(def.order) ..
                ". The second was ignored.", "F82C00")
            return false
        end
    end

    modules[#modules + 1] = def

    table.sort(modules, function(a, b) return (a.order or 0) < (b.order or 0) end)
    return true
end

function ns.GetConfigModules()
    return modules
end

-- What a tab needs and cannot reach through ns: the content width and the
-- layout helpers above. Everything else -- ns.UI, ns.frames.configControls, the
-- accent name -- a module looks up for itself, so this stays short.
local function ModuleContext()
    return {
        CONTENT_W = CONTENT_W,
        SectionHeader = SectionHeader,
        Card = Card,
        Elevate = Elevate,
        MakeSpecSegments = MakeSpecSegments,
        EditedSpecGroups = EditedSpecGroups,
        UpdateMacroTextCounter = UpdateMacroTextCounter,
    }
end

-- ─── CreateConfigPanel ────────────────────────────────────────────────────────

function ns.CreateConfigPanel()
    if frames.configPanel then return end

    local accent = ns.GetThemeAccentName()
    local sr, sg, sb = UI.GetColorRGB("separator")

    -- ── Main frame ────────────────────────────────────────────────────────────
    local configPanel = UI.CreateHeaderedFrame(
        UI.UIParent or UIParent,
        "PriestAssistConfigPanel",
        ns.ADDON_DISPLAY_NAME,
        W, H,
        "FULLSCREEN_DIALOG", 20
    )
    frames.configPanel = configPanel
    configPanel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    RegisterScaledWindow(configPanel)
    -- The tab strip sits directly under the title and is its own box; a line
    -- between the two would be a second edge two pixels above the first.
    configPanel.titleSeparator:Hide()
    configPanel:Hide()
    -- Clearing focus commits a pending edit before the panel disappears.
    configPanel:SetScript("OnHide", function()
        UI.CloseDropdown()
        -- Closing ends a search: reopened, the panel shows a tab again.
        if configControls.searchBox then
            configControls.searchBox:SetText("")
            configControls.searchBox:ClearFocus()
        end
        if configControls.macroText then
            configControls.macroText:ClearFocus()
        end
        if configControls.aboutUrl then
            configControls.aboutUrl:ClearFocus()
        end
    end)

    -- The addon icon in the header used to be drawn here. It moved into
    -- UI.CreateHeaderedFrame in 1.10 so every window has one, not just this one.

    -- The title bar is taller here than on the other windows, and what is in
    -- it is larger: this is the window people look at for minutes, the others
    -- are read once and closed. UI.CreateHeaderedFrame builds the parts at the
    -- size every window shares; they are moved and resized here.
    local HEAD_MID = -(HEADER_END / 2) - 1
    local EDGE = PAD + 1

    configPanel.dragHandle:SetHeight(HEADER_END)

    -- The addon icon as a disc with a ring in the accent around it.
    local ICON = 30
    configPanel.icon:ClearAllPoints()
    configPanel.icon:SetSize(ICON, ICON)
    configPanel.icon:SetPoint("CENTER", configPanel, "TOPLEFT", EDGE + ICON / 2 + 2, HEAD_MID)
    UI.MakeRound(configPanel.icon, configPanel)

    local ring = UI.CreateDot(configPanel, ICON + 4, "accent", "ARTWORK")
    ring:SetPoint("CENTER", configPanel.icon, "CENTER", 0, 0)
    UI.OnAccentChanged(function() ring:SetColor("accent") end)

    UI.SetFontSize(configPanel.title, 18)
    configPanel.title:ClearAllPoints()
    configPanel.title:SetPoint("LEFT", configPanel.icon, "RIGHT", 12, 0)

    -- Version label, right after the title since 2.0; it sat at the far end of
    -- the bar, against the close button.
    -- Read from the TOC at runtime, so it never needs bumping by hand.
    local versionStr = C_AddOns and C_AddOns.GetAddOnMetadata(ns.ADDON_NAME, "Version")
    local versionLabel = UI.CreateFontString(configPanel,
        versionStr and ("v" .. versionStr) or "", "textDim", "FONT_SMALL")
    versionLabel:SetPoint("LEFT", configPanel.title, "RIGHT", 8, -2)

    -- Which specialisation the colours are following: its name behind a dot,
    -- in a box tinted the same way. Not a button. Hidden on anything that is
    -- not a priest, where there is no specialisation the addon knows.
    local specPill = CreateFrame("Frame", nil, configPanel)
    specPill:SetHeight(22)
    specPill:SetPoint("LEFT", versionLabel, "RIGHT", 12, 2)
    specPill.dot = UI.CreateDot(specPill, 8, "accent", "OVERLAY")
    specPill.dot:SetPoint("LEFT", specPill, "LEFT", 10, 0)
    specPill.text = UI.CreateFontString(specPill, "", "accent", "FONT_TITLE")
    specPill.text:SetPoint("LEFT", specPill.dot, "RIGHT", 6, 0)

    local function PaintSpecPill()
        local specID = ns.GetOwnPriestSpec and ns.GetOwnPriestSpec()

        if not specID then
            specPill:Hide()
            return
        end

        -- The name is the client's, so it is set as data and not translated.
        specPill.text:SetText((ns.GetSpecDisplay(specID)))
        specPill:SetWidth(math.ceil((specPill.text:GetStringWidth() or 0) + 34))

        local r, g, b = UI.GetColorRGB("accent")
        UI.SkinFrame(specPill, { r, g, b, 0.14 }, { r, g, b, 0.45 }, 8)
        specPill.dot:SetColor("accent")
        specPill:Show()
    end

    PaintSpecPill()
    UI.OnAccentChanged(PaintSpecPill)

    --- A specialisation change that does not change the accent -- the colours
    --- are switched off -- still changes the name in the title bar.
    function ns.UpdateConfigSpec()
        PaintSpecPill()
    end

    -- The close button, boxed like every other button in this window. On the
    -- other windows it is a bare cross that gets a box under the mouse.
    local close = configPanel.close
    close:ClearAllPoints()
    close:SetSize(28, 28)
    close:SetPoint("RIGHT", configPanel, "TOPRIGHT", -EDGE, HEAD_MID)
    UI.SkinFrame(close, "bgWidget", "border", 5)
    -- Hooked, so they run after the handlers the button came with and have
    -- the last word on its box. Those still colour the cross.
    close:HookScript("OnEnter", function(self) UI.SkinFrame(self, "bgHover", "accent", 5) end)
    close:HookScript("OnLeave", function(self) UI.SkinFrame(self, "bgWidget", "border", 5) end)
    close:HookScript("OnHide",  function(self) UI.SkinFrame(self, "bgWidget", "border", 5) end)

    -- Search, in the title bar next to the close button. Raised above the
    -- drag handle, which covers the whole bar and would otherwise take the
    -- click meant for the field.
    local searchBox = UI.CreateSearchBox(configPanel, 260, 28, "Search...")
    searchBox:SetPoint("RIGHT", close, "LEFT", -10, 0)
    searchBox:SetFrameLevel((configPanel:GetFrameLevel() or 20) + 3)
    configControls.searchBox = searchBox

    -- The window's scale, left of the search: smaller, the value, larger. The
    -- value is a button too and goes back to 100%. Boxed like the close
    -- button, and raised above the drag handle like the search field.
    do
        local level = (configPanel:GetFrameLevel() or 20) + 3

        local function HeadButton(text, width, onClick)
            local btn = CreateFrame("Button", nil, configPanel)
            btn:SetSize(width, 28)
            btn:SetFrameLevel(level)

            btn.label = UI.CreateFontString(btn, text, "text", "FONT_TITLE")
            btn.label:SetPoint("CENTER", 0, 0)

            local hovered, enabled = false, true

            local function Paint()
                local lit = hovered and enabled

                UI.SkinFrame(btn, lit and "bgHover" or "bgWidget", lit and "accent" or "border", 5)
                btn.label:SetColor(enabled and "text" or "textDim")
            end

            -- A step that is not there: the box stays, the sign goes grey and
            -- the mouse no longer lights it.
            function btn:SetAvailable(available)
                enabled = available and true or false
                Paint()
            end

            btn:SetScript("OnEnter", function() hovered = true; Paint() end)
            btn:SetScript("OnLeave", function() hovered = false; Paint() end)
            btn:SetScript("OnHide",  function() hovered = false; Paint() end)
            btn:SetScript("OnClick", function()
                if enabled then
                    onClick()
                end
            end)

            Paint()
            UI.OnAccentChanged(Paint)

            return btn
        end

        -- Each button passes itself as the point that stays put, so it is
        -- still under the mouse for the next click.
        local larger, value, smaller

        local function Step(direction, btn)
            ns.SetConfigScale(ns.GetConfigScale() + direction * SCALE_STEP, btn)
        end

        larger = HeadButton("+", 28, function() Step(1, larger) end)
        larger:SetPoint("RIGHT", searchBox, "LEFT", -10, 0)

        value = HeadButton("100%", 52, function() ns.SetConfigScale(1, value) end)
        value:SetPoint("RIGHT", larger, "LEFT", -4, 0)

        -- An en dash rather than the hyphen: the hyphen is half as wide as the
        -- plus beside it, and the true minus sign is not in every client font.
        smaller = HeadButton("\226\128\147", 28, function() Step(-1, smaller) end)
        smaller:SetPoint("RIGHT", value, "LEFT", -4, 0)

        function value.Update()
            local scale = ns.GetConfigScale()

            value.label:SetText(string.format("%d%%", math.floor(scale * 100 + 0.5)))
            smaller:SetAvailable(scale > SCALE_MIN + 0.001)
            larger:SetAvailable(scale < ScaleLimit() - 0.001)
        end

        value.Update()

        configControls.scaleDown  = smaller
        configControls.scaleValue = value
        configControls.scaleUp    = larger
    end

    -- ── Tab bar ───────────────────────────────────────────────────────────────
    -- One rounded strip holding every tab, the active one filled in the accent.
    -- Until 2.0 the tabs were bare labels on a full-width band with a 2px bar
    -- under the active one.
    local TAB_INSET = EDGE

    local tabBar = CreateFrame("Frame", nil, configPanel)
    tabBar:SetPoint("TOPLEFT",  configPanel, "TOPLEFT",  TAB_INSET, -HEADER_END)
    tabBar:SetPoint("TOPRIGHT", configPanel, "TOPRIGHT", -TAB_INSET, -HEADER_END)
    tabBar:SetHeight(TAB_H)
    UI.SkinFrame(tabBar, "bgInput", "border", 5)

    -- ── Scope line ────────────────────────────────────────────────────────────
    -- What the settings below apply to, or what a search found. Most tabs are
    -- the same in every profile and one is not, and until 2.0 nothing said
    -- which: the Macro tab's profile dropdown was the only hint.
    local scopeLabel = UI.CreateFontString(configPanel, "", "accent", 15)
    scopeLabel:SetPoint("LEFT", configPanel, "TOPLEFT", EDGE + 4, -(HEADER_END + TAB_H + SCOPE_H / 2) - 2)

    do
        local line = configPanel:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("TOPLEFT",  configPanel, "TOPLEFT",  EDGE, -(HEADER_END + TAB_H + SCOPE_H))
        line:SetPoint("TOPRIGHT", configPanel, "TOPRIGHT", -EDGE, -(HEADER_END + TAB_H + SCOPE_H))
        line:SetColorTexture(sr, sg, sb, 1)
    end

    -- ── Footer ────────────────────────────────────────────────────────────────
    -- A line and nothing behind the buttons. The lighter band that used to fill
    -- the footer was a rectangle reaching into both bottom corners, which a
    -- rounded window does not have.
    local footerSep = configPanel:CreateTexture(nil, "OVERLAY")
    footerSep:SetPoint("BOTTOMLEFT",  configPanel, "BOTTOMLEFT",  EDGE, FOOTER_H)
    footerSep:SetPoint("BOTTOMRIGHT", configPanel, "BOTTOMRIGHT", -EDGE, FOOTER_H)
    footerSep:SetHeight(1)
    footerSep:SetColorTexture(sr, sg, sb, 1)

    -- Footer: which profile is active on the left, the three actions on the
    -- right. The profile strip is new in 2.0. It does what a click in the
    -- Profiles tab's list does, from every tab, because which profile you are
    -- looking at matters on most of them and was only visible on two.
    local btnRow = UI.CreateFrame(configPanel, nil, CONTENT_W, 30)
    btnRow:SetPoint("BOTTOM", configPanel, "BOTTOM", 0, 11)

    local function FooterBtn(text, width, onClick)
        local btn = UI.CreateButton(btnRow, text, accent, width, 30)
        btn:SetOnClick(onClick)
        return btn
    end

    configControls.resetPositionButton = FooterBtn("Reset Position", 138, function()
        local dbase = ns.GetDB()
        dbase.reminderPoint = ns.CopyDefaults(ns.DEFAULTS.reminderPoint, {})
        ns.ApplyReminderSettings()
    end)
    configControls.resetPositionButton:SetPoint("RIGHT", 0, 0)

    configControls.updateButton = FooterBtn("Update Macro", 128, function()
        ns.RequestMacroUpdate(true)
    end)
    configControls.updateButton:SetPoint("RIGHT", configControls.resetPositionButton, "LEFT", -10, 0)

    configControls.testButton = FooterBtn("Test", 118, function()
        ns.ShowReminder(true)
    end)
    configControls.testButton:SetPoint("RIGHT", configControls.updateButton, "LEFT", -10, 0)

    do
        -- Through HeaderText, so it takes the heading's translation. A key of
        -- its own would be "Profile", which is also the German for the card
        -- titled "Profiles", and that title would be translated twice.
        local label = UI.CreateFontString(btnRow, HeaderText("Profile"), "textDim", "FONT_TITLE")
        label:SetPoint("LEFT", btnRow, "LEFT", 0, 0)

        local STRIP_GAP, SEG_PAD = 2, 14

        local strip = CreateFrame("Frame", nil, btnRow)
        strip:SetPoint("LEFT", label, "RIGHT", 10, 0)
        UI.SkinFrame(strip, "bgInput", "border", 5)

        local buttons = {}
        local x = STRIP_GAP

        for _, key in ipairs(ns.PROFILE_ORDER) do
            local btn = CreateFrame("Button", nil, strip)
            btn.key = key
            btn._hovered = false

            btn.text = UI.CreateFontString(btn, ns.GetProfileDisplayName(key), "textDim", "FONT_TITLE")
            btn.text:SetPoint("CENTER", 0, 0)

            local width = math.ceil((btn.text:GetStringWidth() or 0) + SEG_PAD * 2)
            btn:SetSize(width, 30 - STRIP_GAP * 2)
            btn:SetPoint("LEFT", strip, "LEFT", x, 0)
            x = x + width

            buttons[#buttons + 1] = btn
        end

        strip:SetSize(x + STRIP_GAP, 30)

        local active

        local function Paint()
            for _, btn in ipairs(buttons) do
                if btn.key == active then
                    UI.SkinFrame(btn, "accentFill", "accentFill", 3)
                    btn.text:SetColor("onAccent")
                elseif btn._hovered then
                    UI.SkinFrame(btn, "bgHover", nil, 3)
                    btn.text:SetColor("text")
                else
                    UI.SkinFrame(btn, nil, nil, 3)
                    btn.text:SetColor("textDim")
                end
            end
        end

        for _, btn in ipairs(buttons) do
            btn:SetScript("OnEnter", function(self) self._hovered = true; Paint() end)
            btn:SetScript("OnLeave", function(self) self._hovered = false; Paint() end)
            btn:SetScript("OnClick", function(self) ns.SetActiveProfile(self.key) end)
        end

        function strip:SetActive(key)
            active = key
            Paint()
        end

        UI.OnAccentChanged(Paint)
        Paint()

        configControls.footerProfiles = strip
    end

    -- ── Tab content frames ────────────────────────────────────────────────────
    local function MakeTab()
        local f = UI.CreateFrame(configPanel, nil, 1, 1)
        f:SetPoint("TOPLEFT",     configPanel, "TOPLEFT",     1 + PAD,    CONTENT_Y)
        f:SetPoint("BOTTOMRIGHT", configPanel, "BOTTOMRIGHT", -(1 + PAD), FOOTER_H + 2)
        f:Hide()
        return f
    end

    -- ── Tab button system ─────────────────────────────────────────────────────
    -- The registry is the whole list now. This function no longer knows what a
    -- tab contains, only that each one gets a frame and a button.
    local context   = ModuleContext()
    local tabFrames = {}
    local tabDefs   = {}
    local tabScopes = {}

    -- While a tab builds, every piece of text a widget is created with is
    -- noted on the card the widget sits in: that is the search's index. Text
    -- set later -- status lines, names that arrive after login -- is not in
    -- it, which is right: a search for a setting should not find a sentence
    -- about the current state of one.
    --
    -- The card is found by walking up from the widget, not by taking the one
    -- made last: a tab is free to make all its cards first and fill them
    -- afterwards. Eight steps is deeper than any widget nests, and a bound at
    -- all because the walk must end even where a parent is never nil.
    UI.SetLabelSink(function(text, parent)
        local frame = parent

        for _ = 1, 8 do
            if type(frame) ~= "table" then return end

            local card = cardOf[frame]

            if card then
                -- A slider's "0" and "120" are text too, and nobody looks
                -- for a setting by one of its end values.
                if not text:find("^[%d%s%p]*$") then
                    card.words[#card.words + 1] = text:lower()
                end

                return
            end

            frame = frame.GetParent and frame:GetParent() or nil
        end
    end)

    for index, def in ipairs(ns.GetConfigModules()) do
        local frame = MakeTab()

        buildingTab = index
        def.Build(frame, context)

        tabFrames[index] = frame
        tabDefs[index]   = def.title
        tabScopes[index] = def.Scope or false
    end

    buildingTab = nil
    UI.SetLabelSink(nil)

    local tabButtons = {}
    local activeTab  = 0

    -- True while search results are showing in place of a tab. Declared
    -- here, ahead of the search itself, because PaintTabs reads it.
    local searching = false

    --- Every tab button from the two things it depends on: which one is
    --- active and which one the mouse is on. Colours are looked up on each
    --- call, so this is also what an accent change runs.
    local function PaintTabs()
        for i, btn in ipairs(tabButtons) do
            -- No tab is the active one while results from all of them show.
            if i == activeTab and not searching then
                UI.SkinFrame(btn, "accentFill", "accentFill", 3)
                btn._lbl:SetColor("onAccent")
            elseif btn._hovered then
                UI.SkinFrame(btn, "bgHover", nil, 3)
                btn._lbl:SetColor("text")
            else
                UI.SkinFrame(btn, nil, nil, 3)
                btn._lbl:SetColor("textDim")
            end
        end
    end

    -- ── Search ────────────────────────────────────────────────────────────────
    -- Typing in the title bar replaces the tab with every card, from any tab,
    -- whose title or contents mention what was typed. The cards are the real
    -- ones, lifted out of their tabs and put back afterwards, so a setting
    -- found this way is changed right where it was found.
    local results = MakeTab()
    local hits = {}
    local scrolled = 0

    -- Only for a search that found nothing. How many it found is on the line
    -- under the tabs, where a tab says what it applies to.
    local resultInfo = UI.CreateFontString(results, "No setting matches this search.", "textDim", "FONT_NORMAL")
    resultInfo:SetPoint("TOPLEFT", results, "TOPLEFT", 4, -8)

    -- The cards get a frame of their own, cut off at its edges: a long result
    -- list is scrolled, and the cards pushed out at the top would otherwise
    -- lie across the tab strip.
    local resultArea = CreateFrame("Frame", nil, results)
    resultArea:SetAllPoints(results)

    if resultArea.SetClipsChildren then
        resultArea:SetClipsChildren(true)
    end

    --- The line under the tabs. A tab that is not the same in every profile
    --- says what it is instead, through `Scope` on its registration.
    local function PaintScope()
        if searching then
            scopeLabel:SetText(ns.Lf("Search results (%d)", #hits))
        elseif tabScopes[activeTab] then
            scopeLabel:SetText(tabScopes[activeTab]() or "")
        else
            scopeLabel:SetText(ns.L("All profiles (the same in every profile)"))
        end
    end

    configControls.scope = { Update = PaintScope }

    --- Full-width cards first, one under the other, then the rest in two
    --- columns below them. Everything is chained by anchors, so nothing here
    --- needs to know how tall a card is.
    local function PlaceHits()
        local top = -scrolled
        local lastFull, lastLeft, lastRight
        local narrow = 0

        for _, card in ipairs(hits) do
            if card.outer == CONTENT_W then
                card:Place(resultArea, lastFull, 0, top)
                lastFull = card
            end
        end

        for _, card in ipairs(hits) do
            if card.outer ~= CONTENT_W then
                narrow = narrow + 1

                if narrow % 2 == 1 then
                    card:Place(resultArea, lastLeft or lastFull, 0, top)
                    lastLeft = card
                else
                    card:Place(resultArea, lastRight or lastFull, COL_W + COL_GAP, top)
                    lastRight = card
                end
            end
        end
    end

    local function ApplySearch(text)
        local query = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

        UI.CloseDropdown()

        for _, card in ipairs(hits) do
            card:Home()
        end

        hits = {}
        scrolled = 0

        -- One letter matches nearly every card, and moving all of them on the
        -- first keystroke is a flash, not a result.
        if #query < 2 then
            if searching then
                searching = false
                results:Hide()
                for i, f in ipairs(tabFrames) do f:SetShown(i == activeTab) end
                PaintTabs()
                PaintScope()
            end

            return
        end

        for _, card in ipairs(cards) do
            for _, words in ipairs(card.words) do
                if words:find(query, 1, true) then
                    hits[#hits + 1] = card
                    card:SetTag(ns.L(tabDefs[card.tab] or ""))
                    break
                end
            end
        end

        PlaceHits()

        resultInfo:SetShown(#hits == 0)

        searching = true
        for _, f in ipairs(tabFrames) do f:Hide() end
        results:Show()
        PaintTabs()
        PaintScope()
    end

    -- Scrolls only while something is still out of sight below, measured at
    -- the moment of the scroll: by then the client has laid the cards out.
    results:EnableMouseWheel(true)
    results:SetScript("OnMouseWheel", function(self, delta)
        if delta < 0 then
            local floor = resultArea:GetBottom() or 0
            local lowest = floor

            for _, card in ipairs(hits) do
                lowest = math.min(lowest, card:GetBottom() or floor)
            end

            if lowest >= floor then
                return
            end
        end

        -- An open list belongs to a dropdown that is about to move away
        -- from under it.
        UI.CloseDropdown()

        scrolled = math.max(0, scrolled - delta * 40)
        PlaceHits()
    end)

    searchBox:SetOnTextChanged(ApplySearch)

    --- The same as typing it. Nothing in the addon calls this; it is here so
    --- a test can search without an edit box that takes keys.
    function ns.SetConfigSearch(text)
        searchBox:SetText(text or "")
    end

    local function ActivateTab(idx)
        -- Picking a tab is leaving the search, whichever tab it is.
        if searching then
            activeTab = idx
            searchBox:SetText("")
            searchBox:ClearFocus()
            return
        end

        if idx == activeTab then return end
        UI.CloseDropdown()
        activeTab = idx
        for i, f in ipairs(tabFrames) do f:SetShown(i == idx) end
        PaintTabs()
        PaintScope()
    end

    -- The strip is as wide as the content, and the tabs share it evenly.
    -- TAB_GAP is the strip's padding around the row of tabs.
    --
    -- Whole pixels, so no tab edge lands between two; what the division leaves
    -- over goes to the last tab rather than staying as a gap at the right end.
    local TAB_GAP = 2
    local TAB_ROOM = W - TAB_INSET * 2 - TAB_GAP * 2
    local TAB_W = math.floor(TAB_ROOM / #tabDefs)
    local tabX = TAB_GAP

    for i, name in ipairs(tabDefs) do
        local width = (i == #tabDefs) and (TAB_ROOM - TAB_W * (#tabDefs - 1)) or TAB_W

        local tabBtn = CreateFrame("Button", nil, tabBar)
        tabBtn:SetSize(width, TAB_H - TAB_GAP * 2)
        tabBtn:SetPoint("LEFT", tabBar, "LEFT", tabX, 0)
        tabX = tabX + width

        local lbl = UI.CreateFontString(tabBtn, name, "textDim", "FONT_TITLE")
        lbl:SetPoint("CENTER", 0, 0)
        tabBtn._lbl = lbl
        tabBtn._hovered = false

        tabBtn:SetScript("OnEnter", function(self)
            self._hovered = true
            PaintTabs()
        end)
        tabBtn:SetScript("OnLeave", function(self)
            self._hovered = false
            PaintTabs()
        end)

        local idx = i
        tabBtn:SetScript("OnClick", function() ActivateTab(idx) end)
        tabButtons[i] = tabBtn
    end

    -- ── TAB 1: General ────────────────────────────────────────────────────────

    -- ── TAB 2: Reminder ───────────────────────────────────────────────────────
    -- ── Buddy tab ─────────────────────────────────────────────────────────────
    --
    -- Global settings, not profile ones: where a HUD element sits belongs to the
    -- screen rather than to the specialisation. Everything applies at once
    -- except the two glow settings, which are baked into the aura button when it
    -- is created -- those rebuild the frame.


    -- ── TAB 3: Macro ──────────────────────────────────────────────────────────
    -- Everything on this tab belongs to the selected profile.

    -- ── TAB 4: Profiles ───────────────────────────────────────────────────────

    -- ── TAB 5: Priority ───────────────────────────────────────────────────────

    -- Elevate all dropdown lists above the panel
    local function ElevateAll()
        local level = (configPanel:GetFrameLevel() or 1) + 50
        local dropdowns = {
            configControls.fontDropdown,
            configControls.outlineDropdown,
            configControls.reminderStrata,
            configControls.macroScope,
            configControls.combatPotion,
            configControls.combatPotionQuality,
        }

        for _, contentType in ipairs(ns.CONTENT_ORDER) do
            dropdowns[#dropdowns + 1] = configControls.contentProfile
                and configControls.contentProfile[contentType]
        end

        for _, dd in ipairs(dropdowns) do
            Elevate(dd, configPanel)
            if dd and dd.list then dd.list:SetFrameLevel(level) end
        end
    end

    configPanel._elevateAll = ElevateAll

    ActivateTab(1)

    -- The widgets repaint themselves. What is left is everything a tab paints
    -- by hand in its Refresh -- the segments, the target preview's stripe --
    -- and the strip above, which belongs to no tab.
    UI.OnAccentChanged(function()
        PaintTabs()
        ns.RefreshConfigPanel()
    end)
end

-- ─── OpenConfigPanel ──────────────────────────────────────────────────────────

function ns.OpenConfigPanel()
    ns.CreateConfigPanel()
    UI.CloseDropdown()

    local configPanel = frames.configPanel
    configPanel:Show()

    -- After Show, because a hidden panel refuses to refresh.
    ns.RefreshConfigPanel()
    configPanel:Raise()
    configPanel:SetFrameStrata("FULLSCREEN_DIALOG")
    configPanel:SetFrameLevel(20)

    if configPanel._elevateAll then
        configPanel._elevateAll()
    end
end
