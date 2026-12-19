local ADDON_NAME, ns = ...

-- The Profiles tab. Moved out of Config.lua under 6.7; the body is unchanged
-- apart from reaching the shared helpers through ctx and ns.

ns.RegisterConfigModule({
    id    = "profiles",
    order = 40,
    title = "Profiles",

    Scope = function()
        return ns.Lf("Active profile: %s", ns.L(ns.GetProfileDisplayName(ns.GetActiveProfileKey())))
    end,

    Build = function(p, ctx)
        local accent = ns.GetThemeAccentName()
        local controls = ns.frames.configControls

        -- The panel's own colours, derived here rather than inherited.
        -- These were upvalues of ns.CreateConfigPanel until 6.7 moved the
        -- tab out; the extraction rewrote UI. and configControls. and left
        -- them behind as nil globals, which SetBackdropBorderColor then
        -- refused with "bad argument #1".
        local card = ctx.Card(p, "Profiles", { column = 1 })

        -- Same value as the one on the Macro tab, not a second opinion. Two
        -- independent controls could disagree, and the first sign of it would
        -- be a macro built from the wrong profile.
        --
        -- What they choose on the left, the buttons at the right end of the
        -- same line. The line is a frame of its own because the buttons' width
        -- follows the specialisations' names, which arrive after login.
        local specRow = CreateFrame("Frame", nil, card)
        specRow:SetSize(card.width, 24)
        card:Row(specRow)

        local specLabel = ns.UI.CreateFontString(specRow, "Specialisation", "textDim", "FONT_SMALL")
        specLabel:SetPoint("LEFT", specRow, "LEFT", 0, 0)

        controls.profileSpecSegments = ctx.MakeSpecSegments(card, ctx.EditedSpecGroups(),
            function(specID) ns.SetEditedSpecKey(specID) end)
        controls.profileSpecSegments:SetPoint("RIGHT", specRow, "RIGHT", 0, 0)

        -- Read-only list for now; free naming and management can follow later.
        local listFrame = CreateFrame("Frame", nil, card)
        card:Row(listFrame)
        listFrame:SetSize(card.width, #ns.PROFILE_ORDER * 28 + 8)
        ns.UI.SkinFrame(listFrame, "bgInput", "border", 5)

        local rows = {}

        for index, key in ipairs(ns.PROFILE_ORDER) do
            local row = CreateFrame("Button", nil, listFrame)
            row:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 4, -(4 + (index - 1) * 28))
            row:SetPoint("TOPRIGHT", listFrame, "TOPRIGHT", -4, -(4 + (index - 1) * 28))
            row:SetHeight(28)

            row.label = ns.UI.CreateFontString(row, ns.GetProfileDisplayName(key), "text", "FONT_TITLE")
            row.label:SetPoint("LEFT", 8, 0)

            row.marker = ns.UI.CreateFontString(row, "", accent, "FONT_SMALL")
            row.marker:SetPoint("RIGHT", -8, 0)

            -- Left of the word, not in it. An inline |T| escape would ride on
            -- the text's baseline and follow its colour changes; a texture of
            -- its own sits centred against the row and stays green.
            row.dot = row:CreateTexture(nil, "ARTWORK")
            row.dot:SetSize(10, 10)
            row.dot:SetPoint("RIGHT", row.marker, "LEFT", -5, 0)
            row.dot:SetTexture(ns.ACTIVE_DOT_PATH)
            row.dot:Hide()

            row.profileKey = key
            row:SetScript("OnClick", function() ns.SetActiveProfile(key) end)
            row:SetScript("OnEnter", function(self) self.label:SetColor(accent) end)
            row:SetScript("OnLeave", function(self)
                self.label:SetColor(self.profileKey == ns.GetActiveProfileKey() and accent or "text")
            end)

            rows[#rows + 1] = row
        end

        function listFrame:Refresh()
            local activeKey = ns.GetActiveProfileKey()

            for _, row in ipairs(rows) do
                local isActive = (row.profileKey == activeKey)
                row.label:SetColor(isActive and accent or "text")
                row.marker:SetText(isActive and ns.L("active") or "")
                row.dot:SetShown(isActive)
            end
        end

        controls.profileList = listFrame

        -- ── Automatic switching ───────────────────────────────────────────────
        local cardAuto = ctx.Card(p, "Automatic Switching", { column = 2 })

        controls.autoSwitchProfiles = ns.UI.CreateCheckButton(cardAuto,
            "Switch profile automatically based on content",
            function(checked)
                ns.GetDB().autoSwitchProfiles = checked and true or false
                ns.RefreshConfigPanel()

                if checked then
                    -- Apply straight away instead of waiting for a zone change.
                    ns.state.lastContentType = nil
                    ns.CheckContentProfile()
                end
            end)
        cardAuto:Row(controls.autoSwitchProfiles)

        -- Five mappings in two columns to stay inside the panel height.
        local MAP_W = math.floor((cardAuto.width - 12) / 2)
        local MAP_ROW = 28 + 33

        controls.contentProfile = {}

        for index, contentType in ipairs(ns.CONTENT_ORDER) do
            local column = (index - 1) % 2
            local rowIdx = math.floor((index - 1) / 2)

            local dropdown = ns.UI.CreateDropdown(cardAuto, MAP_W, 4)
            -- 33 clear above the first row, same as every other dropdown with
            -- its name over it: at less, the name ran into the checkbox above.
            -- A row is the box, the name and the gap to the next.
            dropdown:SetPoint("TOPLEFT", controls.autoSwitchProfiles, "BOTTOMLEFT",
                column * (MAP_W + 12), -(33 + rowIdx * MAP_ROW))
            dropdown:SetLabel(ns.GetContentDisplayName(contentType))
            dropdown:SetItems(ns.PROFILE_OPTIONS)
            dropdown:SetOnSelect(function(value)
                ns.GetDB().contentProfiles[contentType] = value
                ns.state.lastContentType = nil
                ns.CheckContentProfile()
                ns.RefreshConfigPanel()
            end)

            controls.contentProfile[contentType] = dropdown
        end

        -- Under the mappings since 2.0, inside the card they explain. It sat
        -- at the bottom edge of the tab, a window's height away from them.
        local rowsOfMappings = math.ceil(#ns.CONTENT_ORDER / 2)

        controls.contentStatus = ns.UI.CreateFontString(cardAuto, "", "textDim", "FONT_SMALL")
        controls.contentStatus:SetPoint("TOPLEFT", controls.autoSwitchProfiles, "BOTTOMLEFT",
            0, -(rowsOfMappings * MAP_ROW + 12))
        controls.contentStatus:SetWidth(cardAuto.width)
        controls.contentStatus:SetJustifyH("LEFT")
        controls.contentStatus:SetSpacing(3)
        cardAuto:FitTo(controls.contentStatus)
    end,
    -- Moved out of ns.RefreshConfigPanel with 6.7. The body is unchanged; the
    -- four values it used to read from that function's scope arrive in `state`.
    Refresh = function(view)
        local db, cc = view.db, view.cc
        local profile, profileKey = view.profile, view.profileKey

        -- Profiles tab
        if cc.autoSwitchProfiles then cc.autoSwitchProfiles:SetChecked(db.autoSwitchProfiles and true or false) end
        for _, contentType in ipairs(ns.CONTENT_ORDER) do
            local dropdown = cc.contentProfile and cc.contentProfile[contentType]
            if dropdown then
                dropdown:SetSelectedValue(db.contentProfiles[contentType])
                dropdown:SetAlpha(db.autoSwitchProfiles and 1.0 or 0.4)
                -- The clickable part is the inner button, not the container.
                if dropdown.button then
                    dropdown.button:EnableMouse(db.autoSwitchProfiles and true or false)
                end
            end
        end
        if cc.contentStatus then
            local contentType = ns.GetContentDisplayName(ns.GetCurrentContentType())

            -- With switching off the mapping does not apply, so saying which
            -- profile it points at would be misleading.
            if db.autoSwitchProfiles then
                cc.contentStatus:SetText(ns.Lf("You are in %s, so profile \"%s\" is active.",
                    contentType, ns.L(ns.GetProfileDisplayName(profileKey))))
            else
                cc.contentStatus:SetText(ns.Lf(
                    "You are in %s. Automatic switching is off, so \"%s\" stays active until you pick another one.",
                    contentType, ns.L(ns.GetProfileDisplayName(profileKey))))
            end
        end
        if cc.profileList then cc.profileList:Refresh() end
    end,
})
