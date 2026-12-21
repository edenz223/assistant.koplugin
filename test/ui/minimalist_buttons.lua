-- test/ui/minimalist_buttons.lua
-- Headless UI test for Minimalist Mode one-handed button stacking in
-- ResultViewer: each remaining action button gets its own full-width row,
-- with Close on the bottom-most row; standard mode keeps the two-row layout.
--
-- Usage: SDL_VIDEODRIVER=dummy ./test/runui.sh ui/minimalist_buttons
--
-- Dev-only: test/ is excluded from release zips.
local script_path = debug.getinfo(1, "S").source:sub(2)
local project_root = script_path:match("^(.*)/test/")
if project_root then
    package.path = project_root .. "/?.lua;" .. project_root .. "/api_handlers/?.lua;" .. package.path
end

local wb = require("test.wbuilder")
local UIManager = wb.UIManager
local ResultViewer = require("dialogs/viewer")
local Device = require("device")
local _ = require("core/gettext")

local passed, failed = 0, 0
local function check(name, ok, detail)
    if ok then
        passed = passed + 1
        print("  PASS: " .. name)
    else
        failed = failed + 1
        print("  FAIL: " .. name .. (detail and (" -- " .. detail) or ""))
    end
end
local function eq(name, actual, expected)
    check(name, actual == expected,
        string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

local function make_assistant(minimalist)
    return {
        settings = {
            readSetting = function(_, key, def)
                if key == "minimalist_mode" then return minimalist end
                if key == "auto_save_to_notebook" then return false end
                return def
            end,
        },
        ui = { doc_settings = true },
        ui_language_is_rtl = false,
    }
end

local function make_ui()
    return {
        doc_settings = true,
        highlight = { selected_text = "a passage" },
    }
end

print("\n== minimalist_buttons ==")

-- 1. Minimalist mode with Annotate + Close: 2 full-width rows, Close at bottom
do
    local viewer = ResultViewer:new{
        assistant = make_assistant(true),
        ui = make_ui(),
        text = "Answer body.",
        is_show_addnote = true,
    }
    UIManager:show(viewer)
    local rows = viewer.button_table.buttons
    eq("minimalist highlight: 2 rows", #rows, 2)
    eq("minimalist highlight: row 1 has 1 button", #rows[1], 1)
    eq("minimalist highlight: row 1 is Annotate", rows[1][1].text, _("Annotate"))
    eq("minimalist highlight: row 2 has 1 button", #rows[2], 1)
    eq("minimalist highlight: row 2 is Close", rows[2][1].id, "close")

    local table_w = viewer.button_table.width
    local annotate_w = viewer.button_table.button_by_id[rows[1][1]]
        and viewer.button_table.button_by_id[rows[1][1]]:getSize().w
        or viewer.button_table[1][1]:getSize().w
    local close_btn = viewer.button_table:getButtonById("close")
    eq("minimalist highlight: Annotate spans full button_table width", annotate_w, table_w)
    eq("minimalist highlight: Close spans full button_table width", close_btn:getSize().w, table_w)

    local screen_h = Device.screen:getHeight()
    local frame_h = viewer.frame:getSize().h
    check("minimalist short reply: frame shrinks below full height",
        frame_h < math.floor(screen_h * 0.75),
        string.format("frame_h=%d, screen_h=%d", frame_h, screen_h))
    eq("minimalist short reply: stays single page after shrink",
        viewer.scroll_text_w.htmlbox_widget.page_count, 1)

    close_btn.callback()
    check("minimalist highlight: Close callback closes viewer", not UIManager:isWidgetShown(viewer))
end

-- 2. Minimalist mode with Annotate + Vocabulary Builder + Close: 3 single-button rows
do
    local viewer = ResultViewer:new{
        assistant = make_assistant(true),
        ui = make_ui(),
        text = "Answer body.",
        is_show_addnote = true,
        extra_buttons = { { text = "Vocabulary Builder" } },
    }
    UIManager:show(viewer)
    local rows = viewer.button_table.buttons
    eq("minimalist + extra: 3 rows", #rows, 3)
    eq("minimalist + extra: row 1 is Annotate", rows[1][1].text, _("Annotate"))
    eq("minimalist + extra: row 2 is Vocabulary Builder", rows[2][1].text, "Vocabulary Builder")
    eq("minimalist + extra: row 3 is Close", rows[3][1].id, "close")
    UIManager:close(viewer)
end

-- 3. Minimalist mode without highlight/extras: 1 full-width Close row
do
    local viewer = ResultViewer:new{
        assistant = make_assistant(true),
        text = "Answer body.",
        is_show_addnote = false,
    }
    UIManager:show(viewer)
    local rows = viewer.button_table.buttons
    eq("minimalist close-only: 1 row", #rows, 1)
    eq("minimalist close-only: row 1 has 1 button", #rows[1], 1)
    eq("minimalist close-only: Close spans full width",
        viewer.button_table:getButtonById("close"):getSize().w, viewer.button_table.width)
    UIManager:close(viewer)
end

-- 3b. Minimalist multi-page reply expands to full window height
do
    local long_lines = {}
    for i = 1, 80 do
        long_lines[i] = string.format("Line %d: A long paragraph to force multiple pages in the viewer.", i)
    end
    local viewer = ResultViewer:new{
        assistant = make_assistant(true),
        ui = make_ui(),
        text = table.concat(long_lines, "\n\n"),
        is_show_addnote = true,
    }
    UIManager:show(viewer)
    local screen_h = Device.screen:getHeight()
    local full_h = screen_h - Device.screen:scaleBySize(30)
    check("minimalist long reply: expands to full height",
        viewer.frame:getSize().h >= full_h - 4,
        string.format("frame_h=%d, full_h=%d", viewer.frame:getSize().h, full_h))
    check("minimalist long reply: spans multiple pages",
        viewer.scroll_text_w.htmlbox_widget.page_count > 1)
    UIManager:close(viewer)
end

-- 4. Standard mode keeps nav row + single combined action row and full height
do
    local viewer = ResultViewer:new{
        assistant = make_assistant(false),
        ui = make_ui(),
        text = "Answer body.",
        is_show_addnote = true,
        onSubmit = function() end,
    }
    UIManager:show(viewer)
    local rows = viewer.button_table.buttons
    eq("standard mode: 2 rows (nav + action)", #rows, 2)
    eq("standard mode: nav row has 4 buttons", #rows[1], 4)
    eq("standard mode: action row has 4 buttons", #rows[2], 4)
    local screen_h = Device.screen:getHeight()
    local full_h = screen_h - Device.screen:scaleBySize(30)
    check("standard mode short reply: keeps full height",
        viewer.frame:getSize().h >= full_h - 4,
        string.format("frame_h=%d, full_h=%d", viewer.frame:getSize().h, full_h))
    UIManager:close(viewer)
end

print(string.format("\nminimalist_buttons: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
