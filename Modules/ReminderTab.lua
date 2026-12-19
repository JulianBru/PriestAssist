local ADDON_NAME, ns = ...

-- The Reminder tab. Moved out of Config.lua under 6.7; the body is unchanged
-- apart from reaching the shared helpers through ctx and ns.

ns.RegisterConfigModule({
    id    = "reminder",
    order = 20,
    title = "Reminder",

    Build = function(p, ctx)
        local controls = ns.frames.configControls

        -- Two columns since 2.0: how the text looks on the left, where and for
        -- how long it shows on the right.
        local cardApp = ctx.Card(p, "Appearance", { column = 1 })

        controls.fontDropdown = ns.UI.CreateDropdown(cardApp, cardApp.width, 8)
        cardApp:Row(controls.fontDropdown, "label")
        controls.fontDropdown:SetLabel("Font")
        controls.fontDropdown:SetItems(ns.GetFontDropdownItems())
        controls.fontDropdown:SetOnSelect(function(value)
            local d = ns.GetDB()
            d.reminderFont = value
            ns.ApplyReminderSettings()
        end)

        controls.outlineDropdown = ns.UI.CreateDropdown(cardApp, cardApp.width, 4)
        cardApp:Row(controls.outlineDropdown, "label")
        controls.outlineDropdown:SetLabel("Outline")
        controls.outlineDropdown:SetItems(ns.OUTLINE_OPTIONS)
        controls.outlineDropdown:SetOnSelect(function(value)
            local d = ns.GetDB()
            d.reminderOutline = value
            ns.ApplyReminderSettings()
        end)

        -- Font Size slider
        controls.fontSizeSlider = ns.UI.CreateSlider(cardApp, "Font Size", cardApp.width - 2, 12, 40, 1, false, true)
        cardApp:Row(controls.fontSizeSlider, "slider", 1)
        controls.fontSizeSlider:SetOnValueChanged(function(value)
            local d = ns.GetDB()
            d.reminderFontSize = value
            ns.ApplyReminderSettings()
        end)
        controls.fontSizeSlider:EnableMouseWheel(true)

        -- Section: Display
        local cardDisplay = ctx.Card(p, "Display", { column = 2 })

        controls.reminderStrata = ns.UI.CreateDropdown(cardDisplay, cardDisplay.width, 6)
        cardDisplay:Row(controls.reminderStrata, "label")
        controls.reminderStrata:SetLabel("Frame Strata")
        controls.reminderStrata:SetItems(ns.STRATA_OPTIONS)
        controls.reminderStrata:SetOnSelect(function(value)
            local d = ns.GetDB()
            d.reminderStrata = value
            ns.ApplyReminderSettings()
        end)

        -- Section: Timing
        local cardTiming = ctx.Card(p, "Timing", { column = 2, below = cardDisplay })

        -- Fade Out Delay slider
        controls.durationSlider = ns.UI.CreateSlider(cardTiming, "Fade Out Delay", cardTiming.width - 2, 1, 15, 1, false, true)
        cardTiming:Row(controls.durationSlider, "slider", 1)
        controls.durationSlider:SetOnValueChanged(function(value)
            ns.GetDB().reminderDuration = value
        end)
        controls.durationSlider:EnableMouseWheel(true)
    end,
    -- Moved out of ns.RefreshConfigPanel with 6.7. The body is unchanged; the
    -- four values it used to read from that function's scope arrive in `state`.
    Refresh = function(view)
        local db, cc = view.db, view.cc
        local profile, profileKey = view.profile, view.profileKey

        if cc.durationSlider      then cc.durationSlider:SetValue(db.reminderDuration or ns.DEFAULTS.reminderDuration) end
        if cc.fontSizeSlider      then cc.fontSizeSlider:SetValue(db.reminderFontSize or ns.DEFAULTS.reminderFontSize) end
        if cc.reminderStrata      then cc.reminderStrata:SetSelectedValue(db.reminderStrata or ns.DEFAULTS.reminderStrata) end
        if cc.fontDropdown        then
            cc.fontDropdown:SetItems(ns.GetFontDropdownItems())
            cc.fontDropdown:SetSelectedValue(db.reminderFont or ns.DEFAULTS.reminderFont)
        end
        if cc.outlineDropdown     then cc.outlineDropdown:SetSelectedValue(db.reminderOutline or ns.DEFAULTS.reminderOutline) end
    end,
})
