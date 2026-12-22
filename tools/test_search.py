"""Offline tests for search.lua and items.lua, run against a small fake of the menu.

    python tools/test_search.py        (needs: pip install lupa)
"""

import pathlib
import unittest

from lupa import LuaRuntime

SCRIPTS = pathlib.Path(__file__).resolve().parent.parent / "AdminMenuMod" / "Scripts"

FAKE = r"""
logs = {}
print = function(m) logs[#logs + 1] = m end
clicks = {}
local W = {}
local serial = 0
local function text(s) return { ToString = function() return s end } end
W.__index = {
    IsValid = function(w) return not w.dead end,
    GetFullName = function(w) return w.class .. " /Engine/Transient.Admin_1." .. w.name end,
    GetChildrenCount = function(w) return #w.kids end,
    GetChildAt = function(w, i) return w.kids[i + 1] end,
    GetParent = function(w) return w.parent end,
    GetVisibility = function(w) return w.vis end,
    SetVisibility = function(w, v) w.vis = v end,
    GetIsEnabled = function(w) return not w.off end,
    GetText = function(w) return text(w.txt) end,
    SetText = function(w, t) w.txt = t:ToString() end,
    SetHintText = function(w, t) w.hint = t:ToString() end,
    SetPadding = function() end,
    SetHorizontalAlignment = function(w, v) w.align = v end,
    SetJustification = function(w, v) w.justify = v end,
    GetFontSize = function(w) return w.size or 12 end,
    SetFontSize = function(w, v) w.size = v end,
    AddChild = function(w, c) w.kids[#w.kids + 1] = c; c.parent = w; return c end,
    RemoveChild = function(w, c)
        for i, k in ipairs(w.kids) do
            if k == c then table.remove(w.kids, i); c.parent = nil; return true end
        end
    end,
}
function new(class, name, kids)
    serial = serial + 1
    local w = setmetatable({ class = class, name = name or (class .. serial), kids = {}, vis = 0 }, W)
    for _, k in ipairs(kids or {}) do w:AddChild(k) end
    return w
end
local function clickable(w, label)
    w.OnClicked = {
        GetBindings = function() return w.bound end,
        Clear = function() w.bound = {} end,
        Add = function(_, o, f) w.bound[#w.bound + 1] = { Object = o, FunctionName = f } end,
    }
    w.bound = { { Object = w, FunctionName = "BndEvt" } }
    w.says = label
    return w
end
function plain(name, label)
    local t = new("TextBlock"); t.txt = label
    return clickable(new("Button", name, { t }), label)
end
function cheatButton(label)
    local w = new("BP_VoyageCheat_Button_C"); w.Text = label
    w.ButtonText = new("TextBlock"); w.ButtonText.size = 20; w.ButtonText.Slot = new("ButtonSlot"); w.Button = clickable(new("Button"), label)
    return w
end
function menuButton(label)
    local w = clickable(new("BP_VoyageCheat_MenuButton_Widget_C"), "widget:" .. label)
    w.Text = label; w.Button = clickable(new("Button"), label)
    return w
end

-- What the engine does when a widget with an inner Button is clicked.
function click(w)
    for _, b in ipairs(w.Button.bound) do
        if not b.Object.dead then clicks[#clicks + 1] = b.Object.says end
    end
end

cheat = new("BP_VoyageCheatWiget_C", "Admin_1.Cheat")
local function page(name, kids)
    cheat[name] = new("VerticalBox", name, kids); return cheat[name]
end
cheat.GiveEssentialsBtn = plain("GiveEssentialsBtn", "Give Essentials")
root = new("VerticalBox", "RootPanel", { cheat.GiveEssentialsBtn,
    plain("TriggerCrashBtn", "Trigger Crash"), plain("EraseSaveBtn", "Erase save") })
scroll = new("ScrollBox", "ScrollBox_0", { root })
cheat.RootOverlay = new("Overlay", "RootOverlay", { new("HorizontalBox", "H", {
    scroll, page("Crafting_Items_Submenu"), page("Crafting_OreNuggets_Submenu"),
    page("Spawn_ResourceContainer_Submenu", { cheatButton("Bulk Battery"), cheatButton("Oil Barrel") }) }) })
populated = 0
function cheat.PopulateItems()
    populated = populated + 1
    for _, l in ipairs({ "Signal chip S", "Battery cell", "Red hat" }) do
        local b = menuButton(l); b.bound = { { Object = cheat, FunctionName = "OnItemClicked" } }
        cheat.Crafting_Items_Submenu:AddChild(b)
    end
end
function cheat.PopulateNuggets() cheat.Crafting_OreNuggets_Submenu:AddChild(menuButton("Iron")) end
function cheat.AddMenuButtonFunc(_, item, _, panel, _, out)
    out.ButtonWidget = menuButton(item.label); panel:AddChild(out.ButtonWidget)
end

FindAllOf = function() return { cheat } end
StaticFindObject = function(p)
    if p:find("TextLibrary") then return { IsValid = function() return true end, Conv_StringToText = function(_, s) return text(s) end } end
    if p:find("WidgetBlueprintLibrary") then
        return { IsValid = function() return true end, Create = function()
            box = new("BP_VoyageCheat_FilterBox_C"); box.txtFilter = new("EditableTextBox"); box.txtFilter.txt = ""
            return box
        end }
    end
    if p:find("DA_") then
        if p:find("OxyFuel") then return { IsValid = function() return false end } end
        return { IsValid = function() return true end, label = p:find("MultiFuel") and "ONi Gigagen" or p }
    end
    return { IsValid = function() return true end, GetAllPatterns = function() end }
end
LoopInGameThreadWithDelay = function(_, fn) tick = fn; return 1 end
CancelDelayedAction = function() cancelled = true end
state = { widget = new("BP_AdminWidget_C", "Admin_1") }
package.loaded.state = state
inject = { findTemplate = function() end, makeButton = function(_, _, _, l) return cheatButton(l) end }
package.loaded.inject = inject

function type_(s) box.txtFilter.txt = s; tick() end
function shown()
    local t = {}
    for _, k in ipairs(scroll.kids) do
        if k.class == "BP_VoyageCheat_Button_C" and k.vis == 0 then t[#t + 1] = k end
    end
    return t
end
function labels() local t = {}; for i, b in ipairs(shown()) do t[i] = b.ButtonText.txt end; return table.concat(t, "|") end
function errors() local t = {}; for _, l in ipairs(logs) do if l:find("ERROR") then t[#t + 1] = l end end; return table.concat(t) end
"""


class Search(unittest.TestCase):
    def setUp(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute(FAKE)
        self.lua.execute('package.path = "%s/?.lua;" .. package.path' % SCRIPTS.as_posix())
        self.lua.execute('search = require("search"); search.start({}); tick()')

    def run_lua(self, code):
        return self.lua.execute(code)

    def tearDown(self):
        self.assertEqual(self.run_lua("return errors()"), "")

    def test_box_first_and_page_buttons_last(self):
        self.assertTrue(self.run_lua("return scroll.kids[1] == box and scroll.kids[#scroll.kids] == root"))
        self.assertEqual(self.run_lua("return labels()"), "")
        self.assertEqual(self.run_lua("return populated"), 0)

    def test_finds_across_pages(self):
        self.run_lua('type_("batt")')
        self.assertEqual(self.run_lua("return labels()"), "Battery cell  (Items)|Bulk Battery  (Storage)")
        self.assertEqual(self.run_lua("return root.vis"), 1)

    def test_group_name_and_nuggets(self):
        self.run_lua('type_("iron")')
        self.assertEqual(self.run_lua("return labels()"), "Iron  (Ore Nuggets)")

    def test_clearing_restores_the_page_buttons(self):
        self.run_lua('type_("batt"); type_("b")')
        self.assertEqual(self.run_lua("return labels() .. root.vis"), "0")

    def test_results_are_left_aligned_in_the_page_button_size(self):
        self.run_lua('type_("bulk")')
        self.assertEqual(self.run_lua(
            "local t = shown()[1].ButtonText; return t.size .. t.justify .. t.Slot.align"), "1201")

    def test_no_hits(self):
        self.run_lua('type_("zzz")')
        self.assertEqual(self.run_lua("return labels()"), "Nothing found")
        self.run_lua("click(shown()[1])")
        self.assertEqual(self.run_lua("return #clicks"), 0)

    def test_dangerous_buttons_are_never_offered(self):
        for word in ("crash", "erase"):
            self.run_lua('type_("%s")' % word)
            self.assertEqual(self.run_lua("return labels()"), "Nothing found")

    def test_click_fires_the_real_button_once(self):
        self.run_lua('type_("bulk"); click(shown()[1])')
        self.run_lua('type_("essent"); click(shown()[1])')
        self.run_lua('type_("chip"); click(shown()[1])')
        self.assertEqual(self.run_lua('return table.concat(clicks, "|")'), "Bulk Battery|Give Essentials|Signal chip S")

    def test_a_reused_result_only_does_the_new_thing(self):
        self.run_lua('type_("bulk"); type_("oil"); click(shown()[1])')
        self.assertEqual(self.run_lua('return table.concat(clicks, "|")'), "Oil Barrel")

    def test_missing_items_added_once_and_not_doubled(self):
        self.run_lua('type_("giga"); tick(); type_("gigagen")')
        self.assertEqual(self.run_lua("return labels()"), "ONi Gigagen  (Items)")
        self.run_lua('type_("red hat")')
        self.assertEqual(self.run_lua("return labels()"), "Red hat  (Items)")

    def test_page_opened_by_the_player_is_not_filled_again(self):
        self.run_lua('cheat.PopulateItems(); tick(); type_("chip")')
        self.assertEqual(self.run_lua("return populated"), 1)
        self.assertEqual(self.run_lua("return labels()"), "Signal chip S  (Items)")

    def test_click_after_the_game_rebuilt_the_list(self):
        self.run_lua('''type_("chip")
            local list = cheat.Crafting_Items_Submenu
            while list.kids[1] do list.kids[1].dead = true; list:RemoveChild(list.kids[1]) end
            cheat.PopulateItems(); type_("signal"); click(shown()[1])''')
        self.assertEqual(self.run_lua('return table.concat(clicks, "|")'), "Signal chip S")

    def test_loop_stops_when_the_menu_closes(self):
        self.run_lua("state.widget = nil; tick()")
        self.assertTrue(self.run_lua("return cancelled"))


if __name__ == "__main__":
    unittest.main()
