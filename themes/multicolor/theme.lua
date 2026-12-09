--[[
     Nord Multicolor Awesome WM theme 2.0
     Based on multicolor theme by github.com/lcpz
     last modified by: github.com/megvadulthangya
     Adapted with Nord color scheme
--]]

local gears = require("gears")
local lain  = require("lain")
local awful = require("awful")
local wibox = require("wibox")
local dpi   = require("beautiful.xresources").apply_dpi
local beautiful = require("beautiful") -- Szükséges a weather és a global wallpaper eléréséhez

local os = os
local my_table = gears.table

local theme = {}

-- Nord Color Scheme
theme.nord0  = "#2E3440"  -- darkest gray
theme.nord1  = "#3B4252"  -- dark gray
theme.nord2  = "#434C5E"  -- medium gray
theme.nord3  = "#4C566A"  -- light gray
theme.nord4  = "#D8DEE9"  -- lightest gray
theme.nord5  = "#E5E9F0"  -- off white
theme.nord6  = "#ECEFF4"  -- white
theme.nord7  = "#8FBCBB"  -- teal
theme.nord8  = "#88C0D0"  -- light blue
theme.nord9  = "#81A1C1"  -- blue
theme.nord10 = "#5E81AC"  -- dark blue
theme.nord11 = "#BF616A"  -- red
theme.nord12 = "#D08770"  -- orange
theme.nord13 = "#EBCB8B"  -- yellow
theme.nord14 = "#A3BE8C"  -- green
theme.nord15 = "#B48EAD"  -- purple

theme.confdir = "/usr/share/awesome/themes/multicolor"

-- ============================================================================
-- ALAPÉRTELMEZETT HÁTTÉRKÉP (VISSZAKAPCSOLVA)
-- ============================================================================
theme.wallpaper = theme.confdir .. "/wall.png"
-- ============================================================================

theme.font = "Terminus 12"

-- Main colors
theme.menu_bg_normal = theme.nord0
theme.menu_bg_focus = theme.nord1
theme.bg_normal = theme.nord0
theme.bg_focus = theme.nord1
theme.bg_urgent = theme.nord11
theme.fg_normal = theme.nord4
theme.fg_focus = theme.nord8
theme.fg_urgent = theme.nord6
theme.fg_minimize = theme.nord3

-- Borders
theme.border_width = dpi(1)
theme.border_normal = theme.nord1
theme.border_focus = theme.nord8
theme.border_marked = theme.nord12

-- Menu
theme.menu_border_width = 0
theme.menu_width = dpi(250)
theme.menu_submenu_icon = theme.confdir .. "/icons/submenu.png"
theme.menu_fg_normal = theme.nord4
theme.menu_fg_focus = theme.nord8
theme.menu_bg_normal = theme.nord0 .. "dd"
theme.menu_bg_focus = theme.nord1 .. "dd"

-- Widget icons (paths remain the same)
theme.widget_temp = theme.confdir .. "/icons/temp.png"
theme.widget_uptime = theme.confdir .. "/icons/ac.png"
theme.widget_cpu = theme.confdir .. "/icons/cpu.png"
theme.widget_weather = theme.confdir .. "/icons/dish.png"
theme.widget_fs = theme.confdir .. "/icons/fs.png"
theme.widget_mem = theme.confdir .. "/icons/mem.png"
theme.widget_note = theme.confdir .. "/icons/note.png"
theme.widget_note_on = theme.confdir .. "/icons/note_on.png"
theme.widget_netdown = theme.confdir .. "/icons/net_down.png"
theme.widget_netup = theme.confdir .. "/icons/net_up.png"
theme.widget_mail = theme.confdir .. "/icons/mail.png"
theme.widget_batt = theme.confdir .. "/icons/bat.png"
theme.widget_clock = theme.confdir .. "/icons/clock.png"
theme.widget_vol = theme.confdir .. "/icons/spkr.png"

-- Taglist
theme.taglist_squares_sel = theme.confdir .. "/icons/square_a.png"
theme.taglist_squares_unsel = theme.confdir .. "/icons/square_b.png"

-- Tasklist
theme.tasklist_plain_task_name = true
theme.tasklist_disable_icon = true
theme.useless_gap = 0
theme.separators_height = dpi(18)

-- Layout icons (paths remain the same)
theme.layout_tile = theme.confdir .. "/icons/tile.png"
theme.layout_tilegaps = theme.confdir .. "/icons/tilegaps.png"
theme.layout_tileleft = theme.confdir .. "/icons/tileleft.png"
theme.layout_tilebottom = theme.confdir .. "/icons/tilebottom.png"
theme.layout_tiletop = theme.confdir .. "/icons/tiletop.png"
theme.layout_fairv = theme.confdir .. "/icons/fairv.png"
theme.layout_fairh = theme.confdir .. "/icons/fairh.png"
theme.layout_spiral = theme.confdir .. "/icons/spiral.png"
theme.layout_dwindle = theme.confdir .. "/icons/dwindle.png"
theme.layout_max = theme.confdir .. "/icons/max.png"
theme.layout_fullscreen = theme.confdir .. "/icons/fullscreen.png"
theme.layout_magnifier = theme.confdir .. "/icons/magnifier.png"
theme.layout_floating = theme.confdir .. "/icons/floating.png"

-- Titlebar icons (paths remain the same)
theme.titlebar_close_button_normal = theme.confdir .. "/icons/titlebar/close_normal.png"
theme.titlebar_close_button_focus = theme.confdir .. "/icons/titlebar/close_focus.png"
theme.titlebar_minimize_button_normal = theme.confdir .. "/icons/titlebar/minimize_normal.png"
theme.titlebar_minimize_button_focus = theme.confdir .. "/icons/titlebar/minimize_focus.png"
theme.titlebar_ontop_button_normal_inactive = theme.confdir .. "/icons/titlebar/ontop_normal_inactive.png"
theme.titlebar_ontop_button_focus_inactive = theme.confdir .. "/icons/titlebar/ontop_focus_inactive.png"
theme.titlebar_ontop_button_normal_active = theme.confdir .. "/icons/titlebar/ontop_normal_active.png"
theme.titlebar_ontop_button_focus_active = theme.confdir .. "/icons/titlebar/ontop_focus_active.png"
theme.titlebar_sticky_button_normal_inactive = theme.confdir .. "/icons/titlebar/sticky_normal_inactive.png"
theme.titlebar_sticky_button_focus_inactive = theme.confdir .. "/icons/titlebar/sticky_focus_inactive.png"
theme.titlebar_sticky_button_normal_active = theme.confdir .. "/icons/titlebar/sticky_normal_active.png"
theme.titlebar_sticky_button_focus_active = theme.confdir .. "/icons/titlebar/sticky_focus_active.png"
theme.titlebar_floating_button_normal_inactive = theme.confdir .. "/icons/titlebar/floating_normal_inactive.png"
theme.titlebar_floating_button_focus_inactive = theme.confdir .. "/icons/titlebar/floating_focus_inactive.png"
theme.titlebar_floating_button_normal_active = theme.confdir .. "/icons/titlebar/floating_normal_active.png"
theme.titlebar_floating_button_focus_active = theme.confdir .. "/icons/titlebar/floating_focus_active.png"
theme.titlebar_maximized_button_normal_inactive = theme.confdir .. "/icons/titlebar/maximized_normal_inactive.png"
theme.titlebar_maximized_button_focus_inactive = theme.confdir .. "/icons/titlebar/maximized_focus_inactive.png"
theme.titlebar_maximized_button_normal_active = theme.confdir .. "/icons/titlebar/maximized_normal_active.png"
theme.titlebar_maximized_button_focus_active = theme.confdir .. "/icons/titlebar/maximized_focus_active.png"

local markup = lain.util.markup

-- Clockenstein calendar and alarm widget
os.setlocale(os.getenv("LANG"))
local Clockenstein = require("widgets.clockenstein")

local function create_clockenstein_for_screen(s)
    local clock = awful.widget.watch(
        "date +'%A %d %B|%H:%M'", 60,
        function(widget, stdout)
            local date_text, time_text = stdout:match("^(.-)|(%d%d:%d%d)")
            if not date_text or not time_text then
                return
            end

            widget:set_markup(markup.font(theme.font,
                markup(theme.nord9, date_text .. " ")
                .. markup(theme.nord12, ">")
                .. markup(theme.nord8, " " .. time_text .. " ")
            ))
        end
    )

    local clock_widget = wibox.widget {
        wibox.widget.imagebox(theme.widget_clock),
        clock,
        layout = wibox.layout.align.horizontal,
    }

    return Clockenstein.new(clock_widget, {
        font = theme.font,
        fg = theme.nord4,
        bg = theme.nord0,
        bg_alt = theme.nord1,
        accent = theme.nord8,
        border = theme.nord1,
        muted = theme.nord3,
        green = theme.nord14,
        red = theme.nord11,
        screen = s,
    })
end

-- CPU with Nord colors
local cpuicon = wibox.widget.imagebox(theme.widget_cpu)
local cpu = lain.widget.cpu({
    settings = function()
        widget:set_markup(markup.fontfg(theme.font, theme.nord11, cpu_now.usage .. "% "))
    end
})

-- Coretemp with Nord colors
local tempicon = wibox.widget.imagebox(theme.widget_temp)
local temp = lain.widget.temp({
    settings = function()
        widget:set_markup(markup.fontfg(theme.font, theme.nord12, coretemp_now .. "°C "))
    end
})

-- Battery with Nord colors
local baticon = wibox.widget.imagebox(theme.widget_batt)
local bat = lain.widget.bat({
    settings = function()
        local perc = bat_now.perc ~= "N/A" and bat_now.perc .. "%" or bat_now.perc

        if bat_now.ac_status == 1 then
            perc = perc .. " plug"
        end

        widget:set_markup(markup.fontfg(theme.font, theme.nord14, perc .. " "))
    end
})

-- ALSA volume with Nord colors
local volicon = wibox.widget.imagebox(theme.widget_vol)
theme.volume = lain.widget.alsa({
    settings = function()
        if volume_now.status == "off" then
            volume_now.level = volume_now.level .. "M"
        end

        widget:set_markup(markup.fontfg(theme.font, theme.nord9, volume_now.level .. "% "))
    end
})

-- Net with Nord colors (MODERNIZÁLT - Speedtest stílus)
local netdownicon = wibox.widget.imagebox(theme.widget_netdown)
local netdowninfo = wibox.widget.textbox() -- Ez csak egy üres textbox, a lain widget ír bele
local netupicon = wibox.widget.imagebox(theme.widget_netup)
local netupinfo = lain.widget.net({
    settings = function()
        -- Segédfüggvény: BIT alapú sebesség
        local function format_speed_bits(speed_kb_per_sec)
            local speed_kbit = (tonumber(speed_kb_per_sec) or 0) * 8
            if speed_kbit >= 1000000 then -- Gigabit
                return string.format("%.1f Gbps", speed_kbit / 1000000)
            elseif speed_kbit >= 1000 then -- Megabit
                return string.format("%.1f Mbps", speed_kbit / 1000)
            else -- Kilobit
                return string.format("%.0f Kbps", speed_kbit)
            end
        end

        local received = format_speed_bits(net_now.received)
        local sent     = format_speed_bits(net_now.sent)

        -- Két külön widgetbe írjuk a két értéket (ahogy a Multicolor témánál szokás)
        -- Feltöltés (widget, amihez a netupinfo csatolva van)
        widget:set_markup(markup.fontfg(theme.font, theme.nord11, sent .. " "))
        
        -- Letöltés (a különálló netdowninfo widgetbe írjuk)
        netdowninfo:set_markup(markup.fontfg(theme.font, theme.nord14, received .. " "))
    end
})

-- MEM with Nord colors
local memicon = wibox.widget.imagebox(theme.widget_mem)
local memory = lain.widget.mem({
    settings = function()
        widget:set_markup(markup.fontfg(theme.font, theme.nord13, mem_now.used .. "M "))
    end
})

-- MPD with Nord colors
local mpdicon = wibox.widget.imagebox()
theme.mpd = lain.widget.mpd({
    settings = function()
        mpd_notification_preset = {
            text = string.format("%s [%s] - %s\n%s", mpd_now.artist,
                   mpd_now.album, mpd_now.date, mpd_now.title)
        }

        if mpd_now.state == "play" then
            artist = mpd_now.artist .. " > "
            title  = mpd_now.title .. " "
            mpdicon:set_image(theme.widget_note_on)
        elseif mpd_now.state == "pause" then
            artist = "mpd "
            title  = "paused "
        else
            artist = ""
            title  = ""
            mpdicon._private.image = nil
            mpdicon:emit_signal("widget::redraw_needed")
            mpdicon:emit_signal("widget::layout_changed")
        end
        widget:set_markup(
            markup.fontfg(theme.font, theme.nord15, artist) .. 
            markup.fontfg(theme.font, theme.nord4, title)
        )
    end
})

-- WEATHER WIDGET (Ikonnal)
-- Használjuk a multicolor téma "dish" (tányér/antenna) ikonját az időjáráshoz
local weathericon = wibox.widget.imagebox(theme.widget_weather)

function theme.at_screen_connect(s)
    local clockenstein = create_clockenstein_for_screen(s)
    -- Quake application
    s.quake = lain.util.quake({ app = _G.terminal })

    -- OKOS HÁTTÉRKÉP BEÁLLÍTÁS
    local wallpaper = beautiful.wallpaper 
    if wallpaper then
        if type(wallpaper) == "function" then
            wallpaper = wallpaper(s)
        end
        gears.wallpaper.maximized(wallpaper, s, true)
    end

    -- Tags
    awful.tag(_G.tagnames, s, awful.layout.layouts[1])

    -- Create a promptbox for each screen
    s.mypromptbox = awful.widget.prompt()
    -- Create layoutbox
    s.mylayoutbox = awful.widget.layoutbox(s)
    s.mylayoutbox:buttons(my_table.join(
        awful.button({}, 1, function () awful.layout.inc( 1) end),
        awful.button({}, 2, function () awful.layout.set( awful.layout.layouts[1] ) end),
        awful.button({}, 3, function () awful.layout.inc(-1) end),
        awful.button({}, 4, function () awful.layout.inc( 1) end),
        awful.button({}, 5, function () awful.layout.inc(-1) end)
    ))

    -- Create a taglist widget
    s.mytaglist = awful.widget.taglist(s, awful.widget.taglist.filter.all, _G.taglist_buttons)

    -- Create a tasklist widget
    s.mytasklist = awful.widget.tasklist(s, awful.widget.tasklist.filter.currenttags, _G.tasklist_buttons)

    -- Create the top wibox
    s.mywibox = awful.wibar({
        position = "top", 
        screen = s, 
        height = dpi(19), 
        bg = theme.nord0, 
        fg = theme.nord4
    })

    -- Add widgets to the wibox
    s.mywibox:setup {
        layout = wibox.layout.align.horizontal,
        { -- Left widgets
            layout = wibox.layout.fixed.horizontal,
            s.mytaglist,
            s.mypromptbox,
            mpdicon,
            theme.mpd.widget,
        },
        nil, -- Middle widget (empty)
        { -- Right widgets
            layout = wibox.layout.fixed.horizontal,
            wibox.widget.systray(),
            netdownicon,
            netdowninfo,
            netupicon,
            netupinfo.widget,
            volicon,
            theme.volume.widget,
            memicon,
            memory.widget,
            cpuicon,
            cpu.widget,
            tempicon,
            temp.widget,
            baticon,
            bat.widget,
            -- IDŐJÁRÁS WIDGET (Ikon + Szöveg)
            weathericon,
            beautiful.weather_widget,
            --
            clockenstein.widget,
        },
    }

    -- Create the bottom wibox
    s.mybottomwibox = awful.wibar({
        position = "bottom", 
        screen = s, 
        border_width = 0, 
        height = dpi(20), 
        bg = theme.nord0, 
        fg = theme.nord4
    })

    -- Add widgets to the bottom wibox
    s.mybottomwibox:setup {
        layout = wibox.layout.align.horizontal,
        { -- Left widgets
            layout = wibox.layout.fixed.horizontal,
        },
        s.mytasklist, -- Middle widget
        { -- Right widgets
            layout = wibox.layout.fixed.horizontal,
            s.mylayoutbox,
        },
    }
end

return theme