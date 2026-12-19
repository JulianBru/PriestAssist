local ADDON_NAME, ns = ...

-- The Buddy tab. Moved out of Config.lua under 6.7; the body is unchanged
-- apart from reaching the shared helpers through ctx and ns.

ns.RegisterConfigModule({
    id    = "buddy",
    order = 60,
    title = "Buddy",

    Build = function(p, ctx)
        local accent = ns.GetThemeAccentName()
        local controls = ns.frames.configControls

        -- Three cards since 2.0: the frame itself on the left -- what it shows,
        -- when, how big and where -- and the two ways it calls for attention
        -- on the right, the glow and the sound.
        local card = ctx.Card(p, "Buddy Frame",
            { column = 1, info = function() ns.ShowBuddySpellHelp() end })
        local HALF = math.floor((card.width - 10) / 2)

        -- Which spell each specialisation is watched for is the one thing about
        -- this feature nobody can guess, and the answer is twenty-six rows
        -- long. It goes behind a button rather than into the tab.
        -- On the header line rather than below it. Below it is where the other
        -- tabs put theirs, but they have nothing beside it -- here the first row
        -- of checkboxes runs the full width, and the checkbox is created later
        -- so it sat on top and swallowed every click meant for this button.
        controls.buddySpellHelp = card.info

        controls.buddyEnabled = ns.UI.CreateCheckButton(card,
            "Show the buddy frame",
            function(checked)
                ns.GetDB().buddyFrame.enabled = checked and true or false
                ns.ApplyBuddyFrameSettings()
            end)
        card:Row(controls.buddyEnabled)

        controls.buddyLocked = ns.UI.CreateCheckButton(card,
            "Lock the position",
            function(checked)
                ns.GetDB().buddyFrame.locked = checked and true or false
                ns.ApplyBuddyFrameSettings()
            end)
        -- Two to a row, as they were before 2.0. Each is as wide as its own
        -- label, so the left one does not reach under the right one.
        controls.buddyLocked:SetPoint("TOPLEFT", controls.buddyEnabled, "TOPLEFT", HALF + 10, 0)

        controls.buddyOwnName = ns.UI.CreateCheckButton(card,
            "Show your own name",
            function(checked)
                ns.GetDB().buddyFrame.showOwnName = checked and true or false
                ns.ApplyBuddyFrameSettings()
            end)
        card:Row(controls.buddyOwnName, 8)

        controls.buddyTargetName = ns.UI.CreateCheckButton(card,
            "Show the target's name",
            function(checked)
                ns.GetDB().buddyFrame.showTargetName = checked and true or false
                ns.ApplyBuddyFrameSettings()
            end)
        controls.buddyTargetName:SetPoint("TOPLEFT", controls.buddyOwnName, "TOPLEFT", HALF + 10, 0)

        -- Its own row rather than beside the two names: those two are about
        -- what the frame shows, this one also decides whether something keeps
        -- running. Off means the script is taken off the frame, not skipped.
        controls.buddyRangeCheck = ns.UI.CreateCheckButton(card,
            "Show whether your target is in range",
            function(checked)
                ns.GetDB().buddyFrame.rangeCheck = checked and true or false
                ns.ApplyBuddyFrameSettings()
            end)
        card:Row(controls.buddyRangeCheck, 8)

        -- Style and visibility, side by side: both answer "what does it look
        -- like and when", and neither needs the full width.
        controls.buddyStyle = ns.UI.CreateDropdown(card, HALF, 4)
        card:Row(controls.buddyStyle, "label")
        controls.buddyStyle:SetLabel("Style")
        controls.buddyStyle:SetItems({
            { value = "framed",    text = "Framed" },
            { value = "frameless", text = "Frameless" },
            { value = "compact",   text = "Target only" },
        })
        controls.buddyStyle:SetOnSelect(function(value)
            ns.GetDB().buddyFrame.style = value
            ns.ApplyBuddyFrameSettings()
            ns.RefreshConfigPanel()
        end)

        controls.buddyVisibility = ns.UI.CreateDropdown(card, HALF, 4)
        controls.buddyVisibility:SetPoint("TOPLEFT", controls.buddyStyle,
            "TOPRIGHT", 10, 0)
        controls.buddyVisibility:SetLabel("Visible")
        controls.buddyVisibility:SetItems({
            { value = "always",   text = "Always" },
            { value = "group",    text = "In a group" },
            { value = "instance", text = "Dungeons and raids" },
            { value = "combat",   text = "In combat" },
        })
        controls.buddyVisibility:SetOnSelect(function(value)
            ns.GetDB().buddyFrame.visibility = value
            ns.ApplyBuddyFrameSettings()
        end)

        controls.buddyStyleNote = ns.UI.CreateFontString(card,
            "Unlocked, the frame keeps its box and ignores the visibility rule, "
            .. "so you can always find it to move it.", "textDim", "FONT_SMALL")
        card:Row(controls.buddyStyleNote, 10, 1)
        controls.buddyStyleNote:SetWidth(card.width - 2)
        controls.buddyStyleNote:SetJustifyH("LEFT")

        controls.buddyScale = ns.UI.CreateSlider(card, "Scale", card.width - 2,
            50, 150, 5, true, true)
        card:Row(controls.buddyScale, "slider", 1)
        controls.buddyScale:SetOnValueChanged(function(value)
            ns.GetDB().buddyFrame.scale = value / 100
            ns.ApplyBuddyFrameSettings()
        end)
        controls.buddyScale:EnableMouseWheel(true)

        controls.buddySpacing = ns.UI.CreateSlider(card, "Icon Spacing", card.width - 2,
            0, 120, 2, false, true)
        card:Row(controls.buddySpacing, "slider", 1)
        controls.buddySpacing:SetOnValueChanged(function(value)
            ns.GetDB().buddyFrame.spacing = value
            ns.ApplyBuddyFrameSettings()
        end)
        controls.buddySpacing:EnableMouseWheel(true)

        -- Not "Reset Position": the panel footer already has a button by that
        -- name, and the two do different things.
        controls.buddyReset = ns.UI.CreateButton(card, "Reset Buddy Position", accent, 170, 26)
        card:Row(controls.buddyReset, 16)
        controls.buddyReset:SetScript("OnClick", function()
            ns.ResetBuddyFramePosition()
        end)

        -- Glow
        local cardGlow = ctx.Card(p, "Glow", { column = 2 })

        controls.buddyGlowIntro = ns.UI.CreateFontString(cardGlow,
            "A dashed line travels around the target's icon for exactly as long "
            .. "as their cooldown runs. It is the signal to press Power Infusion, "
            .. "so nothing here looks different until one does.",
            "textDim", "FONT_SMALL")
        cardGlow:Row(controls.buddyGlowIntro, 12, 1)
        controls.buddyGlowIntro:SetWidth(cardGlow.width - 2)
        controls.buddyGlowIntro:SetJustifyH("LEFT")

        -- The dropdown is placed first and the checkbox hangs off it, because a
        -- dropdown carries its label *above* itself. Anchoring it to the
        -- checkbox put that label back up into the paragraph above -- and the
        -- paragraph is two lines, so nothing showed the collision until it was
        -- on screen. The 34 is the same clearance the Style row uses.
        controls.buddyGlowColor = ns.UI.CreateDropdown(cardGlow, cardGlow.width, 4)
        controls.buddyGlowColor:SetLabel("Glow Color")
        controls.buddyGlowColor:SetItems({
            { value = "gold",   text = "Gold" },
            { value = "white",  text = "White" },
            { value = "danger", text = "Red" },
        })
        controls.buddyGlowColor:SetOnSelect(function(value)
            ns.GetDB().buddyFrame.glowColor = value
            ns.RebuildBuddyFrame()
        end)

        -- Hung off the dropdown's button so the two line up whatever the label
        -- above it needs.
        controls.buddyGlow = ns.UI.CreateCheckButton(cardGlow,
            "Show the glow",
            function(checked)
                ns.GetDB().buddyFrame.glow = checked and true or false
                ns.RebuildBuddyFrame()
            end)

        -- Sound, in a card of its own under the glow: both answer "how does it
        -- tell me", and this one is the version that works while you are
        -- looking somewhere else.
        local cardSound = ctx.Card(p, "Sound", { column = 2, below = cardGlow })

        controls.buddySoundPick = ns.UI.CreateDropdown(cardSound, cardSound.width, 8)
        controls.buddySoundPick:SetLabel("Sound")
        controls.buddySoundPick:SetOnSelect(function(value)
            ns.GetDB().buddyFrame.soundName = value
            ns.ApplyBuddyFrameSettings()

            -- Played once on picking, because a list of names tells you nothing
            -- about what they sound like.
            local path = ns.ResolveSound(value)

            if path then
                PlaySoundFile(path, "Master")
            end
        end)

        controls.buddySound = ns.UI.CreateCheckButton(cardSound,
            "Play a sound when their cooldown starts",
            function(checked)
                ns.GetDB().buddyFrame.sound = checked and true or false
                ns.ApplyBuddyFrameSettings()
            end)

        -- Each switch above the choice it switches. They were side by side,
        -- the checkbox left of its dropdown, which needs twice the width a
        -- card has. Placed here at the end because the dropdowns are built
        -- before their checkboxes.
        cardGlow:Row(controls.buddyGlow)
        cardGlow:Row(controls.buddyGlowColor, "label")
        cardSound:Row(controls.buddySound)
        cardSound:Row(controls.buddySoundPick, "label")
    end,
    -- Moved out of ns.RefreshConfigPanel with 6.7. The body is unchanged; the
    -- four values it used to read from that function's scope arrive in `state`.
    Refresh = function(view)
        local db, cc = view.db, view.cc
        local profile, profileKey = view.profile, view.profileKey

        if cc.buddyEnabled then
            local buddy = db.buddyFrame

            cc.buddyEnabled:SetChecked(buddy.enabled and true or false)
            cc.buddyLocked:SetChecked(buddy.locked and true or false)
            cc.buddyOwnName:SetChecked(buddy.showOwnName ~= false)
            cc.buddyTargetName:SetChecked(buddy.showTargetName ~= false)
            cc.buddyRangeCheck:SetChecked(buddy.rangeCheck ~= false)
            cc.buddyGlow:SetChecked(buddy.glow ~= false)
            cc.buddySound:SetChecked(buddy.sound and true or false)

            -- Rebuilt on every refresh rather than once at build: which sounds
            -- exist depends on LibSharedMedia, and other addons register theirs
            -- at their own load time, which may be after ours.
            cc.buddySoundPick:SetItems(ns.GetSoundDropdownItems())
            cc.buddySoundPick:SetSelectedValue(buddy.soundName
                or ns.DEFAULTS.buddyFrame.soundName)
            cc.buddyScale:SetValue(math.floor((buddy.scale or 1) * 100 + 0.5))
            cc.buddyVisibility:SetSelectedValue(buddy.visibility or "always")
            cc.buddyGlowColor:SetSelectedValue(buddy.glowColor or "gold")
            cc.buddyStyle:SetSelectedValue(buddy.style or "framed")

            -- Target only has no left half, so there is no own name to show. The
            -- box stays where it is and goes grey rather than disappearing, so the
            -- tab does not change height when the style changes.
            cc.buddySpacing:SetValue(buddy.spacing or 42)

            -- Target only has no left half, so neither the own name nor the space
            -- between two icons has anything to act on. They stay in place and go
            -- grey rather than disappearing, so the tab keeps its height.
            local twoColumns = (buddy.style or "framed") ~= "compact"

            cc.buddyOwnName:SetEnabled(twoColumns)
            cc.buddySpacing:SetAlpha(twoColumns and 1.0 or 0.4)
            cc.buddySpacing:EnableMouse(twoColumns)
        end
    end,
})
