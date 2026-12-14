-- Y with no target on the HUD runs a game binding (quest log or bags), so the
-- window opens as the game's own: opening it from addon code tainted it.
-- Never a BindToCoreBindingActive listener: the game calls it in a window open.
local Modifier = _G.GamepadDefaultsKeyModifier

local FaceTopButton = {
    Y_KEY = GAMEPAD_FACE_TOP or "PAD4",
    -- Game binding per Modifier.ACTIONS id; Off binds nothing.
    BINDING_FOR_ACTION = { [1] = "TOGGLEQUESTLOG", [2] = "OPENALLBAGS" },
}
Modifier.FaceTopButton = FaceTopButton

local bindingFrame                  -- the secure frame that holds the Y binding
local attributesAfterCombat = {}    -- name -> value, set once combat ends

-- Runs in the game's secure environment each time an attribute of bindingFrame
-- changes; the game passes the changed attribute's name as `name`.
local UPDATE_BINDING_SNIPPET = [[
    local watched = name == "state-ybutton" or name == "hud-shown" or name == "top-bar-active"
        or name == "binding-command" or name == "rebind-count"
    if not watched then return end
    self:ClearBindings()
    local bindingCommand = self:GetAttribute("binding-command")
    local yFree = self:GetAttribute("state-ybutton") == "free"
    local onTheHud = self:GetAttribute("hud-shown") and self:GetAttribute("top-bar-active")
    if bindingCommand ~= "" and yFree and onTheHud then
        self:SetBinding(true, self:GetAttribute("binding-key"), bindingCommand)
    end
]]

local function bindingForChosenAction()
    return FaceTopButton.BINDING_FOR_ACTION[Modifier.GetSettings().action] or ""
end

-- Out of combat at once; in combat, once it ends (addon code can't change a
-- secure frame's attributes in combat).
local function setAttributeWhenAllowed(name, value)
    if InCombatLockdown() then
        attributesAfterCombat[name] = value
        return
    end
    bindingFrame:SetAttribute(name, value)
end

function FaceTopButton.ApplyAttributesAfterCombat()
    for name, value in pairs(attributesAfterCombat) do
        attributesAfterCombat[name] = nil
        local succeeded, errorMessage = pcall(bindingFrame.SetAttribute, bindingFrame, name, value)
        if not succeeded then geterrorhandler()(errorMessage) end
    end
end

-- The setting changed: the next press does the new thing, no reload.
function FaceTopButton.ApplyChosenAction()
    if not bindingFrame then return end
    setAttributeWhenAllowed("binding-command", bindingForChosenAction())
end

-- The game's stack of controller keys, or nil without the controller UI's code.
function FaceTopButton.GameBindingManager()
    local bindingManager = _G.GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    if type(bindingManager) ~= "table" or type(bindingManager.IsOnlyCoreBindingSetActive) ~= "function" then
        return nil
    end
    return bindingManager
end

-- True when only the game's HUD keys are on (no window open). Without the
-- game's binding manager, the HUD is taken as shown.
function FaceTopButton.HudShown()
    local bindingManager = FaceTopButton.GameBindingManager()
    return bindingManager == nil or bindingManager:IsOnlyCoreBindingSetActive() == true
end

-- The game's controller bars (PageUnit.lua), or nil without the controller UI.
function FaceTopButton.GamePageUnit()
    local mainBar = _G.GamepadMainActionBarFrame
    local pageUnit = type(mainBar) == "table" and mainBar.PageUnit
    if type(pageUnit) ~= "table" or type(pageUnit.GetActiveBar) ~= "function" or type(pageUnit.actionBars) ~= "table" then
        return nil
    end
    return pageUnit
end

-- Only on the top bar is Y the inspect button: LT, RT or a vehicle bar put a
-- skill on Y. Before the game picks a bar, or without the controller UI, the
-- top bar is taken as active.
function FaceTopButton.TopBarActive()
    local pageUnit = FaceTopButton.GamePageUnit()
    if not pageUnit then return true end
    local activeBar = pageUnit:GetActiveBar()
    return activeBar == nil or activeBar == pageUnit.actionBars.topBar
end

local function afterActiveBarChanged()
    setAttributeWhenAllowed("top-bar-active", FaceTopButton.TopBarActive())
end

-- On the HUD, set the Y binding again so it is the newest on Y.
local function afterGameKeysChanged()
    local shown = FaceTopButton.HudShown()
    setAttributeWhenAllowed("hud-shown", shown)
    if shown then
        setAttributeWhenAllowed("rebind-count", (bindingFrame:GetAttribute("rebind-count") or 0) + 1)
    end
end

-- The game re-sets its controller keys with these as a window opens or closes.
FaceTopButton.GAME_KEY_METHODS = { "AddBindingSet", "RemoveSet", "ClearBindings" }

-- Post-hooks afterChange on each. YButtonIcon.lua uses it too.
function FaceTopButton.HookGameKeyChanges(afterChange)
    local bindingManager = FaceTopButton.GameBindingManager()
    if not bindingManager then return end
    for _, methodName in ipairs(FaceTopButton.GAME_KEY_METHODS) do
        if type(bindingManager[methodName]) == "function" then
            hooksecurefunc(bindingManager, methodName, afterChange)
        end
    end
end

-- Runs afterChange each time the game changes the bar under the face buttons
-- (a post-hook on SetActiveActionBar). YButtonIcon.lua uses it too.
function FaceTopButton.HookActiveBarChanges(afterChange)
    local pageUnit = FaceTopButton.GamePageUnit()
    if pageUnit and type(pageUnit.SetActiveActionBar) == "function" then
        hooksecurefunc(pageUnit, "SetActiveActionBar", afterChange)
    end
end

function FaceTopButton.Start()
    if bindingFrame then return end
    bindingFrame = CreateFrame("Frame", "GamepadDefaultsKeyModifierYBinding", UIParent, "SecureHandlerAttributeTemplate")
    bindingFrame:SetAttribute("binding-key", FaceTopButton.Y_KEY)
    bindingFrame:SetAttribute("hud-shown", FaceTopButton.HudShown())
    bindingFrame:SetAttribute("top-bar-active", FaceTopButton.TopBarActive())
    bindingFrame:SetAttribute("binding-command", bindingForChosenAction())
    bindingFrame:SetAttribute("_onattributechanged", UPDATE_BINDING_SNIPPET)
    -- "game" with a target, or all fight: secure code can't see LT or RT held.
    RegisterStateDriver(bindingFrame, "ybutton", "[combat][@target,exists] game; free")
    FaceTopButton.HookGameKeyChanges(afterGameKeysChanged)
    FaceTopButton.HookActiveBarChanges(afterActiveBarChanged)
end
