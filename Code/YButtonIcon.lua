-- While Y does the chosen action, shows its icon over the game's magnifier on Y
-- and fades that (alpha kept to put back); the game's icon is never changed.
-- Post-hooks follow the game's icon, key and bar changes; its code runs as is.
local Modifier = _G.GamepadDefaultsKeyModifier
local FaceTopButton = Modifier.FaceTopButton

local YButtonIcon = {
    -- Per Modifier.ACTIONS id: atlases to try in order (cursor-style ones match
    -- the magnifier), then an item icon.
    ICONS = {
        [1] = { atlases = { "crosshair_directions_32" }, texture = "Interface\\Icons\\INV_Misc_Map_01" },
        [2] = { atlases = { "crosshair_lootall_32", "crosshair_pickup_32" }, texture = "Interface\\Icons\\INV_Misc_Bag_08" },
    },
    -- A round mask of the same size, only if the button has no CircleMask.
    ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
}
Modifier.YButtonIcon = YButtonIcon

local gameIcon            -- the game's texture on Y (its SpecialActionIcon)
local gameIconAlpha       -- its alpha before we faded it
local actionIcon          -- our texture on top of it, cut round

-- The game's Y button and its icon, or nil without the controller UI's bar.
local function findYButtonAndIcon()
    local pageUnit = FaceTopButton.GamePageUnit()
    local actionBars = pageUnit and pageUnit.actionBars
    local button = actionBars and actionBars.topBar and actionBars.topBar.Right
        and actionBars.topBar.Right.ActionButton2
    if type(button) ~= "table" or (button.IsForbidden and button:IsForbidden()) then return nil end
    return button, button.SpecialActionIcon
end

local function atlasExists(atlas)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil
end

local function showIcon(icon)
    for _, atlas in ipairs(icon.atlases) do
        if atlasExists(atlas) then
            actionIcon:SetAtlas(atlas)
            return
        end
    end
    actionIcon:SetTexture(icon.texture)
end

-- Game controller buttons cut their icons with their own CircleMask
-- (ActionBarButton.xml), the magnifier too: ours goes under the same one.
local function roundMaskFor(button)
    if button.CircleMask then return button.CircleMask end
    local mask = button:CreateMaskTexture()
    mask:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -3)
    mask:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
    mask:SetTexture(YButtonIcon.ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    return mask
end

-- Y does the action: no target or targeting modifier, no window open, top bar,
-- out of combat (the [combat] of FaceTopButton.lua).
local function yDoesTheAction()
    if UnitExists("target") or UnitAffectingCombat("player") then return false end
    if GamepadMode and GamepadMode.IsTargetingModifierDown and GamepadMode.IsTargetingModifierDown() then return false end
    return FaceTopButton.HudShown() and FaceTopButton.TopBarActive()
end

function YButtonIcon.Refresh()
    if not actionIcon then return end
    local icon = YButtonIcon.ICONS[Modifier.GetSettings().action]
    local showAction = icon ~= nil and yDoesTheAction()
    if showAction then
        showIcon(icon)
        gameIcon:SetAlpha(0)
    else
        gameIcon:SetAlpha(gameIconAlpha)
    end
    actionIcon:SetShown(showAction)
end

function YButtonIcon.Start()
    if actionIcon then return end
    local button, foundIcon = findYButtonAndIcon()
    if not (button and foundIcon) then return end
    gameIcon, gameIconAlpha = foundIcon, foundIcon:GetAlpha()

    local layer, sublevel = gameIcon:GetDrawLayer()
    actionIcon = button:CreateTexture(nil, layer, nil, math.min((sublevel or 0) + 1, 7))
    actionIcon:SetAllPoints(gameIcon)
    actionIcon:AddMaskTexture(roundMaskFor(button))
    actionIcon:Hide()

    for _, methodName in ipairs({ "SetAtlas", "SetTexture", "SetColorTexture" }) do
        hooksecurefunc(gameIcon, methodName, YButtonIcon.Refresh)
    end
    FaceTopButton.HookGameKeyChanges(YButtonIcon.Refresh)
    FaceTopButton.HookActiveBarChanges(YButtonIcon.Refresh)
    YButtonIcon.Refresh()
end
