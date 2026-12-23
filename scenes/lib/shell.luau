-- Pleamar's shared logic: cava -> six spectrum bands, the config file, and the
-- launcher's filtered app list.  The scene decides what is drawn; this file
-- only reports facts and models.
local M = {}
local center = require("lib/center")
local todo = require("lib/todo")

local function truthy(v)
    return v == true or v == 1 or v == "true"
end

local function screen_active()
    return truthy(fact.screen_on) and not truthy(fact.session_locked)
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function number(v, fallback)
    local n = tonumber(v)
    if n == nil then return fallback end
    return n
end

function M.start(layout)
    text.layout = layout
    fact.notch_mode = true

    --  skwd-wall v2's shader names, in its own catalog order.  Index 0 is
    --  "off"; the shell sends the selected name with every wallpaper apply.
    --  Keep this list in step with wall-proto's transition catalog.
    local WALL_TRANSITIONS = {
        "off",
        "random",
        "chromatic-bloom",
        "circle-crop",
        "colour-distance",
        "crossfade",
        "crosswarp",
        "crosshatch",
        "directional",
        "directional-scaled",
        "directional-wipe",
        "fadecolor",
        "glitch",
        "glitch-displace",
        "heat-melt",
        "ink-splash",
        "inkwell-drop",
        "iris",
        "morph",
        "mosaic-tumble",
        "parametric-glitch",
        "perlin",
        "pixelate",
        "pixelfade-wave",
        "plasma-flow",
        "polka-dots-curtain",
        "puzzle-right",
        "randomsquares",
        "sand-bloom",
        "sand-donut",
        "sand-galaxy",
        "sand-globe",
        "sand-helix",
        "sand-maelstrom",
        "sand-mobius",
        "sand-murmuration",
        "sand-tornado",
        "smoke",
        "soft-warp-fade",
        "voronoi-shatter",
        "zoom-blur-pull",
    }
    local WALL_TRANSITION_DEFAULT = 5          -- crossfade
    local WALL_TRANSITION_MS = 650

    --  ── config ──────────────────────────────────────────────────────────
    --  One shared file for both layouts: ~/.config/pleamar-shell/config.json.
    --  The file service is sandboxed to the scene's data folder, so the config
    --  uses `sh` (declared in the scene's permissions) to read and write HOME.
    local READ = 'mkdir -p "$HOME/.config/pleamar-shell" 2>/dev/null; cat "$HOME/.config/pleamar-shell/config.json" 2>/dev/null'

    local cfg = {
        font_family = "Space Grotesk",
        wallpaper = "",
        wallpaper_dir = "",
        wallpaper_auto = false,
        wallpaper_minutes = 5,
        wallpaper_transition = WALL_TRANSITION_DEFAULT,
        wallpaper_transition_ms = WALL_TRANSITION_MS,
        snd_on = true,
        nt_pos = 1,
        nt_drift = false,
        nt_snd_on = true,
        nt_sound = 1,
        nt_dnd = false,
        nt_secs = 6,
        palette = {
            ink = "#eaf7f5", faint = "#9fb8b6", aqua = "#8ff5df",
            azure = "#58c8ff", tint = "#0c1a1e", panel = "#0a171b",
            deep = "#050c0f",
        },
        glass_on = true,
        glass_mix = 100,
        glass_bend = true,
        glass_shine = true,
        glass_frost_auto = false,
        glass_color_tint = 22,
        glass_shadow_amt = 24,
        glass_refr = 1,
        glass_disp = 1,
        glass_dome = 0,
        glass_milk = 0,
        glass_smoke = 0,
        glass_vivid = 1.18,
        glass_mirror = 1,
        glass_highlight = 1,
        glass_ripple = 1,
        glass_border = 0,
        panel_gradient = 0,
        panel_gradient_strength = 55,
        panel_water_on = true,
        panel_water_style = 0,
        panel_water_strength = 42,
        panel_water_speed = 100,
        panel_water_color_mix = 50,
        panel_water_pointer = 50,
        pw_caustic_scale = 100,
        pw_caustic_sharp = 55,
        pw_caustic_ripple = 55,
        pw_rip_rate = 100,
        pw_rip_rings = 60,
        pw_rip_gloss = 65,
        pw_drop_size = 100,
        pw_drop_density = 60,
        pw_drop_trails = 65,
        glass_tint = 58,
        glass_frost = 100,
        glass_edge = 34,
        wave_gain = 1.4,
        music_frame_on = true,
        music_frame_sides = 1,
        notch_tint_on = false,
        notch_tint_depth = 55,
        music_frame_sens = 1,
        music_frame_hgt = 50,
        music_frame_blend = 100,
        music_frame_cols = 12,
        notch_clock_h = 56,
        bar_show_date = true,
        bar_show_lunar = true,
        bar_show_weekday = true,
        bar_show_secs = true,
        bar_show_cpu = true,
        bar_show_mem = true,
        bar_show_gpu = true,
        bar_show_net = true,
        bar_show_countdown = true,
        bar_show_todo = true,
        desk_cd_on = true,
        desk_cd_compact = false,
        desk_cd_x = -1,
        desk_cd_y = -1,
        desk_wx_on = true,
        desk_wx_compact = false,
        desk_wx_x = -1,
        desk_wx_y = -1,
        kc_on = false,
        kc_pinned = true,
        kc_style = 0,
        kc_mode = 0,
        kc_scale = 100,
        kc_timeout = 2,
        kc_x = -1,
        kc_y = -1,
        bar_order = { "cpu", "mem", "gpu", "net", "clock", "date", "countdown", "todo" },
        bar_font_size = 18,
        bar_num_style = 1,
        bar_num_weight = 105,
        lock_blur = 36,
        lock_12h = true,
        lock_ampm = true,
        lock_media = true,
        lock_secs = false,
        lock_power = true,
        lock_px = 200,
        lock_date = 0,
        lock_mask = 0,
        lock_pal = 1,
        idle_lock_seconds = 0,
        idle_off_seconds = 0,
        drawer_motion = 100,
        drawer_neck = 100,
        drawer_pop = 100,
        frame_wave_on = true,
        frame_wave_strength = 100,
        frame_wave_speed = 100,
        edge_wave_on = true,
        edge_wave_height = 10,
        edge_wave_speed = 100,
        slider_fill = 0,
        glass_preset_i = 0,
        weather_city = "",
    }

    local function sq(v)
        return "'" .. tostring(v):gsub("'", "'\\''") .. "'"
    end

    local PALETTE_KEYS = { "ink", "faint", "aqua", "azure", "primary", "secondary", "tint", "panel", "deep" }
    local function hex_to_rgb(h)
        return tonumber(h:sub(2, 3), 16) / 255,
               tonumber(h:sub(4, 5), 16) / 255,
               tonumber(h:sub(6, 7), 16) / 255
    end
    --  One palette colour is three facts; rgb() in the scene turns them back
    --  into a colour without rewriting a file or reloading the scene.
    local function set_palette(pal)
        if type(pal) ~= "table" then return end
        for _, k in ipairs(PALETTE_KEYS) do
            local h = pal[k]
            if type(h) == "string" and h:match("^#%x%x%x%x%x%x$") then
                local r, g, b = hex_to_rgb(h)
                fact["pal_" .. k .. "_r"] = r
                fact["pal_" .. k .. "_g"] = g
                fact["pal_" .. k .. "_b"] = b
                cfg.palette[k] = h
            end
        end
        --  Keep the whole answer too: primary, secondary, tertiary and the
        --  Material-style roles are for scripts that come later.
        cfg.palette = pal
    end
    local function write_palette(pal)
        if type(pal) ~= "table" then return end
        --  `run`'s input option was not reaching sh here; a quoted printf is
        --  plain and testable, and the palette is only a couple of kilobytes.
        local cmd = 'mkdir -p "$HOME/.config/pleamar-shell" 2>/dev/null; printf %s '
            .. sq(json.encode(pal)) .. ' > "$HOME/.config/pleamar-shell/palette.json"'
        local wrote, err = pcall(run, "sh", { "-c", cmd }, function(_, code)
            if code ~= 0 then log("palette.json write exited " .. tostring(code)) end
        end)
        if not wrote then log("palette.json could not be saved: " .. tostring(err)) end
    end

    --  Seconds, so the shortest timers are useful (0 is Never).
    local IDLE_STEPS = { 0, 5, 10, 30, 60, 120, 180, 300, 420, 600, 900, 1200, 1800, 2700, 3600, 5400, 7200 }
    local function idle_index(s)
        local at = 1
        for i, v in ipairs(IDLE_STEPS) do if v <= s then at = i end end
        return at - 1
    end
    local function idle_words(s)
        s = math.floor(clamp(number(s, 0), 0, 7200))
        if s == 0 then return "Never" end
        if s < 60 then return s .. (s == 1 and " second" or " seconds") end
        local m, rem = s // 60, s % 60
        if rem > 0 then return m .. " min " .. rem .. " s" end
        if m < 60 then return m .. (m == 1 and " minute" or " minutes") end
        local h = m // 60
        return h .. (h == 1 and " hour" or " hours") .. (m % 60 > 0 and (" " .. (m % 60) .. " min") or "")
    end

    local BAR_ORDER_DEFAULT = { "cpu", "mem", "gpu", "net", "clock", "date", "countdown", "todo" }
    local BAR_ORDER_META = {
        cpu = { fact = "bar_ord_cpu", label = "CPU" },
        mem = { fact = "bar_ord_mem", label = "内存" },
        gpu = { fact = "bar_ord_gpu", label = "GPU" },
        net = { fact = "bar_ord_net", label = "网速" },
        clock = { fact = "bar_ord_clock", label = "时间" },
        date = { fact = "bar_ord_date", label = "日期" },
        countdown = { fact = "bar_ord_cd", label = "倒计时" },
        todo = { fact = "bar_ord_todo", label = "待办" },
    }
    local function normalize_bar_order(list)
        local out, seen = {}, {}
        if type(list) == "table" then
            for _, k in ipairs(list) do
                if type(k) == "string" and BAR_ORDER_META[k] and not seen[k] then
                    seen[k] = true
                    out[#out + 1] = k
                end
            end
        end
        for _, k in ipairs(BAR_ORDER_DEFAULT) do
            if not seen[k] then
                seen[k] = true
                out[#out + 1] = k
            end
        end
        return out
    end
    local function bar_slot_enabled(k)
        if k == "cpu" then return truthy(fact.bar_show_cpu) end
        if k == "mem" then return truthy(fact.bar_show_mem) end
        if k == "gpu" then return truthy(fact.bar_show_gpu) end
        if k == "net" then return truthy(fact.bar_show_net) end
        if k == "clock" then return true end
        if k == "date" then
            return truthy(fact.bar_show_date) or truthy(fact.bar_show_lunar) or truthy(fact.bar_show_weekday)
        end
        if k == "countdown" then return truthy(fact.bar_show_countdown) end
        if k == "todo" then return truthy(fact.bar_show_todo) end
        return false
    end
    local function sync_bar_order()
        cfg.bar_order = normalize_bar_order(cfg.bar_order)
        local slots = {}
        for idx, k in ipairs(cfg.bar_order) do
            local meta = BAR_ORDER_META[k]
            fact[meta.fact] = idx - 1
            slots[idx] = { key = k, label = meta.label, enabled = bar_slot_enabled(k) }
        end
        model.bar_order_slots = slots
    end

    local function apply(saved)
        if type(saved.font_family) == "string" and saved.font_family ~= "" then
            cfg.font_family = saved.font_family
        end
        if type(saved.wallpaper) == "string" then cfg.wallpaper = saved.wallpaper end
        if type(saved.wallpaper_dir) == "string" then cfg.wallpaper_dir = saved.wallpaper_dir end
        if type(saved.wallpaper_auto) == "boolean" then cfg.wallpaper_auto = saved.wallpaper_auto end
        cfg.wallpaper_minutes = clamp(number(saved.wallpaper_minutes, cfg.wallpaper_minutes), 1, 60)
        cfg.wallpaper_transition = math.floor(clamp(
            number(saved.wallpaper_transition, cfg.wallpaper_transition), 0, #WALL_TRANSITIONS - 1))
        cfg.wallpaper_transition_ms = math.floor(clamp(
            number(saved.wallpaper_transition_ms, cfg.wallpaper_transition_ms), 50, 2000))
        if type(saved.snd_on) == "boolean" then cfg.snd_on = saved.snd_on end
        cfg.nt_pos = clamp(number(saved.nt_pos, cfg.nt_pos), 0, 1)
        if type(saved.nt_drift) == "boolean" then cfg.nt_drift = saved.nt_drift end
        if type(saved.nt_snd_on) == "boolean" then cfg.nt_snd_on = saved.nt_snd_on end
        cfg.nt_sound = clamp(number(saved.nt_sound, cfg.nt_sound), 1, 8)
        if type(saved.nt_dnd) == "boolean" then cfg.nt_dnd = saved.nt_dnd end
        cfg.nt_secs = math.floor(clamp(number(saved.nt_secs, cfg.nt_secs), 2, 60))
        if type(saved.palette) == "table" then
            set_palette(saved.palette)
            write_palette(saved.palette)
        end
        if type(saved.glass_on) == "boolean" then cfg.glass_on = saved.glass_on end
        cfg.glass_mix = math.floor(clamp(number(saved.glass_mix, cfg.glass_mix), 0, 100))
        if type(saved.glass_bend) == "boolean" then cfg.glass_bend = saved.glass_bend end
        if type(saved.glass_shine) == "boolean" then cfg.glass_shine = saved.glass_shine end
        if type(saved.glass_frost_auto) == "boolean" then cfg.glass_frost_auto = saved.glass_frost_auto end
        cfg.glass_color_tint = math.floor(clamp(number(saved.glass_color_tint, cfg.glass_color_tint), 0, 100))
        cfg.glass_shadow_amt = math.floor(clamp(number(saved.glass_shadow_amt, cfg.glass_shadow_amt), 0, 60))
        cfg.glass_refr = clamp(number(saved.glass_refr, cfg.glass_refr), 0, 2)
        cfg.glass_disp = clamp(number(saved.glass_disp, cfg.glass_disp), 0, 2)
        cfg.glass_dome = clamp(number(saved.glass_dome, cfg.glass_dome), -1, 1)
        cfg.glass_milk = clamp(number(saved.glass_milk, cfg.glass_milk), 0, 1)
        cfg.glass_smoke = clamp(number(saved.glass_smoke, cfg.glass_smoke), 0, 1)
        cfg.glass_vivid = clamp(number(saved.glass_vivid, cfg.glass_vivid), 0, 2)
        cfg.glass_mirror = clamp(number(saved.glass_mirror, cfg.glass_mirror), 0, 2)
        cfg.glass_highlight = clamp(number(saved.glass_highlight, cfg.glass_highlight), 0, 2)
        cfg.glass_ripple = clamp(number(saved.glass_ripple, cfg.glass_ripple), 0, 1)
        cfg.glass_border = clamp(number(saved.glass_border, cfg.glass_border), 0, 100)
        cfg.panel_gradient = math.floor(clamp(number(saved.panel_gradient, cfg.panel_gradient), 0, 2))
        cfg.panel_gradient_strength = clamp(number(saved.panel_gradient_strength, cfg.panel_gradient_strength), 0, 100)
        if type(saved.panel_water_on) == "boolean" then cfg.panel_water_on = saved.panel_water_on end
        cfg.panel_water_style = math.floor(clamp(number(saved.panel_water_style, cfg.panel_water_style), 0, 2))
        cfg.panel_water_strength = clamp(number(saved.panel_water_strength, cfg.panel_water_strength), 0, 100)
        cfg.panel_water_speed = clamp(number(saved.panel_water_speed, cfg.panel_water_speed), 0, 200)
        cfg.panel_water_color_mix = clamp(number(saved.panel_water_color_mix, cfg.panel_water_color_mix), 0, 100)
        cfg.panel_water_pointer = clamp(number(saved.panel_water_pointer, cfg.panel_water_pointer), 0, 100)
        cfg.pw_caustic_scale = clamp(number(saved.pw_caustic_scale, cfg.pw_caustic_scale), 40, 200)
        cfg.pw_caustic_sharp = clamp(number(saved.pw_caustic_sharp, cfg.pw_caustic_sharp), 0, 100)
        cfg.pw_caustic_ripple = clamp(number(saved.pw_caustic_ripple, cfg.pw_caustic_ripple), 0, 100)
        cfg.pw_rip_rate = clamp(number(saved.pw_rip_rate, cfg.pw_rip_rate), 20, 200)
        cfg.pw_rip_rings = clamp(number(saved.pw_rip_rings, cfg.pw_rip_rings), 0, 100)
        cfg.pw_rip_gloss = clamp(number(saved.pw_rip_gloss, cfg.pw_rip_gloss), 0, 100)
        cfg.pw_drop_size = clamp(number(saved.pw_drop_size, cfg.pw_drop_size), 50, 180)
        cfg.pw_drop_density = clamp(number(saved.pw_drop_density, cfg.pw_drop_density), 0, 100)
        cfg.pw_drop_trails = clamp(number(saved.pw_drop_trails, cfg.pw_drop_trails), 0, 100)
        cfg.glass_tint = clamp(number(saved.glass_tint, cfg.glass_tint), 20, 100)
        cfg.glass_frost = clamp(number(saved.glass_frost, cfg.glass_frost), 0, 100)
        cfg.glass_edge = clamp(number(saved.glass_edge, cfg.glass_edge), 0, 100)
        cfg.wave_gain = clamp(number(saved.wave_gain, cfg.wave_gain), 0.8, 2.4)
        if type(saved.music_frame_on) == "boolean" then cfg.music_frame_on = saved.music_frame_on end
        if type(saved.notch_tint_on) == "boolean" then cfg.notch_tint_on = saved.notch_tint_on end
        cfg.notch_tint_depth = clamp(number(saved.notch_tint_depth, cfg.notch_tint_depth), 0, 100)
        cfg.music_frame_sides = math.floor(clamp(number(saved.music_frame_sides, cfg.music_frame_sides), 0, 1))
        cfg.music_frame_sens = clamp(number(saved.music_frame_sens, cfg.music_frame_sens), 0.3, 3.0)
        cfg.music_frame_hgt = math.floor(clamp(number(saved.music_frame_hgt, cfg.music_frame_hgt), 10, 120))
        cfg.music_frame_blend = math.floor(clamp(number(saved.music_frame_blend, cfg.music_frame_blend), 0, 100))
        cfg.music_frame_cols = math.floor(clamp(number(saved.music_frame_cols, cfg.music_frame_cols), 6, 48))
        cfg.notch_clock_h = math.floor(clamp(number(saved.notch_clock_h, cfg.notch_clock_h), 22, 96))
        if type(saved.bar_show_date) == "boolean" then cfg.bar_show_date = saved.bar_show_date end
        if type(saved.bar_show_lunar) == "boolean" then cfg.bar_show_lunar = saved.bar_show_lunar end
        if type(saved.bar_show_weekday) == "boolean" then cfg.bar_show_weekday = saved.bar_show_weekday end
        if type(saved.bar_show_secs) == "boolean" then cfg.bar_show_secs = saved.bar_show_secs end
        if type(saved.bar_show_cpu) == "boolean" then cfg.bar_show_cpu = saved.bar_show_cpu end
        if type(saved.bar_show_mem) == "boolean" then cfg.bar_show_mem = saved.bar_show_mem end
        if type(saved.bar_show_gpu) == "boolean" then cfg.bar_show_gpu = saved.bar_show_gpu end
        if type(saved.bar_show_net) == "boolean" then cfg.bar_show_net = saved.bar_show_net end
        if type(saved.bar_show_countdown) == "boolean" then cfg.bar_show_countdown = saved.bar_show_countdown end
        if type(saved.bar_show_todo) == "boolean" then cfg.bar_show_todo = saved.bar_show_todo end
        if type(saved.desk_cd_on) == "boolean" then cfg.desk_cd_on = saved.desk_cd_on end
        if type(saved.desk_cd_compact) == "boolean" then cfg.desk_cd_compact = saved.desk_cd_compact end
        cfg.desk_cd_x = math.floor(clamp(number(saved.desk_cd_x, cfg.desk_cd_x), -1, 16384))
        cfg.desk_cd_y = math.floor(clamp(number(saved.desk_cd_y, cfg.desk_cd_y), -1, 16384))
        if type(saved.desk_wx_on) == "boolean" then cfg.desk_wx_on = saved.desk_wx_on end
        if type(saved.desk_wx_compact) == "boolean" then cfg.desk_wx_compact = saved.desk_wx_compact end
        cfg.desk_wx_x = math.floor(clamp(number(saved.desk_wx_x, cfg.desk_wx_x), -1, 16384))
        cfg.desk_wx_y = math.floor(clamp(number(saved.desk_wx_y, cfg.desk_wx_y), -1, 16384))
        if type(saved.kc_on) == "boolean" then cfg.kc_on = saved.kc_on end
        if type(saved.kc_pinned) == "boolean" then cfg.kc_pinned = saved.kc_pinned end
        cfg.kc_style = math.floor(clamp(number(saved.kc_style, cfg.kc_style), 0, 3))
        cfg.kc_mode = math.floor(clamp(number(saved.kc_mode, cfg.kc_mode), 0, 1))
        cfg.kc_scale = math.floor(clamp(number(saved.kc_scale, cfg.kc_scale), 70, 180))
        cfg.kc_timeout = math.floor(clamp(number(saved.kc_timeout, cfg.kc_timeout), 1, 5))
        cfg.kc_x = math.floor(clamp(number(saved.kc_x, cfg.kc_x), -3, 16384))
        cfg.kc_y = math.floor(clamp(number(saved.kc_y, cfg.kc_y), -2, 16384))
        if type(saved.bar_order) == "table" then cfg.bar_order = normalize_bar_order(saved.bar_order) end
        cfg.bar_font_size = clamp(number(saved.bar_font_size, cfg.bar_font_size), 12, 26)
        cfg.notch_clock_h = math.max(cfg.notch_clock_h, math.floor(cfg.bar_font_size + 0.5) + 10)
        cfg.bar_num_style = math.floor(clamp(number(saved.bar_num_style, cfg.bar_num_style), 0, 3))
        cfg.bar_num_weight = math.floor(clamp(number(saved.bar_num_weight, cfg.bar_num_weight), 70, 145))
        cfg.lock_blur = clamp(number(saved.lock_blur, cfg.lock_blur), 0, 120)
        if type(saved.lock_12h) == "boolean" then cfg.lock_12h = saved.lock_12h end
        if type(saved.lock_ampm) == "boolean" then cfg.lock_ampm = saved.lock_ampm end
        if type(saved.lock_media) == "boolean" then cfg.lock_media = saved.lock_media end
        if type(saved.lock_secs) == "boolean" then cfg.lock_secs = saved.lock_secs end
        if type(saved.lock_power) == "boolean" then cfg.lock_power = saved.lock_power end
        cfg.lock_px = math.floor(clamp(number(saved.lock_px, cfg.lock_px), 80, 240))
        cfg.lock_date = math.floor(clamp(number(saved.lock_date, cfg.lock_date), 0, 3))
        cfg.lock_mask = math.floor(clamp(number(saved.lock_mask, cfg.lock_mask), 0, 3))
        cfg.lock_pal = math.floor(clamp(number(saved.lock_pal, cfg.lock_pal), 0, 4))
        --  Existing configs stored whole minutes; keep those as a fallback
        --  for one load, then write seconds.
        local lock_s = tonumber(saved.idle_lock_seconds)
        if lock_s == nil then lock_s = (tonumber(saved.idle_lock_minutes) or 0) * 60 end
        local off_s = tonumber(saved.idle_off_seconds)
        if off_s == nil then off_s = (tonumber(saved.idle_off_minutes) or 0) * 60 end
        cfg.idle_lock_seconds = math.floor(clamp(lock_s, 0, 7200))
        cfg.idle_off_seconds = math.floor(clamp(off_s, 0, 7200))
        cfg.drawer_motion = math.floor(clamp(number(saved.drawer_motion, cfg.drawer_motion), 0, 200))
        cfg.drawer_neck = math.floor(clamp(number(saved.drawer_neck, cfg.drawer_neck), 0, 200))
        cfg.drawer_pop = math.floor(clamp(number(saved.drawer_pop, cfg.drawer_pop), 0, 200))
        if type(saved.frame_wave_on) == "boolean" then cfg.frame_wave_on = saved.frame_wave_on end
        cfg.frame_wave_strength = math.floor(clamp(number(saved.frame_wave_strength, cfg.frame_wave_strength), 0, 200))
        cfg.frame_wave_speed = math.floor(clamp(number(saved.frame_wave_speed, cfg.frame_wave_speed), 0, 200))
        if type(saved.edge_wave_on) == "boolean" then cfg.edge_wave_on = saved.edge_wave_on end
        cfg.edge_wave_height = math.floor(clamp(number(saved.edge_wave_height, cfg.edge_wave_height), 2, 28))
        cfg.edge_wave_speed = math.floor(clamp(number(saved.edge_wave_speed, cfg.edge_wave_speed), 20, 200))
        cfg.slider_fill = math.floor(clamp(number(saved.slider_fill, cfg.slider_fill), 0, 4))
        cfg.glass_preset_i = math.floor(clamp(number(saved.glass_preset_i, cfg.glass_preset_i), -1, 5))
        if type(saved.weather_city) == "string" then
            cfg.weather_city = saved.weather_city:gsub("^%s+", ""):gsub("%s+$", "")
        end

        text.weather_city = cfg.weather_city
        text.font_family = cfg.font_family
        text.font_choice = cfg.font_family
        text.wallpaper = cfg.wallpaper
        text.wallpaper_dir = cfg.wallpaper_dir
        text.wall_name = cfg.wallpaper:match("([^/]+)$") or ""
        fact.wall_auto = cfg.wallpaper_auto
        fact.wall_minutes = cfg.wallpaper_minutes
        fact.wall_transition = cfg.wallpaper_transition
        fact.wall_transition_ms = cfg.wallpaper_transition_ms
        fact.wall_transition_count = #WALL_TRANSITIONS
        text.wall_transition_name = WALL_TRANSITIONS[cfg.wallpaper_transition + 1] or "off"
        fact.snd_on = cfg.snd_on
        fact.nt_pos = cfg.nt_pos
        fact.nt_drift = cfg.nt_drift
        fact.nt_snd_on = cfg.nt_snd_on
        fact.nt_sound = cfg.nt_sound
        fact.nt_dnd = cfg.nt_dnd
        fact.nt_secs = cfg.nt_secs
        fact.wall_remain = cfg.wallpaper_auto and cfg.wallpaper_minutes or 0
        text.wall_next = cfg.wallpaper_auto
            and string.format("Next in %d min", cfg.wallpaper_minutes)
            or "Auto rotation off"
        fact.glass_on = cfg.glass_on
        fact.glass_mix = cfg.glass_mix
        fact.glass_bend = cfg.glass_bend
        fact.glass_shine = cfg.glass_shine
        fact.glass_frost_auto = cfg.glass_frost_auto
        fact.glass_color_tint = cfg.glass_color_tint
        fact.glass_shadow_amt = cfg.glass_shadow_amt
        fact.glass_refr = cfg.glass_refr
        fact.glass_disp = cfg.glass_disp
        fact.glass_dome = cfg.glass_dome
        fact.glass_milk = cfg.glass_milk
        fact.glass_smoke = cfg.glass_smoke
        fact.glass_vivid = cfg.glass_vivid
        fact.glass_mirror = cfg.glass_mirror
        fact.glass_highlight = cfg.glass_highlight
        fact.glass_ripple = cfg.glass_ripple
        fact.glass_border = cfg.glass_border
        fact.panel_gradient = cfg.panel_gradient
        fact.panel_gradient_strength = cfg.panel_gradient_strength
        fact.panel_water_on = cfg.panel_water_on
        fact.panel_water_style = cfg.panel_water_style
        fact.panel_water_strength = cfg.panel_water_strength
        fact.panel_water_speed = cfg.panel_water_speed
        fact.panel_water_color_mix = cfg.panel_water_color_mix
        fact.panel_water_pointer = cfg.panel_water_pointer
        fact.pw_caustic_scale = cfg.pw_caustic_scale
        fact.pw_caustic_sharp = cfg.pw_caustic_sharp
        fact.pw_caustic_ripple = cfg.pw_caustic_ripple
        fact.pw_rip_rate = cfg.pw_rip_rate
        fact.pw_rip_rings = cfg.pw_rip_rings
        fact.pw_rip_gloss = cfg.pw_rip_gloss
        fact.pw_drop_size = cfg.pw_drop_size
        fact.pw_drop_density = cfg.pw_drop_density
        fact.pw_drop_trails = cfg.pw_drop_trails
        fact.glass_tint = cfg.glass_tint
        fact.glass_frost = cfg.glass_frost
        fact.glass_edge = cfg.glass_edge
        fact.wave_gain = cfg.wave_gain
        fact.music_frame_on = cfg.music_frame_on
        fact.notch_tint_on = cfg.notch_tint_on
        fact.notch_tint_depth = cfg.notch_tint_depth
        fact.music_frame_sides = cfg.music_frame_sides
        fact.music_frame_sens = cfg.music_frame_sens
        fact.music_frame_hgt = cfg.music_frame_hgt
        fact.music_frame_blend = cfg.music_frame_blend
        fact.music_frame_cols = cfg.music_frame_cols
        fact.notch_clock_h = cfg.notch_clock_h
        fact.bar_show_date = cfg.bar_show_date
        fact.bar_show_lunar = cfg.bar_show_lunar
        fact.bar_show_weekday = cfg.bar_show_weekday
        fact.bar_show_secs = cfg.bar_show_secs
        fact.bar_show_cpu = cfg.bar_show_cpu
        fact.bar_show_mem = cfg.bar_show_mem
        fact.bar_show_gpu = cfg.bar_show_gpu
        fact.bar_show_net = cfg.bar_show_net
        fact.bar_show_countdown = cfg.bar_show_countdown
        fact.bar_show_todo = cfg.bar_show_todo
        fact.desk_cd_on = cfg.desk_cd_on
        fact.desk_cd_compact = cfg.desk_cd_compact
        fact.desk_cd_x = cfg.desk_cd_x
        fact.desk_cd_y = cfg.desk_cd_y
        fact.desk_wx_on = cfg.desk_wx_on
        fact.desk_wx_compact = cfg.desk_wx_compact
        fact.desk_wx_x = cfg.desk_wx_x
        fact.desk_wx_y = cfg.desk_wx_y
        fact.kc_on = cfg.kc_on
        fact.kc_pinned = cfg.kc_pinned
        fact.kc_style = cfg.kc_style
        fact.kc_mode = cfg.kc_mode
        fact.kc_scale = cfg.kc_scale
        fact.kc_timeout = cfg.kc_timeout
        fact.kc_x = cfg.kc_x
        fact.kc_y = cfg.kc_y
        fact.bar_font_size = cfg.bar_font_size
        fact.bar_num_style = cfg.bar_num_style
        fact.bar_num_weight = cfg.bar_num_weight
        sync_bar_order()
        center.refresh_bar_date()
        center.refresh_sys()
        fact.lock_blur = cfg.lock_blur
        fact.lock_12h = cfg.lock_12h
        fact.lock_ampm = cfg.lock_ampm
        fact.lock_media = cfg.lock_media
        fact.lock_secs = cfg.lock_secs
        fact.lock_power = cfg.lock_power
        fact.lock_px = cfg.lock_px
        fact.lock_date = cfg.lock_date
        fact.lock_mask = cfg.lock_mask
        fact.lock_pal = cfg.lock_pal
        fact.idle_lock_seconds = cfg.idle_lock_seconds
        fact.idle_off_seconds = cfg.idle_off_seconds
        fact.idle_lock_i = idle_index(cfg.idle_lock_seconds)
        fact.idle_off_i = idle_index(cfg.idle_off_seconds)
        text.idle_lock_t = idle_words(cfg.idle_lock_seconds)
        text.idle_off_t = idle_words(cfg.idle_off_seconds)
        fact.drawer_motion = cfg.drawer_motion
        fact.drawer_neck = cfg.drawer_neck
        fact.drawer_pop = cfg.drawer_pop
        fact.frame_wave_on = cfg.frame_wave_on
        fact.frame_wave_strength = cfg.frame_wave_strength
        fact.frame_wave_speed = cfg.frame_wave_speed
        fact.edge_wave_on = cfg.edge_wave_on
        fact.edge_wave_height = cfg.edge_wave_height
        fact.edge_wave_speed = cfg.edge_wave_speed
        fact.slider_fill = cfg.slider_fill
        fact.glass_preset_i = cfg.glass_preset_i
    end

    local save_pending, save_running = nil, false
    local save_waiters = {}
    local flush_save
    local function save(done)
        local payload = {
            v = 6,
            weather_city = tostring(text.weather_city or cfg.weather_city or ""),
            font_family = tostring(cfg.font_family or text.font_family or "Space Grotesk"),
            wallpaper = tostring(text.wallpaper or ""),
            wallpaper_dir = tostring(text.wallpaper_dir or ""),
            wallpaper_auto = truthy(fact.wall_auto),
            wallpaper_minutes = number(fact.wall_minutes, 5),
            wallpaper_transition = number(fact.wall_transition, WALL_TRANSITION_DEFAULT),
            wallpaper_transition_ms = number(fact.wall_transition_ms, WALL_TRANSITION_MS),
            snd_on = truthy(fact.snd_on),
            nt_pos = number(fact.nt_pos, 1),
            nt_drift = truthy(fact.nt_drift),
            nt_snd_on = truthy(fact.nt_snd_on),
            nt_sound = number(fact.nt_sound, 1),
            nt_dnd = truthy(fact.nt_dnd),
            nt_secs = number(fact.nt_secs, 6),
            palette = cfg.palette,
            glass_on = truthy(fact.glass_on),
            glass_mix = number(fact.glass_mix, 100),
            glass_bend = truthy(fact.glass_bend),
            glass_shine = truthy(fact.glass_shine),
            glass_frost_auto = truthy(fact.glass_frost_auto),
            glass_color_tint = number(fact.glass_color_tint, 22),
            glass_shadow_amt = number(fact.glass_shadow_amt, 24),
            glass_refr = number(fact.glass_refr, 1),
            glass_disp = number(fact.glass_disp, 1),
            glass_dome = number(fact.glass_dome, 0),
            glass_milk = number(fact.glass_milk, 0),
            glass_smoke = number(fact.glass_smoke, 0),
            glass_vivid = number(fact.glass_vivid, 1.18),
            glass_mirror = number(fact.glass_mirror, 1),
            glass_highlight = number(fact.glass_highlight, 1),
            glass_ripple = number(fact.glass_ripple, 1),
            glass_border = number(fact.glass_border, 0),
            panel_gradient = number(fact.panel_gradient, 0),
            panel_gradient_strength = number(fact.panel_gradient_strength, 55),
            panel_water_on = truthy(fact.panel_water_on),
            panel_water_style = math.floor(clamp(number(fact.panel_water_style, 0), 0, 2)),
            panel_water_strength = number(fact.panel_water_strength, 42),
            panel_water_speed = number(fact.panel_water_speed, 100),
            panel_water_color_mix = number(fact.panel_water_color_mix, 50),
            panel_water_pointer = number(fact.panel_water_pointer, 50),
            pw_caustic_scale = number(fact.pw_caustic_scale, 100),
            pw_caustic_sharp = number(fact.pw_caustic_sharp, 55),
            pw_caustic_ripple = number(fact.pw_caustic_ripple, 55),
            pw_rip_rate = number(fact.pw_rip_rate, 100),
            pw_rip_rings = number(fact.pw_rip_rings, 60),
            pw_rip_gloss = number(fact.pw_rip_gloss, 65),
            pw_drop_size = number(fact.pw_drop_size, 100),
            pw_drop_density = number(fact.pw_drop_density, 60),
            pw_drop_trails = number(fact.pw_drop_trails, 65),
            glass_tint = number(fact.glass_tint, 58),
            glass_frost = number(fact.glass_frost, 100),
            glass_edge = number(fact.glass_edge, 34),
            wave_gain = number(fact.wave_gain, 1.4),
            music_frame_on = truthy(fact.music_frame_on),
            notch_tint_on = truthy(fact.notch_tint_on),
            notch_tint_depth = number(fact.notch_tint_depth, 55),
            music_frame_sides = number(fact.music_frame_sides, 1),
            music_frame_sens = number(fact.music_frame_sens, 1),
            music_frame_hgt = number(fact.music_frame_hgt, 50),
            music_frame_blend = number(fact.music_frame_blend, 100),
            music_frame_cols = number(fact.music_frame_cols, 12),
            notch_clock_h = number(fact.notch_clock_h, 56),
            bar_show_date = truthy(fact.bar_show_date),
            bar_show_lunar = truthy(fact.bar_show_lunar),
            bar_show_weekday = truthy(fact.bar_show_weekday),
            bar_show_secs = truthy(fact.bar_show_secs),
            bar_show_cpu = truthy(fact.bar_show_cpu),
            bar_show_mem = truthy(fact.bar_show_mem),
            bar_show_gpu = truthy(fact.bar_show_gpu),
            bar_show_net = truthy(fact.bar_show_net),
            bar_show_countdown = truthy(fact.bar_show_countdown),
            bar_show_todo = truthy(fact.bar_show_todo),
            desk_cd_on = truthy(fact.desk_cd_on),
            desk_cd_compact = truthy(fact.desk_cd_compact),
            desk_cd_x = math.floor(number(fact.desk_cd_x, -1)),
            desk_cd_y = math.floor(number(fact.desk_cd_y, -1)),
            desk_wx_on = truthy(fact.desk_wx_on),
            desk_wx_compact = truthy(fact.desk_wx_compact),
            desk_wx_x = math.floor(number(fact.desk_wx_x, -1)),
            desk_wx_y = math.floor(number(fact.desk_wx_y, -1)),
            kc_on = truthy(fact.kc_on),
            kc_pinned = truthy(fact.kc_pinned),
            kc_style = math.floor(clamp(number(fact.kc_style, 0), 0, 3)),
            kc_mode = math.floor(clamp(number(fact.kc_mode, 0), 0, 1)),
            kc_scale = math.floor(clamp(number(fact.kc_scale, 100), 70, 180)),
            kc_timeout = math.floor(clamp(number(fact.kc_timeout, 2), 1, 5)),
            kc_x = math.floor(clamp(number(fact.kc_x, -1), -3, 16384)),
            kc_y = math.floor(clamp(number(fact.kc_y, -1), -2, 16384)),
            bar_order = normalize_bar_order(cfg.bar_order),
            bar_font_size = number(fact.bar_font_size, 18),
            bar_num_style = math.floor(clamp(number(fact.bar_num_style, 1), 0, 3)),
            bar_num_weight = math.floor(clamp(number(fact.bar_num_weight, 105), 70, 145)),
            lock_blur = number(fact.lock_blur, 36),
            lock_12h = truthy(fact.lock_12h),
            lock_ampm = truthy(fact.lock_ampm),
            lock_media = truthy(fact.lock_media),
            lock_secs = truthy(fact.lock_secs),
            lock_power = truthy(fact.lock_power),
            lock_px = number(fact.lock_px, 200),
            lock_date = number(fact.lock_date, 0),
            lock_mask = number(fact.lock_mask, 0),
            lock_pal = number(fact.lock_pal, 1),
            idle_lock_seconds = number(fact.idle_lock_seconds, 0),
            idle_off_seconds = number(fact.idle_off_seconds, 0),
            drawer_motion = number(fact.drawer_motion, 100),
            drawer_neck = number(fact.drawer_neck, 100),
            drawer_pop = number(fact.drawer_pop, 100),
            frame_wave_on = truthy(fact.frame_wave_on),
            frame_wave_strength = number(fact.frame_wave_strength, 100),
            frame_wave_speed = number(fact.frame_wave_speed, 100),
            edge_wave_on = truthy(fact.edge_wave_on),
            edge_wave_height = math.floor(clamp(number(fact.edge_wave_height, 10), 2, 28)),
            edge_wave_speed = math.floor(clamp(number(fact.edge_wave_speed, 100), 20, 200)),
            slider_fill = number(fact.slider_fill, 0),
            glass_preset_i = number(fact.glass_preset_i, 0),
        }
        --  One writer at a time, latest snapshot wins.  A wallpaper apply and
        --  the colour read that follows it both save; without this queue a
        --  slower earlier write could put the old picture back in config.json.
        save_pending = payload
        if done then save_waiters[#save_waiters + 1] = done end
        flush_save()
    end

    flush_save = function()
        if save_running or not save_pending then return end
        local payload = save_pending
        save_pending = nil
        save_running = true
        local waiters = save_waiters
        save_waiters = {}
        local cmd = 'mkdir -p "$HOME/.config/pleamar-shell" 2>/dev/null; printf %s '
            .. sq(json.encode(payload)) .. ' > "$HOME/.config/pleamar-shell/config.json"'
        local wrote, err = pcall(run, "sh", { "-c", cmd }, function(_, code)
            save_running = false
            if save_pending then
                --  A newer snapshot arrived while this one was writing: it
                --  goes next, and the callbacks wait for the real last write.
                for _, cb in ipairs(save_waiters) do waiters[#waiters + 1] = cb end
                save_waiters = waiters
            else
                for _, cb in ipairs(waiters) do cb(code) end
            end
            flush_save()
        end)
        if not wrote then
            save_running = false
            log("config could not be saved: " .. tostring(err))
            for _, cb in ipairs(waiters) do cb(1) end
            flush_save()
        end
    end

    local kc_want
    apply(cfg)
    pcall(run, "sh", { "-c", READ }, function(out, code)
        if code == 0 and out and out ~= "" then
            local ok, saved = pcall(json.decode, out)
            if ok and type(saved) == "table" then
                apply(saved)
            else
                log("config.json could not be parsed; using defaults")
            end
        end
        fact.desk_cd_ready = true
        fact.desk_wx_ready = true
        if truthy(fact.desk_wx_on) then center.refresh_weather(false) end
        if kc_want then kc_want() end
        save()
    end)

    --  Where this checkout lives, for helpers and the lock scene.
    --  Read natively via Pleamar's `env` service, falling back to `sh` only if unavailable.
    local shell_root = ""
    do
        local ok, v = pcall(sys.ask, "env", "PLEAMAR_SHELL_ROOT")
        if ok and type(v) == "string" and v ~= "" then
            shell_root = v:gsub("%s+$", "")
        end
    end
    center.start(function() return shell_root end)
    if shell_root == "" then
        run("sh", { "-c", 'printf %s "${PLEAMAR_SHELL_ROOT:-}"' }, function(out)
            if out then shell_root = tostring(out):gsub("%s+$", "") end
            center.refresh_root()
            if kc_want then kc_want() end
        end)
    end

    --  Zero-latency native audio via Pleamar's built-in 48-voice mixer
    --  (`services: "sound"`).  Preloads panel.wav and plays directly with subtle
    --  pitch/pan variation; falls back to a synthesized water-droplet tone or
    --  pw-play only if the native mixer or asset is unavailable.
    if type(sound) == "table" and sound.load then
        pcall(sound.load, "sfx/panel.wav")
    end
    local last_snd = 0
    local function play_panel_sound()
        if not truthy(fact.snd_on) then return end
        local now = os.clock()
        if now - last_snd < 0.045 then return end
        last_snd = now
        local pan = 0
        if type(mouse) == "table" and type(mouse.x) == "number" then
            pan = clamp((mouse.x - 960) / 960 * 0.25, -0.25, 0.25)
        end
        local pitch = 0.97 + math.random() * 0.06
        if type(sound) == "table" then
            if sound.play and pcall(sound.play, "sfx/panel.wav", { volume = 0.5, pitch = pitch, pan = pan }) then
                return
            end
            if sound.tone and pcall(sound.tone, { wave = "sine", freq = 720 * pitch, to = 1040 * pitch, ms = 34, attack = 3, release = 28, volume = 0.14, pan = pan }) then
                return
            end
        end
        if shell_root == "" then return end
        run("sh", { "-c", "pw-play --volume 0.5 " .. sq(shell_root .. "/assets/panel.wav") .. " >/dev/null 2>&1" }, function(_, code)
            if code ~= 0 then log("panel sound could not play") end
        end)
    end

    --  ── wallpaper ──────────────────────────────────────────────────────
    --  bin/pleamar-wall selects skwd-wall v2 when its daemon is available
    --  (swaybg only as a fallback), and bin/pleamar-colors reads the
    --  palette: set the picture, then recolour the bar, panels and launcher
    --  from its primary, exactly where the old aqua/azure lived.
    local function shq(v)
        return "'" .. tostring(v):gsub("'", "'\\''") .. "'"
    end

    --  ── idle ────────────────────────────────────────────────────────────
    --  swayidle owns the waiting; this only starts it with the two timers.
    --  There is no suspend timer: 0 is Never, and that is the whole contract.
    local idle_gen = 0
    local function apply_idle()
        if shell_root == "" then return end
        idle_gen = idle_gen + 1
        local mine = idle_gen
        after(250, function()
            if mine ~= idle_gen then return end
            local lock = math.floor(clamp(number(fact.idle_lock_seconds, 0), 0, 7200))
            local off = math.floor(clamp(number(fact.idle_off_seconds, 0), 0, 7200))
            local cmd = shq(shell_root .. "/bin/pleamar-idle") .. " " .. lock .. " " .. off
            run("sh", { "-c", cmd }, function(_, code)
                if code ~= 0 then log("idle timers could not be applied") end
            end)
        end)
    end
    after(1200, apply_idle)
    --  Keep the lock scene warm so its wallpaper is ready before the first
    --  lock; it draws nothing until `locked` is true.
    after(1500, function()
        if shell_root == "" then return end
        run("sh", { "-c", shq(shell_root .. "/bin/pleamar-lock") .. " ensure" }, function(_, code)
            if code ~= 0 then log("lock scene could not start") end
        end)
    end)
    local function basename(v)
        return tostring(v or ""):match("([^/]+)$") or ""
    end

    local wall_files = {}
    local wall_thumbs = {}
    local wall_token, thumb_token, color_token = 0, 0, 0
    local wall_sync_running, wall_sync_hold_until, wall_recover_next_at = false, 0, 0
    local show_wall_page, refresh_wallpapers, set_wallpaper, recolor
    local reset_wall_countdown, update_wall_next, start_wallpaper
    local adopt_wallpaper, sync_wallpaper, recover_wallpapers

    local THUMB_SCRIPT = table.concat({
        'cache="$HOME/.cache/pleamar-shell/wallpapers"',
        'mkdir -p "$cache" || exit 1',
        'for f in "$@"; do',
        '  [ -f "$f" ] || continue',
        '  st=$(stat -Lc "%s:%Y:%Z:%i" -- "$f" 2>/dev/null || true)',
        '  h=$(printf "%s|%s" "$f" "$st" | md5sum | cut -c1-16)',
        '  out="$cache/$h.jpg"',
        '  if [ ! -s "$out" ]; then',
        '    tmp="$cache/.tmp.$$.$h.jpg"',
        '    if magick "$f[0]" -auto-orient -thumbnail 352x198^ -gravity center -extent 352x198 -quality 86 "$tmp" >/dev/null 2>&1; then',
        '      mv -f "$tmp" "$out" >/dev/null 2>&1 || rm -f "$tmp"',
        '    else',
        '      rm -f "$tmp"',
        '    fi',
        '  fi',
        '  [ -s "$out" ] && printf "%s\\t%s\\n" "$out" "$f"',
        'done',
    }, "\n")

    local function recolor_now(path)
        color_token = color_token + 1
        local token = color_token
        if shell_root == "" then return end
        local cmd = shq(shell_root .. "/bin/pleamar-colors") .. " " .. shq(path) .. " 2>/dev/null"
        run("sh", { "-c", cmd }, function(out, code)
            if token ~= color_token or tostring(text.wallpaper or "") ~= path then return end
            if code ~= 0 or not out or out == "" then
                log("wallpaper colours could not be read: " .. tostring(path))
                return
            end
            local ok, pal = pcall(json.decode, out)
            if ok and type(pal) == "table" then
                set_palette(pal)
                write_palette(pal)
                save()
            else
                log("wallpaper colours were not JSON")
            end
        end)
    end
    recolor = recolor_now

    show_wall_page = function()
        local page = math.floor(clamp(number(fact.wp_page, 0), 0, 100000))
        local start = page * 9
        local picked = {}
        for i = start + 1, math.min(start + 9, #wall_files) do
            picked[#picked + 1] = wall_files[i]
        end
        if #picked == 0 then
            model.wp_rows = {}
            return
        end
        thumb_token = thumb_token + 1
        local token = thumb_token
        local args = { "-c", THUMB_SCRIPT, "pleamar-thumbs" }
        for _, p in ipairs(picked) do args[#args + 1] = p end
        run("sh", args, function(out, code)
            if token ~= thumb_token then return end
            if code ~= 0 or not out then
                log("wallpaper thumbnails could not be made")
                return
            end
            local thumbs = {}
            for line in string.gmatch(out, "[^\n]+") do
                local t, p = line:match("^([^\t]+)\t(.+)$")
                if t and p then
                    thumbs[p] = t
                    wall_thumbs[p] = t
                end
            end
            local rows = {}
            for _, p in ipairs(picked) do
                rows[#rows + 1] = {
                    thumb = thumbs[p] or "",
                    name = basename(p),
                    path = p,
                    cur = p == tostring(text.wallpaper or ""),
                }
            end
            model.wp_rows = rows
        end)
    end

    recover_wallpapers = function()
        local now = os.time()
        if now < wall_recover_next_at then return end
        wall_recover_next_at = now + 30
        refresh_wallpapers(true)
    end

    start_wallpaper = function(path)
        if shell_root == "" then
            log("started without PLEAMAR_SHELL_ROOT; external wallpaper is unavailable")
            return
        end
        local helper = shell_root .. "/bin/pleamar-wall"
        local at = math.floor(clamp(cfg.wallpaper_transition, 0, #WALL_TRANSITIONS - 1))
        local shader = at > 0 and WALL_TRANSITIONS[at + 1] or ""
        local ms = math.floor(clamp(cfg.wallpaper_transition_ms, 50, 2000))
        local cmd = "PLEAMAR_WALL_SHADER=" .. shq(shader)
            .. " PLEAMAR_WALL_TRANSITION_MS=" .. tostring(ms)
            .. " " .. shq(helper) .. " " .. shq(path)
        run("sh", { "-c", cmd }, function(_, code)
            if tostring(text.wallpaper or "") ~= path then return end
            if code ~= 0 then
                log("wallpaper backend could not start; wallpaper unchanged")
                --  Exit 2 means `path` no longer exists on disk (e.g. the
                --  folder was reorganized while the shell stayed up).  Rescan
                --  so desktop, auto-rotation and lockscreen recover cleanly.
                if code == 2 then recover_wallpapers() end
                return
            end
            --  Do not recolour the shell for a picture the backend rejected:
            --  that left the settings/panel palette ahead of the desktop.
            recolor(path)
        end)
    end

    set_wallpaper = function(path, persist)
        path = tostring(path or "")
        if path == "" then return end
        --  A transition can lag `wall.outputs` by a frame or two.  Do not let
        --  the sync watcher mistake the old picture for an external change
        --  while our own apply is in flight.
        wall_sync_hold_until = os.time() + 3
        text.wallpaper = path
        text.wall_name = basename(path)
        cfg.wallpaper = path
        if persist then save() end
        show_wall_page()
        if truthy(fact.wall_auto) and reset_wall_countdown then reset_wall_countdown() end
        start_wallpaper(path)
    end

    --  A picture chosen in skwd's own picker (or applied by skwd-helm) is an
    --  external change: adopt it into the same state the settings grid reads,
    --  persist it, and run the one colour job.  Never apply it again here.
    adopt_wallpaper = function(path)
        path = tostring(path or "")
        if path == "" or path == tostring(text.wallpaper or "") then return end
        text.wallpaper = path
        text.wall_name = basename(path)
        cfg.wallpaper = path
        save()
        show_wall_page()
        recolor(path)
        if truthy(fact.wall_auto) and reset_wall_countdown then reset_wall_countdown() end
    end

    --  Poll the backend rather than subscribing to skwd events: the shell's
    --  process model already uses short `sh` commands, and a missed event must
    --  not leave the settings page showing a different picture forever.
    sync_wallpaper = function()
        if shell_root == "" or wall_sync_running then return end
        if not screen_active() then return end
        if os.time() < wall_sync_hold_until then return end
        wall_sync_running = true
        local helper = shell_root .. "/bin/pleamar-wall"
        local cur = tostring(text.wallpaper or "")
        local cmd = shq(helper) .. " ensure"
        if cur ~= "" then cmd = cmd .. " " .. shq(cur) end
        cmd = cmd .. " 2>/dev/null"
        --  `ensure` also revives skwd's static renderer (or swaybg) when a
        --  monitor power cycle left no background layer.
        run("sh", { "-c", cmd }, function(out, code)
            if code ~= 0 then
                wall_sync_running = false
                --  Exit 11: backend has a connected output but no live static
                --  wallpaper and neither its record nor `cur` exists on disk.
                if code == 11 then recover_wallpapers() end
                return
            end
            local path = tostring(out or ""):gsub("%s+$", "")
            if path == "" or path == tostring(text.wallpaper or "") then
                wall_sync_running = false
                return
            end
            --  An external skwd apply does not go through our apply path:
            --  drop the old swaybg layer before the colours and settings move.
            run("sh", { "-c", shq(helper) .. " stop-swaybg 2>/dev/null" }, function()
                wall_sync_running = false
                if path == tostring(text.wallpaper or "") then return end
                adopt_wallpaper(path)
            end)
        end)
    end
    after(1000, sync_wallpaper)
    every(5000, sync_wallpaper)

    refresh_wallpapers = function(prune)
        wall_token = wall_token + 1
        local token = wall_token
        local dir_arg = tostring(cfg.wallpaper_dir or "")
        local lines = {
            'dir=' .. shq(dir_arg),
            '[ -n "$dir" ] || dir="$HOME/Pictures/Wallpapers"',
            'dir="${dir%/}"',
            '[ -n "$dir" ] || dir="/"',
            'printf "__DIR__\\t%s\\n" "$dir"',
            'find "$dir" -maxdepth 1 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" -o -iname "*.gif" -o -iname "*.avif" \\) -print | sort',
        }
        if prune then
            local prune_lines = {
                'cache="$HOME/.cache/pleamar-shell/wallpapers"',
                'if [ -d "$dir" ] && [ -d "$cache" ] && command -v python3 >/dev/null 2>&1; then',
                '  python3 - "$dir" "$cache" <<"__PY__"',
                'import hashlib, os, sys, time',
                'wdir, cdir = sys.argv[1], sys.argv[2]',
                'if not os.path.isdir(wdir):',
                '    sys.exit(0)',
                'exts = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".avif"}',
                'keep = set()',
                'for name in os.listdir(wdir):',
                '    if os.path.splitext(name)[1].lower() not in exts:',
                '        continue',
                '    p = os.path.join(wdir, name)',
                '    if not os.path.isfile(p):',
                '        continue',
                '    try:',
                '        st = os.stat(p)',
                '    except OSError:',
                '        continue',
                '    key = f"{p}|{st.st_size}:{st.st_mtime_ns // 1000000000}:{st.st_ctime_ns // 1000000000}:{st.st_ino}"',
                '    keep.add(hashlib.md5(key.encode()).hexdigest()[:16] + ".jpg")',
                'now = time.time()',
                'for name in os.listdir(cdir):',
                '    cp = os.path.join(cdir, name)',
                '    if not os.path.isfile(cp):',
                '        continue',
                '    if name.startswith(".tmp."):',
                '        try:',
                '            if now - os.path.getmtime(cp) > 120:',
                '                os.unlink(cp)',
                '        except OSError:',
                '            pass',
                '        continue',
                '    if name.endswith(".jpg") and name not in keep:',
                '        try:',
                '            os.unlink(cp)',
                '        except OSError:',
                '            pass',
                '__PY__',
                'fi',
            }
            for _, l in ipairs(prune_lines) do lines[#lines + 1] = l end
        end
        local script = table.concat(lines, "\n")
        run("sh", { "-c", script }, function(out, code)
            if token ~= wall_token then return end
            if code ~= 0 or not out then
                log("wallpaper folder could not be read")
                return
            end
            local dir = ""
            local files = {}
            for line in string.gmatch(out, "[^\n]+") do
                local d = line:match("^__DIR__\t(.+)$")
                if d then
                    dir = d
                elseif line:match("^/") then
                    files[#files + 1] = line
                end
            end
            wall_thumbs = {}
            wall_files = files
            text.wallpaper_dir = dir
            fact.wp_pages = math.max(1, math.ceil(#files / 9))
            if fact.wp_page >= fact.wp_pages then fact.wp_page = fact.wp_pages - 1 end
            if fact.wp_page < 0 then fact.wp_page = 0 end
            text.wall_count = #files == 0 and "No wallpapers" or (#files .. " wallpapers")

            local current = tostring(text.wallpaper or "")
            local found, at = false, 0
            for i, p in ipairs(files) do
                if p == current then found, at = true, i break end
            end
            if found then
                --  Open the picker on the page the picture in use is on, as
                --  Vitreus's picker does.
                fact.wp_page = math.floor((at - 1) / 9)
            end
            if not found then current = files[1] or "" end
            if current ~= "" then
                --  A saved path that vanished (or a fresh install) falls back
                --  to the first picture, and the picker shows the selection.
                set_wallpaper(current, true)
            else
                text.wallpaper = ""
                text.wall_name = ""
                model.wp_rows = {}
            end
            if truthy(fact.wall_auto) then reset_wall_countdown() end
        end)
    end

    --  A slideshow counts whole minutes, in the folder's sorted order.  It
    --  only starts when the picker's Auto rotate switch is on.
    reset_wall_countdown = function()
        fact.wall_remain = math.floor(clamp(number(fact.wall_minutes, 5), 1, 60))
        if update_wall_next then update_wall_next() end
    end
    update_wall_next = function()
        if not truthy(fact.wall_auto) then
            text.wall_next = "Auto rotation off"
        else
            local remain = math.max(0, math.floor(number(fact.wall_remain, 0)))
            text.wall_next = remain > 0
                and string.format("Next in %d min", remain)
                or "Next in less than a minute"
        end
    end
    local function step_wallpaper(delta)
        local n = #wall_files
        if n == 0 then return end
        local current = tostring(text.wallpaper or "")
        local at = 0
        for i, p in ipairs(wall_files) do
            if p == current then at = i break end
        end
        local idx
        if at == 0 then
            idx = delta < 0 and n or 1
        else
            idx = ((at - 1 + delta) % n + n) % n + 1
        end
        local picked = wall_files[idx]
        if picked and picked ~= current then
            fact.wp_page = math.floor((idx - 1) / 9)
            set_wallpaper(picked, true)
        end
    end
    local function next_wallpaper() step_wallpaper(1) end
    local function prev_wallpaper() step_wallpaper(-1) end
    every(60000, function()
        if not screen_active() then return end
        if not truthy(fact.wall_auto) or #wall_files == 0 then return end
        local remain = math.floor(number(fact.wall_remain, 0))
        if remain > 1 then
            fact.wall_remain = remain - 1
            update_wall_next()
        else
            next_wallpaper()
        end
    end)

    after(200, function() refresh_wallpapers() end)

    --  ── notifications ──────────────────────────────────────────────────
    --  Pleamar is the org.freedesktop.Notifications server.  The logic keeps
    --  its own history and decides when a toast is shown; the service keeps
    --  the live record so actions can be invoked.
    local NT_SOUNDS = {
        { "message-new-instant", "Message" }, { "message", "Soft" }, { "bell", "Bell" },
        { "dialog-information", "Info" }, { "complete", "Done" }, { "device-added", "Device" },
        { "alarm-clock-elapsed", "Alarm" }, { "dialog-warning", "Warning" },
    }
    local apps_by_id = {}
    local nt_hist, nt_seen, nt_seen_order, nt_queue = {}, {}, {}, {}
    local nt_now, nt_first = nil, true
    local nt_timer, nt_total, nt_left = nil, 6, 6
    local function nt_clean(v)
        return ((v or ""):gsub("<[^>]*>", ""):gsub("&amp;", "&"):gsub("&lt;", "<"):gsub("&gt;", ">"))
    end
    local function resolve_nt_meta(n)
        local raw_app = nt_clean(n.app):gsub("^%s+", ""):gsub("%s+$", "")
        local raw_icon = tostring(n.icon or "")
        local desk = tostring(n.desktop or ""):gsub("%.desktop$", ""):gsub("^%s+", ""):gsub("%s+$", "")
        local matched = nil
        if desk ~= "" then
            matched = apps_by_id[string.lower(desk)]
        end
        if not matched and raw_app ~= "" then
            matched = apps_by_id[string.lower(raw_app)]
        end
        local app_name = raw_app
        if app_name == "" then
            if matched then
                local ln = nt_clean(matched.local_name):gsub("^%s+", ""):gsub("%s+$", "")
                local nm = nt_clean(matched.name):gsub("^%s+", ""):gsub("%s+$", "")
                app_name = ln ~= "" and ln or nm
            elseif desk ~= "" then
                app_name = desk:match("([^%.]+)$") or desk
            end
        end
        if app_name == "" then app_name = "System" end
        local icon = raw_icon
        if icon == "" and matched and tostring(matched.icon or "") ~= "" then
            icon = tostring(matched.icon)
        end
        if icon == "" and tostring(n.image or "") ~= "" then
            icon = tostring(n.image)
        end
        return app_name, icon
    end
    local function nt_clock(t)
        if type(t) == "number" and t > 0 then return os.date("%H:%M", t) end
        return os.date("%H:%M")
    end
    local function nt_save_hist()
        local rows = {}
        for i = 1, math.min(#nt_hist, 8) do
            local h = nt_hist[i]
            rows[i] = { app = h.app, title = h.title, body = h.body, when = h.when, urgent = h.urgent }
        end
        model.nt_history = rows
    end
    local function nt_add_hist(n)
        local app_name = resolve_nt_meta(n)
        table.insert(nt_hist, 1, {
            id = n.id,
            app = app_name,
            title = nt_clean(n.title ~= "" and n.title or "Notification"),
            body = nt_clean(n.body),
            when = nt_clock(n.time), urgent = tostring(n.urgency) == "critical" or tostring(n.urgency) == "2",
        })
        while #nt_hist > 30 do table.remove(nt_hist) end
        fact.nt_unread = number(fact.nt_unread, 0) + 1
        nt_save_hist()
    end
    local function nt_sound(idx)
        if not truthy(fact.nt_snd_on) then return end
        local s = NT_SOUNDS[math.floor(number(idx, 1))] or NT_SOUNDS[1]
        if type(sound) == "table" and sound.play then
            if pcall(sound.play, "sfx/sounds/" .. s[1] .. ".oga", { volume = 0.72 }) then
                return
            end
        end
        if shell_root == "" then return end
        run("sh", { "-c", "pw-play --volume 0.7 " .. sq(shell_root .. "/assets/sounds/" .. s[1] .. ".oga") .. " >/dev/null 2>&1" }, function(_, code)
            if code ~= 0 then log("notification sound could not play") end
        end)
    end
    local function nt_cancel_timer()
        if nt_timer then
            cancel(nt_timer)
            nt_timer = nil
        end
    end
    local recompute_quiet
    local function nt_finish()
        local n = nt_now
        nt_cancel_timer()
        nt_now = nil
        if truthy(fact.nt_has) then fact.nt_has = false end
        fact.nt_timed = false
        fact.nt_left = 1
        text.nt_countdown = ""
        if n then pcall(sys.call, "notifications.dismiss", n.id) end
        if recompute_quiet then recompute_quiet() end
        --  The queue is pumped by the timer below; calling a timer API from
        --  the close event handler has been unreliable here.
    end
    local function nt_tick(id)
        nt_timer = nil
        if not nt_now or nt_now.id ~= id or not truthy(fact.nt_timed) then return end
        nt_left = nt_left - 0.05
        if nt_left <= 0 then
            fact.nt_left = 0
            text.nt_countdown = "0s"
            nt_finish()
            return
        end
        fact.nt_left = clamp(nt_left / nt_total, 0, 1)
        local label = tostring(math.max(1, math.ceil(nt_left))) .. "s"
        if text.nt_countdown ~= label then text.nt_countdown = label end
        nt_timer = after(50, function() nt_tick(id) end)
    end
    local function show_nt(n)
        if nt_now then table.insert(nt_queue, 1, n) return end
        nt_cancel_timer()
        nt_now = n
        fact.nt_has = true
        fact.nt_timed = false
        fact.nt_left = 1
        text.nt_countdown = ""
        local app_name, icon_path = resolve_nt_meta(n)
        fact.nt_urgent = tostring(n.urgency) == "critical" or tostring(n.urgency) == "2"
        text.nt_app = app_name:upper()
        text.nt_title = nt_clean(n.title ~= "" and n.title or "Notification")
        text.nt_body = nt_clean(n.body)
        text.nt_time = nt_clock(n.time)
        text.nt_icon = icon_path
        fact.nt_icon_on = text.nt_icon ~= ""
        fact.nt_new = number(fact.nt_new, 0) + 1
        local acts = {}
        for _, a in ipairs(n.actions or {}) do
            if a.key ~= "default" and a.label and a.label ~= "" and #acts < 3 then
                acts[#acts + 1] = { label = a.label }
            end
        end
        model.nt_actions = acts
        if truthy(fact.nt_dnd) then
            fact.nt_has = false
            nt_now = nil
            pcall(sys.call, "notifications.dismiss", n.id)
            if recompute_quiet then recompute_quiet() end
            return
        end
        if recompute_quiet then recompute_quiet() end
        nt_sound(fact.nt_sound)
        if not truthy(fact.nt_urgent) then
            nt_total = math.floor(clamp(number(fact.nt_secs, cfg.nt_secs), 2, 60))
            nt_left = nt_total
            fact.nt_timed = true
            text.nt_countdown = tostring(nt_total) .. "s"
            nt_timer = after(50, function() nt_tick(n.id) end)
        end
    end
    local function nt_pump()
        if nt_now or #nt_queue == 0 then return end
        if not screen_active() then return end
        show_nt(table.remove(nt_queue, 1))
    end
    every(100, function()
        if not nt_now and #nt_queue > 0 and screen_active() then nt_pump() end
    end)
    local nt_watch = sys.watch("notifications", function(list)
        if not list then return end
        local active_ids = {}
        local oldest = true
        for i = #list, 1, -1 do
            local n = list[i]
            active_ids[n.id] = true
            if not nt_seen[n.id] then
                nt_seen[n.id] = true
                nt_seen_order[#nt_seen_order + 1] = n.id
                nt_add_hist(n)
                if nt_first then
                    pcall(sys.call, "notifications.dismiss", n.id)   -- backlog from before login
                elseif truthy(fact.nt_dnd) or not screen_active() then
                    pcall(sys.call, "notifications.dismiss", n.id)
                else
                    nt_queue[#nt_queue + 1] = n
                end
                oldest = false
            end
        end
        --  Keep `nt_seen` bounded across long uptimes while never forgetting
        --  IDs still present in the compositor's live notification list.
        if #nt_seen_order > 256 then
            local keep = {}
            local cut = #nt_seen_order - 192
            for idx = 1, #nt_seen_order do
                local id = nt_seen_order[idx]
                if idx > cut or active_ids[id] then
                    keep[#keep + 1] = id
                else
                    nt_seen[id] = nil
                end
            end
            nt_seen_order = keep
        end
        nt_first = false
        nt_pump()
    end)
    if not nt_watch then log("the notifications service is not available") end
    pcall(sys.call, "notifications.keep", true)
    nt_save_hist()

    local function nt_set_sound_name()
        local s = NT_SOUNDS[math.floor(number(fact.nt_sound, 1))] or NT_SOUNDS[1]
        text.nt_sound_name = s[2]
    end
    nt_set_sound_name()
    after(500, function() nt_set_sound_name() end)

    --  ── quiet: the scene only runs hot while the water can move ─────────
    recompute_quiet = function()
        if not screen_active() then
            if not truthy(fact.quiet) then fact.quiet = true end
            return
        end
        local wave_wanted = truthy(fact.music_frame_on)
        local playing = wave_wanted and truthy(fact.music_on)
        local open = truthy(fact.panel_open) or truthy(fact.launch_open) or truthy(fact.center_open) or truthy(fact.nt_center) or truthy(fact.todo_open) or truthy(fact.nt_has)
        local q = (not playing) and (not open)
        if truthy(fact.quiet) ~= q then fact.quiet = q end
    end
    recompute_quiet()

    local todo_ctrl = todo.start({
        on_open = function()
            fact.panel_open = false
            fact.launch_open = false
            fact.nt_center = false
            if truthy(fact.center_open) then center.close() end
        end,
        on_state = function()
            recompute_quiet()
        end,
        play_sound = play_panel_sound,
    })

    --  A bar that appears under the pointer can receive the tail of a click
    --  meant for the window beneath it.  The scene takes its own presses only
    --  once this is true.
    after(500, function() fact.ready = true end)

    --  ── cava ────────────────────────────────────────────────────────────
    --  One line per frame: 24 bars, 0..1000.  Six groups of four, peak of the
    --  group, square-rooted so quiet mids still move the water.
    local CAVA_CONF = table.concat({
        "[general]",
        "bars = 24",
        "framerate = 60",
        "[input]",
        "method = pipewire",
        "[smoothing]",
        "noise_reduction = 10",
        "[output]",
        "method = raw",
        "raw_target = /dev/stdout",
        "data_format = ascii",
        "ascii_max_range = 1000",
        "bar_delimiter = 59",
        "frame_delimiter = 10",
    }, "\n") .. "\n"

    local cava = nil
    local cava_conf = nil
    local last_bands = { 0, 0, 0, 0, 0, 0 }
    local last_spec = {}
    for i = 0, 23 do last_spec[i] = 0 end
    --  Per-band envelope followers for the 6 wave bands.
    local peaks = { 0, 0, 0, 0, 0, 0 }
    local silence = 0

    local function set_band(k, v)
        if math.abs(v - last_bands[k]) > 0.008 then
            last_bands[k] = v
            fact["bands." .. (k - 1)] = v
        end
    end

    --  Also pass all 24 raw cava bars directly as spec.0..spec.23 for the
    --  Notches frame music visualiser (mirrors Vitreus's spec.* facts).
    local function set_spec(i, v)
        if math.abs(v - last_spec[i]) > 0.005 then
            last_spec[i] = v
            fact["spec." .. i] = v
        end
    end

    local function reset_bands()
        for k = 1, 6 do
            set_band(k, 0)
            peaks[k] = 0
        end
        for i = 0, 23 do set_spec(i, 0) end
        if truthy(fact.music_on) then fact.music_on = false end
        silence = 0
        recompute_quiet()
    end

    local function stop_cava()
        if cava then
            kill(cava, "term")
            cava = nil
        end
        reset_bands()
    end

    local function start_cava()
        if cava or not cava_conf then return end
        for k = 1, 6 do peaks[k] = 0 end
        local mine
        mine = spawn("cava", { "-p", cava_conf }, function(line)
            if cava ~= mine then return end
            local raw = {}
            for v in string.gmatch(line, "(%d+);") do
                raw[#raw + 1] = number(v, 0) / 1000
            end
            if #raw < 6 then return end

            local peak = 0
            local gain = clamp(number(fact.wave_gain, 1.4), 0.8, 2.4)

            --  Pass all 24 raw bars directly to spec.* (for the frame visualiser).
            for i = 0, 23 do
                set_spec(i, raw[i + 1] or 0)
            end

            for k = 1, 6 do
                local m = 0
                for j = (k - 1) * 4 + 1, k * 4 do
                    m = m + (raw[j] or 0)
                end
                m = m / 4
                --  Fast attack, slower tail: the peak jumps to a beat and
                --  falls by ~8% per cava frame (60 fps), about half a second.
                if m > peaks[k] then
                    peaks[k] = m
                else
                    peaks[k] = peaks[k] * 0.92
                end
                local norm = clamp(m / math.max(peaks[k], 0.035), 0, 1)
                local v = math.min(1, (norm ^ (1 / gain)) * 0.9)
                set_band(k, v)
                if v > peak then peak = v end
            end

            if peak > 0.02 then
                silence = 0
                if not truthy(fact.music_on) then
                    fact.music_on = true
                    recompute_quiet()
                end
            else
                silence = silence + 1
                --  cava runs at 60 fps.  The old threshold of 30 held the
                --  last frame for half a second after the music stopped;
                --  three silent frames (~50 ms) are enough to avoid a
                --  one-frame dropout without a visible tail.
                if silence > 3 and truthy(fact.music_on) then
                    for k = 1, 6 do set_band(k, 0) end
                    fact.music_on = false
                    recompute_quiet()
                end
            end
        end, function()
            if cava == mine then cava = nil end
        end)
        cava = mine
    end

    local folder = sys.ask("files.folder")
    if folder and folder ~= "" then
        folder = tostring(folder):gsub("%s+$", "")
        cava_conf = folder .. "/cava.conf"
        local wrote, err = pcall(sys.call, "files.write", "cava.conf", CAVA_CONF)
        if not wrote then log("cava.conf could not be saved: " .. tostring(err)) end
    else
        log("no scene data folder; cava cannot start")
    end

    --  Start when the frame waves are on OR while Centre panel needs live spectrum.
    --  Always stop while locked or DPMS-off so cava does not burn CPU or push frames.
    local function cava_wanted()
        if not screen_active() then return false end
        if truthy(fact.music_frame_on) then return true end
        if truthy(fact.center_open) then
            local t = math.floor(number(fact.center_tab, 0))
            return t == 0 or t == 3 or t == 4
        end
        return false
    end
    local function cava_want()
        if cava_wanted() then
            start_cava()
        else
            stop_cava()
        end
    end
    cava_want()
    on("fact:center_open", cava_want)
    on("fact:center_tab", cava_want)
    every(5000, function()
        if cava_wanted() and not cava then start_cava() end
    end)

    --  ── keycast: floating glass keypress OSD ────────────────────────────
    --  Spawns `bin/pleamar-keycast` (stdlib Linux evdev reader, 0% idle CPU)
    --  ONLY while `kc_on` is enabled and the screen is awake & unlocked.
    --  Kills the helper and wipes any buffered keystrokes immediately on lock,
    --  DPMS-off, or toggle-off so neither CPU/GPU nor keystroke history lingers.
    local kc_proc = nil
    local kc_entries = {}
    local kc_fade_gen = 0

    local function kc_text_width(s)
        local w = 0
        local i, n = 1, #s
        while i <= n do
            local b = s:byte(i)
            if b >= 224 and b < 240 then
                w = w + 10.6
                i = i + 3
            elseif b >= 192 and b < 224 then
                w = w + 9.4
                i = i + 2
            else
                local ch = s:sub(i, i)
                if ch == " " then
                    w = w + 4.8
                elseif ch == "W" or ch == "M" then
                    w = w + 13.4
                elseif ch == "I" or ch == "i" or ch == "l" or ch == "t" or ch == "f" or ch == "r"
                    or ch == "1" or ch == "." or ch == "," or ch == ":" or ch == ";"
                    or ch == "'" or ch == "`" or ch == "|" then
                    w = w + 6.4
                elseif ch >= "A" and ch <= "Z" then
                    w = w + 10.4
                elseif ch >= "0" and ch <= "9" then
                    w = w + 9.6
                elseif ch == "+" then
                    w = w + 9.6
                else
                    w = w + 8.8
                end
                i = i + 1
            end
        end
        return w
    end

    local function kc_pill_width(label, has_badge)
        local bw = has_badge and 30 or 0
        return math.max(44, math.ceil(kc_text_width(label) + 28 + bw))
    end

    local function kc_sync_model()
        local rows = {}
        local x = 0
        local gap = 10
        local n = #kc_entries
        for i = 1, n do
            local e = kc_entries[i]
            local has_badge = e.repeat_n > 1
            local pw = kc_pill_width(e.label, has_badge)
            rows[i] = {
                label = e.label,
                badge = has_badge and ("×" .. tostring(e.repeat_n)) or "",
                has_badge = has_badge,
                is_chord = e.is_chord,
                is_latest = (i == n),
                px = x,
                pw = pw,
            }
            x = x + pw + (i < n and gap or 0)
        end
        model.kc_keys = rows
        fact.kc_count = n
        fact.kc_row_w = n > 0 and x or 294
    end

    local function kc_clear_now()
        kc_fade_gen = kc_fade_gen + 1
        kc_entries = {}
        model.kc_keys = {}
        fact.kc_count = 0
        fact.kc_active = false
        fact.kc_row_w = 294
    end

    local function kc_push(ev)
        if not truthy(fact.kc_on) or not screen_active() then return end
        local mode = math.floor(clamp(number(fact.kc_mode, 0), 0, 1))
        if mode == 1 and not ev.chord and not ev.special then return end
        local label = tostring(ev.label or "")
        if label == "" then return end

        --  If the previous burst already faded out, start a clean row.
        if not truthy(fact.kc_active) then
            kc_entries = {}
        end

        local is_chord = truthy(ev.chord)
        local last = kc_entries[#kc_entries]
        if last and last.label == label and last.is_chord == is_chord then
            last.repeat_n = math.min(99, last.repeat_n + 1)
        else
            kc_entries[#kc_entries + 1] = {
                label = label,
                is_chord = is_chord,
                repeat_n = 1,
            }
            while #kc_entries > 6 do
                table.remove(kc_entries, 1)
            end
        end

        kc_sync_model()
        fact.kc_active = true
        fact.kc_seq = number(fact.kc_seq, 0) + 1

        kc_fade_gen = kc_fade_gen + 1
        local mine = kc_fade_gen
        local delay_ms = math.floor(clamp(number(fact.kc_timeout, 2), 1, 5) * 1000)
        after(delay_ms, function()
            if mine ~= kc_fade_gen then return end
            fact.kc_active = false
            --  Wipe keystroke history shortly after the fade-out finishes.
            after(450, function()
                if mine ~= kc_fade_gen then return end
                kc_entries = {}
                model.kc_keys = {}
                fact.kc_count = 0
                fact.kc_row_w = 294
            end)
        end)
    end

    local function stop_keycast()
        if kc_proc then
            kill(kc_proc, "term")
            kc_proc = nil
        end
        fact.kc_drag = false
        kc_clear_now()
    end

    local function start_keycast()
        if kc_proc or shell_root == "" then return end
        fact.kc_perm_err = false
        local cmd = "exec python3 -u " .. shq(shell_root .. "/bin/pleamar-keycast")
        local mine
        mine = spawn("sh", { "-c", cmd }, function(line)
            if kc_proc ~= mine or not line or line == "" then return end
            local ok, ev = pcall(json.decode, line)
            if not ok or type(ev) ~= "table" then return end
            if ev.error == "permission" then
                fact.kc_perm_err = true
                log("keycast: /dev/input permission denied (user must be in the 'input' group)")
                return
            end
            if ev.ready then
                fact.kc_perm_err = false
                return
            end
            if ev.label then
                kc_push(ev)
            end
        end, function(code)
            if kc_proc == mine then
                kc_proc = nil
                if code == 13 then fact.kc_perm_err = true end
            end
        end)
        kc_proc = mine
    end

    local function kc_wanted()
        return truthy(fact.kc_on) and screen_active()
    end

    kc_want = function()
        if kc_wanted() then
            start_keycast()
        else
            stop_keycast()
        end
    end
    kc_want()
    every(5000, function()
        if kc_wanted() and not kc_proc and not truthy(fact.kc_perm_err) then
            start_keycast()
        end
    end)

    --  ── launcher: one search for apps, files, commands, emoji, clipboard,
    --  wallpapers, windows, the web and arithmetic.  The prefixes are
    --  Vitreus's; the result rows carry an action closure and the scene only
    --  draws their fields.
    local all_apps = {}
    local results = {}
    local search_token = 0
    local emoji = nil
    local emoji_loading = false

    local MODE = { ["#"] = "files", [">"] = "commands", [":"] = "emoji", ["^"] = "clipboard",
                   ["~"] = "wallpapers", ["@"] = "windows", ["?"] = "web", ["!"] = "web", ["="] = "calc" }
    local MODE_LABEL = { apps = "APPS", files = "FILES", commands = "COMMANDS", emoji = "EMOJI",
                         clipboard = "CLIPBOARD", wallpapers = "WALLPAPERS", windows = "WINDOWS",
                         web = "WEB", calc = "CALC" }
    local HINT = "Apps · # files · > commands · : emoji · ^ clip · ~ walls · @ windows · ? web · = calc"

    local function clean_q(q)
        return (tostring(q or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    end
    local function shell(cmd, cb)
        run("sh", { "-c", cmd }, cb or function() end)
    end
    local function copy_text(str)
        if not pcall(sys.call, "clipboard.set", tostring(str or "")) then
            shell("printf %s " .. shq(str) .. " | wl-copy")
        end
    end
    local function open_url(url)
        shell("xdg-open " .. shq(url) .. " >/dev/null 2>&1")
    end
    local function urlenc(v)
        return (tostring(v):gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", c:byte()) end))
    end
    local function row(name, sub, kind, glyph, run_fn, icon, exec)
        return { name = name, sub = sub or "", kind = kind or "", glyph = glyph or "",
                 has_glyph = (glyph or "") ~= "", run = run_fn, icon = icon or "", exec = exec or "" }
    end
    local function set_rows(list, mode, msg)
        results = list or {}
        local rows = {}
        for i = 1, math.min(#results, 10) do
            local r = results[i]
            rows[i] = { name = r.name, sub = r.sub, exec = r.exec, icon = r.icon,
                        glyph = r.glyph, has_glyph = r.has_glyph,
                        is_thumb = (r.kind == "WALLPAPER" and not r.has_glyph), kind = r.kind }
        end
        model.la_apps = rows
        fact.la_sel = 0
        text.la_mode = MODE_LABEL[mode] or "SEARCH"
        text.la_hint = msg or HINT
    end
    local function run_result(i)
        local r = results[i]
        if not r or not r.run then return end
        r.run()
        if truthy(fact.launch_open) then fact.launch_open = false end
    end

    -- ── apps (with frecency ranking persisted via native files service) ──
    local app_frecency = {}
    do
        local ok, saved = pcall(sys.ask, "files.read", "launcher_frecency.json", "json")
        if ok and type(saved) == "table" then app_frecency = saved end
    end
    local function app_key(a)
        local k = tostring(a.id or "")
        if k == "" then k = tostring(a.exec or a.name or "") end
        return k
    end
    local function frecency_score(key)
        local e = key ~= "" and app_frecency[key] or nil
        if type(e) ~= "table" then return 0 end
        local cnt = number(e.count, 0)
        if cnt <= 0 then return 0 end
        local age = math.max(0, os.time() - number(e.last, 0))
        local w = age < 14400 and 4.0 or (age < 86400 and 2.0 or (age < 604800 and 1.2 or 0.6))
        return cnt * w
    end
    local function record_app_launch(key)
        if key == "" then return end
        local e = app_frecency[key]
        if type(e) ~= "table" then e = { count = 0, last = 0 } end
        e.count = number(e.count, 0) + 1
        e.last = os.time()
        app_frecency[key] = e
        pcall(sys.call, "files.write", "launcher_frecency.json", app_frecency)
    end
    local function app_row(a)
        local name = tostring(a.name or a.local_name or a.id or "?")
        local desc = tostring(a.comment or a.generic_name or "")
        local icon = tostring(a.icon or "")
        local glyph = icon == "" and name:sub(1, 1):upper() or ""
        local key = app_key(a)
        return row(name, desc, "APP", glyph, function()
            local exec = tostring(a.exec or "")
            if exec ~= "" then
                record_app_launch(key)
                local ok, err = pcall(sys.call, "apps.launch", exec)
                if not ok then log("app launch failed: " .. tostring(err)) end
            end
        end, icon, a.exec)
    end
    local function search_apps(q)
        local ql = q:lower()
        local out = {}
        if ql == "" then
            local ranked = {}
            for _, a in ipairs(all_apps) do
                ranked[#ranked + 1] = { a = a, fr = frecency_score(app_key(a)) }
            end
            table.sort(ranked, function(x, y)
                if x.fr ~= y.fr then return x.fr > y.fr end
                return tostring(x.a.name or ""):lower() < tostring(y.a.name or ""):lower()
            end)
            for i = 1, math.min(#ranked, 8) do out[i] = app_row(ranked[i].a) end
            return out
        end
        local scored = {}
        for _, a in ipairs(all_apps) do
            local name = tostring(a.name or a.local_name or ""):lower()
            local fields = tostring(a.id or "") .. " " .. tostring(a.wmclass or "") .. " "
                .. tostring(a.comment or "") .. " " .. tostring(a.generic_name or "") .. " "
                .. tostring(a.keywords or "") .. " " .. tostring(a.categories or "")
            local sc = 0
            if name == ql then sc = 100
            elseif name:sub(1, #ql) == ql then sc = 80
            elseif name:find(ql, 1, true) then sc = 60
            elseif fields:lower():find(ql, 1, true) then sc = 30 end
            if sc > 0 then
                sc = sc + math.min(25, frecency_score(app_key(a)) * 3)
                scored[#scored + 1] = { a = a, sc = sc }
            end
        end
        table.sort(scored, function(x, y)
            if x.sc ~= y.sc then return x.sc > y.sc end
            return tostring(x.a.name or ""):lower() < tostring(y.a.name or ""):lower()
        end)
        for i = 1, math.min(#scored, 8) do out[i] = app_row(scored[i].a) end
        return out
    end

    -- ── arithmetic and a few everyday conversions ──
    local function calc(src)
        local pos, s = 1, src:gsub("%s+", ""):lower()
        local function peek() return s:sub(pos, pos) end
        local expr
        local FUN = { sqrt = math.sqrt, sin = math.sin, cos = math.cos, tan = math.tan, abs = math.abs,
                      floor = math.floor, ceil = math.ceil, log = math.log10, ln = math.log,
                      round = function(v) return math.floor(v + 0.5) end }
        local function atom()
            local c = peek()
            if c == "(" then pos = pos + 1; local v = expr(); if peek() ~= ")" then error("paren") end; pos = pos + 1; return v
            elseif c == "-" then pos = pos + 1; return -atom()
            elseif c == "+" then pos = pos + 1; return atom() end
            local num = s:match("^%d*%.?%d+", pos)
            if num then pos = pos + #num; return tonumber(num) end
            local id = s:match("^%a+", pos)
            if id then
                pos = pos + #id
                if id == "pi" then return math.pi elseif id == "e" then return math.exp(1) end
                local f = FUN[id]
                if not f or peek() ~= "(" then error("name") end
                pos = pos + 1; local v = expr()
                if peek() ~= ")" then error("paren") end
                pos = pos + 1; return f(v)
            end
            error("token")
        end
        local function pow()
            local v = atom()
            if peek() == "^" then pos = pos + 1; return v ^ pow() end
            return v
        end
        local function term()
            local v = pow()
            while true do
                local c = peek()
                if c == "*" then pos = pos + 1; v = v * pow()
                elseif c == "/" then pos = pos + 1; v = v / pow()
                elseif c == "%" then pos = pos + 1; v = v % pow()
                else return v end
            end
        end
        expr = function()
            local v = term()
            while true do
                local c = peek()
                if c == "+" then pos = pos + 1; v = v + term()
                elseif c == "-" then pos = pos + 1; v = v - term()
                else return v end
            end
        end
        local v = expr()
        if pos <= #s then error("trailing") end
        return v
    end
    local function calc_row(q)
        if not q:find("%d") then return nil end
        if q:find("[^%d%a%s%.%+%-%*/%%%^%(%)]") then return nil end
        local ok, v = pcall(calc, q)
        if not ok or type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
        local str = string.format("%.10g", v)
        return row("= " .. str, q .. "  ·  Enter copies", "CALC", "=", function()
            copy_text(str)
        end)
    end
    local U = {
        m = { "len", 1 }, km = { "len", 1000 }, cm = { "len", .01 }, mm = { "len", .001 },
        mi = { "len", 1609.344 }, ft = { "len", .3048 }, ["in"] = { "len", .0254 }, yd = { "len", .9144 },
        kg = { "mass", 1 }, g = { "mass", .001 }, mg = { "mass", .000001 }, lb = { "mass", .45359237 }, oz = { "mass", .028349523 },
        l = { "vol", 1 }, ml = { "vol", .001 }, gal = { "vol", 3.785411784 }, qt = { "vol", .946352946 },
        b = { "data", 1 }, kb = { "data", 1000 }, mb = { "data", 1000000 }, gb = { "data", 1000000000 },
        kib = { "data", 1024 }, mib = { "data", 1048576 }, gib = { "data", 1073741824 },
        s = { "time", 1 }, min = { "time", 60 }, h = { "time", 3600 }, d = { "time", 86400 },
        kmh = { "speed", 1 / 3.6 }, mph = { "speed", .44704 }, mps = { "speed", 1 },
    }
    local TEMP = { c = true, f = true, k = true }
    local function unit_row(q)
        local s = q:lower():gsub(",", ""):gsub("°", "")
        local p, of = s:match("^([%d%.]+)%%%s*of%s+([%d%.]+)$")
        if p and tonumber(p) and tonumber(of) then
            local str = string.format("%.6g", tonumber(p) * tonumber(of) / 100)
            return row("= " .. str, p .. "% of " .. of .. "  ·  Enter copies", "CALC", "%", function()
                copy_text(str)
            end)
        end
        local n, a, b = s:match("^(%-?[%d%.]+)%s*([%a/%d]+)%s+to%s+([%a/%d]+)$")
        if not n then n, a, b = s:match("^(%-?[%d%.]+)%s*([%a/%d]+)%s+in%s+([%a/%d]+)$") end
        if not n then n, a, b = s:match("^(%-?[%d%.]+)%s*([%a/%d]+)%s+as%s+([%a/%d]+)$") end
        if not n then return nil end
        local v = tonumber(n)
        if not v then return nil end
        local out
        if TEMP[a] and TEMP[b] then
            local k = a == "c" and v + 273.15 or (a == "f" and (v - 32) * 5 / 9 + 273.15 or v)
            out = b == "c" and k - 273.15 or (b == "f" and (k - 273.15) * 9 / 5 + 32 or k)
        else
            local ua, ub = U[a], U[b]
            if not ua or not ub or ua[1] ~= ub[1] then return nil end
            out = v * ua[2] / ub[2]
        end
        local str = string.format("%.6g", out)
        return row("= " .. str .. " " .. b, n .. " " .. a .. " → " .. b .. "  ·  Enter copies", "CALC", "=", function()
            copy_text(str)
        end)
    end

    -- ── commands ──
    local function open_page(page)
        return function() fact.settings_page = page; fact.panel_open = true; fact.launch_open = false end
    end
    local COMMANDS = {
        { "Settings: Wallpaper", "open", open_page(4), "background picture image colors palette" },
        { "Settings: Glass", "open", open_page(1), "blur transparency frosted glass look material preset border smoke vivid mirror highlight ripple notch tint" },
        { "Settings: Theme", "open", open_page(10), "theme palette slider fill water caustic ripple droplet rain liquid gradient backdrop" },
        { "Settings: Bar", "open", open_page(2), "notch height font number style date lunar weekday seconds widget order cpu mem gpu net countdown todo desktop 桌面 倒计时 待办 sound" },
        { "Todo: open", "open", function() todo_ctrl.open() end, "todo task checklist 待办 清单 任务" },
        { "Settings: Frame music", "open", open_page(0), "spectrum music cava edge sensitivity columns blend" },
        { "Settings: Font", "open", open_page(3), "typeface text" },
        { "Settings: Motion", "open", open_page(6), "drawer animation wave neck pop bounce" },
        { "Settings: Notifications", "open", open_page(5), "toast dnd sound countdown position" },
        { "Settings: Lock screen", "open", open_page(7), "lock password blur clock date mask" },
        { "Settings: Idle", "open", open_page(8), "idle lock screen off timeout seconds swayidle" },
        { "Settings: Weather", "open", open_page(9), "weather city forecast open-meteo" },
        { "Settings: Widgets · Countdown", "open", open_page(11), "desktop widget countdown anniversary 桌面 组件 倒计时" },
        { "Settings: Widgets · Weather", "open", open_page(12), "desktop widget weather forecast 桌面 组件 天气" },
        { "Desktop countdown: toggle", "action", function() fact.desk_cd_on = not truthy(fact.desk_cd_on); save() end, "desktop widget countdown anniversary 桌面 倒计时" },
        { "Desktop weather: toggle", "action", function() fact.desk_wx_on = not truthy(fact.desk_wx_on); if truthy(fact.desk_wx_on) then center.refresh_weather(false) end; save() end, "desktop widget weather forecast 桌面 天气" },
        { "Panel sound: toggle", "action", function() fact.snd_on = not truthy(fact.snd_on) end, "click audio mute" },
        { "Frame music: toggle", "action", function() fact.music_frame_on = not truthy(fact.music_frame_on) end, "notch frame audio" },
        { "Wallpaper: next", "action", function() next_wallpaper() end, "background picture next rotate" },
        { "Wallpaper: previous", "action", function() prev_wallpaper() end, "background picture previous prev back rotate" },
        { "Screenshot", "action", function() shell("niri msg action screenshot-screen") end, "capture image screen" },
        { "Home folder", "action", function() shell("xdg-open " .. shq("$HOME") .. " >/dev/null 2>&1") end, "files folder documents" },
        { "Terminal", "action", function() shell("setsid -f kitty >/dev/null 2>&1") end, "shell command term" },
        { "Notification test", "action", function() shell("notify-send -a pleamar-shell 'Notification test' 'This is how a notification looks and sounds.'") end, "notify test audio" },
    }
    local function search_commands(q)
        local out, ql = {}, q:lower()
        for _, c in ipairs(COMMANDS) do
            if ql == "" or c[1]:lower():find(ql, 1, true) or c[2]:lower():find(ql, 1, true) or c[4]:find(ql, 1, true) then
                out[#out + 1] = row(c[1], c[2], "COMMAND", ">", c[3])
            end
        end
        return out
    end

    -- ── emoji, clipboard, files, windows, wallpapers, web ──
    local function search_emoji(q, done)
        local function go()
            local out, ql = {}, q:lower()
            for i = 1, #emoji do
                local e = emoji[i]
                local name = tostring(e.n or e.name or "")
                local keys = tostring((e.k or "") .. " " .. tostring(e.g or ""))
                if ql == "" or name:lower():find(ql, 1, true) or keys:lower():find(ql, 1, true) or tostring(e.c or "") == q then
                    local char = tostring(e.c or "")
                    out[#out + 1] = row(char, name, "EMOJI", char, function()
                        copy_text(char)
                    end)
                    if #out >= 8 then break end
                end
            end
            done(out)
        end
        if emoji then return go() end
        done({}, "Reading emoji…")
        if not emoji_loading then
            emoji_loading = true
            shell('cat "${PLEAMAR_SHELL_ROOT:-.}/assets/emoji.json"', function(out)
                emoji_loading = false
                local ok, list = pcall(json.decode, out or "[]")
                if ok and type(list) == "table" then emoji = list; search_now() end
            end)
        end
    end
    local function search_clip(q, done)
        shell("cliphist list 2>/dev/null | head -80", function(out)
            local rows, ql = {}, q:lower()
            for line in (out or ""):gmatch("[^\n]+") do
                local id, textv = line:match("^(%d+)\t(.*)$")
                if id and (ql == "" or textv:lower():find(ql, 1, true)) then
                    local img = textv:find("^%[%[ binary data") ~= nil
                    rows[#rows + 1] = row(img and "Copied image" or textv, img and "image" or "text", "CLIP",
                        img and "▣" or "T", function()
                            shell("printf '%s\\t' " .. shq(id) .. " | cliphist decode | wl-copy")
                        end)
                    if #rows >= 8 then break end
                end
            end
            done(rows, #rows == 0 and "Clipboard history is empty" or nil)
        end)
    end
    local function search_files(q, done)
        if #q < 2 then return done({}, "Type two letters to search files") end
        shell('find "$HOME" -maxdepth 5 -type f -iname ' .. shq("*" .. q .. "*") .. ' -print 2>/dev/null | head -60', function(out)
            local rows = {}
            for path in (out or ""):gmatch("[^\n]+") do
                local name = path:match("([^/]+)$") or path
                local dir = path:match("^(.*)/[^/]*$") or ""
                rows[#rows + 1] = row(name, dir, "FILE", "F", function()
                    shell("xdg-open " .. shq(path) .. " >/dev/null 2>&1")
                end)
                if #rows >= 8 then break end
            end
            done(rows, #rows == 0 and "No file matches" or nil)
        end)
    end
    local function search_windows(q, done)
        shell("niri msg --json windows 2>/dev/null", function(out)
            local ok, list = pcall(json.decode, out or "[]")
            local rows, ql = {}, q:lower()
            if ok and type(list) == "table" then
                for _, w in ipairs(list) do
                    local title = tostring(w.title or "")
                    local app = tostring(w.app_id or "")
                    if ql == "" or (title .. " " .. app):lower():find(ql, 1, true) then
                        rows[#rows + 1] = row(title ~= "" and title or app, app, "WINDOW", "W", function()
                            shell("niri msg action focus-window --id " .. tostring(w.id))
                        end)
                        if #rows >= 8 then break end
                    end
                end
            end
            done(rows, "No window matches")
        end)
    end
    local function search_wallpapers(q, done)
        local matched, missing, ql = {}, {}, q:lower()
        for _, path in ipairs(wall_files) do
            local name = path:match("([^/]+)$") or path
            if ql == "" or name:lower():find(ql, 1, true) then
                matched[#matched + 1] = { name = name, path = path }
                if not wall_thumbs[path] then missing[#missing + 1] = path end
                if #matched >= 8 then break end
            end
        end
        local function build_rows()
            local rows = {}
            for _, m in ipairs(matched) do
                local thumb = wall_thumbs[m.path] or ""
                rows[#rows + 1] = row(m.name, m.path, "WALLPAPER", thumb == "" and "W" or "", function()
                    set_wallpaper(m.path, true)
                end, thumb)
            end
            return rows
        end
        done(build_rows(), HINT)
        if #missing > 0 then
            local args = { "-c", THUMB_SCRIPT, "pleamar-la-thumbs" }
            for _, p in ipairs(missing) do args[#args + 1] = p end
            pcall(run, "sh", args, function(out, code)
                if code ~= 0 or not out then return end
                local any = false
                for line in string.gmatch(out, "[^\n]+") do
                    local t, p = line:match("^([^\t]+)\t(.+)$")
                    if t and p then
                        wall_thumbs[p] = t
                        any = true
                    end
                end
                if any then done(build_rows(), HINT) end
            end)
        end
    end
    local BANGS = {
        { "ddg", "DuckDuckGo", "https://duckduckgo.com/?q=%s" },
        { "g", "Google", "https://www.google.com/search?q=%s" },
        { "yt", "YouTube", "https://www.youtube.com/results?search_query=%s" },
        { "gh", "GitHub", "https://github.com/search?q=%s" },
        { "w", "Wikipedia", "https://en.wikipedia.org/w/index.php?search=%s" },
        { "aw", "Arch Wiki", "https://wiki.archlinux.org/index.php?search=%s" },
        { "so", "Stack Overflow", "https://stackoverflow.com/search?q=%s" },
    }
    local BANG = {}
    for _, b in ipairs(BANGS) do BANG[b[1]] = b end
    local function search_web(raw, done)
        local q = clean_q(raw):gsub("^%?%s*", "")
        if q:sub(1, 1) == "!" then
            local name, rest = q:match("^!(%S+)%s*(.*)$")
            if name and BANG[name] then return search_web("!" .. name .. " " .. rest, done) end
            local site = BANG[name or "ddg"] or BANG.ddg
            q = clean_q(name and rest or q)
            local url = string.format(site[3], urlenc(q))
            done({ row("Search " .. site[2] .. " for “" .. q .. "”", "Enter opens the browser", "WEB", "?", function() open_url(url) end) })
            return
        end
        if q == "" then
            local rows = {}
            for _, b in ipairs(BANGS) do
                rows[#rows + 1] = row("!" .. b[1] .. "  " .. b[2], "Type !" .. b[1] .. " then what to look for", "WEB", "!", function()
                    text.query = "!" .. b[1] .. " "; fact.launch_open = true
                end)
            end
            return done(rows)
        end
        done({ row("Search the web for “" .. q .. "”", "Enter opens DuckDuckGo", "WEB", "?", function()
            open_url("https://duckduckgo.com/?q=" .. urlenc(q))
        end) })
    end

    local function search_now()
        search_token = search_token + 1
        local tok = search_token
        local raw = tostring(text.query or "")
        local first = raw:sub(1, 1)
        local mode = MODE[first] or "apps"
        local q = clean_q(MODE[first] and raw:sub(2) or raw)
        local function done(list, msg) if tok == search_token then set_rows(list, mode, msg) end end
        if mode == "apps" then
            local c = unit_row(q) or calc_row(q)
            local list = search_apps(q)
            local out = {}
            if c then out[1] = c end
            for _, r in ipairs(list) do out[#out + 1] = r end
            return done(out, HINT)
        elseif mode == "files" then return search_files(q, done)
        elseif mode == "commands" then return done(search_commands(q), HINT)
        elseif mode == "emoji" then return search_emoji(q, done)
        elseif mode == "clipboard" then return search_clip(q, done)
        elseif mode == "wallpapers" then return search_wallpapers(q, done)
        elseif mode == "windows" then return search_windows(q, done)
        elseif mode == "web" then return search_web(raw, done)
        elseif mode == "calc" then
            local c = unit_row(q) or calc_row(q)
            return done(c and { c } or {}, "Try: 2+2, 15% of 80, 5 km to mi")
        end
    end

    local watched = sys.watch("apps", function(list)
        all_apps = list or {}
        local idx = {}
        for _, a in ipairs(all_apps) do
            local id = tostring(a.id or ""):gsub("%.desktop$", "")
            if id ~= "" then idx[string.lower(id)] = a end
            local wm = tostring(a.wmclass or "")
            if wm ~= "" and not idx[string.lower(wm)] then idx[string.lower(wm)] = a end
        end
        for _, a in ipairs(all_apps) do
            local nm = tostring(a.name or "")
            if nm ~= "" and not idx[string.lower(nm)] then idx[string.lower(nm)] = a end
        end
        apps_by_id = idx
        if truthy(fact.launch_open) then search_now() end
    end)
    if not watched then log("the apps service is not available") end
    after(400, function()
        shell('cat "${PLEAMAR_SHELL_ROOT:-.}/assets/emoji.json"', function(out)
            local ok, list = pcall(json.decode, out or "[]")
            if ok and type(list) == "table" then emoji = list end
        end)
    end)
    --  ── fonts ───────────────────────────────────────────────────────────
    --  The settings page shows a scrollable list of every matching family.
    --  Saving one only writes the choice; a manual shell restart applies it,
    --  because pleamar resolves family names when a process starts.
    local all_fonts = {}
    local font_matches = {}

    local function refresh_fonts()
        local q = string.lower(tostring(text.font_query or "")):gsub("^%s+", ""):gsub("%s+$", "")
        local compact = q:gsub("%s+", "")
        local out = {}
        font_matches = {}
        for i = 1, #all_fonts do
            local name = all_fonts[i]
            local low = string.lower(name)
            if q == "" or string.find(low, q, 1, true)
                or (compact ~= "" and string.find((low:gsub("%s+", "")), compact, 1, true)) then
                out[#out + 1] = { name = name }
                font_matches[#out] = name
                if #out >= 64 then break end
            end
        end
        model.font_rows = out
    end

    run("sh", { "-c", "fc-list -f '%{family}\\n' | cut -d, -f1 | sort -u" }, function(out, code)
        if code ~= 0 or not out then
            log("installed fonts could not be listed")
            return
        end
        local seen = {}
        for line in string.gmatch(out, "[^\n]+") do
            line = line:gsub("%s+$", "")
            if line ~= ""
                and not line:match("^Material Symbols")
                and not line:match("^Noto Color Emoji")
                and not seen[line] then
                seen[line] = true
                all_fonts[#all_fonts + 1] = line
            end
        end
        refresh_fonts()
    end)

    --  ── facts and events ────────────────────────────────────────────────
    on("fact:glass_on", function() save() end)
    on("fact:glass_mix", function() save() end)
    on("fact:glass_bend", function() save() end)
    on("fact:glass_shine", function() save() end)
    on("fact:glass_frost_auto", function() save() end)
    on("fact:glass_color_tint", function() save() end)
    on("fact:glass_shadow_amt", function() save() end)
    on("fact:glass_refr", function() save() end)
    on("fact:glass_disp", function() save() end)
    on("fact:glass_dome", function() save() end)
    on("fact:glass_milk", function() save() end)
    on("fact:glass_smoke", function() save() end)
    on("fact:glass_vivid", function() save() end)
    on("fact:glass_mirror", function() save() end)
    on("fact:glass_highlight", function() save() end)
    on("fact:glass_ripple", function() save() end)
    on("fact:glass_border", function() save() end)
    on("fact:panel_gradient", function() save() end)
    on("fact:panel_gradient_strength", function() save() end)
    on("fact:panel_water_on", function() save() end)
    on("fact:panel_water_style", function() save() end)
    on("fact:panel_water_strength", function() save() end)
    on("fact:panel_water_speed", function() save() end)
    on("fact:panel_water_color_mix", function() save() end)
    on("fact:panel_water_pointer", function() save() end)
    on("fact:pw_caustic_scale", function() save() end)
    on("fact:pw_caustic_sharp", function() save() end)
    on("fact:pw_caustic_ripple", function() save() end)
    on("fact:pw_rip_rate", function() save() end)
    on("fact:pw_rip_rings", function() save() end)
    on("fact:pw_rip_gloss", function() save() end)
    on("fact:pw_drop_size", function() save() end)
    on("fact:pw_drop_density", function() save() end)
    on("fact:pw_drop_trails", function() save() end)

    --  Material presets: one event sets the shared glass values.  The sliders
    --  remain authoritative afterwards; this is only a starting point.
    local GLASS_PRESETS = {
        { frost = 1.00, frost_auto = false, mix = 100, color_tint = 22, shadow = 24, refr = 1.00, disp = 1.00, dome = 0.00, milk = 0.00, smoke = 0.00, vivid = 1.18, mirror = 1.00, highlight = 1.00, ripple = 1.00, tint = 58, edge = 34, border = 0 },
        { frost = 0.00, frost_auto = false, mix = 100, color_tint = 10, shadow = 20, refr = 1.60, disp = 1.80, dome = 0.00, milk = 0.00, smoke = 0.00, vivid = 1.20, mirror = 1.20, highlight = 1.10, ripple = 1.00, tint = 30, edge = 55, border = 20 },
        { frost = 0.40, frost_auto = false, mix = 100, color_tint = 32, shadow = 34, refr = 1.00, disp = 1.10, dome = 0.00, milk = 0.00, smoke = 0.75, vivid = 1.10, mirror = 0.80, highlight = 0.80, ripple = 1.00, tint = 55, edge = 30, border = 0 },
        { frost = 0.70, frost_auto = false, mix = 100, color_tint = 24, shadow = 18, refr = 1.00, disp = 1.00, dome = 0.00, milk = 0.80, smoke = 0.00, vivid = 1.00, mirror = 0.80, highlight = 0.80, ripple = 1.00, tint = 25, edge = 35, border = 0 },
        { frost = 0.35, frost_auto = true,  mix = 100, color_tint = 16, shadow = 28, refr = 1.30, disp = 1.50, dome = 0.00, milk = 0.10, smoke = 0.20, vivid = 1.25, mirror = 1.80, highlight = 1.60, ripple = 1.00, tint = 35, edge = 60, border = 30 },
        { frost = 0.14, frost_auto = false, mix = 100, color_tint = 14, shadow = 24, refr = 1.18, disp = 1.20, dome = 0.04, milk = 0.02, smoke = 0.06, vivid = 1.12, mirror = 1.25, highlight = 1.20, ripple = 0.55, tint = 40, edge = 68, border = 36 },
    }
    on("glass_preset", function(v)
        local i = math.floor(clamp(number(v, 0), 0, #GLASS_PRESETS - 1))
        local p = GLASS_PRESETS[i + 1]
        fact.glass_preset_i = i
        fact.glass_mix = p.mix
        fact.glass_frost_auto = p.frost_auto
        fact.glass_frost = p.frost * 100
        fact.glass_color_tint = p.color_tint
        fact.glass_shadow_amt = p.shadow
        fact.glass_refr = p.refr
        fact.glass_disp = p.disp
        fact.glass_dome = p.dome
        fact.glass_milk = p.milk
        fact.glass_smoke = p.smoke
        fact.glass_vivid = p.vivid
        fact.glass_mirror = p.mirror
        fact.glass_highlight = p.highlight
        fact.glass_ripple = p.ripple
        fact.glass_tint = p.tint
        fact.glass_edge = p.edge
        fact.glass_border = p.border
        save()
    end)
    on("fact:slider_fill", function() save() end)
    on("fact:glass_preset_i", function() save() end)
    on("fact:glass_tint", function() save() end)
    on("fact:glass_frost", function() save() end)
    on("fact:glass_edge", function() save() end)
    on("fact:music_frame_on", function()
        save()
        cava_want()
    end)
    on("fact:notch_tint_on", function() save() end)
    on("fact:notch_tint_depth", function() save() end)
    on("fact:music_frame_sides",  function() save() end)
    on("fact:music_frame_sens",   function() save() end)
    on("fact:music_frame_hgt",    function() save() end)
    on("fact:music_frame_blend",  function() save() end)
    on("fact:music_frame_cols",   function() save() end)
    on("fact:notch_clock_h",      function() save() end)
    on("fact:bar_font_size",      function()
        local min_h = math.floor(clamp(number(fact.bar_font_size, 18), 12, 26) + 0.5) + 10
        if number(fact.notch_clock_h, 56) < min_h then
            fact.notch_clock_h = min_h
        end
        save()
    end)
    on("fact:bar_num_style",      function() save() end)
    on("fact:bar_num_weight",     function() save() end)
    on("fact:bar_show_date",      function() center.refresh_bar_date(); sync_bar_order(); save() end)
    on("fact:bar_show_lunar",     function() center.refresh_bar_date(); sync_bar_order(); save() end)
    on("fact:bar_show_weekday",   function() center.refresh_bar_date(); sync_bar_order(); save() end)
    on("fact:bar_show_secs",      function() save() end)
    on("fact:bar_show_cpu",       function() center.refresh_sys(); sync_bar_order(); save() end)
    on("fact:bar_show_mem",       function() center.refresh_sys(); sync_bar_order(); save() end)
    on("fact:bar_show_gpu",       function() center.refresh_sys(); sync_bar_order(); save() end)
    on("fact:bar_show_net",       function() center.refresh_sys(); sync_bar_order(); save() end)
    local last_screen_active = screen_active()
    local function on_screen_state()
        local active = screen_active()
        center.refresh_sys()
        cava_want()
        kc_want()
        recompute_quiet()
        if active and not last_screen_active then
            center.on_wake()
            wall_recover_next_at = 0
            after(400, sync_wallpaper)
            after(1800, sync_wallpaper)
        end
        last_screen_active = active
    end
    on("fact:screen_on",          on_screen_state)
    on("fact:session_locked",     on_screen_state)
    on("fact:bar_show_countdown", function() center.refresh_bar_date(); sync_bar_order(); save() end)
    on("fact:bar_show_todo",      function() sync_bar_order(); save() end)
    on("fact:desk_cd_on",         function() save() end)
    on("fact:desk_cd_compact",    function() save() end)
    on("desk_cd_save",            function() save() end)
    on("desk_cd_reset",           function() fact.desk_cd_x = -1; fact.desk_cd_y = -1; save() end)
    on("fact:desk_wx_on",         function() if truthy(fact.desk_wx_on) then center.refresh_weather(false) end; save() end)
    on("fact:desk_wx_compact",    function() save() end)
    on("desk_wx_save",            function() save() end)
    on("desk_wx_reset",           function() fact.desk_wx_x = -1; fact.desk_wx_y = -1; save() end)
    on("fact:kc_on",              function() fact.kc_perm_err = false; kc_want(); save() end)
    on("fact:kc_pinned",          function() if truthy(fact.kc_pinned) then fact.kc_drag = false end; save() end)
    on("fact:kc_style",           function() save() end)
    on("fact:kc_mode",            function() save() end)
    on("fact:kc_scale",           function() save() end)
    on("fact:kc_timeout",         function() save() end)
    on("kc_save",                 function() save() end)
    on("kc_reset",                function() fact.kc_x = -1; fact.kc_y = -1; save() end)
    on("kc_preset", function(v)
        local p = math.floor(clamp(number(v, 0), 0, 4))
        if p == 0 then
            fact.kc_x, fact.kc_y = -1, -1      -- bottom-left (default)
        elseif p == 1 then
            fact.kc_x, fact.kc_y = -2, -1      -- bottom-center
        elseif p == 2 then
            fact.kc_x, fact.kc_y = -3, -1      -- bottom-right
        elseif p == 3 then
            fact.kc_x, fact.kc_y = -1, -2      -- top-left
        else
            fact.kc_x, fact.kc_y = -3, -2      -- top-right
        end
        save()
    end)
    on("ipc_toggle_keycast", function(arg)
        local mode = tostring(arg or ""):lower()
        if mode == "on" then
            fact.kc_on = true
        elseif mode == "off" then
            fact.kc_on = false
        elseif mode == "pin" then
            fact.kc_pinned = true
        elseif mode == "unpin" then
            fact.kc_pinned = false
        else
            fact.kc_on = not truthy(fact.kc_on)
        end
    end)
    on("bar_order_move", function(code)
        code = math.floor(number(code, -1) + 0.5)
        local slot = math.floor(code / 2) + 1
        local dir = (code % 2 == 0) and -1 or 1
        local target = slot + dir
        cfg.bar_order = normalize_bar_order(cfg.bar_order)
        if slot >= 1 and slot <= #cfg.bar_order and target >= 1 and target <= #cfg.bar_order then
            cfg.bar_order[slot], cfg.bar_order[target] = cfg.bar_order[target], cfg.bar_order[slot]
            sync_bar_order()
            save()
        end
    end)
    on("bar_order_reset", function()
        cfg.bar_order = normalize_bar_order(BAR_ORDER_DEFAULT)
        sync_bar_order()
        save()
    end)
    on("fact:lock_blur", function() save() end)
    on("fact:lock_12h", function() save() end)
    on("fact:lock_ampm", function() save() end)
    on("fact:lock_media", function() save() end)
    on("fact:lock_secs", function() save() end)
    on("fact:lock_power", function() save() end)
    on("fact:lock_px", function() save() end)
    on("fact:lock_date", function() save() end)
    on("fact:lock_mask", function() save() end)
    on("fact:lock_pal", function() save() end)
    on("fact:idle_lock_i", function(v)
        local i = math.floor(clamp(number(v, 0), 0, #IDLE_STEPS - 1))
        fact.idle_lock_seconds = IDLE_STEPS[i + 1]
        text.idle_lock_t = idle_words(IDLE_STEPS[i + 1])
        save()
        apply_idle()
    end)
    on("fact:idle_off_i", function(v)
        local i = math.floor(clamp(number(v, 0), 0, #IDLE_STEPS - 1))
        fact.idle_off_seconds = IDLE_STEPS[i + 1]
        text.idle_off_t = idle_words(IDLE_STEPS[i + 1])
        save()
        apply_idle()
    end)
    on("fact:panel_open", function()
        if truthy(fact.panel_open) then
            fact.todo_open = false
            if truthy(fact.center_open) then center.close() end
        end
        recompute_quiet()
    end)
    on("settings_close", function()
        fact.panel_open = false
    end)
    on("fact:launch_open", function()
        if truthy(fact.launch_open) then
            fact.todo_open = false
            text.query = ""
            search_now()
            if truthy(fact.center_open) then center.close() end
        end
        recompute_quiet()
    end)
    on("launch_close", function()
        fact.launch_open = false
    end)
    on("fact:drawer_motion", function() save() end)
    on("fact:drawer_neck", function() save() end)
    on("fact:drawer_pop", function() save() end)
    on("fact:frame_wave_on", function() save() end)
    on("fact:frame_wave_strength", function() save() end)
    on("fact:frame_wave_speed", function() save() end)
    on("fact:edge_wave_on", function() save() end)
    on("fact:edge_wave_height", function() save() end)
    on("fact:edge_wave_speed", function() save() end)

    on("text:font_query", function() refresh_fonts() end)
    on("weather_apply", function()
        local city = tostring(text.weather_city or ""):gsub("^%s+", ""):gsub("%s+$", "")
        text.weather_city = city
        cfg.weather_city = city
        save()
    end)
    on("ui_sound", function() play_panel_sound() end)
    on("fact:nt_pos", function()
        cfg.nt_pos = clamp(number(fact.nt_pos, 1), 0, 1)
        save()
    end)
    on("fact:nt_drift", function()
        cfg.nt_drift = truthy(fact.nt_drift)
        save()
    end)
    on("fact:nt_sound", function()
        local v = math.floor(clamp(number(fact.nt_sound, 1), 1, #NT_SOUNDS))
        if fact.nt_sound ~= v then fact.nt_sound = v end
        cfg.nt_sound = v
        nt_set_sound_name()
        save()
    end)
    on("fact:nt_snd_on", function()
        cfg.nt_snd_on = truthy(fact.nt_snd_on)
        save()
        if cfg.nt_snd_on then nt_sound(fact.nt_sound) end
    end)
    on("fact:nt_dnd", function()
        cfg.nt_dnd = truthy(fact.nt_dnd)
        save()
        if not cfg.nt_dnd then nt_pump() end
    end)
    on("fact:nt_secs", function()
        local v = math.floor(clamp(number(fact.nt_secs, 6), 2, 60))
        if fact.nt_secs ~= v then fact.nt_secs = v end
        cfg.nt_secs = v
        save()
    end)
    on("nt_close", function() nt_finish() end)
    on("nt_act", function(i)
        if nt_now then
            local a = (nt_now.actions or {})[math.floor(number(i, 0)) + 1]
            if a then pcall(sys.call, "notifications.invoke", nt_now.id, a.key) end
        end
        nt_finish()
    end)
    on("nt_clear", function()
        pcall(sys.call, "notifications.clear")
        nt_hist = {}
        nt_save_hist()
        fact.nt_unread = 0
        nt_finish()
    end)
    on("nt_history_dismiss", function(i)
        local idx = math.floor(number(i, -1)) + 1
        if idx >= 1 and idx <= #nt_hist then
            local h = nt_hist[idx]
            if h and h.id then pcall(sys.call, "notifications.dismiss", h.id) end
            table.remove(nt_hist, idx)
            fact.nt_unread = math.max(0, number(fact.nt_unread, 0) - 1)
            nt_save_hist()
        end
    end)
    on("fact:nt_center", function()
        if truthy(fact.nt_center) then
            fact.nt_unread = 0
            nt_save_hist()
            fact.panel_open, fact.launch_open, fact.todo_open = false, false, false
            if truthy(fact.center_open) then center.close() end
        end
        recompute_quiet()
    end)
    on("nt_center_toggle", function()
        fact.nt_center = not truthy(fact.nt_center)
        if truthy(fact.nt_center) then
            fact.panel_open, fact.launch_open, fact.todo_open = false, false, false
            nt_save_hist()
            fact.nt_unread = 0
        end
        recompute_quiet()
    end)
    on("nt_center_close", function() fact.nt_center = false end)
    on("nt_history_act", function(i)
        local h = nt_hist[math.floor(number(i, 0)) + 1]
        if h and h.id then pcall(sys.call, "notifications.invoke", h.id, "default") end
        fact.nt_center = false
    end)
    on("nt_settings", function()
        fact.nt_center = false
        fact.settings_page = 5
        fact.panel_open = true
        fact.launch_open = false
    end)
    on("nt_dnd_toggle", function()
        fact.nt_dnd = not truthy(fact.nt_dnd)
        cfg.nt_dnd = truthy(fact.nt_dnd)
        save()
        if not cfg.nt_dnd then nt_pump() end
    end)
    on("nt_sound_toggle", function()
        fact.nt_snd_on = not truthy(fact.nt_snd_on)
        cfg.nt_snd_on = truthy(fact.nt_snd_on)
        save()
        if cfg.nt_snd_on then nt_sound(fact.nt_sound) end
    end)
    on("nt_sound_set", function(d)
        local v = math.floor(number(fact.nt_sound, 1)) + math.floor(number(d, 0))
        if v < 1 then v = #NT_SOUNDS elseif v > #NT_SOUNDS then v = 1 end
        fact.nt_sound = v
        cfg.nt_sound = v
        nt_set_sound_name()
        save()
        nt_sound(v)
    end)
    on("nt_pos_set", function(v)
        fact.nt_pos = clamp(number(v, 1), 0, 1)
    end)
    on("nt_drift_toggle", function()
        fact.nt_drift = not truthy(fact.nt_drift)
        cfg.nt_drift = truthy(fact.nt_drift)
        save()
    end)
    on("nt_test", function()
        run("sh", { "-c", "notify-send -a pleamar-shell 'Notification test' 'This is how a notification looks and sounds.'" }, function(_, code)
            if code ~= 0 then log("notify-send failed") end
        end)
    end)
    on("fact:snd_on", function()
        cfg.snd_on = truthy(fact.snd_on)
        save()
        if cfg.snd_on then play_panel_sound() end
    end)
    on("wall_refresh", function() refresh_wallpapers(true) end)
    on("fact:wall_auto", function()
        cfg.wallpaper_auto = truthy(fact.wall_auto)
        if cfg.wallpaper_auto then reset_wall_countdown()
        else fact.wall_remain = 0; update_wall_next() end
        save()
    end)
    on("fact:wall_minutes", function()
        local v = math.floor(clamp(number(fact.wall_minutes, 5), 1, 60))
        if fact.wall_minutes ~= v then fact.wall_minutes = v end
        cfg.wallpaper_minutes = v
        if truthy(fact.wall_auto) then reset_wall_countdown() end
        save()
    end)
    on("fact:wall_transition", function()
        local v = math.floor(clamp(number(fact.wall_transition, WALL_TRANSITION_DEFAULT), 0, #WALL_TRANSITIONS - 1))
        if fact.wall_transition ~= v then fact.wall_transition = v end
        cfg.wallpaper_transition = v
        text.wall_transition_name = WALL_TRANSITIONS[v + 1] or "off"
        save()
    end)
    on("fact:wall_transition_ms", function()
        local v = math.floor(clamp(number(fact.wall_transition_ms, WALL_TRANSITION_MS), 50, 2000))
        if fact.wall_transition_ms ~= v then fact.wall_transition_ms = v end
        cfg.wallpaper_transition_ms = v
        save()
    end)
    on("wall_apply", function()
        local chosen = tostring(text.wall_choice or "")
        if chosen ~= "" then set_wallpaper(chosen, true) end
    end)
    on("wall_prev", function() prev_wallpaper() end)
    on("wall_next", function() next_wallpaper() end)
    on("wall_random", function()
        if #wall_files == 0 then return end
        local cur = tostring(text.wallpaper or "")
        local idx = 1
        if #wall_files > 1 then
            local cur_i = 0
            for i, p in ipairs(wall_files) do
                if p == cur then cur_i = i break end
            end
            idx = math.random(1, #wall_files)
            if idx == cur_i then
                idx = (cur_i % #wall_files) + 1
            end
        end
        local picked = wall_files[idx]
        if picked then
            fact.wp_page = math.floor((idx - 1) / 9)
            set_wallpaper(picked, true)
        end
    end)
    on("fact:wp_page", function() show_wall_page() end)

    --  Lock screen settings Example bar: mirror lockscreen's random glyphs safely.
    do
        local LB_SYMS = { "#", "@", "&", "%", "+", "*", "~", "?", "!", "$", "^", "=" }
        local lb_list = {}
        local function utf8_len_approx(s)
            local _, count = tostring(s or ""):gsub("[^\128-\191]", "")
            return count
        end
        on("text:lb_pw", function(v)
            local want = math.min(18, utf8_len_approx(v))
            while #lb_list < want do
                lb_list[#lb_list + 1] = {
                    idx = math.random(0, 15),
                    rot = math.random(-20, 20),
                    outline = math.random() < 0.35,
                    ci = math.random(0, 59),
                    sym = LB_SYMS[math.random(1, #LB_SYMS)],
                }
            end
            while #lb_list > want do
                table.remove(lb_list)
            end
            model.lb_glyphs = lb_list
        end)
        on("lb_submit", function()
            if #lb_list > 0 then
                fact.lb_ok = true
                text.lb_pw = ""
                lb_list = {}
                model.lb_glyphs = {}
                after(900, function() fact.lb_ok = false end)
            end
        end)
        on("fact:panel_open", function(v)
            if not truthy(v) and text.lb_pw ~= "" then
                text.lb_pw = ""
                lb_list = {}
                model.lb_glyphs = {}
                fact.lb_ok = false
            end
        end)
    end
    on("font_pick", function(i)
        local chosen = font_matches[math.floor(number(i, -1)) + 1]
        if chosen then
            text.font_choice = chosen
            text.font_status = ""
        end
    end)
    on("font_apply", function()
        local chosen = tostring(text.font_choice or "Space Grotesk")
        --  Keep `font_family` as the font the running process actually loaded.
        --  The saved choice is applied by a manual service restart.
        cfg.font_family = chosen
        text.font_choice = chosen
        text.font_status = "Saved; restart pleamar-shell.service to apply"
        save(function(code)
            if code ~= 0 then log("font choice could not be saved") end
        end)
    end)
    on("text:query", function()
        after(60, function()
            if truthy(fact.launch_open) then search_now() end
        end)
    end)
    on("submit:query", function()
        if truthy(fact.launch_open) then run_result(math.floor(number(fact.la_sel, 0)) + 1) end
    end)
    on("launch_submit", function()
        if truthy(fact.launch_open) then run_result(math.floor(number(fact.la_sel, 0)) + 1) end
    end)
    on("launch", function(i)
        if not truthy(fact.launch_open) then return end
        run_result(math.floor(number(i, 0)) + 1)
    end)
    on("la_hint", function(i)
        local prefix = ({ "#", ">", ":", "^", "~", "@", "?", "!", "=", "?" })[math.floor(number(i, 0)) + 1]
        if prefix then text.query = prefix; search_now() end
    end)
    on("la_move", function(d)
        local n = #results
        if n == 0 then return end
        local at = math.floor(number(fact.la_sel, 0) + number(d, 0) + 0.5)
        if at < 0 then at = n - 1 elseif at >= n then at = 0 end
        fact.la_sel = at
    end)

    --  ── IPC: open the panels from a terminal ───────────────────────────
    --  Set the public fact first so the surface is opening, then focus the
    --  query after it has had one frame to appear.  Focusing a field also
    --  asks the compositor for the keyboard, so the search is usable at once.
    on("ipc_open_search", function()
        center.close()
        fact.panel_open = false
        fact.nt_center = false
        fact.launch_open = true
        text.query = ""
        search_now()
    end)
    on("ipc_open_settings", function(page)
        center.close()
        if page ~= nil and tostring(page) ~= "" then
            local p = math.floor(number(page, 0))
            if p >= 0 and p <= 13 then fact.settings_page = p end
        end
        fact.launch_open = false
        fact.nt_center = false
        fact.panel_open = true
    end)
    on("lock_now", function()
        center.close()
        fact.panel_open = false
        fact.launch_open = false
        save(function(code)
            if code ~= 0 or shell_root == "" then return end
            after(180, function()
                run("sh", { "-c", shq(shell_root .. "/bin/pleamar-lock") .. " lock" }, function(_, c)
                    if c ~= 0 then log("lock could not start") end
                end)
            end)
        end)
    end)
    on("lock_test", function()
        center.close()
        fact.panel_open = false
        fact.launch_open = false
        save(function(code)
            if code ~= 0 or shell_root == "" then return end
            after(180, function()
                run("sh", { "-c", shq(shell_root .. "/bin/pleamar-lock") .. " test" }, function(_, c)
                    if c ~= 0 then log("test lock could not start") end
                end)
            end)
        end)
    end)
    on("ipc_open_notifications", function()
        center.close()
        fact.panel_open = false
        fact.launch_open = false
        fact.nt_center = true
        fact.nt_unread = 0
    end)
    --  ── the lock scene, kept alive ─────────────────────────────────────
    --  pleamar-lock-keeper supervises the lock scene on its own; keep a light
    --  15 s safety check here as a fallback without hammering the process table.
    local lock_watch_busy, lock_watch_ready = false, false
    after(5000, function() lock_watch_ready = true end)
    every(15000, function()
        if shell_root == "" or not lock_watch_ready or lock_watch_busy then return end
        lock_watch_busy = true
        local helper = shq(shell_root .. "/bin/pleamar-lock")
        run("sh", { "-c", helper .. " alive" }, function(_, alive)
            if alive == 0 then
                lock_watch_busy = false
                return
            end
            local lock_hint = 'sid=${XDG_SESSION_ID:-$(loginctl list-sessions --no-legend 2>/dev/null | while read -r s uid user rest; do [ "$user" = "$USER" ] && { echo "$s"; break; }; done)}; loginctl show-session "$sid" -p LockedHint --value 2>/dev/null'
            run("sh", { "-c", lock_hint }, function(out)
                local locked = tostring(out or ""):lower():find("yes") ~= nil
                log("lock scene is gone; " .. (locked and "re-locking" or "starting it again"))
                run("sh", { "-c", helper .. (locked and " lock" or " ensure") }, function(_, code)
                    if code ~= 0 then log("lock scene could not be restarted") end
                    lock_watch_busy = false
                end)
            end)
        end)
    end)
end

return M
