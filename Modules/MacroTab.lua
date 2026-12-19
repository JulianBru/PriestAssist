local ADDON_NAME, ns = ...

-- The Macro tab.
--
-- Rebuilt for the macro factory: one row per macro instead of one "primary
-- macro" dropdown, and only the macros of the specialisation the tab is editing
-- are shown. The spec selector was already here, so the row count follows from
-- it -- two for Shadow, three for Discipline and Holy -- and the tab stays flat
-- instead of needing six rows and a scroll bar.
--
-- Every row is built once, for all six macros, and shown or hidden on refresh.
-- Building them per specialisation would mean rebuilding widgets whenever the
-- selector moves, and the panel is built once at login.

local ROW_H = 34

-- Which macros belong to a specialisation: the ones it owns, plus the ones that
-- belong to no specialisation in particular. Power Infusion is the second kind,
-- because the spell is the one thing all three specs share.
local function MacrosForSpec(specKey)
    local list = {}

    for _, entry in ipairs(ns.MACRO_CATALOGUE) do
        if entry.spec == nil or entry.spec == specKey then
            list[#list + 1] = entry
        end
    end

    return list
end

ns.RegisterConfigModule({
    id    = "macro",
    order = 30,
    title = "Macro",

    -- The only tab whose settings differ between profiles, and between the
    -- three specialisations within one.
    Scope = function()
        -- The name comes back in English; the catalogue has it.
        local profile = ns.L(ns.GetProfileDisplayName(ns.GetActiveProfileKey()))
        local spec = ns.GetEditedSpecKey()

        if ns.SPEC_PROFILE_NAMES[spec] then
            return ns.Lf("Profile: %s / %s", profile, (ns.GetSpecDisplay(spec)))
        end

        return ns.Lf("Profile: %s", profile)
    end,

    Build = function(p, ctx)
        local accent = ns.GetThemeAccentName()
        local controls = ns.frames.configControls

        -- One card across the window for the macros themselves, since their
        -- rows are the widest thing in the panel; what they share and the text
        -- field sit below it, side by side. Until 2.0 these were four sections
        -- one under the other, each re-anchored by hand when a row came or went.
        local card = ctx.Card(p, "Macros")
        controls.macroCard = card

        -- Which specialisation's macros these are, chosen at the right end of a
        -- line that says so. The line is a frame of its own because the
        -- buttons' width follows the specialisations' names, which arrive
        -- after login.
        --
        -- The profile dropdown that stood here until 2.0 is gone. It set the
        -- active profile, which the row at the bottom of the window now does
        -- from every tab, and the line under the tabs names it.
        local specRow = CreateFrame("Frame", nil, card)
        specRow:SetSize(card.width, 24)
        card:Row(specRow, 10)

        local specHint = ns.UI.CreateFontString(specRow,
            "Macros of the specialisation you are editing", "textDim", "FONT_SMALL")
        specHint:SetPoint("LEFT", specRow, "LEFT", 0, 0)

        controls.macroSpecSegments = ctx.MakeSpecSegments(card, ctx.EditedSpecGroups(),
            function(specID) ns.SetEditedSpecKey(specID) end, 22)
        controls.macroSpecSegments:SetPoint("RIGHT", specRow, "RIGHT", 0, 0)

        -- ── One row per macro ─────────────────────────────────────────────────
        -- The column headings' row. The macro rows hang off it in Refresh, so
        -- it keeps the name the section header had that they used to hang off.
        local secMacros = CreateFrame("Frame", nil, card)
        secMacros:SetSize(card.width, 12)
        card:Row(secMacros, 10)
        controls.macroRowsSection = secMacros

        local NAME_W = 170
        local TRINKET_W = 150
        local EXTRA_X = NAME_W + TRINKET_W + 20

        -- Column captions once, above the rows. Labelling each dropdown the way
        -- the old single-macro tab did would cost a line of height per macro,
        -- and three rows of "Trinket" says no more than one.
        local headMacro = ns.UI.CreateFontString(secMacros, "Macro", "textDim", "FONT_SMALL")
        headMacro:SetPoint("LEFT", secMacros, "LEFT", 0, 0)

        local headTrinket = ns.UI.CreateFontString(secMacros, "Trinket", "textDim", "FONT_SMALL")
        headTrinket:SetPoint("LEFT", secMacros, "LEFT", NAME_W + 8, 0)

        local headExtras = ns.UI.CreateFontString(secMacros, "Also in this macro",
            "textDim", "FONT_SMALL")
        headExtras:SetPoint("LEFT", secMacros, "LEFT", EXTRA_X, 0)

        controls.macroRowsHeader = headTrinket
        controls.macroExtraX = EXTRA_X
        controls.macroRows = {}

        for _, entry in ipairs(ns.MACRO_CATALOGUE) do
            local row = CreateFrame("Frame", nil, card)
            row:SetSize(card.width, ROW_H)

            -- The spell's own name, so the row says what it casts rather than
            -- repeating the macro's two-letter suffix. Falls back to the macro
            -- name before the spell database is ready.
            row.label = ns.UI.CreateFontString(row, entry.name, "text", "FONT_TITLE")
            row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
            row.label:SetWidth(NAME_W)
            row.label:SetJustifyH("LEFT")

            -- And under it the macro's own name, the one to look for in the
            -- game's macro window.
            row.macroName = ns.UI.CreateFontString(row, entry.name, "textDim", 10)
            row.macroName:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 3)

            row.trinket = ns.UI.CreateDropdown(row, TRINKET_W, 4)
            row.trinket:SetPoint("LEFT", row, "LEFT", NAME_W + 8, 0)
            row.trinket:SetItems(ns.TRINKET_OPTIONS)
            row.trinket:SetOnSelect(function(value)
                ns.GetProfileForEditedMacro(entry.id).macros[entry.id].trinket = value
                ns.RequestMacroUpdate()
                ns.RefreshConfigPanel()
            end)

            -- In the extras column, not the trinket's. It sat under "Trinket"
            -- first, and the heading then said something false about the one
            -- row it stood over: Power Word: Barrier has no trinket, and a
            -- column heading that lies is worse than an empty cell. Under
            -- "Also in this macro" it is at least true -- the placement
            -- conditional is part of the macro.
            --
            -- The trinket cell stays empty for this row rather than being
            -- filled with something. Nothing belongs there.
            if entry.alternative and entry.alternative.placement then
                local alternative = entry.alternative

                row.placement = ns.UI.CreateDropdown(row, TRINKET_W + 40, 4)
                row.placement:SetPoint("LEFT", row, "LEFT", EXTRA_X, 0)
                row.placement:SetItems(ns.MACRO_PLACEMENT_OPTIONS)
                row.placement:SetOnSelect(function(value)
                    ns.GetProfileForEditedMacro(alternative.id)
                        .macros[alternative.id].placement = value
                    ns.RequestMacroUpdate()
                    ns.RefreshConfigPanel()
                end)
            end

            row.racial = ns.UI.CreateCheckButton(row, "Racial", function(checked)
                ns.GetProfileForEditedMacro(entry.id).macros[entry.id].racial =
                    checked and true or false
                ns.RequestMacroUpdate()
                ns.RefreshConfigPanel()
            end)
            -- The Power Infusion macro's own spell is Power Infusion, so there
            -- is nothing to opt into; every other macro may carry the line.
            if entry.id ~= "standalone" then
                row.powerInfusion = ns.UI.CreateCheckButton(row, "Power Infusion",
                    function(checked)
                        ns.GetProfileForEditedMacro(entry.id).macros[entry.id].powerInfusion =
                            checked and true or false
                        ns.RequestMacroUpdate()
                        ns.RefreshConfigPanel()
                    end)
            end

            -- Declared in the catalogue, not offered everywhere: only Evangelism
            -- lands on you and wastes itself when nothing is targeted.
            if entry.mouseover then
                row.mouseover = ns.UI.CreateCheckButton(row, "Mouseover",
                    function(checked)
                        ns.GetProfileForEditedMacro(entry.id).macros[entry.id].mouseover =
                            checked and true or false
                        ns.RequestMacroUpdate()
                        ns.RefreshConfigPanel()
                    end)
            end

            -- Positions come from the refresh, not from here: which of the three
            -- is present depends on the macro and on the character's race, and
            -- fixed columns either leave a hole or run off the edge.

            -- Anchored and hidden from the start. A frame with no position at
            -- all leaves its children nowhere in particular, and the refresh is
            -- the first thing to give it one.
            row:SetPoint("TOPLEFT", secMacros, "BOTTOMLEFT", 0, -6)
            row:Hide()

            controls.macroRows[entry.id] = row
        end

        -- ── Shared across the profile ─────────────────────────────────────────
        local cardShared = ctx.Card(p, "Shared", { column = 1, below = card })

        -- The potion across the card, then its two details side by side.
        local POTION_W  = cardShared.width
        local QUALITY_W = math.floor((cardShared.width - 8) / 2)

        controls.combatPotion = ns.UI.CreateDropdown(cardShared, POTION_W, 8)
        cardShared:Row(controls.combatPotion, "label")
        controls.combatPotion:SetLabel("Combat Potion")
        controls.combatPotion:SetItems(ns.COMBAT_POTION_OPTIONS)
        controls.combatPotion:SetOnSelect(function(value)
            ns.GetEditedProfile().combatPotion = value
            ns.RequestMacroUpdate()
            ns.RefreshConfigPanel()
        end)

        controls.combatPotionQuality = ns.UI.CreateDropdown(cardShared, QUALITY_W, 4)
        cardShared:Row(controls.combatPotionQuality, "label")
        controls.combatPotionQuality:SetLabel("Potion Priority")
        controls.combatPotionQuality:SetItems(ns.COMBAT_POTION_QUALITY_OPTIONS)
        controls.combatPotionQuality:SetOnSelect(function(value)
            ns.GetEditedProfile().combatPotionQuality =
                tonumber(value) or ns.PROFILE_DEFAULTS.combatPotionQuality
            ns.RequestMacroUpdate()
            ns.RefreshConfigPanel()
        end)

        -- The potion is the one shared cooldown that cannot sit in two macros:
        -- a trinket already on cooldown does nothing, a second potion is drunk.
        controls.potionMacro = ns.UI.CreateDropdown(cardShared, QUALITY_W, 4)
        controls.potionMacro:SetPoint("TOPLEFT", controls.combatPotionQuality, "TOPRIGHT", 8, 0)
        controls.potionMacro:SetLabel("Potion goes in")
        controls.potionMacro:SetOnSelect(function(value)
            ns.GetEditedProfile().potionMacro = value
            ns.RequestMacroUpdate()
            ns.RefreshConfigPanel()
        end)

        controls.potionBeforeTrinket = ns.UI.CreateCheckButton(cardShared,
            "Use the potion before the trinket",
            function(checked)
                ns.GetEditedProfile().potionBeforeTrinket = checked and true or false
                ns.RequestMacroUpdate()
                ns.RefreshConfigPanel()
            end)
        cardShared:Row(controls.potionBeforeTrinket)

        controls.announceTarget = ns.UI.CreateCheckButton(cardShared,
            "Announce target in party or raid chat",
            function(checked)
                ns.GetEditedProfile().announceTarget = checked and true or false
            end)
        cardShared:Row(controls.announceTarget, 8)

        -- Warnings (shown only when relevant, height follows the content)
        -- In the card with the macro rows, under the last of them: what it
        -- warns about is a checkbox in one of those rows. Across the window it
        -- is two lines; in the half-width card below it was three, and that
        -- card then reached into the footer. Not a row: it comes and goes,
        -- and Refresh puts it under the last row showing.
        controls.macroNotice = ns.UI.CreateNotice(card, card.width, ns.WARNING_ICON_PATH)
        controls.macroNotice:SetPoint("TOPLEFT", secMacros, "BOTTOMLEFT", 0, -10)
        controls.macroNotice:Hide()

        -- ── Editable macro text ───────────────────────────────────────────────
        -- One field for whichever macro the picker points at, rather than one
        -- field per macro: three boxes of 120 pixels do not fit, and only one is
        -- ever being edited.
        local cardText = ctx.Card(p, "Macro Text", { column = 2, below = card })

        -- Which macro, across the card, and its text under it.
        controls.macroTextPick = ns.UI.CreateDropdown(cardText, cardText.width, 4)
        cardText:Row(controls.macroTextPick)
        controls.macroTextPick:SetOnSelect(function(value)
            ns.state.editMacro = value
            ns.RefreshConfigPanel()
        end)

        -- A fixed height since 2.0. It used to take whatever the tab had left
        -- below everything else, which was the only thing on the tab that
        -- could be squeezed -- and was, twice, down to four lines.
        controls.macroText = ns.UI.CreateEditBox(cardText, cardText.width, 112)
        controls.macroText:SetAccent(accent)
        controls.macroText:SetMaxLetters(ns.MACRO_MAX_LENGTH)
        cardText:Row(controls.macroText)

        controls.macroTextHint = ns.UI.CreateFontString(cardText,
            "Click away to apply. Generated lines are rebuilt automatically.",
            "textDim", "FONT_SMALL")
        cardText:Row(controls.macroTextHint, 6)

        controls.macroTextCounter = ns.UI.CreateFontString(cardText, "", "textDim", "FONT_SMALL")
        controls.macroTextCounter:SetPoint("TOPRIGHT", controls.macroText, "BOTTOMRIGHT", 0, -6)

        controls.macroText:SetOnTextChanged(function(text)
            ctx.UpdateMacroTextCounter(text)
        end)

        controls.macroText:SetOnCommit(function(text)
            ns.ApplyMacroTextFromPanel(text,
                controls.macroText._variant,
                controls.macroText._generated,
                controls.macroText._profile)
            ns.RefreshConfigPanel()
        end)
    end,

    Refresh = function(view)
        local db, cc = view.db, view.cc
        local profile, profileKey = view.profile, view.profileKey
        local UpdateMacroTextCounter = view.UpdateMacroTextCounter

        if cc.announceTarget then cc.announceTarget:SetChecked(profile.announceTarget and true or false) end
        if cc.combatPotion   then cc.combatPotion:SetSelectedValue(profile.combatPotion or ns.PROFILE_DEFAULTS.combatPotion) end
        if cc.combatPotionQuality then cc.combatPotionQuality:SetSelectedValue(profile.combatPotionQuality or ns.PROFILE_DEFAULTS.combatPotionQuality) end
        if cc.potionBeforeTrinket then cc.potionBeforeTrinket:SetChecked(profile.potionBeforeTrinket and true or false) end

        if not cc.macroRows then
            return
        end

        local visible = MacrosForSpec(ns.GetEditedSpecKey())
        local racialID, racialName, racialIcon = ns.GetKnownRacial()

        -- Anchored on refresh rather than at build: which rows are visible
        -- follows the specialisation selector, and a hidden row must not leave
        -- a gap where it would have been.
        local previous = cc.macroRowsSection
        local offset = -6

        for _, entry in ipairs(visible) do
            local row = cc.macroRows[entry.id]

            -- The talented shape of this macro. For Ultimate Penitence that may
            -- be Power Word: Barrier, which is a different spell with different
            -- settings under its own id -- so the row is drawn for `form`, not
            -- for the catalogue entry.
            --
            -- ResolveMacroForm answers for the character that is logged in. The
            -- tab can edit another specialisation's profile, where the question
            -- has no answer, and it falls back to the main entry there: the
            -- alternative's stored settings are left alone, just not shown.
            local form = ns.ResolveMacroForm(entry.id)
            local shown = ns.MACRO_BY_ID[form] or entry
            local settings = profile.macros and profile.macros[form] or {}
            local alternate = shown.main ~= nil

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, offset)
            row:Show()

            previous, offset = row, -4

            row.label:SetText(ns.GetSpellName(shown.spellID, shown.name))

            -- One of the two, never both. Trinket, racial and Power Infusion
            -- belong to a damage cooldown; nobody presses a defensive to spend
            -- them, so the alternative offers a placement instead and nothing
            -- else.
            row.trinket:SetShown(not alternate)
            row.trinket:SetSelectedValue(settings.trinket or "none")

            if row.placement then
                row.placement:SetShown(alternate)
                row.placement:SetSelectedValue(settings.placement or "none")
            end

            -- Only characters with one of the four on-use racials see the box,
            -- and it is labelled with the one they actually have.
            row.racial:SetShown(racialName ~= nil and not alternate)
            row.racial:SetChecked(settings.racial and true or false)

            if racialName and row.racial.SetLabel then
                local icon = racialIcon and ("|T" .. racialIcon .. ":14:14:0:0|t ") or ""
                row.racial:SetLabel(icon .. racialName)
            end

            if row.racial.SetTooltipSpell then
                row.racial:SetTooltipSpell(racialID)
            end

            if row.powerInfusion then
                row.powerInfusion:SetShown(not alternate)
                row.powerInfusion:SetChecked(settings.powerInfusion and true or false)
            end

            if row.mouseover then
                row.mouseover:SetShown(not alternate)
                row.mouseover:SetChecked(settings.mouseover and true or false)
            end

            -- Packed left to right, in the order they matter: the two that
            -- belong to this macro first, the character-wide racial last.
            --
            -- Fixed columns cannot do this. Three of them are only sometimes
            -- present -- the racial depends on the race, the mouseover on the
            -- spell -- so a fixed layout either leaves a gap where nothing is
            -- or runs past the right edge on the one row that has all three.
            --
            -- The step comes from the checkbox itself. It measured its own label
            -- when it was built, and the racial measured its again a few lines
            -- up when SetLabel gave it this character's spell -- so its width is
            -- the width of what is on screen, and the spacing here and the
            -- clickable area cannot drift apart.
            local x = cc.macroExtraX

            for _, part in ipairs({ "powerInfusion", "mouseover", "racial" }) do
                local box = row[part]

                if box and box:IsShown() then
                    box:ClearAllPoints()
                    box:SetPoint("LEFT", row, "LEFT", x, 0)

                    x = x + (box:GetWidth() or 20) + 18
                end
            end
        end

        for _, entry in ipairs(ns.MACRO_CATALOGUE) do
            local shown = false

            for _, visibleEntry in ipairs(visible) do
                shown = shown or (visibleEntry.id == entry.id)
            end

            if not shown then
                cc.macroRows[entry.id]:Hide()
            end
        end

        -- The card ends under the last row showing, and the two cards below
        -- follow it by themselves. Until 2.0 the next section was re-anchored
        -- here by hand.
        if cc.macroCard then
            cc.macroCard:FitTo(previous)
            cc.macroCard.lastMacroRow = previous
        end

        -- The potion and the text field both name a macro, and both lists hold
        -- only what this specialisation has.
        --
        -- Named by the talented spell, the same way the rows above are. The
        -- value stays the catalogue id -- it is what both settings store and
        -- what the text field edits -- but a list that said "Ultimate
        -- Penitence" next to a row and a body that both said Power Word:
        -- Barrier was three names for one macro and only one of them right.
        local options = {}

        for _, entry in ipairs(visible) do
            local shown = ns.MACRO_BY_ID[ns.ResolveMacroForm(entry.id)] or entry

            options[#options + 1] = {
                text = ns.GetSpellName(shown.spellID, shown.name),
                value = entry.id,
            }
        end

        if cc.potionMacro then
            cc.potionMacro:SetItems(options)
            cc.potionMacro:SetSelectedValue(profile.potionMacro or "standalone")
        end

        local editing = ns.state.editMacro

        local editable = false
        for _, entry in ipairs(visible) do
            editable = editable or (entry.id == editing)
        end

        if not editable then
            editing = visible[1] and visible[1].id or "standalone"
            ns.state.editMacro = editing
        end

        if cc.macroTextPick then
            cc.macroTextPick:SetItems(options)
            cc.macroTextPick:SetSelectedValue(editing)
        end

        if cc.macroNotice then
            local entries = {}

            if ns.ShouldShowVoidformMadnessWarning(profile) then
                entries[#entries + 1] = { text = ns.GetVoidformMadnessWarningText(), color = "danger" }
            end

            cc.macroNotice:SetLines(entries)
            cc.macroNotice:SetShown(#entries > 0)

            -- Under the last macro row showing, and the card then ends below
            -- the notice. Without one it ends below that row, see above.
            if #entries > 0 and cc.macroCard and cc.macroCard.lastMacroRow then
                cc.macroNotice:ClearAllPoints()
                cc.macroNotice:SetPoint("TOPLEFT", cc.macroCard.lastMacroRow, "BOTTOMLEFT", 0, -10)
                cc.macroCard:FitTo(cc.macroNotice)
            end
        end

        -- Never overwrite the field while the user is typing in it.
        if cc.macroText and not cc.macroText:IsFocused() then
            local generatedBody = ns.BuildGeneratedMacroBody(editing, profile)
            local macroBody = ns.BuildMacroBody(editing, profile)

            -- Remember which macro and profile the content belongs to, and exactly
            -- which lines were shown as generated. A commit is split against that
            -- snapshot, so no switch in between can misfile the player's own lines.
            cc.macroText._variant = editing
            cc.macroText._profile = profileKey
            cc.macroText._generated = generatedBody
            -- The macro body carries the assigned target's name.
            cc.macroText:SetText(ns.UI.ApplyGlyphFallback(cc.macroText, macroBody))
            UpdateMacroTextCounter(macroBody)
        end
    end,
})
