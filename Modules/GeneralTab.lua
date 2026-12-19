local ADDON_NAME, ns = ...

-- The General tab. Moved out of Config.lua under 6.7; the body is unchanged
-- apart from reaching the shared helpers through ctx and ns.

ns.RegisterConfigModule({
    id    = "general",
    order = 10,
    title = "General",

    Build = function(p, ctx)
        local accent = ns.GetThemeAccentName()
        local controls = ns.frames.configControls

        -- The panel's own colours, derived here rather than inherited.
        -- These were upvalues of ns.CreateConfigPanel until 6.7 moved the
        -- tab out; the extraction rewrote UI. and configControls. and left
        -- them behind as nil globals, which SetBackdropBorderColor then
        -- refused with "bad argument #1".
        local sr, sg, sb = ns.UI.GetColorRGB("separator")

        -- Two columns since 2.0. Left is what the addon does for you right
        -- now and how it behaves; right is where the target comes from, in the
        -- order the sources outrank each other, and the macros below them.
        local cardTarget = ctx.Card(p, "Current Target", { column = 1 })

        -- Above the settings rather than below them: it is the answer to the
        -- question people open this panel with.
        local preview = CreateFrame("Frame", nil, cardTarget)
        cardTarget:Row(preview)
        preview:SetSize(cardTarget.width, 52)
        ns.UI.SkinFrame(preview, "bgWidget", "border", 5)

        controls.previewFrame = preview

        -- A stripe down the left edge, carrying the class colour. The row is
        -- otherwise a grey box with grey text in a panel full of grey boxes,
        -- and this is the one line that should be findable without reading.
        controls.previewStripe = preview:CreateTexture(nil, "ARTWORK")
        -- Short of the corners by their radius: the box is rounded since 2.0
        -- and a stripe running the full height would stick out of both.
        controls.previewStripe:SetPoint("TOPLEFT", preview, "TOPLEFT", 1, -5)
        controls.previewStripe:SetPoint("BOTTOMLEFT", preview, "BOTTOMLEFT", 1, 5)
        controls.previewStripe:SetWidth(3)

        local iconHolder = CreateFrame("Frame", nil, preview)
        iconHolder:SetSize(32, 32)
        iconHolder:SetPoint("LEFT", preview, "LEFT", 12, 0)

        -- The icon's one-pixel frame: a filled square behind an icon that is
        -- inset by one. It was a backdrop edge until 2.0.
        local iconEdge = iconHolder:CreateTexture(nil, "BACKGROUND")
        iconEdge:SetAllPoints()
        iconEdge:SetColorTexture(sr, sg, sb, 1)

        controls.previewIcon = iconHolder:CreateTexture(nil, "ARTWORK")
        controls.previewIcon:SetPoint("TOPLEFT", 1, -1)
        controls.previewIcon:SetPoint("BOTTOMRIGHT", -1, 1)

        controls.previewName = ns.UI.CreateFontString(preview, "", "text", "FONT_HEADER")
        controls.previewName:SetPoint("BOTTOMLEFT", iconHolder, "RIGHT", 10, 2)
        controls.previewName:SetWordWrap(false)

        controls.previewDetail = ns.UI.CreateFontString(preview, "", "textDim", "FONT_SMALL")
        controls.previewDetail:SetPoint("TOPLEFT", iconHolder, "RIGHT", 10, -4)
        controls.previewDetail:SetWordWrap(false)

        -- Top right, on the name's line: a quiet label on the row rather than
        -- something competing with the detail line underneath.
        controls.previewSource = ns.UI.CreateFontString(preview, "", "textDim", "FONT_SMALL")
        controls.previewSource:SetPoint("RIGHT", preview, "RIGHT", -12, 9)
        controls.previewSource:SetJustifyH("RIGHT")
        controls.previewSource:SetWordWrap(false)

        local cardGeneral = ctx.Card(p, "General", { column = 1, below = cardTarget })

        controls.reminderEnabled = ns.UI.CreateCheckButton(cardGeneral,
            "Show raid and dungeon reminder",
            function(checked)
                ns.GetDB().reminderEnabled = checked and true or false
                ns.UpdateReminderVisibility()
            end)
        -- Two columns, sized to their contents rather than split evenly: the
        -- left pair's labels are short and the right pair's are long, and equal
        -- halves would clip "Warn on ready check if your target is missing" by
        -- a few pixels at any panel width worth having.
        -- One below the other since 2.0. They were pairs side by side, 274
        -- apart, which a card half the window wide has no room for.
        cardGeneral:Row(controls.reminderEnabled)

        controls.validateTarget = ns.UI.CreateCheckButton(cardGeneral,
            "Warn on ready check if your target is missing",
            function(checked)
                ns.GetDB().validateTargetOnReadyCheck = checked and true or false
            end)
        cardGeneral:Row(controls.validateTarget, 8)

        controls.minimapEnabled = ns.UI.CreateCheckButton(cardGeneral,
            "Show minimap button",
            function(checked)
                local d = ns.GetDB()
                d.minimap.hidden = not checked
                ns.UpdateMinimapButtonVisibility()
            end)
        cardGeneral:Row(controls.minimapEnabled, 8)

        controls.muteChat = ns.UI.CreateCheckButton(cardGeneral,
            "Silence chat messages from PriestAssist",
            function(checked)
                -- Said before the flag takes effect, or the confirmation would
                -- be the first thing swallowed.
                if checked then
                    ns.Print("Chat messages are now silenced. The reminder frame and this " ..
                        "panel still show everything.", "A5AAD9")
                end

                ns.GetDB().muteChat = checked and true or false

                if not checked then
                    ns.Print("Chat messages are back on.", "A5AAD9")
                end
            end)
        cardGeneral:Row(controls.muteChat, 8)

        -- ── Appearance ────────────────────────────────────────────────────────
        -- Its own card, bottom left: how the panel looks is not about Power
        -- Infusion, and the other settings in this column are.
        local cardLook = ctx.Card(p, "Appearance", { column = 1, below = cardGeneral })

        controls.specColors = ns.UI.CreateCheckButton(cardLook,
            "Use the colour of your specialisation",
            function(checked)
                ns.GetDB().useSpecColors = checked and true or false
                ns.ApplyThemeAccent()
            end)
        cardLook:Row(controls.specColors)

        -- Says what the box is doing right now, like the two hints in the
        -- right column. Filled in by Refresh.
        controls.specColorsHint = ns.UI.CreateFontString(cardLook, "", "textDim", "FONT_SMALL")
        cardLook:Row(controls.specColorsHint, 6)
        controls.specColorsHint:SetWidth(cardLook.width)
        controls.specColorsHint:SetJustifyH("LEFT")

        -- ── Raid note ─────────────────────────────────────────────────────────
        -- The note format is the one thing about this feature nobody can guess,
        -- so the example sits one click away rather than in the readme.
        local cardNote = ctx.Card(p, "Raid Note", { column = 2, info = function() ns.ShowNoteHelp() end })
        controls.noteHelp = cardNote.info

        controls.useNoteAssignment = ns.UI.CreateCheckButton(cardNote,
            "Take the Power Infusion target from the raid note",
            function(checked)
                ns.GetDB().useNoteAssignment = checked and true or false

                if checked then
                    -- force: report right away instead of waiting for a change.
                    ns.CheckNoteAssignment(true)
                end

                ns.RefreshConfigPanel()
            end)
        cardNote:Row(controls.useNoteAssignment)

        controls.noteStatus = ns.UI.CreateFontString(cardNote, "", "textDim", "FONT_SMALL")
        cardNote:Row(controls.noteStatus, 8)
        controls.noteStatus:SetWidth(cardNote.width)
        controls.noteStatus:SetJustifyH("LEFT")
        controls.noteStatus:SetSpacing(3)

        -- Named after the tab it draws from, the same way the card above is
        -- named after the raid note: heading says where the target comes from,
        -- checkbox says what happens. Below the note, because the note outranks
        -- it -- reading order matches the order they apply in.
        --
        -- The most machinery of any feature here -- ranking, hero talents,
        -- precedence, priest-to-priest comms -- and a status line cannot carry
        -- it, hence the Info button.
        local cardGain = ctx.Card(p, "Damage Gain",
            { column = 2, below = cardNote, info = function() ns.ShowDamageGainHelp() end })
        controls.autoAssignHelp = cardGain.info

        controls.autoAssign = ns.UI.CreateCheckButton(cardGain,
            "Take the Power Infusion target from the Damage Gain list",
            function(checked)
                ns.GetDB().autoAssignTarget = checked and true or false

                if checked then
                    ns.MaintainAssignment()
                end

                ns.RefreshConfigPanel()
            end)
        cardGain:Row(controls.autoAssign)

        controls.autoAssignStatus = ns.UI.CreateFontString(cardGain, "", "textDim", "FONT_SMALL")
        cardGain:Row(controls.autoAssignStatus, 8)
        controls.autoAssignStatus:SetWidth(cardGain.width)
        controls.autoAssignStatus:SetJustifyH("LEFT")
        controls.autoAssignStatus:SetSpacing(3)

        -- Two checkboxes rather than one three-way dropdown: a dropdown needs a
        -- label above it and costs 54px on a tab that had none to spare, and
        -- "off" and "lead only" are not really the same kind of choice anyway --
        -- one is whether to take part, the other is from whom.
        controls.answerTop = ns.UI.CreateCheckButton(cardGain,
            "Answer !pa top in chat",
            function(checked)
                ns.GetDB().answerTopRequests = checked and "everyone" or "nobody"
                ns.RefreshConfigPanel()
            end)
        cardGain:Row(controls.answerTop, 10)

        controls.answerTopLeadOnly = ns.UI.CreateCheckButton(cardGain,
            "Only from lead and assist",
            function(checked)
                ns.GetDB().answerTopRequests = checked and "leadassist" or "everyone"
                ns.RefreshConfigPanel()
            end)
        controls.answerTopLeadOnly:SetPoint("TOPLEFT", controls.answerTop, "TOPLEFT",
            math.floor(cardGain.width / 2), 0)

        -- Global on purpose: there are exactly two macros, they cannot change
        -- tab per zone without losing their action bar placement.
        local cardMacros = ctx.Card(p, "Macros", { column = 2, below = cardGain })

        controls.macroScope = ns.UI.CreateDropdown(cardMacros, cardMacros.width, 4)
        -- The dropdown's own label is drawn 6px above it, so anchoring at -20
        -- put "Macro Tab" straight through the "MACROS" heading. This clears it.
        cardMacros:Row(controls.macroScope, "label")
        controls.macroScope:SetLabel("Macro Tab")
        controls.macroScope:SetItems(ns.MACRO_SCOPE_OPTIONS)
        controls.macroScope:SetOnSelect(function(value)
            local d = ns.GetDB()
            if d.macroScope == value then return end

            d.macroScope = value
            ns.RequestMacroUpdate()
            ns.RefreshConfigPanel()
        end)
    end,
    -- Moved out of ns.RefreshConfigPanel with 6.7. The body is unchanged; the
    -- four values it used to read from that function's scope arrive in `state`.
    Refresh = function(view)
        local db, cc = view.db, view.cc
        local profile, profileKey = view.profile, view.profileKey
        local SetPreviewIcon = view.SetPreviewIcon

        if cc.reminderEnabled     then cc.reminderEnabled:SetChecked(db.reminderEnabled and true or false) end
        if cc.minimapEnabled      then cc.minimapEnabled:SetChecked(not (db.minimap and db.minimap.hidden)) end
        if cc.specColors          then cc.specColors:SetChecked(db.useSpecColors ~= false) end
        if cc.specColorsHint then
            cc.specColorsHint:SetText(ns.L(db.useSpecColors ~= false
                and "The window follows Shadow, Discipline or Holy."
                or "Off. The window uses plain white."))
        end
        if cc.useNoteAssignment   then cc.useNoteAssignment:SetChecked(db.useNoteAssignment and true or false) end
        if cc.previewName then
            local view = ns.GetAssignmentOverview()

            -- Fetched here, not borrowed from CreateConfigPanel: those are locals
            -- in that function, and `db` up there is a colour while `db` in here is
            -- the database.
            local accentR, accentG, accentB = ns.UI.GetColorRGB(ns.GetThemeAccentName())
            local dimR, dimG, dimB = ns.UI.GetColorRGB("textDim")
            local dangerR, dangerG, dangerB = ns.UI.GetColorRGB("danger")

            if view.name == "" then
                SetPreviewIcon(cc.previewIcon, nil, nil)
                cc.previewIcon:SetDesaturated(true)
                cc.previewStripe:SetColorTexture(dimR, dimG, dimB, 0.5)
                cc.previewName:SetTextSafe(ns.L("No target"))
                cc.previewName:SetColor("textDim")
                cc.previewDetail:SetTextSafe(ns.L("Target somebody and press /pa, or let the Damage Gain tab choose."))
                cc.previewSource:SetText("")
            else
                SetPreviewIcon(cc.previewIcon, view.icon, view.classFile)
                -- Greyed out while they are not here, so an absent target reads as
                -- a problem at a glance rather than after reading the line below.
                cc.previewIcon:SetDesaturated(not view.present)

                cc.previewName:SetTextSafe(view.name)

                local classColor = view.classFile and C_ClassColor and C_ClassColor.GetClassColor
                    and C_ClassColor.GetClassColor(view.classFile)

                if classColor and view.present then
                    cc.previewName:SetTextColor(classColor.r, classColor.g, classColor.b, 1)
                    cc.previewStripe:SetColorTexture(classColor.r, classColor.g, classColor.b, 1)
                else
                    cc.previewName:SetColor(view.present and "text" or "textDim")

                    -- Red rather than the class colour while they are missing: the
                    -- stripe is the fastest thing to read on the row, so it should
                    -- carry the problem, not the decoration.
                    if view.present then
                        cc.previewStripe:SetColorTexture(accentR, accentG, accentB, 1)
                    else
                        cc.previewStripe:SetColorTexture(dangerR, dangerG, dangerB, 1)
                    end
                end

                local detail = {}

                if view.specName then
                    detail[#detail + 1] = view.specName ..
                        (view.heroName and (", " .. view.heroName) or "")
                end

                if view.gain then
                    local absolute = ns.FormatAbsoluteGain(view.dps)
                    detail[#detail + 1] = string.format("%.2f%%", view.gain) ..
                        (absolute ~= "" and (" / " .. absolute) or "") ..
                        (view.exact and "" or ns.L(" (hero talent unknown)"))
                end

                if not view.present then
                    detail[#detail + 1] = ns.L("not in your group")
                elseif not view.online then
                    detail[#detail + 1] = "offline"
                elseif #detail == 0 then
                    detail[#detail + 1] = ns.L("specialisation not known yet")
                end

                cc.previewDetail:SetTextSafe(table.concat(detail, "  -  "))
                cc.previewDetail:SetColor(view.present and "textDim" or "danger")
                cc.previewSource:SetText(ns.L(view.sourceLabel or ""))
            end
        end
        if cc.validateTarget      then cc.validateTarget:SetChecked(db.validateTargetOnReadyCheck and true or false) end
        if cc.autoAssign          then cc.autoAssign:SetChecked(db.autoAssignTarget and true or false) end
        if cc.answerTop and cc.answerTopLeadOnly then
            local mode = db.answerTopRequests or "everyone"

            cc.answerTop:SetChecked(mode ~= "nobody")
            cc.answerTopLeadOnly:SetChecked(mode == "leadassist")

            -- Restricting who may ask says nothing while nobody is answered at all.
            cc.answerTopLeadOnly:SetAlpha(mode == "nobody" and 0.4 or 1.0)
        end
        if cc.muteChat            then cc.muteChat:SetChecked(db.muteChat and true or false) end
        if cc.autoAssignStatus then
            cc.autoAssignStatus:SetText(ns.L(db.autoAssignTarget
                and "Assigns whoever gains the most from your Power Infusion and keeps it " ..
                    "current as the group changes. /pa, the raid note and another priest's " ..
                    "claim all take precedence."
                or "Off. See the Damage Gain tab for the ranking, or assign once with /pa auto."))
        end
        if cc.noteStatus then
            local sources = ns.GetRaidNoteSources()

            if not db.useNoteAssignment then
                cc.noteStatus:SetText(ns.L("Only applies in raids. Expects lines like \"PI: YourName TargetName\"."))
            elseif #sources == 0 then
                cc.noteStatus:SetText(ns.L("Neither MRT nor NorthernSkyRaidTools is enabled, so there is no note to read."))
            else
                cc.noteStatus:SetText(ns.Lf(
                    "Reading from %s on ready check, pull and roster changes. /pa still overrides it.",
                    table.concat(sources, ns.L(" and "))))
            end
        end
        if cc.macroScope          then cc.macroScope:SetSelectedValue(db.macroScope or ns.DEFAULTS.macroScope) end
    end,
})
