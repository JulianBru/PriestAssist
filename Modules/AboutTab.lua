local ADDON_NAME, ns = ...

-- The About tab: what this addon is, who wrote it, and two links.
--
-- The first tab moved out under 6.7, chosen because it is the smallest and has
-- no refresh -- nothing here changes once it is drawn, so the module needs a
-- Build and nothing else.

ns.RegisterConfigModule({
    id    = "about",
    order = 70,
    title = "About",

    -- Nothing here is a setting, so the line names what the tab is about.
    Scope = function()
        local version = ns.CurrentVersion()

        return ns.ADDON_DISPLAY_NAME .. (version ~= "" and (" v" .. version) or "")
    end,

    Build = function(p, ctx)
        local accent = ns.GetThemeAccentName()
        local controls = ns.frames.configControls

        -- What it is and who made it on the left, where to find it and what
        -- changed on the right.
        local cardAbout = ctx.Card(p, "About", { column = 1 })

        local title = ns.UI.CreateFontString(cardAbout, ns.ADDON_DISPLAY_NAME, accent, 15)
        cardAbout:Row(title)

        local tagline = ns.UI.CreateFontString(cardAbout,
            "World of Warcraft addon for Power Infusion", "textDim", "FONT_SMALL")
        cardAbout:Row(tagline, 4)

        local description = ns.UI.CreateFontString(cardAbout, ns.ADDON_DESCRIPTION, "text")
        cardAbout:Row(description, 12)
        description:SetWidth(cardAbout.width)
        description:SetJustifyH("LEFT")
        description:SetJustifyV("TOP")
        description:SetSpacing(3)
        description:SetWordWrap(true)

        -- Author
        local cardAuthor = ctx.Card(p, "Author", { column = 1, below = cardAbout })

        local authorName = ns.UI.CreateFontString(cardAuthor, ns.ADDON_AUTHOR, accent, 15)
        cardAuthor:Row(authorName)

        local authorChar = ns.UI.CreateFontString(cardAuthor, ns.ADDON_CHARACTER, "textDim", "FONT_SMALL")
        cardAuthor:Row(authorChar, 4)

        -- Links
        local cardLinks = ctx.Card(p, "Links", { column = 2 })

        -- The two buttons share the card's width between them.
        local LINK_BTN_W = math.floor((cardLinks.width - 10) / 2)

        controls.aboutUrl = ns.UI.CreateCopyBox(cardLinks, cardLinks.width, 28)

        local function ShowLink(url)
            controls.aboutUrl:SetValue(url)
            controls.aboutUrl:Focus()
        end

        controls.githubButton = ns.UI.CreateButton(cardLinks, "GitHub", accent, LINK_BTN_W, 30)
        cardLinks:Row(controls.githubButton)
        controls.githubButton:SetIcon(ns.LINK_ICON_GITHUB, 16)
        controls.githubButton:SetOnClick(function() ShowLink(ns.LINK_GITHUB) end)

        controls.curseforgeButton = ns.UI.CreateButton(cardLinks, "CurseForge", accent, LINK_BTN_W, 30)
        controls.curseforgeButton:SetPoint("LEFT", controls.githubButton, "RIGHT", 10, 0)
        controls.curseforgeButton:SetIcon(ns.LINK_ICON_CURSEFORGE, 16)
        controls.curseforgeButton:SetOnClick(function() ShowLink(ns.LINK_CURSEFORGE) end)

        cardLinks:Row(controls.aboutUrl)
        controls.aboutUrl:SetValue(ns.LINK_CURSEFORGE)

        local urlHint = ns.UI.CreateFontString(cardLinks,
            "Pick a link, then press Ctrl+C to copy it. Addons cannot open a browser.",
            "textDim", "FONT_SMALL")
        cardLinks:Row(urlHint, 10)
        urlHint:SetWidth(cardLinks.width)
        urlHint:SetJustifyH("LEFT")

        -- Here rather than behind a slash command: the version and the links are
        -- already on this tab, so it is where somebody looks for "what changed".
        -- Shown once by itself after an update; this is the way back to it for
        -- anybody who closed it before reading.
        local cardNew = ctx.Card(p, "What's New", { column = 2, below = cardLinks })

        local newHint = ns.UI.CreateFontString(cardNew,
            "Shown once after every update. This is the way back to it.",
            "textDim", "FONT_SMALL")
        cardNew:Row(newHint)

        controls.whatsNewButton = ns.UI.CreateButton(cardNew, "What's New", accent, 150, 30)
        cardNew:Row(controls.whatsNewButton)
        controls.whatsNewButton:SetIcon(ns.INFO_ICON_PATH, 14)
        controls.whatsNewButton:SetOnClick(function() ns.ShowWhatsNew() end)
    end,
})
