local ADDON_NAME, ns = ...

-- What changed, shown once after an update.
--
-- Its own file rather than another window in Config.lua. Config.lua is the
-- panel's shell -- the tabs moved into Modules/ under 6.7 for the same reason,
-- and this is a feature that happens to draw a window, not part of the panel.
-- It borrows the shell through ns.InfoWindow, which is public since 1.10.
--
-- Nothing here is registered and nothing runs at load. ns.ShouldShowWhatsNew
-- decides, Core.lua asks on login, and the About tab has a button back to it.

-- Written by hand and kept short on purpose. The changelog has eighteen entries
-- for 1.10; somebody who has just logged in wants to raid, and a window they
-- have to scroll gets closed unread. Five headings is the most that can be
-- taken in at a glance, and the full list is on the project page.
--
-- The version is in the title rather than in the text, so updating this for the
-- next release is one string and five paragraphs rather than a hunt.
local TITLE = "Priest Assist: What's new in 2.0"

function ns.ShowWhatsNew()
    local frame, build = ns.InfoWindow("whatsNew", TITLE, 470, 480)

    -- Built on the first call only; afterwards the window exists and the
    -- builder is nil. See ns.InfoWindow.
    if build then
        build.add("Merry Christmas from Priest Assist! Our present this year is a "
            .. "new settings window. What it sets has not changed: every option "
            .. "is still there, under the tab it was on.", "text")

        build.heading("Cards in two columns")
        build.add("The window is wider, and each tab groups its options into "
            .. "cards. The Info buttons sit in the title of the card they "
            .. "explain.")

        build.heading("Search")
        build.add("Type into the field at the top and every card that mentions "
            .. "it shows, from all tabs at once. The options work right there.")

        build.heading("Profiles at the bottom")
        build.add("The row at the bottom switches the active profile, whichever "
            .. "tab you are on.")

        build.heading("The colour of your specialisation")
        build.add("Purple for Shadow, blue for Discipline, gold for Holy. The "
            .. "Appearance card in the General tab turns it off, and the window "
            .. "is white.")

        build.add("Your settings, macros and profiles carried over unchanged. "
            .. "We plan to keep Priest Assist maintained in patch 12.2 as well. "
            .. "Happy holidays!", "textDim", 10)
    end

    frame:Show()
    frame:Raise()
end
