--[[
    AdminMenuMod - opens The Last Caretaker's own built-in admin menu on F1.

    Plain Lua against the game's own API, so it needs no cooking and is independent of
    the engine version. That is the whole point: an engine bump breaks cooked assets, not
    scripts.

    The menu itself is the game's own widget. This mod ships no game content, it only
    asks the game to open something it already has.

    Keys:
      F1          open / close the admin menu
      CTRL + F1   panic key: hand input back to the game whatever the state

    While the menu is open the character can still walk, so things can be placed one
    after another without closing it. The camera stays still until the menu closes.

    Signatures read from a JMAP dump of the running game, not guessed:
      WidgetBlueprintLibrary:Create(WorldContextObject, WidgetType, OwningPlayer)
      UserWidget:AddToViewport(ZOrder)
      Widget:RemoveFromParent()                                  -- no arguments
      WidgetBlueprintLibrary:SetInputMode_GameAndUIEx(PC, WidgetToFocus, MouseLockMode,
                                                      bHideCursorDuringCapture, bFlushInput)
      WidgetBlueprintLibrary:SetInputMode_GameOnly(PC, bFlushInput)   -- two arguments
      Controller:SetIgnoreLookInput(bNewLookInput)                -- one argument
      Controller:ResetIgnoreInputFlags()                          -- no arguments

    Two things in here were learned the hard way and are worth knowing before editing:

      BP_AdminWidget_C:CloseWidget only fires the widget's own close event and does not
      remove it from the viewport, so RemoveFromParent has to follow it.

      SetInputMode_GameOnly takes two arguments. Called with one, it fails, and if the
      failure is swallowed the player is left stuck in UI mode with a dead ESC key. That
      is why every call here logs its error and why CTRL + F1 exists.

    The extra buttons live in inject.lua. Bulk Battery and Fill Station are built in
    catalog.lua, the weather reset is in weatherreset.lua, the search box is in
    search.lua, and the extra items on the Items page are in items.lua.
--]]

local UEHelpers = require("UEHelpers")

local ADMIN_WIDGET_CLASS = "/Game/UI/Game/Admin/BP_AdminWidget.BP_AdminWidget_C"
local WIDGET_LIB_CDO = "/Script/UMG.Default__WidgetBlueprintLibrary"
local TOGGLE_KEY = Key.F1
local PANIC_KEY = Key.F1
local PANIC_MODIFIERS = { ModifierKey.CONTROL }
local NO_MODIFIERS = {}

-- EMouseLockMode: 0 = DoNotLock, 1 = LockOnCapture, 2 = LockAlways, 3 = LockInFullscreen
local MOUSE_LOCK_MODE = 0

local state = require("state")
local inject = require("inject")

local function log(msg)
    print("[AdminMenu] " .. msg .. "\n")
end

-- Optional, like the weather module: the menu must open even if this file is broken.
local searchOk, search = pcall(require, "search")
if not searchOk then
    log("search unavailable: " .. tostring(search))
    search = nil
end

-- Calls fn and LOGS any error. Never swallow silently: that is exactly what hid the
-- SetInputMode_GameOnly signature bug for two rounds of testing.
local function try(what, fn)
    local ok, err = pcall(fn)
    if not ok then
        log("ERROR in " .. what .. ": " .. tostring(err))
    end
    return ok
end

local function isValid(obj)
    return obj ~= nil and obj.IsValid ~= nil and obj:IsValid()
end

local function widgetLib()
    local lib = StaticFindObject(WIDGET_LIB_CDO)
    if isValid(lib) then
        return lib
    end
    log("could not find WidgetBlueprintLibrary")
    return nil
end

local function findWidgetClass()
    local cls = StaticFindObject(ADMIN_WIDGET_CLASS)
    if isValid(cls) then
        return cls
    end
    if LoadAsset ~= nil then
        try("LoadAsset", function() LoadAsset(ADMIN_WIDGET_CLASS) end)
        cls = StaticFindObject(ADMIN_WIDGET_CLASS)
        if isValid(cls) then
            return cls
        end
    end
    return nil
end

-- Shares input between the menu and the game: the mouse works the menu, the movement
-- keys still walk the character, so several things can be placed in a row without
-- closing the menu. Keys the menu does not use fall through to the game.
-- Look input is ignored so the camera stays put while the cursor works the menu.
local function grabInputForUI(pc, widget)
    local lib = widgetLib()
    if lib ~= nil then
        try("SetInputMode_GameAndUIEx", function()
            lib:SetInputMode_GameAndUIEx(pc, widget, MOUSE_LOCK_MODE, false, false)
        end)
    end
    try("SetIgnoreLookInput(true)", function() pc:SetIgnoreLookInput(true) end)
    pc.bShowMouseCursor = true
end

-- Hands input back to the game. Called on close and by the panic key.
local function releaseInputToGame(pc)
    if not isValid(pc) then
        log("no valid PlayerController - cannot restore input")
        return
    end
    -- ResetIgnoreInputFlags clears both counters no matter how many times SetIgnore*
    -- was called, which is safer than passing false. Those flags are counter based.
    try("ResetIgnoreInputFlags", function() pc:ResetIgnoreInputFlags() end)
    local lib = widgetLib()
    if lib ~= nil then
        -- Two arguments. One argument fails silently and locks input in UI mode.
        try("SetInputMode_GameOnly", function()
            lib:SetInputMode_GameOnly(pc, false)
        end)
    end
    pc.bShowMouseCursor = false
end

local function closeMenu(pc)
    if isValid(state.widget) then
        -- Let the widget run its own cleanup first, then remove it for real.
        if state.widget.CloseWidget ~= nil then
            try("CloseWidget", function() state.widget:CloseWidget() end)
        end
        local removed = false
        if state.widget.RemoveFromParent ~= nil then
            removed = try("RemoveFromParent", function() state.widget:RemoveFromParent() end)
        end
        if not removed and state.widget.RemoveFromViewport ~= nil then
            removed = try("RemoveFromViewport", function() state.widget:RemoveFromViewport() end)
        end
        log(removed and "closed" or "could not remove the widget from the viewport")
    end
    state.widget = nil
    releaseInputToGame(pc)
end

local function openMenu(pc)
    local cls = findWidgetClass()
    if cls == nil then
        log("could not find " .. ADMIN_WIDGET_CLASS .. " - are you in a loaded game?")
        return
    end

    local lib = widgetLib()
    if lib == nil then
        return
    end

    local ok, widget = pcall(function()
        return lib:Create(pc, cls, pc)
    end)
    if not ok then
        log("ERROR in Create: " .. tostring(widget))
        return
    end
    if not isValid(widget) then
        log("Create returned no widget")
        return
    end

    if not try("AddToViewport", function() widget:AddToViewport(0) end) then
        return
    end

    state.widget = widget
    grabInputForUI(pc, widget)

    -- The menu is built fresh on every open, so the extra buttons have to be put back
    -- each time. A failure here must never stop the menu from working.
    try("inject buttons", function() inject.apply(pc) end)
    if search ~= nil then
        try("search", function() search.start(pc) end)
    end

    log("opened")
end

local function toggleMenu()
    -- UI must be touched from the game thread, otherwise the game can crash.
    -- Key binds run on their own thread, so this deferral is required here.
    ExecuteInGameThread(function()
        local pc = UEHelpers.GetPlayerController()
        if not isValid(pc) then
            log("no PlayerController - load a save first")
            return
        end
        if state.widget ~= nil then
            closeMenu(pc)
        else
            openMenu(pc)
        end
    end)
end

-- Panic key: cleans up whatever the state, so the game never has to be killed to get
-- control back.
local function panicRestore()
    ExecuteInGameThread(function()
        local pc = UEHelpers.GetPlayerController()
        if isValid(state.widget) then
            if state.widget.RemoveFromParent ~= nil then
                try("panic RemoveFromParent", function() state.widget:RemoveFromParent() end)
            end
        end
        state.widget = nil
        releaseInputToGame(pc)
        log("panic key: input handed back to the game")
    end)
end

if IsKeyBindRegistered ~= nil and IsKeyBindRegistered(TOGGLE_KEY, NO_MODIFIERS) then
    log("F1 is already bound by another mod - the menu has no key. Change TOGGLE_KEY in main.lua")
else
    RegisterKeyBindAsync(TOGGLE_KEY, NO_MODIFIERS, toggleMenu)
    log("loaded - F1 opens the menu")
end

-- Registered on its own, so another mod holding F1 never takes the panic key with it.
RegisterKeyBindAsync(PANIC_KEY, PANIC_MODIFIERS, panicRestore)
log("CTRL + F1 is the input panic key")

-- Developer tools: menuscan (menu.lua), craftlist / craftdata (craft.lua), patterns
-- (patterns.lua) and weatherscan (weather.lua). They are
-- not part of the release, so their absence is normal and must not stop the mod loading.
pcall(function() require("menu") end)
pcall(function() require("craft") end)
pcall(function() require("patterns") end)
pcall(function() require("weather") end)
