-- Our addons of one .toc Category share one row in Options > AddOns, with an
-- Open button each; the first to load makes it. Register(group, page) replaces
-- RegisterVerticalLayoutCategory + RegisterAddOnCategory (shared global rows).

local _, addonTable = ...

local SettingsGroup = {}
addonTable.SettingsGroup = SettingsGroup

function SettingsGroup.Register(groupName, pageName)
    ArtisanSettingsGroups = ArtisanSettingsGroups or {}
    local group = ArtisanSettingsGroups[groupName]
    local isNewGroup = group == nil
    if isNewGroup then
        group = { category = Settings.RegisterVerticalLayoutCategory(groupName) }
        ArtisanSettingsGroups[groupName] = group
    end

    local category, layout = Settings.RegisterVerticalLayoutSubcategory(group.category, pageName)
    local categoryID = category:GetID()
    Settings.RegisterInitializer(group.category, CreateSettingsButtonInitializer(pageName, "Open",
        function() Settings.OpenToCategory(categoryID) end, nil, false))

    -- Registered once it has a page, so the list draws the row with its +.
    if isNewGroup then Settings.RegisterAddOnCategory(group.category) end
    return category, layout
end
