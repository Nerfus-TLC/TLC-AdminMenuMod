--[[
    search.lua - one search box at the top of the Cheats page, for every page under it.

    The left column of the Cheats page is a ScrollBox holding one VerticalBox with the
    page buttons. This puts a search box and a set of result buttons above it. While
    there is text in the box the page buttons are hidden and the results take their place.

    The box is the game's own BP_VoyageCheat_FilterBox, the one it has above its long item
    lists, so it looks the same. Only its text is used here.

    A result's click is bound straight to the click handler of the real button, wherever in
    the menu that is. No Lua runs when a result is clicked, and that matters: the game loads
    an item from disk the first time it is spawned, and a load that starts underneath a Lua
    callback froze the game for good. Firing the real button from a click hook did just that.

    The long lists are empty until their page has been opened. The first search fills them
    with the game's own Populate functions, which is why it takes a moment.

    There is no event for the text that is safe to hook, so a light loop runs while the
    menu is open and only does work when the text or the Items list has changed.
--]]

local state = require("state")
local inject = require("inject")

local FILTER_CLASS = "/Game/UI/Game/HUD/BP_VoyageCheat_FilterBox.BP_VoyageCheat_FilterBox_C"
local BUTTON_CLASS = "/Game/UI/Game/HUD/BP_VoyageCheat_Button.BP_VoyageCheat_Button_C"
local WIDGET_LIB_CDO = "/Script/UMG.Default__WidgetBlueprintLibrary"
local TEXT_LIB_CDO = "/Script/Engine.Default__KismetTextLibrary"

local POLL_MS = 150
local MIN_CHARS = 2
local MAX_RESULTS = 30
local HINT = "Search cheats"

-- ESlateVisibility
local VISIBLE, COLLAPSED = 0, 1
-- EHorizontalAlignment
local ALIGN_LEFT = 1
-- ETextJustify
local JUSTIFY_LEFT = 0

-- {list, the game function that fills it}. Only called while the list is still as empty
-- as it was when the menu opened, so a page the player has opened is not filled twice.
local LISTS = {
    { "Crafting_Items_Submenu", "PopulateItems" },
    { "Crafting_Parts_Submenu", "PopulateParts" },
    { "Crafting_Materials_Submenu", "PopulateMaterials" },
    { "Crafting_OreNuggets_Submenu", "PopulateNuggets" },
    { "Equipment_Memories_Submenu", "PopulateMemories" },
    { "Equipment_Food_Submenu", "PopulateFood" },
    { "PaintsList_Submenu", "PopulatePaintsList" },
    { "Weapons_Submenu", "PopulateWeaponsSubmenu" },
    { "WeaponAttachments_Submenu", "PopulateAttachmentsSubmenu" },
    { "Ammo_Submenu", "PopulateAmmoSubmenu" },
}

-- Never offered as a result: one key too many must not cost anybody a save.
local BLOCKED = { "Crash", "Erase", "SaveManager", "Savegame" }

-- Widgets that only hold other widgets, by the class name in front of the full name.
local CONTAINERS = {
    VerticalBox = true, HorizontalBox = true, ScrollBox = true, SizeBox = true,
    Overlay = true, Border = true, GridPanel = true,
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

-- The cheat page inside the menu that is open now, never the blueprint's template.
local function findCheatWidget(widget)
    local tag = fullName(widget):match("([^.]+)$")
    if tag == nil then
        return nil
    end
    for _, o in ipairs(FindAllOf("BP_VoyageCheatWiget_C") or {}) do
        local full = fullName(o)
        if full:find("/Engine/Transient", 1, true) and full:find(tag, 1, true) then
            return o
        end
    end
    return nil
end

local function toText(s)
    local lib = StaticFindObject(TEXT_LIB_CDO)
    if not isValid(lib) then
        return nil
    end
    return lib:Conv_StringToText(s)
end

local function classOf(full)
    return full:match("^(%S+)")
end

local function isBlocked(full)
    -- Only the widget's own name: the path in front of it is the same for everything.
    local name = full:match("([^.]+)$") or ""
    for _, word in ipairs(BLOCKED) do
        if name:find(word, 1, true) then
            return true
        end
    end
    return false
end

-- "Crafting_OreNuggets_Submenu" -> "Ore Nuggets"
local function groupName(full)
    local name = (full:match("([^.]+)$") or ""):match("^(.*)_Submenu$")
    if name == nil then
        return nil
    end
    if name == "Spawn_ResourceContainer" then
        return "Storage"
    end
    name = name:gsub("^Spawn_", ""):gsub("^Crafting_", ""):gsub("^Equipment_", "")
    return (name:gsub("_", " "):gsub("(%l)(%u)", "%1 %2"))
end

-- The label of any button in the menu, or nil. Plain UMG buttons hold a TextBlock, the
-- game's two button widgets have a Text string.
local function labelOf(button, class)
    local label
    pcall(function()
        if class == "Button" then
            label = str(button:GetChildAt(0):GetText())
        else
            label = str(button.Text)
        end
    end)
    return label ~= "" and label or nil
end

local function addEntries(s, widget, group, depth)
    if not isValid(widget) or depth > 12 then
        return
    end
    local full = fullName(widget)
    if s.own[full] or isBlocked(full) then
        return
    end
    local class = classOf(full)
    if CONTAINERS[class] then
        group = groupName(full) or group
        for i = 0, widget:GetChildrenCount() - 1 do
            addEntries(s, widget:GetChildAt(i), group, depth + 1)
        end
    elseif class == "Button" or class == "BP_VoyageCheat_Button_C"
        or class == "BP_VoyageCheat_MenuButton_Widget_C"
    then
        local label = labelOf(widget, class)
        if label ~= nil and widget:GetIsEnabled() then
            s.entries[#s.entries + 1] = {
                button = widget, class = class, label = label, lower = label:lower(), group = group,
            }
        end
    end
end

local function countOf(s, name)
    local ok, n = pcall(function() return s.cheat[name]:GetChildrenCount() end)
    return ok and n or nil
end

local function fillLists(s)
    if s.filled then
        return
    end
    s.filled = true
    for _, entry in ipairs(LISTS) do
        local name, populate = entry[1], entry[2]
        local before = countOf(s, name)
        if before ~= nil and before == s.initial[name] then
            step(populate, function() s.cheat[populate](s.cheat) end)
            log(string.format("%s: %d -> %s buttons", name, before, tostring(countOf(s, name))))
        end
    end
end

local function buildIndex(s)
    local started = os.clock()
    s.entries = {}
    addEntries(s, s.cheat.RootOverlay, nil, 0)
    s.stale = false
    log(string.format("search index: %d buttons, %.0f ms", #s.entries, (os.clock() - started) * 1000))
end

local function setLabel(s, button, label)
    button.Text = label
    button.ButtonText:SetText(s.textLib:Conv_StringToText(label))
end

-- Points a result at whatever the real button does. Returns false if that button is gone.
local function bindResult(result, entry)
    local ok, bound = pcall(function()
        local clicked = result.button.Button.OnClicked
        clicked:Clear()
        if entry == nil then
            return true
        end
        local source = entry.class == "Button" and entry.button or entry.button.Button
        local count = 0
        for _, binding in ipairs(source.OnClicked:GetBindings() or {}) do
            if isValid(binding.Object) then
                clicked:Add(binding.Object, str(binding.FunctionName))
                count = count + 1
            end
        end
        return count > 0
    end)
    if not ok then
        log("ERROR binding a result: " .. tostring(bound))
    end
    return ok and bound
end

local function showResults(s, needle)
    -- The game rebuilds a list when its page is opened, which leaves dead buttons behind.
    for _, entry in ipairs(s.entries) do
        if entry.lower:find(needle, 1, true) and not isValid(entry.button) then
            buildIndex(s)
            break
        end
    end
    local hits = {}
    for i, entry in ipairs(s.entries) do
        local at = entry.lower:find(needle, 1, true)
        if at ~= nil then
            hits[#hits + 1] = { entry = entry, first = at == 1, order = i }
        end
    end
    -- Labels that start with the text come first, otherwise the order of the menu.
    table.sort(hits, function(a, b)
        if a.first ~= b.first then
            return a.first
        end
        return a.order < b.order
    end)

    for i, result in ipairs(s.results) do
        local hit = hits[i]
        local entry = nil
        if hit == nil then
            if i == 1 then
                setLabel(s, result.button, "Nothing found")
            end
        elseif i == #s.results and #hits > #s.results then
            setLabel(s, result.button, string.format("%d more - keep typing", #hits - i + 1))
        else
            entry = hit.entry
            setLabel(s, result.button,
                entry.group ~= nil and string.format("%s  (%s)", entry.label, entry.group) or entry.label)
        end
        if not bindResult(result, entry) then
            log("nothing to bind for " .. tostring(entry and entry.label))
        end
        result.button:SetVisibility((hit ~= nil or i == 1) and VISIBLE or COLLAPSED)
    end
    s.rootPanel:SetVisibility(COLLAPSED)
    log(string.format("search '%s': %d hits", needle, #hits))
end

local function hideResults(s)
    for _, result in ipairs(s.results) do
        result.button:SetVisibility(COLLAPSED)
    end
    s.rootPanel:SetVisibility(s.rootVisibility)
end

-- The labels are longer than the column is wide at the size cheat buttons normally use, so
-- they get the size of the page buttons. Both the slot and the text are left aligned: text
-- that does not fit is centred by default, and then loses its beginning as well.
local function styleResult(button, fontSize)
    button.ButtonText.Slot:SetHorizontalAlignment(ALIGN_LEFT)
    button.ButtonText:SetJustification(JUSTIFY_LEFT)
    if fontSize ~= nil and fontSize > 0 then
        button.ButtonText:SetFontSize(fontSize)
    end
end

-- Builds the search box and the result buttons and puts them above the page buttons.
local function build(s, pc)
    local lib = StaticFindObject(WIDGET_LIB_CDO)
    local filterClass = StaticFindObject(FILTER_CLASS)
    local buttonClass = StaticFindObject(BUTTON_CLASS)
    s.textLib = StaticFindObject(TEXT_LIB_CDO)
    if not (isValid(lib) and isValid(filterClass) and isValid(buttonClass) and isValid(s.textLib)) then
        log("a class the search needs is missing - no search box")
        return
    end

    local root = s.cheat.GiveEssentialsBtn:GetParent()
    local scroll = isValid(root) and root:GetParent() or nil
    if not isValid(scroll) or classOf(fullName(scroll)) ~= "ScrollBox" then
        log("the Cheats page is laid out differently now - no search box")
        return
    end

    local filter = step("create search box", function() return lib:Create(pc, filterClass, pc) end)
    if not isValid(filter) or not isValid(filter.txtFilter) then
        log("the search box could not be created")
        return
    end
    step("search box hint", function() filter.txtFilter:SetHintText(s.textLib:Conv_StringToText(HINT)) end)

    local template = inject.findTemplate(s.cheat.Spawn_ResourceContainer_Submenu)
    local results = {}
    local fontSize = step("page button font size", function()
        return s.cheat.GiveEssentialsBtn:GetChildAt(0):GetFontSize()
    end)
    print("[AdminMenu][step] create result buttons\n")
    for i = 1, MAX_RESULTS do
        local button = inject.makeButton(pc, lib, buttonClass, "Search result " .. i, template)
        if button ~= nil then
            local result = { button = button }
            results[#results + 1] = result
            s.own[fullName(button)] = true
            local styled, why = pcall(styleResult, button, fontSize)
            if not styled and i == 1 then
                log("could not style the results: " .. tostring(why))
            end
            button:SetVisibility(COLLAPSED)
        end
    end
    if #results == 0 then
        log("no result buttons could be created - no search box")
        return
    end

    -- UMG has no "insert at the top" that Lua can call, so the page buttons are taken out
    -- and put back last. They must end up back in the ScrollBox whatever happens between.
    local oldSlot = root.Slot
    local _, removed = step("take the page buttons out", function() scroll:RemoveChild(root) end)
    if not removed then
        return
    end
    local _, added = step("add search box and results", function()
        scroll:AddChild(filter)
        for _, result in ipairs(results) do
            local slot = scroll:AddChild(result.button)
            slot:SetPadding({ Left = 0.0, Top = 0.0, Right = 0.0, Bottom = 2.0 })
        end
    end)
    local slot = step("put the page buttons back", function() return scroll:AddChild(root) end)
    for _, field in ipairs({ "Padding", "HorizontalAlignment", "VerticalAlignment" }) do
        pcall(function() slot["Set" .. field](slot, oldSlot[field]) end)
    end
    if not added then
        return
    end

    s.own[fullName(filter)] = true
    s.filter, s.rootPanel = filter, root
    s.rootVisibility = root:GetVisibility()
    s.results = results
    log("search box added to the Cheats page")
end

local function poll(s)
    local count = s.list:GetChildrenCount()
    if count ~= s.count then
        if s.count ~= nil then
            log(string.format("Items page: %d -> %d buttons", s.count, count))
        end
        if count > 0 and s.items ~= nil then
            s.items.ensure(s)
            count = s.list:GetChildrenCount()
        end
        s.count = count
        s.stale = true
    end

    if s.results == nil then
        return
    end
    local needle = str(s.filter.txtFilter:GetText()):lower():match("^%s*(.-)%s*$")
    if needle == s.needle then
        return
    end
    s.needle = needle
    if #needle < MIN_CHARS then
        s.stale = true
        if s.showing then
            hideResults(s)
            s.showing = false
        end
        return
    end
    if not s.filled then
        fillLists(s)
        if s.items ~= nil then
            s.items.ensure(s)
        end
        s.count = s.list:GetChildrenCount()
        s.stale = true
    end
    if s.stale then
        buildIndex(s)
    end
    showResults(s, needle)
    s.showing = true
end

-- Called each time the menu has been opened. The menu is built fresh every time, so
-- everything here is too.
function M.start(pc)
    if LoopInGameThreadWithDelay == nil or CancelDelayedAction == nil then
        log("this UE4SS is older than v4.0.0 - no search box and no extra items")
        return
    end
    local widget = state.widget
    local cheat = findCheatWidget(widget)
    if cheat == nil or not isValid(cheat.Crafting_Items_Submenu) then
        log("could not find the Cheats page - no search box and no extra items")
        return
    end

    local s = {
        cheat = cheat, list = cheat.Crafting_Items_Submenu,
        needle = "", own = {}, entries = {}, initial = {}, stale = true,
    }
    local itemsOk, items = pcall(require, "items")
    if itemsOk then
        s.items = items
    else
        log("extra items unavailable: " .. tostring(items))
    end
    for _, entry in ipairs(LISTS) do
        s.initial[entry[1]] = countOf(s, entry[1])
    end
    local ok, err = pcall(build, s, pc)
    if not ok then
        log("ERROR building the search box: " .. tostring(err))
    end

    local handle
    handle = LoopInGameThreadWithDelay(POLL_MS, function()
        -- Stops when this menu is closed, also when a new one has been opened since.
        if state.widget ~= widget or not isValid(widget) or not isValid(s.list) then
            CancelDelayedAction(handle)
            return
        end
        local ran, why = pcall(poll, s)
        if not ran then
            log("ERROR in search, stopping it until the menu is reopened: " .. tostring(why))
            CancelDelayedAction(handle)
            -- The page buttons must not stay hidden behind a search that has stopped.
            if s.results ~= nil then
                pcall(hideResults, s)
            end
        end
    end)
end

return M
