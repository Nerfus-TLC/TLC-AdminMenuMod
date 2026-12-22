--[[
    items.lua - adds the items the menu's own Items page lacks.

    They go in through the function the game fills the page with:

        BP_VoyageCheatWiget_C:AddMenuButtonFunc(
            Item            ObjectProperty VoyageItem   hard reference, safe for UE4SS
            ItemCategories  const array                 empty = no category filter
            PanelWidget     ObjectProperty PanelWidget
            BackgroundColor LinearColor
            ButtonWidget    out BP_VoyageCheat_MenuButton_Widget_C)

    It does not bind the click, so the binding is copied from the game's first button.
    From there on the new buttons are the game's own in every way, and a click runs the
    game's code only. The Item property of a button is a soft reference: never read it.

    The game fills the page when it is opened, so search.lua calls ensure() whenever the
    number of buttons on it has changed.
--]]

local LIB_CDO = "/Script/Voyage.Default__VoyageGameplayBlueprintFunctionLibrary"

local BUTTON_COLOR = { R = 0.02, G = 0.2, B = 0.02, A = 1.0 }

local MODULES = "/Game/Data/Assets/Modules/"
local HEAD = "/Game/Data/Assets/Equipment/Head/"

-- {label the game gives the button, asset}. The label is only used to see whether the
-- item is there already, so an item the game adds itself one day is not listed twice.
local ITEMS = {
    { "ONi Gigagen", MODULES .. "DA_Item_Module_ElectricGenerator_MultiFuel.DA_Item_Module_ElectricGenerator_MultiFuel" },
    { "Petagen", MODULES .. "DA_Item_Module_ElectricGenerator_OxyFuel.DA_Item_Module_ElectricGenerator_OxyFuel" },
    { "FLO EH-15 Electric Heater", MODULES .. "Heating/DA_Item_Module_Heater_Electric.DA_Item_Module_Heater_Electric" },
    { "Antlers", HEAD .. "DA_Equipment_AntlersHat.DA_Equipment_AntlersHat" },
    { "Blinking hat", HEAD .. "DA_Equipment_XmasHat_Lights.DA_Equipment_XmasHat_Lights" },
    { "Green hat", HEAD .. "DA_Equipment_XmasHat_Green.DA_Equipment_XmasHat_Green" },
    { "Red hat", HEAD .. "DA_Equipment_XmasHat.DA_Equipment_XmasHat" },
}

local M = {}

local function log(msg)
    print("[AdminMenu] " .. msg .. "\n")
end

local function isValid(o)
    if o == nil then
        return false
    end
    local ok, res = pcall(function() return o:IsValid() end)
    return ok and res == true
end

-- Logs the step BEFORE running it, so a native crash leaves its name as the last line.
local function step(what, fn)
    print("[AdminMenu][step] " .. what .. "\n")
    local ok, res = pcall(fn)
    if not ok then
        log("ERROR in " .. what .. ": " .. tostring(res))
        return nil, false
    end
    return res, true
end

local function str(v)
    if type(v) == "string" then
        return v
    end
    local s
    if pcall(function() s = v:ToString() end) and s ~= nil then
        return tostring(s)
    end
    return ""
end

local function fullName(o)
    local ok, name = pcall(function() return o:GetFullName() end)
    return ok and name or ""
end

local function findItem(path)
    local item = StaticFindObject(path)
    return isValid(item) and item or nil
end

-- s is the state of one open menu: s.cheat is the cheat page, s.list the Items list.
function M.ensure(s)
    if s.itemsFailed then
        return
    end
    local present = {}
    local count = s.list:GetChildrenCount()
    if count == 0 then
        return
    end
    for i = 0, count - 1 do
        pcall(function() present[str(s.list:GetChildAt(i).Text):lower()] = true end)
    end

    local missing = {}
    for _, entry in ipairs(ITEMS) do
        if not present[entry[1]:lower()] then
            missing[#missing + 1] = entry
        end
    end
    if #missing == 0 then
        return
    end

    -- Without the game's own binding the buttons would do nothing, so stop here if it
    -- cannot be read. Set first: one failure is enough, the loop must not repeat it.
    s.itemsFailed = true
    local bindings = step("read the click binding", function()
        return s.list:GetChildAt(0).OnClicked:GetBindings()
    end)
    local target = bindings ~= nil and bindings[1] ~= nil and bindings[1].Object or nil
    if target == nil or fullName(target) ~= fullName(s.cheat) then
        log("could not read how the game binds its item buttons - missing items not added")
        return
    end
    local event = str(bindings[1].FunctionName)

    local loaded = false
    local added = 0
    for _, entry in ipairs(missing) do
        local item = findItem(entry[2])
        if item == nil and not loaded then
            loaded = true
            local lib = StaticFindObject(LIB_CDO)
            if isValid(lib) then
                step("GetAllPatterns", function() lib:GetAllPatterns({}) end)
            end
            item = findItem(entry[2])
        end
        if item == nil then
            log("not in this version of the game: " .. entry[1])
        else
            local out = {}
            local _, ok = step("AddMenuButtonFunc " .. entry[1], function()
                s.cheat:AddMenuButtonFunc(item, {}, s.list, BUTTON_COLOR, out)
            end)
            local button = out.ButtonWidget
            if ok and isValid(button) then
                local _, bound = step("bind " .. entry[1], function() button.OnClicked:Add(target, event) end)
                if bound then
                    added = added + 1
                else
                    pcall(function() s.list:RemoveChild(button) end)
                end
            end
        end
    end
    s.itemsFailed = added == 0
    log(string.format("added %d of %d missing items to the Items page", added, #missing))
end

return M
