--[[

     Blackburn Awesome WM theme 3.0 - Nord color scheme version
     last modified by: github.com/megvadulthangya
     github.com/lcpz

--]]

local gears = require("gears")
local lain  = require("lain")
local awful = require("awful")
local wibox = require("wibox")
local dpi   = require("beautiful.xresources").apply_dpi
local beautiful = require("beautiful") -- Kell a weather widgethez
local Clockenstein = require("widgets.clockenstein")

local os = os
local my_table = gears.table

local theme                                     = {}
theme.dir                                       = "/usr/share/awesome/themes/blackburn"

-- ============================================================================
-- HÁTTÉRKÉP BEÁLLÍTÁS
-- ============================================================================
-- Kikommenteltem, hogy a 'feh' parancsod érvényesüljön az rc.lua-ból!
-- Ha vissza akarod kapni a téma eredeti hátterét, vedd ki a '--' jeleket a sor elejéről.
-- theme.wallpaper                                 = theme.dir .. "/wall.png"
-- ============================================================================

theme.font                                      = "Terminus 12"
theme.taglist_font                              = "Icons 12"

-- Nord color scheme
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

-- Színek
theme.fg_normal                                 = theme.nord4
theme.fg_focus                                  = theme.nord12
theme.bg_normal                                 = theme.nord0
theme.bg_focus                                  = theme.nord0
theme.fg_urgent                                 = theme.nord11
theme.bg_urgent                                 = theme.nord1
theme.border_width                              = dpi(1)
theme.border_normal                             = theme.nord1
theme.border_focus                              = theme.nord12
theme.taglist_fg_focus                          = theme.nord12
theme.taglist_bg_focus                          = theme.nord0
theme.tasklist_fg_focus                         = theme.nord12
theme.tasklist_bg_focus                         = theme.nord0
theme.menu_height                               = dpi(20)
theme.menu_width                                = dpi(250)
theme.menu_submenu_icon                         = theme.dir .. "/icons/submenu.png"
theme.awesome_icon                              = theme.dir .."/icons/awesome.png"
theme.taglist_squares_sel                       = theme.dir .. "/icons/square_sel.png"
theme.taglist_squares_unsel                     = theme.dir .. "/icons/square_unsel.png"
theme.layout_tile                               = theme.dir .. "/icons/tile.png"
theme.layout_tileleft                           = theme.dir .. "/icons/tileleft.png"
theme.layout_tilebottom                         = theme.dir .. "/icons/tilebottom.png"
theme.layout_tiletop                            = theme.dir .. "/icons/tiletop.png"
theme.layout_fairv                              = theme.dir .. "/icons/fairv.png"
theme.layout_fairh                              = theme.dir .. "/icons/fairh.png"
theme.layout_spiral                             = theme.dir .. "/icons/spiral.png"
theme.layout_dwindle                            = theme.dir .. "/icons/dwindle.png"
theme.layout_max                                = theme.dir .. "/icons/max.png"
theme.layout_fullscreen                         = theme.dir .. "/icons/fullscreen.png"
theme.layout_magnifier                          = theme.dir .. "/icons/magnifier.png"
theme.layout_floating                           = theme.dir .. "/icons/floating.png"
theme.tasklist_plain_task_name                  = true
theme.tasklist_disable_icon                     = true
theme.useless_gap                               = 0
theme.separators_height                         = dpi(18)
theme.titlebar_close_button_focus               = theme.dir .. "/icons/titlebar/close_focus.png"
theme.titlebar_close_button_normal              = theme.dir .. "/icons/titlebar/close_normal.png"
theme.titlebar_ontop_button_focus_active        = theme.dir .. "/icons/titlebar/ontop_focus_active.png"
theme.titlebar_ontop_button_normal_active       = theme.dir .. "/icons/titlebar/ontop_normal_active.png"
theme.titlebar_ontop_button_focus_inactive      = theme.dir .. "/icons/titlebar/ontop_focus_inactive.png"
theme.titlebar_ontop_button_normal_inactive     = theme.dir .. "/icons/titlebar/ontop_normal_inactive.png"
theme.titlebar_sticky_button_focus_active       = theme.dir .. "/icons/titlebar/sticky_focus_active.png"
theme.titlebar_sticky_button_normal_active      = theme.dir .. "/icons/titlebar/sticky_normal_active.png"
theme.titlebar_sticky_button_focus_inactive     = theme.dir .. "/icons/titlebar/sticky_focus_inactive.png"
theme.titlebar_sticky_button_normal_inactive    = theme.dir .. "/icons/titlebar/sticky_normal_inactive.png"
theme.titlebar_floating_button_focus_active     = theme.dir .. "/icons/titlebar/floating_focus_active.png"
theme.titlebar_floating_button_normal_active    = theme.dir .. "/icons/titlebar/floating_normal_active.png"
theme.titlebar_floating_button_focus_inactive   = theme.dir .. "/icons/titlebar/floating_focus_inactive.png"
theme.titlebar_floating_button_normal_inactive  = theme.dir .. "/icons/titlebar/floating_normal_inactive.png"
theme.titlebar_maximized_button_focus_active    = theme.dir .. "/icons/titlebar/maximized_focus_active.png"
theme.titlebar_maximized_button_normal_active   = theme.dir .. "/icons/titlebar/maximized_normal_active.png"
theme.titlebar_maximized_button_focus_inactive  = theme.dir .. "/icons/titlebar/maximized_focus_inactive.png"
theme.titlebar_maximized_button_normal_inactive = theme.dir .. "/icons/titlebar/maximized_normal_inactive.png"
theme.titlebar_minimize_button_focus            = theme.dir .. "/icons/titlebar/minimize_focus.png"
theme.titlebar_minimize_button_normal           = theme.dir .. "/icons/titlebar/minimize_normal.png"

_G.tagnames = { "ƀ", "Ƅ", "Ɗ", "ƈ", "ƙ" }

local markup     = lain.util.markup
local separators = lain.util.separators
local gray       = theme.nord3

-- Textclock
-- Clockenstein
local function create_clockenstein_for_screen(s)
    -- Preserve the original Blackburn clock format and typography.
    local clock = wibox.widget.textclock(" %H:%M ")
    clock.font = theme.font

    return Clockenstein.new(clock, {
        font = theme.font,
        fg = theme.fg_normal,
        bg = theme.bg_normal,
        bg_alt = theme.nord1,
        accent = theme.fg_focus,
        border = theme.border_normal,
        muted = gray,
        green = theme.nord14,
        red = theme.nord11,
        screen = s,
    })
end

-- MPD
theme.mpd = lain.widget.mpd({
    settings = function()
        mpd_notification_preset.fg = theme.nord6
        artist = mpd_now.artist .. " "
        title  = mpd_now.title  .. " "

        if mpd_now.state == "pause" then
            artist = "mpd "
            title  = "paused "
        elseif mpd_now.state == "stop" then
            artist = ""
            title  = ""
        end

        widget:set_markup(markup.font(theme.font, markup(gray, artist) .. title .. " "))
    end
})

-- Battery
local bat = lain.widget.bat({
    settings = function()
        bat_header = " Bat "
        bat_p      = bat_now.perc .. " "
        widget:set_markup(markup.font(theme.font, markup(gray, bat_header) .. bat_p))
    end
})

-- ALSA volume
theme.volume = lain.widget.alsa({
    --togglechannel = "IEC958,3",
    settings = function()
        header = " Vol "
        vlevel  = volume_now.level

        if volume_now.status == "off" then
            vlevel = vlevel .. "M "
        else
            vlevel = vlevel .. " "
        end

        widget:set_markup(markup.font(theme.font, markup(gray, header) .. vlevel))
    end
})

-- Net (Speedtest stílus: Mbps/Gbps)
local net = lain.widget.net({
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
        local header   = " Net "

        widget:set_markup(markup.font(theme.font, markup(gray, header) .. received .. "↓ " .. sent .. "↑ "))
    end
})

-- Separators
local first     = wibox.widget.textbox('<span font="Terminus 4"> </span>')
local arrl_pre  = separators.arrow_right("alpha", theme.nord1)
local arrl_post = separators.arrow_right(theme.nord1, "alpha")

local barheight = dpi(18)
local barcolor  = gears.color({
    type  = "linear",
    from  = { barheight, 0 },
    to    = { barheight, barheight },
    stops = { {0, theme.bg_focus }, {0.8, theme.border_normal}, {1, theme.nord1} }
})
theme.titlebar_bg = barcolor

theme.titlebar_bg_focus = gears.color({
    type  = "linear",
    from  = { barheight, 0 },
    to    = { barheight, barheight },
    stops = { {0, theme.bg_normal}, {0.5, theme.border_normal}, {1, theme.nord2} }
})

function theme.at_screen_connect(s)
    local clockenstein = create_clockenstein_for_screen(s)

    s.quake = lain.util.quake({ app = _G.terminal })

    -- HÁTTÉRKÉP LOGIKA JAVÍTVA
    -- Mivel a theme.wallpaper fent ki van kommentelve (értéke nil),
    -- ez a blokk nem fut le, így az Awesome nem nyúl a háttérhez.
    -- Ez hagyja érvényesülni a 'feh'-et.
    if theme.wallpaper then
        local wallpaper = theme.wallpaper
        if type(wallpaper) == "function" then
            wallpaper = wallpaper(s)
        end
        gears.wallpaper.maximized(wallpaper, s, true)
    end

    -- Tags
    awful.tag(_G.tagnames, s, awful.layout.layouts[1])

    s.mypromptbox = awful.widget.prompt()
    s.mylayoutbox = awful.widget.layoutbox(s)
    s.mylayoutbox:buttons(my_table.join(
                           awful.button({}, 1, function () awful.layout.inc( 1) end),
                           awful.button({}, 2, function () awful.layout.set( awful.layout.layouts[1] ) end),
                           awful.button({}, 3, function () awful.layout.inc(-1) end),
                           awful.button({}, 4, function () awful.layout.inc( 1) end),
                           awful.button({}, 5, function () awful.layout.inc(-1) end)))

    s.mytaglist = awful.widget.taglist(s, awful.widget.taglist.filter.all, _G.taglist_buttons)
    s.mytasklist = awful.widget.tasklist(s, awful.widget.tasklist.filter.currenttags, _G.tasklist_buttons, { bg_normal = barcolor, bg_focus = barcolor })

    s.mywibox = awful.wibar({ position = "top", screen = s, height = dpi(18), bg = barcolor })

    s.mywibox:setup {
        layout = wibox.layout.align.horizontal,
        { -- Left widgets
            layout = wibox.layout.fixed.horizontal,
            first,
            s.mytaglist,
            arrl_pre,
            s.mylayoutbox,
            arrl_post,
            s.mypromptbox,
            first,
        },
        s.mytasklist, -- Middle widget
        { -- Right widgets
            layout = wibox.layout.fixed.horizontal,
            wibox.widget.systray(),
            first,
            theme.mpd.widget,
            net.widget,
            bat,
            theme.volume.widget,
            beautiful.weather_widget,
            clockenstein.widget,
        },
    }
end

return theme