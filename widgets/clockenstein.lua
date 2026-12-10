-- widgets/clockenstein.lua
-- Native AwesomeWM interface for Clockenstein calendars and alarms.
-- Clockenstein remains responsible for synchronization, scheduling and ringing.

local awful      = require("awful")
local gears      = require("gears")
local wibox      = require("wibox")
local naughty    = require("naughty")
local json       = require("json")
local lgi        = require("lgi")
local Gio        = lgi.Gio
local GLib       = lgi.GLib

local M = {}

local TEXT_STYLES = setmetatable({}, { __mode = "k" })

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function values_equal(left, right)
    if left == right then
        return true
    end
    if type(left) ~= "table" or type(right) ~= "table" then
        return false
    end

    for key, value in pairs(left) do
        if not values_equal(value, right[key]) then
            return false
        end
    end
    for key in pairs(right) do
        if left[key] == nil then
            return false
        end
    end
    return true
end

local function scale_px(value, colors)
    local scale = colors and tonumber(colors._layout_scale) or 1
    return math.floor((tonumber(value) or 0) * scale + 0.5)
end

local function apply_text_scale(widget, scale)
    local style = TEXT_STYLES[widget]
    if not style then
        return
    end

    local color_markup = style.color
        and (' foreground="' .. style.color .. '"')
        or ""
    local scaled_size = style.size and style.size * (scale or 1)
    local size_markup = scaled_size
        and (' size="' .. tostring(math.floor(scaled_size * 1024 + 0.5)) .. '"')
        or ""
    local weight_markup = style.bold and ' weight="bold"' or ""

    widget:set_markup(
        "<span" .. color_markup .. size_markup .. weight_markup .. ">"
            .. style.text .. "</span>"
    )
end

local function apply_text_tree(root, scale)
    if not root or type(root.get_all_children) ~= "function" then
        return
    end

    apply_text_scale(root, scale)
    for _, child in ipairs(root:get_all_children()) do
        apply_text_scale(child, scale)
    end
end

local BUS_NAME      = "org.x.clockenstein.Calendar.Service"
local BUS_PATH      = "/org/x/clockenstein/Calendar/Service"
local BUS_INTERFACE = "org.x.clockenstein.Calendar.Service"
local ALARM_HELPER  = "/usr/local/bin/clockenstein-awesome-alarms"
local EVENT_REPLY   = GLib.VariantType.new("(a(sssbxxx))")

-- The panel-alarm choice belongs to the AwesomeWM user configuration, not
-- Clockenstein's shared alarm database.
local PANEL_ALARM_DIR = GLib.get_user_config_dir() .. "/awesome"
local PANEL_ALARM_FILE = PANEL_ALARM_DIR .. "/clockenstein-panel-alarm"

local function ensure_panel_alarm_directory()
    local ok, result = pcall(
        GLib.mkdir_with_parents,
        PANEL_ALARM_DIR,
        tonumber("700", 8)
    )
    if not ok then
        return nil, tostring(result)
    end
    if tonumber(result) ~= 0 then
        return nil, "Could not create user configuration directory: " .. PANEL_ALARM_DIR
    end
    return true
end

local function load_panel_alarm_id()
    local file = io.open(PANEL_ALARM_FILE, "r")
    if not file then
        return nil
    end

    local value = file:read("*l")
    file:close()
    value = tostring(value or ""):match("^%s*(.-)%s*$")
    return value ~= "" and value or nil
end

local PANEL_DISPLAY_FILE = PANEL_ALARM_DIR .. "/clockenstein-panel-display"

local function load_panel_display_options()
    local options = {
        show_icon = true,
        show_time = true,
    }

    local file = io.open(PANEL_DISPLAY_FILE, "r")
    if not file then
        return options
    end

    for line in file:lines() do
        local key, value = line:match("^([%w_]+)=([01])$")
        if key == "show_icon" then
            options.show_icon = value == "1"
        elseif key == "show_time" then
            options.show_time = value == "1"
        end
    end
    file:close()

    return options
end

local function store_panel_display_options(options)
    local directory_ok, directory_error = ensure_panel_alarm_directory()
    if not directory_ok then
        return nil, tostring(directory_error)
    end

    local temporary_file = PANEL_DISPLAY_FILE .. ".tmp"
    local file, open_error = io.open(temporary_file, "w")
    if not file then
        return nil, tostring(open_error)
    end

    local value = string.format(
        "show_icon=%d\nshow_time=%d\n",
        options.show_icon and 1 or 0,
        options.show_time and 1 or 0
    )
    local write_ok, write_error = file:write(value)
    if not write_ok then
        file:close()
        os.remove(temporary_file)
        return nil, tostring(write_error)
    end

    local close_ok, close_error = file:close()
    if not close_ok then
        os.remove(temporary_file)
        return nil, tostring(close_error)
    end

    local rename_ok, rename_error = os.rename(temporary_file, PANEL_DISPLAY_FILE)
    if not rename_ok then
        os.remove(temporary_file)
        return nil, tostring(rename_error)
    end

    return true
end

local function store_panel_alarm_id(alarm_id)
    local directory_ok, directory_error = ensure_panel_alarm_directory()
    if not directory_ok then
        return nil, tostring(directory_error)
    end

    local temporary_file = PANEL_ALARM_FILE .. ".tmp"
    local file, open_error = io.open(temporary_file, "w")
    if not file then
        return nil, tostring(open_error)
    end

    local value = alarm_id and (tostring(alarm_id) .. "\n") or "\n"
    local write_ok, write_error = file:write(value)
    if not write_ok then
        file:close()
        os.remove(temporary_file)
        return nil, tostring(write_error)
    end

    local close_ok, close_error = file:close()
    if not close_ok then
        os.remove(temporary_file)
        return nil, tostring(close_error)
    end

    local rename_ok, rename_error = os.rename(temporary_file, PANEL_ALARM_FILE)
    if not rename_ok then
        os.remove(temporary_file)
        return nil, tostring(rename_error)
    end

    return true
end

local WEEKDAY_KEYS = { "mon", "tue", "wed", "thu", "fri", "sat", "sun" }
local WEEKDAY_NAMES = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local WEEKDAY_INDEX = {
    mon = 0, tue = 1, wed = 2, thu = 3, fri = 4, sat = 5, sun = 6,
}

local function escape_markup(value)
    local text = tostring(value or "")
    text = text:gsub("&", "&amp;")
    text = text:gsub("<", "&lt;")
    text = text:gsub(">", "&gt;")
    text = text:gsub('"', "&quot;")
    text = text:gsub("'", "&apos;")
    return text
end

local function safe_color(value, fallback)
    value = tostring(value or "")
    if value:match("^#%x%x%x%x%x%x$") then
        return value
    end
    return fallback
end

local function make_text(value, color, size, bold)
    local widget = wibox.widget.textbox()
    TEXT_STYLES[widget] = {
        text = escape_markup(value),
        color = color and safe_color(color, "#D8DEE9") or nil,
        size = tonumber(size),
        bold = bold == true,
    }
    apply_text_scale(widget)
    return widget
end

local function make_button(label, callback, colors, active, width, horizontal_padding)
    local text = make_text(label, active and colors.bg or colors.fg, 10, true)
    text.align = "center"
    text.valign = "center"

    -- Keep horizontal padding INSIDE the rounded background. The outer
    -- margin below remains responsible only for spacing between buttons.
    -- Natural-width buttons get breathing room; fixed-width controls keep
    -- their existing dimensions unless padding is explicitly requested.
    local padding = horizontal_padding
    if padding == nil then
        padding = width and 0 or 6
    end
    local scaled_padding = scale_px(padding, colors)
    local padded_text = wibox.container.margin(text, scaled_padding, scaled_padding, 0, 0)

    local background = wibox.container.background(
        padded_text,
        active and colors.accent or colors.bg_alt,
        gears.shape.rounded_rect
    )

    local button = wibox.container.margin(
        background, scale_px(6, colors), scale_px(6, colors), scale_px(3, colors), scale_px(3, colors)
    )

    if width then
        button.forced_width = scale_px(width, colors)
    end

    button:buttons(gears.table.join(awful.button({}, 1, callback)))
    return button
end

local function local_midnight(date)
    return os.time({
        year = date.year,
        month = date.month,
        day = date.day,
        hour = 0,
        min = 0,
        sec = 0,
    })
end

local function date_key(timestamp)
    return os.date("%Y-%m-%d", tonumber(timestamp) or 0)
end

local function date_from_key(key)
    local year, month, day = tostring(key):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not year then
        return nil
    end
    return { year = tonumber(year), month = tonumber(month), day = tonumber(day) }
end

local function shift_date(date, days)
    local shifted = os.date("*t", os.time({
        year = date.year,
        month = date.month,
        day = date.day + days,
        hour = 12,
    }))
    return { year = shifted.year, month = shifted.month, day = shifted.day }
end

local function month_grid_range(year, month)
    local first_day = os.date("*t", os.time({ year = year, month = month, day = 1, hour = 12 }))
    local monday_offset = (first_day.wday + 5) % 7
    local start_date = { year = year, month = month, day = 1 - monday_offset }
    local end_date = shift_date(start_date, 42)
    return local_midnight(start_date), local_midnight(end_date)
end

local function event_date_range(event)
    local start_timestamp = tonumber(event.start) or 0
    local end_timestamp = tonumber(event.finish) or start_timestamp
    local last_timestamp = end_timestamp

    -- Clockenstein represents all-day event ends as the following midnight.
    if event.all_day and end_timestamp > start_timestamp then
        last_timestamp = end_timestamp - 1
    end

    return date_key(start_timestamp), date_key(last_timestamp)
end

local function format_alarm_schedule(alarm)
    if alarm.date and alarm.date ~= "" then
        return "One-time · " .. alarm.date
    end

    local selected = {}
    for _, day in ipairs(alarm["repeat"] or {}) do
        local index = tonumber(day)
        if index and WEEKDAY_NAMES[index + 1] then
            table.insert(selected, WEEKDAY_NAMES[index + 1])
        end
    end

    if #selected == 7 then
        return "Every day"
    elseif #selected == 5
        and table.concat(selected, ",") == "Mon,Tue,Wed,Thu,Fri" then
        return "Weekdays"
    elseif #selected > 0 then
        return "Every " .. table.concat(selected, ", ")
    end

    return "Every day"
end

local function format_duration(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)

    if hours > 0 then
        return string.format("%dh %02dm", hours, minutes)
    end
    return string.format("%dm", minutes)
end

local function format_repeat_days(alarm)
    local selected = {}
    for _, day in ipairs(alarm["repeat"] or {}) do
        local index = tonumber(day)
        if index and WEEKDAY_KEYS[index + 1] then
            table.insert(selected, WEEKDAY_KEYS[index + 1])
        end
    end
    return table.concat(selected, ",")
end

local function valid_time(value)
    local hour, minute = tostring(value):match("^(%d%d):(%d%d)$")
    hour, minute = tonumber(hour), tonumber(minute)
    if not hour or not minute or hour > 23 or minute > 59 then
        return nil, "Use a valid 24-hour time in HH:MM format."
    end
    return string.format("%02d:%02d", hour, minute)
end

local function valid_date(value)
    value = tostring(value or ""):match("^%s*(.-)%s*$")
    if value == "" then
        return "-"
    end

    local date = date_from_key(value)
    if not date then
        return nil, "Use YYYY-MM-DD or leave the date empty."
    end

    local timestamp = os.time({
        year = date.year, month = date.month, day = date.day, hour = 12,
    })
    if os.date("%Y-%m-%d", timestamp) ~= value then
        return nil, "That calendar date does not exist."
    end
    return value
end

local function valid_repeat(value)
    value = tostring(value or ""):lower():gsub("%s+", "")
    if value == "" then
        return ""
    end

    local seen = {}
    local values = {}
    for token in value:gmatch("[^,]+") do
        if WEEKDAY_INDEX[token] == nil then
            return nil, "Use comma-separated days: mon,tue,wed,thu,fri,sat,sun."
        end
        if not seen[token] then
            seen[token] = true
            table.insert(values, token)
        end
    end

    table.sort(values, function(a, b)
        return WEEKDAY_INDEX[a] < WEEKDAY_INDEX[b]
    end)
    return table.concat(values, ",")
end

local function valid_boolean(value)
    value = tostring(value or ""):lower():match("^%s*(.-)%s*$")
    if value == "y" or value == "yes" or value == "true" or value == "on" or value == "1" then
        return "1"
    elseif value == "n" or value == "no" or value == "false" or value == "off" or value == "0" then
        return "0"
    end
    return nil, "Enter yes or no."
end

local function valid_interval(value)
    local interval = tonumber(value)
    if not interval or interval % 1 ~= 0 or interval < 1 or interval > 60 then
        return nil, "Use a whole number between 1 and 60 seconds."
    end
    return tostring(interval)
end

local function get_event_variant_value(event_variant, index)
    local child = event_variant:get_child_value(index)
    return child.value
end

function M.new(clock, options)
    options = options or {}

    local self = {
        clock = clock,
        events = {},
        events_loaded = false,
        events_pending = false,
        alarms = {},
        alarms_loaded = false,
        alarms_pending = false,
        body_dirty = true,
        rendered_body_page = nil,
        rendered_tabs_page = nil,
        next_alarm = nil,
        default_sound = "/usr/share/clockenstein/sounds/notification.oga",
        event_error = nil,
        alarm_error = nil,
        panel_alarm_id = load_panel_alarm_id(),
        panel_alarm_error = nil,
        panel_display = load_panel_display_options(),
        alarm_page_index = 1,
        display_metrics_key = nil,
        display_screen = nil,
        compact = false,
        page = "calendar",
        selected_date = os.date("*t"),
        month_year = os.date("%Y"),
        month = tonumber(os.date("%m")),
        today_key = os.date("%Y-%m-%d"),
        prompt_serial = 0,
        form_active = false,
        event_request_serial = 0,
        connection = nil,
    }
    setmetatable(self, { __index = M })

    self.month_year = tonumber(self.month_year)
    self.colors = {
        fg = options.fg or "#D8DEE9",
        bg = options.bg or "#2E3440",
        bg_alt = options.bg_alt or "#3B4252",
        accent = options.accent or "#88C0D0",
        border = options.border or "#4C566A",
        muted = options.muted or "#616E88",
        green = options.green or "#A3BE8C",
        red = options.red or "#BF616A",
        font = options.font or "Terminus 10",
        _layout_scale = 1,
        _text_scale = 1,
    }

    self.widget = wibox.layout.fixed.horizontal()
    self.widget.spacing = scale_px(4, self.colors)

    self.clock_area = wibox.container.background(clock)
    self.widget:add(self.clock_area)

    self.alarm_panel_content = wibox.layout.fixed.horizontal()
    self.alarm_panel_content.spacing = scale_px(4, self.colors)

    self.alarm_icon = make_text("◷", self.colors.accent, 12, true)
    self.alarm_icon.align = "center"
    self.alarm_icon.valign = "center"
    self.alarm_panel_content:add(self.alarm_icon)

    self.alarm_time = make_text("", self.colors.accent, 9, true)
    self.alarm_time.valign = "center"
    self.alarm_panel_content:add(self.alarm_time)

    self.alarm_panel = wibox.container.margin(
        self.alarm_panel_content, scale_px(3, self.colors), scale_px(3, self.colors), 0, 0
    )
    self.alarm_panel.visible = false
    self.widget:add(self.alarm_panel)

    self.title_label = make_text("Clockenstein", self.colors.fg, 12, true)
    self.body = wibox.layout.fixed.vertical()
    self.body.spacing = 5

    self.header = wibox.layout.fixed.horizontal()
    self.header.spacing = scale_px(8, self.colors)
    self.header:add(self.title_label)
    self.header_spacer = wibox.widget.textbox(" ")
    self.header_spacer.forced_width = scale_px(1, self.colors)
    self.header:add(self.header_spacer)
    self.header_close_button = make_button(
        "×", function() self.popup.visible = false end, self.colors, false, 30
    )
    self.header:add(self.header_close_button)

    local tabs = wibox.layout.fixed.horizontal()
    tabs.spacing = 4
    tabs:add(make_button("Calendar", function() self:set_page("calendar") end,
        self.colors, true, nil, 12))
    tabs:add(make_button("Alarms", function() self:set_page("alarms") end,
        self.colors, false, nil, 12))
    self.tabs = tabs

    self.form_label = make_text("", self.colors.accent, 10, true)
    self.form_input = wibox.widget.textbox()
    self.form_input:set_text("")
    self.form_input:set_font(self.colors.font)
    self.form_row = wibox.layout.fixed.horizontal()
    self.form_row.spacing = scale_px(8, self.colors)
    self.form_row:add(self.form_label)
    self.form_row:add(self.form_input)
    self.form_hint = make_text("Enter to continue · Esc to cancel", self.colors.muted, 9, false)
    self.form_layout = wibox.layout.fixed.vertical()
    self.form_layout.spacing = scale_px(3, self.colors)
    self.form_layout:add(self.form_row)
    self.form_layout:add(self.form_hint)
    self.form_margin = wibox.container.margin(
        self.form_layout, scale_px(8, self.colors), scale_px(8, self.colors), scale_px(6, self.colors), scale_px(6, self.colors)
    )
    self.form_area = wibox.container.background(
        self.form_margin, self.colors.bg_alt, gears.shape.rounded_rect
    )
    self.form_area.visible = false


    self.content = wibox.layout.fixed.vertical()
    self.content.spacing = scale_px(8, self.colors)
    self.content:add(self.header)
    self.content:add(tabs)
    self.content:add(self.body)
    self.content:add(self.form_area)

    self.framed_content = wibox.container.margin(
        self.content, scale_px(12, self.colors), scale_px(12, self.colors), scale_px(10, self.colors), scale_px(10, self.colors)
    )
    local background = wibox.container.background(
        self.framed_content,
        self.colors.bg,
        gears.shape.rounded_rect
    )

    self.popup = awful.popup({
        widget = background,
        visible = false,
        ontop = true,
        border_width = 1,
        border_color = self.colors.border,
        bg = self.colors.bg,
        fg = self.colors.fg,
        shape = gears.shape.rounded_rect,
        minimum_width = 340,
        maximum_width = 390,
        maximum_height = 640,
        preferred_positions = { "bottom", "top" },
        preferred_anchors = { "back", "front", "middle" },
        offset = { x = 0, y = 4 },
    })

    self.close_timer = gears.timer({
        timeout = 0.25,
        single_shot = true,
        callback = function()
            if not self.form_active then
                self.popup.visible = false
            end
        end,
    })

    self.widget:connect_signal("mouse::enter", function(_, geometry)
        self.anchor_geometry = geometry or self.anchor_geometry
        self:apply_display_metrics()
    end)
    self.widget:connect_signal("mouse::leave", function()
        self.close_timer:start()
    end)
    self.clock_area:connect_signal("mouse::enter", function(_, geometry)
        self.clock_anchor_geometry = geometry or self.anchor_geometry
        self:show_calendar_page(self.clock_anchor_geometry)
    end)
    self.clock_area:connect_signal("button::press", function(_, _, _, button, _, geometry)
        if button == 1 then
            if self.popup.visible then
                self.popup.visible = false
            else
                self:show_calendar_page(
                    geometry or self.clock_anchor_geometry or self.anchor_geometry
                )
            end
        end
    end)
    self.alarm_panel:connect_signal("mouse::enter", function(_, geometry)
        self.alarm_anchor_geometry = geometry or self.anchor_geometry
        self:show_alarm_page(self.alarm_anchor_geometry)
    end)
    self.alarm_panel:connect_signal("button::press", function(_, _, _, button, _, geometry)
        if button == 1 then
            self.alarm_anchor_geometry = geometry or self.alarm_anchor_geometry
            self:toggle_panel_alarm()
        end
    end)
    self.popup:connect_signal("mouse::enter", function()
        self.close_timer:stop()
    end)
    self.popup:connect_signal("mouse::leave", function()
        if not self.form_active then
            self.close_timer:start()
        end
    end)

    local screen_module = rawget(_G, "screen")
    if screen_module and screen_module.connect_signal then
        self.screen_metrics_handler = function(changed_screen)
            if self.display_screen == changed_screen then
                self:apply_display_metrics(changed_screen)
                if self.popup.visible and self.anchor_geometry then
                    self:show_popup_at(self.anchor_geometry)
                end
            end
        end
        screen_module.connect_signal("property::workarea", self.screen_metrics_handler)
        screen_module.connect_signal("property::geometry", self.screen_metrics_handler)
        screen_module.connect_signal("property::dpi", self.screen_metrics_handler)
        screen_module.connect_signal("property::outputs", self.screen_metrics_handler)
    end

    local connected, connection_or_error = pcall(function()
        return Gio.bus_get_sync(Gio.BusType.SESSION, nil)
    end)
    if connected then
        self.connection = connection_or_error
        self:subscribe_dbus()
    else
        self.event_error = tostring(connection_or_error)
    end

    self:refresh_alarms()
    self.alarm_timer = gears.timer({
        timeout = 60,
        autostart = true,
        callback = function()
            self:refresh_alarms()
        end,
    })
    self:schedule_midnight_refresh()

    self:apply_display_metrics(options.screen)
    self:refresh_events()

    return self
end

function M:handle_day_change()
    local today = os.date("*t")
    local today_key = os.date("%Y-%m-%d")
    local previous_today_key = self.today_key

    if not previous_today_key or previous_today_key == today_key then
        self.today_key = today_key
        return
    end

    self.today_key = today_key

    -- Follow the new day only while the calendar was still showing the
    -- previous current day. Preserve dates selected by the user.
    local selected_follows_today =
        date_key(local_midnight(self.selected_date)) == previous_today_key
    local previous_month = self.month
    local previous_year = self.month_year

    if selected_follows_today then
        self.selected_date = today
        self.month = today.month
        self.month_year = today.year
    end

    local month_changed = self.month ~= previous_month
        or self.month_year ~= previous_year

    -- The calendar also highlights today, even when the user has selected
    -- another date. Invalidate only the calendar body; leave the alarm page
    -- and its cached rendering alone.
    if self.page == "calendar" or self.rendered_body_page == "calendar" then
        self.body_dirty = true
        if self.page == "calendar" and self.popup.visible then
            self:render_body()
        end
    end

    -- The event query covers the displayed month's calendar grid. Fetch a
    -- new range only when automatic day-following crossed a month boundary.
    if month_changed then
        self:refresh_events()
    end
end

function M:schedule_midnight_refresh()
    local now = os.time()
    local current = os.date("*t", now)
    local next_midnight = os.time({
        year = current.year,
        month = current.month,
        day = current.day + 1,
        hour = 0,
        min = 0,
        sec = 1,
    })

    self.midnight_timer = gears.timer({
        timeout = math.max(1, next_midnight - now),
        single_shot = true,
        autostart = true,
        callback = function()
            -- Re-arm first so the next boundary is still scheduled even if
            -- rendering or an event refresh encounters an error.
            self:schedule_midnight_refresh()
            self:handle_day_change()
        end,
    })
end

function M:subscribe_dbus()
    if not self.connection then
        return
    end

    pcall(function()
        self.calendar_signal = self.connection:signal_subscribe(
            BUS_NAME,
            BUS_INTERFACE,
            "Changed",
            BUS_PATH,
            nil,
            Gio.DBusSignalFlags.NONE,
            function()
                self:refresh_events()
            end
        )
    end)

    pcall(function()
        self.alarm_signal = self.connection:signal_subscribe(
            BUS_NAME,
            BUS_INTERFACE,
            "AlarmsChanged",
            BUS_PATH,
            nil,
            Gio.DBusSignalFlags.NONE,
            function()
                self:refresh_alarms()
            end
        )
    end)
end
local function valid_dpi(value)
    value = tonumber(value)
    return value and value >= 50 and value <= 300 and value or nil
end

function M:apply_display_metrics(target_screen)
    if not target_screen then
        local pointer = rawget(_G, "mouse")
        target_screen = pointer and pointer.screen or nil
    end
    target_screen = target_screen or awful.screen.focused()
    if not target_screen then
        return false
    end

    local workarea = target_screen.workarea or target_screen.geometry
    if type(workarea) ~= "table"
        or type(workarea.width) ~= "number"
        or type(workarea.height) ~= "number" then
        return false
    end

    local screen_dpi = valid_dpi(target_screen.dpi) or 96
    local preferred_dpi = valid_dpi(target_screen.preferred_dpi)
    local effective_dpi = preferred_dpi or screen_dpi

    local layout_scale = clamp(effective_dpi / 96, 0.75, 1.75)
    local compact = workarea.width < 1180 or workarea.height < 720
    if compact then
        layout_scale = layout_scale * 0.88
    end
    layout_scale = clamp(layout_scale, 0.72, 1.65)
    local text_scale = clamp((effective_dpi / screen_dpi) * 1.12, 1.10, 1.80)

    local metrics_key = table.concat({
        tostring(target_screen.index or target_screen),
        tostring(math.floor(effective_dpi + 0.5)),
        tostring(math.floor(screen_dpi + 0.5)),
        tostring(workarea.width),
        tostring(workarea.height),
    }, ":")

    self.display_screen = target_screen
    target_screen.clockenstein = self

    if self.display_metrics_key == metrics_key then
        return false
    end
    self.display_metrics_key = metrics_key

    self.popup.screen = target_screen
    self.colors._layout_scale = layout_scale
    self.colors._text_scale = text_scale
    self.compact = compact

    local maximum_width = math.max(
        1, math.min(scale_px(390, self.colors), math.floor(workarea.width * 0.94))
    )
    local maximum_height = math.max(
        1, math.min(scale_px(640, self.colors), math.floor(workarea.height * 0.92))
    )
    self.popup_size_limits = {
        minimum_width = math.min(scale_px(340, self.colors), maximum_width),
        maximum_width = maximum_width,
        maximum_height = maximum_height,
    }
    self.popup.maximum_width = maximum_width
    self.popup.minimum_width = self.popup_size_limits.minimum_width
    self.popup.maximum_height = maximum_height
    self.popup.minimum_height = 1
    self.popup.offset = { x = 0, y = scale_px(4, self.colors) }

    self.widget.spacing = scale_px(4, self.colors)
    self.alarm_panel_content.spacing = scale_px(4, self.colors)
    self.alarm_panel.left = scale_px(3, self.colors)
    self.alarm_panel.right = scale_px(3, self.colors)
    self.body.spacing = scale_px(5, self.colors)
    self.header.spacing = scale_px(8, self.colors)
    self.header_spacer.forced_width = scale_px(1, self.colors)
    self.form_row.spacing = scale_px(8, self.colors)
    self.form_layout.spacing = scale_px(3, self.colors)
    self.form_margin.left = scale_px(8, self.colors)
    self.form_margin.right = scale_px(8, self.colors)
    self.form_margin.top = scale_px(6, self.colors)
    self.form_margin.bottom = scale_px(6, self.colors)
    self.content.spacing = scale_px(8, self.colors)
    self.framed_content.left = scale_px(12, self.colors)
    self.framed_content.right = scale_px(12, self.colors)
    self.framed_content.top = scale_px(10, self.colors)
    self.framed_content.bottom = scale_px(10, self.colors)

    local family, size = tostring(self.colors.font):match("^(.-)%s+([%d%.]+)$")
    if family and size then
        self.form_input:set_font(family .. " " .. tostring(tonumber(size) * (self.colors._text_scale or 1)))
    else
        self.form_input:set_font(self.colors.font)
    end

    self.header:reset()
    self.header:add(self.title_label)
    self.header:add(self.header_spacer)
    self.header_close_button = make_button(
        "×", function() self.popup.visible = false end, self.colors, false, 30
    )
    self.header:add(self.header_close_button)
    self:render_tabs(true)
    self.body_dirty = true
    self:render_body()
    return true
end

function M:prepare_popup_size()
    -- awful.popup applies widget layout measurements through delayed calls.
    -- A measurement queued while the previous page was being laid out can
    -- otherwise overwrite the new page's size after it becomes visible.
    -- Restore the screen limits, fit the completed widget tree, then clamp
    -- subsequent layout callbacks to that final size.
    local limits = self.popup_size_limits
    if type(self.popup._apply_size_now) ~= "function" or not limits then
        return
    end

    self.popup.maximum_width = limits.maximum_width
    self.popup.minimum_width = limits.minimum_width
    self.popup.maximum_height = limits.maximum_height
    self.popup.minimum_height = 1

    self.popup:_apply_size_now(false)

    local width = tonumber(self.popup.width)
    local height = tonumber(self.popup.height)
    if not width or not height or width < 1 or height < 1 then
        return
    end

    -- Keep both dimensions fixed until the next complete content/layout pass.
    self.popup.minimum_width = width
    self.popup.maximum_width = width
    self.popup.minimum_height = height
    self.popup.maximum_height = height
end

function M:show_popup_at(anchor_geometry)
    if type(anchor_geometry) == "table"
        and type(anchor_geometry.x) == "number"
        and type(anchor_geometry.y) == "number"
        and type(anchor_geometry.width) == "number"
        and type(anchor_geometry.height) == "number" then
        self.anchor_geometry = anchor_geometry

        -- awful.popup:move_next_to() maps the popup before it measures and
        -- positions it. Do the same preparation while it is still hidden:
        -- _apply_size_now() uses widget_geo to calculate the final placement.
        -- Only expose the popup after both size and position are settled.
        local private = self.popup._private
        if private and type(self.popup._apply_size_now) == "function" then
            private.widget_geo = anchor_geometry
            local ok, err = pcall(function()
                self.popup:_apply_size_now(true)
            end)
            private.widget_geo = nil
            if not ok then
                error(err)
            end
        else
            -- Compatibility fallback for AwesomeWM builds without the
            -- synchronous popup sizing method.
            self.popup:move_next_to(anchor_geometry)
            return
        end
    end

    self.popup.visible = true
end

function M:show(anchor_geometry)
    self.close_timer:stop()
    self:apply_display_metrics()

    -- mouse::enter and button::press provide the geometry entry for this widget
    -- from wibox:find_widgets(). Use it as the popup anchor instead of the mouse.
    anchor_geometry = anchor_geometry or self.anchor_geometry
    if type(anchor_geometry) ~= "table"
        or type(anchor_geometry.x) ~= "number"
        or type(anchor_geometry.y) ~= "number"
        or type(anchor_geometry.width) ~= "number"
        or type(anchor_geometry.height) ~= "number" then
        return
    end

    self.anchor_geometry = anchor_geometry
    self:ensure_body()
    self:show_popup_at(anchor_geometry)

    if self.page == "calendar" then
        if not self.events_loaded and not self.events_pending then
            self:refresh_events()
        end
    elseif not self.alarms_loaded and not self.alarms_pending then
        self:refresh_alarms()
    end
end

function M:render_tabs(force)
    if not self.tabs then
        return
    end
    if not force and self.rendered_tabs_page == self.page then
        return
    end

    self.tabs:reset()
    self.tabs:add(make_button("Calendar", function() self:set_page("calendar") end,
        self.colors, self.page == "calendar", nil, 12))
    self.tabs:add(make_button("Alarms", function() self:set_page("alarms") end,
        self.colors, self.page == "alarms", nil, 12))
    self.rendered_tabs_page = self.page
end

function M:set_page(page)
    local popup_was_visible = self.popup.visible
    self.page = page
    self:render_tabs()
    self:render_body()

    -- Keep the popup mapped during a page switch. render_body() measures and
    -- fixes the new page's dimensions synchronously; then update its anchor
    -- placement without passing through move_next_to()'s early map operation.
    if popup_was_visible then
        self:show_popup_at(self.anchor_geometry)
    end


    if page == "calendar" then
        self:refresh_events()
    else
        self:refresh_alarms()
    end
end

function M:run_helper(arguments, callback)
    local command = { ALARM_HELPER }
    for _, argument in ipairs(arguments) do
        table.insert(command, tostring(argument))
    end

    awful.spawn.easy_async(command, function(stdout, stderr, _reason, exit_code)
        if exit_code ~= 0 then
            local message = tostring(stderr or ""):gsub("%s+$", "")
            if message == "" then
                message = "The Clockenstein alarm helper returned an error."
            end
            if callback then
                callback(false, message)
            else
                naughty.notify({ title = "Clockenstein", text = message })
            end
            return
        end

        local ok, result = pcall(json.decode, stdout or "")
        if not ok then
            if callback then
                callback(false, "Could not decode alarm data: " .. tostring(result))
            else
                naughty.notify({ title = "Clockenstein", text = "Could not decode alarm data." })
            end
            return
        end
        if callback then
            callback(true, result or {})
        end
    end)
end

function M:set_panel_alarm(alarm_id)
    local selected_id = alarm_id ~= nil and tostring(alarm_id) or nil
    if selected_id == self.panel_alarm_id then
        selected_id = nil
    end

    local saved, save_error = store_panel_alarm_id(selected_id)
    if not saved then
        naughty.notify({
            title = "Clockenstein",
            text = "Could not save the panel alarm selection: " .. tostring(save_error),
        })
        return
    end

    self.panel_alarm_id = selected_id
    self.panel_alarm_error = nil
    self:update_panel_indicator()

    if self.page == "alarms" and self.popup.visible then
        self:render_body()
    end
end

function M:set_panel_display_option(option, value)
    if option ~= "show_icon" and option ~= "show_time" then
        return
    end

    local previous = self.panel_display[option]
    self.panel_display[option] = value == true

    local saved, save_error = store_panel_display_options(self.panel_display)
    if not saved then
        self.panel_display[option] = previous
        naughty.notify({
            title = "Clockenstein",
            text = "Could not save panel display settings: " .. tostring(save_error),
        })
        return
    end

    self:update_panel_indicator()
    if self.page == "alarms" and self.popup.visible then
        self:render_body()
    end
end

function M:get_panel_alarm()
    if not self.panel_alarm_id then
        return nil
    end

    for _, alarm in ipairs(self.alarms or {}) do
        if tostring(alarm.id) == tostring(self.panel_alarm_id) then
            return alarm
        end
    end

    return nil
end

function M:update_panel_indicator()
    local alarm = self:get_panel_alarm()
    local show_icon = self.panel_display.show_icon
    local show_time = self.panel_display.show_time

    self.alarm_panel.visible = alarm ~= nil and (show_icon or show_time)
    self.alarm_icon.visible = alarm ~= nil and show_icon
    self.alarm_time.visible = alarm ~= nil and show_time

    if not alarm then
        self.alarm_icon:set_text("◷")
        self.alarm_time:set_text("")
        return
    end

    local color = alarm.enabled and self.colors.accent or self.colors.muted
    local icon_size = math.floor(12 * (self.colors._text_scale or 1) * 1024 + 0.5)
    local time_size = math.floor(9 * (self.colors._text_scale or 1) * 1024 + 0.5)
    self.alarm_icon:set_markup(
        '<span foreground="' .. color .. '" size="' .. icon_size .. '">◷</span>'
    )
    self.alarm_time:set_markup(
        '<span foreground="' .. color .. '" size="' .. time_size .. '">'
            .. escape_markup(alarm.time or "") .. '</span>'
    )
end

function M:show_calendar_page(anchor_geometry, target_screen, center_on_screen)
    self.close_timer:stop()
    self.page = "calendar"
    self:apply_display_metrics(target_screen)
    self:render_tabs()
    self:ensure_body()

    if not center_on_screen then
        anchor_geometry = anchor_geometry or self.clock_anchor_geometry or self.anchor_geometry
    end

    local has_anchor = type(anchor_geometry) == "table"
        and type(anchor_geometry.x) == "number"
        and type(anchor_geometry.y) == "number"
        and type(anchor_geometry.width) == "number"
        and type(anchor_geometry.height) == "number"

    if has_anchor then
        self.clock_anchor_geometry = anchor_geometry
        self.anchor_geometry = anchor_geometry
        self:show_popup_at(anchor_geometry)
    else
        local popup_screen = target_screen or self.display_screen or awful.screen.focused()
        if popup_screen then
            self.popup.screen = popup_screen
            awful.placement.centered(self.popup, {
                parent = popup_screen,
                honor_workarea = true,
            })
        end
        self.popup.visible = true
    end

    if not self.events_loaded and not self.events_pending then
        self:refresh_events()
    end
end

function M:show_alarm_page(anchor_geometry)
    self.close_timer:stop()
    self.page = "alarms"
    self:apply_display_metrics()
    self:render_tabs()
    self:ensure_body()

    anchor_geometry = anchor_geometry or self.alarm_anchor_geometry or self.anchor_geometry
    if type(anchor_geometry) == "table"
        and type(anchor_geometry.x) == "number"
        and type(anchor_geometry.y) == "number"
        and type(anchor_geometry.width) == "number"
        and type(anchor_geometry.height) == "number" then
        self.anchor_geometry = anchor_geometry
    end

    self:show_popup_at(anchor_geometry)
    if not self.alarms_loaded and not self.alarms_pending then
        self:refresh_alarms()
    end
end

function M:toggle_panel_alarm()
    self:show_alarm_page(self.alarm_anchor_geometry or self.anchor_geometry)

    local alarm = self:get_panel_alarm()
    if not alarm then
        return
    end

    self:run_helper(
        { "enable", alarm.id, alarm.enabled and "0" or "1" },
        function(success, result)
            if not success then
                naughty.notify({ title = "Clockenstein", text = tostring(result) })
                return
            end
            self:refresh_alarms()
        end
    )
end

function M:refresh_alarms()
    if self.alarms_pending then
        return
    end
    self.alarms_pending = true

    self:run_helper({ "list" }, function(success, result)
        self.alarms_pending = false

        if not success then
            local next_error = tostring(result)
            local changed = self.alarm_error ~= next_error
            self.alarm_error = next_error
            self.alarms_loaded = false
            if changed and (self.page == "alarms" or self.rendered_body_page == "alarms") then
                self.body_dirty = true
                if self.page == "alarms" and self.popup.visible then
                    self:render_body()
                end
            end
            return
        end

        local next_alarms = result.alarms or {}
        local next_alarm = result.next_alarm
        local next_default_sound = result.default_sound or self.default_sound
        local changed = not values_equal(self.alarms, next_alarms)
            or not values_equal(self.next_alarm, next_alarm)
            or self.default_sound ~= next_default_sound
            or self.alarm_error ~= nil

        self.alarm_error = nil
        self.alarms = next_alarms
        self.next_alarm = next_alarm
        self.default_sound = next_default_sound
        self.alarms_loaded = true

        if self.panel_alarm_id then
            local selected_alarm_exists = false
            for _, alarm in ipairs(self.alarms) do
                if tostring(alarm.id) == tostring(self.panel_alarm_id) then
                    selected_alarm_exists = true
                    break
                end
            end

            if not selected_alarm_exists then
                self.panel_alarm_id = nil
                changed = true
                local saved, save_error = store_panel_alarm_id(nil)
                if not saved then
                    self.panel_alarm_error = tostring(save_error)
                else
                    self.panel_alarm_error = nil
                end
            end
        end

        if changed then
            self:update_panel_indicator()
            if self.page == "alarms" or self.rendered_body_page == "alarms" then
                self.body_dirty = true
                if self.page == "alarms" and self.popup.visible then
                    self:render_body()
                end
            end
        end
    end)
end

function M:refresh_events()
    if not self.connection then
        local next_error = self.event_error or "D-Bus session connection is unavailable."
        local changed = self.event_error ~= next_error
        self.event_error = next_error
        self.events_loaded = true
        if changed and (self.page == "calendar" or self.rendered_body_page == "calendar") then
            self.body_dirty = true
            if self.popup.visible and self.page == "calendar" then
                self:render_body()
            end
        end
        return
    end

    local start_timestamp, end_timestamp = month_grid_range(self.month_year, self.month)
    self.event_request_serial = self.event_request_serial + 1
    local request_serial = self.event_request_serial
    self.events_pending = true

    local ok, error_message = pcall(function()
        self.connection:call(
            BUS_NAME,
            BUS_PATH,
            BUS_INTERFACE,
            "GetEvents",
            GLib.Variant("(xx)", { start_timestamp, end_timestamp - 1 }),
            EVENT_REPLY,
            Gio.DBusCallFlags.NONE,
            5000,
            nil,
            function(connection, result)
                if request_serial ~= self.event_request_serial then
                    return
                end

                self.events_pending = false
                local call_ok, reply_or_error = pcall(function()
                    return connection:call_finish(result)
                end)
                local next_events = {}
                local next_error
                if not call_ok or not reply_or_error then
                    next_error = tostring(reply_or_error)
                else
                    local array = reply_or_error:get_child_value(0)
                    for index = 0, array:n_children() - 1 do
                        local event_variant = array:get_child_value(index)
                        table.insert(next_events, {
                            uid = get_event_variant_value(event_variant, 0),
                            color = get_event_variant_value(event_variant, 1),
                            summary = get_event_variant_value(event_variant, 2),
                            all_day = get_event_variant_value(event_variant, 3),
                            start = tonumber(get_event_variant_value(event_variant, 4)),
                            finish = tonumber(get_event_variant_value(event_variant, 5)),
                            modified = tonumber(get_event_variant_value(event_variant, 6)),
                        })
                    end
                end

                local changed = not values_equal(self.events, next_events)
                    or self.event_error ~= next_error
                self.events = next_events
                self.event_error = next_error
                self.events_loaded = next_error == nil

                if changed and (self.page == "calendar" or self.rendered_body_page == "calendar") then
                    self.body_dirty = true
                    if self.popup.visible and self.page == "calendar" then
                        self:render_body()
                    end
                end
            end
        )
    end)

    if not ok then
        self.events_pending = false
        local next_error = tostring(error_message)
        local changed = not values_equal(self.events, {}) or self.event_error ~= next_error
        self.events = {}
        self.event_error = next_error
        self.events_loaded = false
        if changed and (self.page == "calendar" or self.rendered_body_page == "calendar") then
            self.body_dirty = true
            if self.popup.visible and self.page == "calendar" then
                self:render_body()
            end
        end
    end
end

function M:ensure_body()
    if self.body_dirty or self.rendered_body_page ~= self.page then
        self:render_body()
    end
end

function M:render_body()
    self.body:reset()
    if self.page == "alarms" then
        self:render_alarms()
    else
        self:render_calendar()
    end
    self:apply_text_scaling()
    self.body_dirty = false
    self.rendered_body_page = self.page
    self:prepare_popup_size()
end

function M:apply_text_scaling()
    local scale = self.colors._text_scale or 1
    apply_text_tree(self.widget, scale)
    apply_text_tree(self.content, scale)
    self:update_panel_indicator()
end

function M:render_calendar()
    local colors = self.colors
    local month_timestamp = os.time({
        year = self.month_year,
        month = self.month,
        day = 1,
        hour = 12,
    })
    local month_label = os.date("%B %Y", month_timestamp)

    local nav = wibox.layout.fixed.horizontal()
    nav.spacing = scale_px(8, self.colors)
    nav:add(make_button("‹", function()
        self:change_month(-1)
    end, colors, false, 30))
    local month_text = make_text(month_label, colors.fg, 11, true)
    month_text.align = "center"
    nav:add(wibox.container.place(month_text, "center", "center"))
    nav:add(make_button("›", function()
        self:change_month(1)
    end, colors, false, 30))
    self.body:add(nav)

    local weekday_row = wibox.layout.fixed.horizontal()
    weekday_row.spacing = 0
    local start_timestamp = month_grid_range(self.month_year, self.month)
    local grid_start_parts = os.date("*t", start_timestamp + 12 * 3600)
    for index = 0, 6 do
        local timestamp = os.time({
            year = grid_start_parts.year,
            month = grid_start_parts.month,
            day = grid_start_parts.day + index,
            hour = 12,
        })
        local weekday = os.date("%a", timestamp)
        local weekday_text = make_text(weekday, colors.muted, 8, true)
        weekday_text.align = "center"
        local cell = wibox.container.margin(
            weekday_text, scale_px(1, self.colors), scale_px(1, self.colors), scale_px(3, self.colors), scale_px(3, self.colors)
        )
        cell.forced_width = scale_px(44, self.colors)
        weekday_row:add(cell)
    end
    self.body:add(weekday_row)

    local event_colors = {}
    for _, event in ipairs(self.events) do
        local first_key, last_key = event_date_range(event)
        local color = safe_color(event.color, colors.accent)
        local current = date_from_key(first_key)
        local finish = date_from_key(last_key)
        if current and finish then
            local current_ts = os.time({
                year = current.year, month = current.month, day = current.day, hour = 12,
            })
            local finish_ts = os.time({
                year = finish.year, month = finish.month, day = finish.day, hour = 12,
            })
            local guard = 0
            while current_ts <= finish_ts and guard < 370 do
                local key = date_key(current_ts)
                event_colors[key] = event_colors[key] or {}
                local seen = false
                for _, existing in ipairs(event_colors[key]) do
                    if existing == color then
                        seen = true
                        break
                    end
                end
                if not seen and #event_colors[key] < 4 then
                    table.insert(event_colors[key], color)
                end
                current_ts = os.time({
                    year = os.date("*t", current_ts).year,
                    month = os.date("*t", current_ts).month,
                    day = os.date("*t", current_ts).day + 1,
                    hour = 12,
                })
                guard = guard + 1
            end
        end
    end

    local grid_start = os.date("*t", start_timestamp + 12 * 3600)
    local selected_key = date_key(local_midnight(self.selected_date))
    local today_key = os.date("%Y-%m-%d")

    for week = 0, 5 do
        local row = wibox.layout.fixed.horizontal()
        row.spacing = 0

        for day = 0, 6 do
            local offset = week * 7 + day
            local timestamp = os.time({
                year = grid_start.year,
                month = grid_start.month,
                day = grid_start.day + offset,
                hour = 12,
            })
            local key = date_key(timestamp)
            local date_parts = os.date("*t", timestamp)
            local cell_timestamp = timestamp
            local cell_month = date_parts.month
            local cell_year = date_parts.year
            local is_current_month = date_parts.month == self.month
            local is_selected = key == selected_key
            local is_today = key == today_key

            local day_number = make_text(
                tostring(date_parts.day),
                is_selected and colors.bg or (is_current_month and colors.fg or colors.muted),
                9,
                is_selected or is_today
            )
            day_number.align = "center"

            local dots_markup = ""
            for _, color in ipairs(event_colors[key] or {}) do
                dots_markup = dots_markup
                    .. '<span foreground="' .. color .. '">●</span>'
            end
            local dots = wibox.widget.textbox()
            dots:set_markup(dots_markup)
            dots.align = "center"
            dots.forced_height = scale_px(6, self.colors)

            local cell_content = wibox.layout.fixed.vertical()
            cell_content.spacing = 0
            cell_content:add(day_number)
            cell_content:add(dots)

            local background = wibox.container.background(
                wibox.container.place(cell_content, "center", "center"),
                is_selected and colors.accent or (is_today and colors.bg_alt or colors.bg),
                gears.shape.rounded_rect
            )
            local cell = wibox.container.margin(
                background, scale_px(2, self.colors), scale_px(2, self.colors), scale_px(2, self.colors), scale_px(2, self.colors)
            )
            cell.forced_width = scale_px(44, self.colors)
            cell.forced_height = scale_px(36, self.colors)
            cell:buttons(gears.table.join(awful.button({}, 1, function()
                self.selected_date = os.date("*t", cell_timestamp)
                if cell_month ~= self.month or cell_year ~= self.month_year then
                    self.month = cell_month
                    self.month_year = cell_year
                    self:refresh_events()
                end
                self:render_body()
            end)))
            row:add(cell)
        end

        self.body:add(row)
    end

    local selected_date_label = os.date(
        "%A, %d %B %Y",
        local_midnight(self.selected_date) + 12 * 3600
    )
    self.body:add(make_text(selected_date_label, colors.accent, 10, true))

    if self.event_error then
        self.body:add(make_text("Calendar service unavailable: " .. self.event_error, colors.red, 9, false))
    else
        local matching = {}
        for _, event in ipairs(self.events) do
            local first_key, last_key = event_date_range(event)
            if selected_key >= first_key and selected_key <= last_key then
                table.insert(matching, event)
            end
        end
        table.sort(matching, function(a, b)
            return (a.start or 0) < (b.start or 0)
        end)

        if #matching == 0 then
            self.body:add(make_text("No events for this day", colors.muted, 9, false))
        else
            local event_limit = self.compact and 3 or 6
            for index, event in ipairs(matching) do
                if index > event_limit then
                    self.body:add(make_text("And " .. tostring(#matching - event_limit) .. " more event(s)…", colors.muted, 9, false))
                    break
                end

                local row = wibox.layout.fixed.horizontal()
                row.spacing = scale_px(6, self.colors)
                local color = safe_color(event.color, colors.accent)
                row:add(make_text("●", color, 10, true))

                local text_column = wibox.layout.fixed.vertical()
                text_column.spacing = 1
                text_column:add(make_text(event.summary ~= "" and event.summary or "(Untitled)", colors.fg, 9, true))
                local time_text
                if event.all_day then
                    time_text = "All day"
                else
                    time_text = os.date("%H:%M", event.start)
                        .. "–" .. os.date("%H:%M", event.finish)
                end
                text_column:add(make_text(time_text, colors.muted, 8, false))
                row:add(text_column)
                self.body:add(wibox.container.margin(
                    row, scale_px(2, self.colors), scale_px(2, self.colors), scale_px(2, self.colors), scale_px(1, self.colors)
                ))
            end
        end
    end

    self.body:add(make_button("Open Clockenstein Calendar", function()
        awful.spawn({ "clockenstein-calendar", "--date=" .. selected_key })
    end, colors, false))
end

function M:change_month(offset)
    local target_month = self.month + offset
    local target_year = self.month_year
    if target_month < 1 then
        target_month = 12
        target_year = target_year - 1
    elseif target_month > 12 then
        target_month = 1
        target_year = target_year + 1
    end

    local last_day = os.date("*t", os.time({
        year = target_year, month = target_month + 1, day = 0, hour = 12,
    })).day
    local selected_day = math.min(self.selected_date.day, last_day)

    self.month = target_month
    self.month_year = target_year
    self.selected_date = os.date("*t", os.time({
        year = target_year,
        month = target_month,
        day = selected_day,
        hour = 12,
    }))
    self:render_body()
    self:refresh_events()
end

function M:render_alarms()
    local colors = self.colors

    local top = wibox.layout.fixed.horizontal()
    top.spacing = scale_px(8, self.colors)
    top:add(make_text("Configured alarms", colors.fg, 11, true))
    top:add(make_button("+ Add", function()
        self:start_alarm_form(nil)
    end, colors, true))
    self.body:add(top)

    if self.alarm_error then
        self.body:add(make_text("Could not load alarms: " .. self.alarm_error, colors.red, 9, false))
    elseif #self.alarms == 0 then
        self.body:add(make_text("No alarms are configured", colors.muted, 9, false))
    end

    if self.next_alarm then
        local next_text = string.format(
            "Next: %s · %s · in %s",
            tostring(self.next_alarm.time or ""),
            tostring(self.next_alarm.label or "Alarm"),
            format_duration(self.next_alarm.seconds_until)
        )
        self.body:add(make_text(next_text, colors.accent, 9, true))
    else
        self.body:add(make_text("No upcoming enabled alarm", colors.muted, 9, false))
    end

    local alarms = {}
    for _, alarm in ipairs(self.alarms) do
        table.insert(alarms, alarm)
    end
    table.sort(alarms, function(a, b)
        return tostring(a.time or "") < tostring(b.time or "")
    end)

    local selected_panel_alarm
    for _, alarm in ipairs(alarms) do
        if self.panel_alarm_id and tostring(alarm.id) == tostring(self.panel_alarm_id) then
            selected_panel_alarm = alarm
            break
        end
    end

    if selected_panel_alarm then
        local selected_label = tostring(selected_panel_alarm.label or "")
        if selected_label == "" then
            selected_label = "Alarm"
        end
        local selected_state = selected_panel_alarm.enabled and "Enabled" or "Disabled"
        self.body:add(make_text(
            "Panel alarm: " .. selected_label .. " · " .. selected_state,
            selected_panel_alarm.enabled and colors.accent or colors.muted,
            9, true
        ))
    elseif #alarms == 0 then
        self.body:add(make_text(
            "Create an alarm, then select it for the clock-panel quick toggle.",
            colors.muted, 8, false
        ))
    else
        self.body:add(make_text(
            "Select one alarm for the clock-panel quick toggle.",
            colors.muted, 8, false
        ))
    end

    self.body:add(make_text(
        "Clock panel display · applies when a panel alarm is selected",
        colors.fg, 9, true
    ))
    if not self.compact then
        self.body:add(make_text(
            "Choose whether the panel shows the alarm icon and its time.",
            colors.muted, 8, false
        ))
    end

    local panel_display_controls = wibox.layout.fixed.horizontal()
    panel_display_controls.spacing = 4
    panel_display_controls:add(make_button(
        self.panel_display.show_icon and "Icon: Shown" or "Icon: Hidden",
        function()
            self:set_panel_display_option("show_icon", not self.panel_display.show_icon)
        end,
        colors,
        self.panel_display.show_icon
    ))
    panel_display_controls:add(make_button(
        self.panel_display.show_time and "Time: Shown" or "Time: Hidden",
        function()
            self:set_panel_display_option("show_time", not self.panel_display.show_time)
        end,
        colors,
        self.panel_display.show_time
    ))
    self.body:add(panel_display_controls)

    if self.panel_alarm_error then
        self.body:add(make_text(
            "Could not update the panel alarm setting: " .. self.panel_alarm_error,
            colors.red, 8, false
        ))
    end

    local page_size = self.compact and 3 or 6
    local page_count = math.max(1, math.ceil(#alarms / page_size))
    self.alarm_page_index = clamp(self.alarm_page_index or 1, 1, page_count)

    if page_count > 1 then
        local pager = wibox.layout.fixed.horizontal()
        pager.spacing = scale_px(4, self.colors)
        pager:add(make_button("‹", function()
            self.alarm_page_index = math.max(1, self.alarm_page_index - 1)
            self:render_body()
        end, colors, false, 30))
        local page_label = make_text(
            "Page " .. self.alarm_page_index .. " of " .. page_count,
            colors.muted, 8, false
        )
        page_label.valign = "center"
        pager:add(wibox.container.place(page_label, "center", "center"))
        pager:add(make_button("›", function()
            self.alarm_page_index = math.min(page_count, self.alarm_page_index + 1)
            self:render_body()
        end, colors, false, 30))
        self.body:add(pager)
    end

    local first_alarm = (self.alarm_page_index - 1) * page_size + 1
    local last_alarm = math.min(#alarms, first_alarm + page_size - 1)
    for index = first_alarm, last_alarm do
        local alarm = alarms[index]
        local entry = wibox.layout.fixed.vertical()
        entry.spacing = scale_px(3, self.colors)

        local details = wibox.layout.fixed.horizontal()
        details.spacing = scale_px(8, self.colors)
        details:add(make_text(alarm.time or "--:--", colors.accent, 13, true))

        local label_column = wibox.layout.fixed.vertical()
        label_column.spacing = 1
        label_column:add(make_text(alarm.label ~= "" and alarm.label or "Alarm", colors.fg, 9, true))
        label_column:add(make_text(format_alarm_schedule(alarm), colors.muted, 8, false))
        details:add(label_column)
        entry:add(details)

        local actions = wibox.layout.fixed.horizontal()
        actions.spacing = scale_px(3, self.colors)
        actions:add(make_button(alarm.enabled and "Disable" or "Enable", function()
            self:run_helper({ "enable", alarm.id, alarm.enabled and "0" or "1" }, function(success, result)
                if not success then
                    naughty.notify({ title = "Clockenstein", text = tostring(result) })
                    return
                end
                self:refresh_alarms()
            end)
        end, colors, alarm.enabled))
        actions:add(make_button("Edit", function()
            self:start_alarm_form(alarm)
        end, colors, false))
        actions:add(make_button("Delete", function()
            self:confirm_delete_alarm(alarm)
        end, colors, false))

        local is_panel_alarm = self.panel_alarm_id ~= nil
            and tostring(self.panel_alarm_id) == tostring(alarm.id)
        actions:add(make_button(
            is_panel_alarm and "Panel alarm ✓" or "Set as panel",
            function()
                self:set_panel_alarm(alarm.id)
            end,
            colors,
            is_panel_alarm
        ))
        entry:add(actions)

        local row_background = wibox.container.background(
            wibox.container.margin(entry, 8, 8, 6, 6),
            colors.bg_alt,
            gears.shape.rounded_rect
        )
        self.body:add(row_background)
    end

    if not self.compact then
        self.body:add(make_text(
            "One-time: set a date · Repeat: leave date empty and choose weekdays · Empty weekdays = every day",
            colors.muted, 8, false
        ))
    end
end

function M:run_form_prompt(label, initial, hint, callback)
    self.form_active = true
    self.close_timer:stop()
    self.form_area.visible = true
    self.form_label:set_text(label)
    self.form_hint:set_text(hint or "Enter to continue · Esc to cancel")
    self.form_input:set_text(initial or "")

    self.prompt_serial = self.prompt_serial + 1
    local serial = self.prompt_serial

    awful.prompt.run({
        prompt = "",
        textbox = self.form_input,
        text = initial or "",
        selectall = true,
        exe_callback = function(value)
            self.prompt_serial = self.prompt_serial + 1
            callback(tostring(value or ""))
        end,
        done_callback = function()
            if self.prompt_serial == serial then
                self:close_form()
            end
        end,
    })
end

function M:close_form()
    self.prompt_serial = self.prompt_serial + 1
    self.form_active = false
    self.form_area.visible = false
    self:render_body()
end

function M:start_alarm_form(alarm)
    -- New alarms default to a safe one-time occurrence just ahead of now,
    -- matching the default behavior of Clockenstein Clocks.
    local default_timestamp = os.time() + 60
    local values = {
        label = alarm and (alarm.label or "") or "",
        time = alarm and (alarm.time or "07:00") or os.date("%H:%M", default_timestamp),
        date = alarm and (alarm.date or "") or os.date("%Y-%m-%d", default_timestamp),
        repeat_days = alarm and format_repeat_days(alarm) or "",
        sound_enabled = alarm and (alarm.sound_enabled and "yes" or "no") or "yes",
        sound = alarm and (alarm.sound or self.default_sound) or self.default_sound,
        sound_interval = alarm and tostring(alarm.sound_interval or 3) or "3",
    }

    local fields = {
        { key = "label", title = "Alarm name", hint = "Enter a label for this alarm." },
        { key = "time", title = "Time (HH:MM)", hint = "Use 24-hour time, for example 07:30." },
        { key = "date", title = "Date (YYYY-MM-DD)", hint = "One-time: keep a date · Repeat: clear this field first." },
        { key = "repeat_days", title = "Repeat days", hint = "Use mon,tue,wed,thu,fri,sat,sun; empty date + empty days repeats daily." },
        { key = "sound_enabled", title = "Sound enabled?", hint = "Enter yes or no." },
        { key = "sound", title = "Sound file path", hint = "Enter a full path, or leave empty for the default." },
        { key = "sound_interval", title = "Sound interval (seconds)", hint = "Use a whole number from 1 to 60." },
    }

    local function ask(index)
        local field = fields[index]
        if not field then
            self:save_alarm(alarm, values)
            return
        end

        self:run_form_prompt(field.title, values[field.key], field.hint, function(input)
            local parsed, validation_error = input
            if field.key == "time" then
                parsed, validation_error = valid_time(input)
            elseif field.key == "date" then
                parsed, validation_error = valid_date(input)
            elseif field.key == "repeat_days" then
                parsed, validation_error = valid_repeat(input)
            elseif field.key == "sound_enabled" then
                parsed, validation_error = valid_boolean(input)
            elseif field.key == "sound_interval" then
                parsed, validation_error = valid_interval(input)
            elseif field.key == "sound" then
                parsed = input:gsub("^%s+", ""):gsub("%s+$", "")
                if parsed == "" then
                    parsed = self.default_sound
                end
            else
                parsed = input:gsub("^%s+", ""):gsub("%s+$", "")
            end

            if parsed == nil then
                naughty.notify({ title = "Clockenstein", text = validation_error or "Invalid value." })
                gears.timer.delayed_call(function() ask(index) end)
                return
            end

            values[field.key] = parsed
            gears.timer.delayed_call(function() ask(index + 1) end)
        end)
    end

    ask(1)
end

function M:save_alarm(alarm, values)
    local date_value = values.date

    local payload = {
        values.label,
        values.time,
        date_value,
        values.repeat_days,
        values.sound_enabled == "1" and "1" or "0",
        values.sound,
        values.sound_interval,
    }

    local command
    if alarm then
        command = { "update", alarm.id }
    else
        command = { "create" }
    end
    for _, value in ipairs(payload) do
        table.insert(command, tostring(value))
    end

    self:close_form()
    self:run_helper(command, function(success, result)
        if not success then
            naughty.notify({ title = "Clockenstein", text = tostring(result) })
            return
        end
        self:refresh_alarms()
        if self.page == "alarms" then
            self:render_body()
        end
    end)
end

function M:confirm_delete_alarm(alarm)
    self:run_form_prompt(
        "Type DELETE to confirm",
        "",
        "This permanently removes the selected alarm · Esc cancels",
        function(value)
            if value ~= "DELETE" then
                self:close_form()
                return
            end

            self:close_form()
            self:run_helper({ "delete", alarm.id }, function(success, result)
                if not success then
                    naughty.notify({ title = "Clockenstein", text = tostring(result) })
                    return
                end
                self:refresh_alarms()
                self:render_body()
            end)
        end
    )
end

return M
