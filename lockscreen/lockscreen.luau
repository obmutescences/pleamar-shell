-- The lock screen's logic. It only reports facts: what the wallpaper's blur is called, who is logged
-- in, what is playing, what the password looks like as shapes, and whether the password was right.

-- ── Settings ─────────────────────────────────────────────────────────────────────────────────────────
-- `lockscreen.json`, in this scene's own folder (~/.local/share/pleamar/lockscreen): what is missing from it, or wrong in it, is the
-- default below, and a file that is not there is written so that there is one to edit. It is read when the scene starts.
--   blur        how blurred the wallpaper is, in pixels at 1920 wide: 18 (light), 36 (medium), 60 (heavy), or anything between
--   show_media  the player's pill under the password bar
--   use_12_hour 12 or 24 hour clock;  show_am_pm: the AM/PM pill beside a 12 hour clock
--   date_format "long" (Wednesday, September 30, 2026), "standard" (Wed, Sep 30, 2026), "dayFirst" (30 September 2026), "iso" (2026-09-30)
--   mask_style  what a typed character becomes: "shapes", "dots", "asterisks" or "special" (a random symbol)
--   clock_size  the clock's size in pixels: 100, 150 or 200 (anything from 80 to 240 works; the card below follows)
--   show_seconds H:MM:SS on the clock
--   show_power  the sleep, restart and power off buttons at the bottom (each is held for a second)
--   monitor     which monitor shows the lock: "all", or the name of one monitor; the others are covered in black. It is the
--               scene's `screens:` line that does it, which Vitreus's Settings page writes (see "Which monitor" below)
--   shape_palette the colours of those: "vibrant", "accent" (the theme's), "neon", "pastel" or "monochrome"
local cfg = { blur = 36, show_media = true, use_12_hour = true, show_am_pm = true, date_format = "long", mask_style = "shapes", shape_palette = "accent", clock_size = 200, show_seconds = false, show_power = true, monitor = "all" }
do
    local ok, saved = pcall(sys.ask, "files.read", "lockscreen.json", "json")
    if ok and type(saved) == "table" then
        for k, v in pairs(cfg) do
            if type(saved[k]) == type(v) then cfg[k] = saved[k] end
        end
        if type(cfg.blur) == "number" then cfg.blur = math.max(0, math.min(120, cfg.blur)) end
        if type(cfg.clock_size) == "number" then cfg.clock_size = math.max(80, math.min(240, cfg.clock_size)) end
    elseif ok and saved == nil then
        pcall(sys.call, "files.write", "lockscreen.json", cfg)
    end
end
fact.show_ampm = cfg.use_12_hour and cfg.show_am_pm
-- The settings as facts, for the shell's Settings page: it reads them with `get` and changes them with `fact` / `text` from outside, which
-- is what the handlers further down listen for (they do not fire for what is set here).
fact.cfg_blur = cfg.blur
fact.cfg_12h = cfg.use_12_hour
fact.cfg_ampm = cfg.show_am_pm
fact.cfg_media = cfg.show_media
text.cfg_date = cfg.date_format
local MASK_FACT = { shapes = "msk_shapes", dots = "msk_dots", asterisks = "msk_stars", special = "msk_special" }
local PAL_FACT = { vibrant = "mp_vibrant", accent = "mp_accent", neon = "mp_neon", pastel = "mp_pastel", monochrome = "mp_mono" }
local MASK_NAME, PAL_NAME = {}, {}
for k, v in pairs(MASK_FACT) do MASK_NAME[v] = k end
for k, v in pairs(PAL_FACT) do PAL_NAME[v] = k end
if not MASK_FACT[cfg.mask_style] then cfg.mask_style = "shapes" end
if not PAL_FACT[cfg.shape_palette] then cfg.shape_palette = "accent" end
fact.mask_style = MASK_FACT[cfg.mask_style]
fact.clock_px = cfg.clock_size
fact.show_power = cfg.show_power
fact.cfg_secs = cfg.show_seconds
fact.mask_pal = PAL_FACT[cfg.shape_palette]
local function save_cfg() pcall(sys.call, "files.write", "lockscreen.json", cfg) end

-- ── Which monitor ────────────────────────────────────────────────────────────────────────────────────
-- Only the chosen monitor shows the lock: the scene's `screens:` line names it (Vitreus's Settings page rewrites that line), and the rest
-- are covered in black. The keyboard goes to the monitor the pointer is on, so the pointer is brought to the chosen one as the lock closes.
text.cfg_monitor = cfg.monitor
on("text:cfg_monitor", function(t)
    t = (t or ""):match("^[%w%._%-]+$") and t or "all"
    cfg.monitor = t
    save_cfg()
end)
-- ── The clock ────────────────────────────────────────────────────────────────────────────────────────
local weekdays = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local zh_weekdays = { "星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六" }
local months = { "January", "February", "March", "April", "May", "June", "July", "August", "September",
                 "October", "November", "December" }

local function date_text(c)
    local wd, mo = weekdays[c.weekday + 1] or "", months[c.month] or ""
    if cfg.date_format == "standard" then return string.format("%s, %s %d, %d", wd:sub(1, 3), mo:sub(1, 3), c.day, c.year) end
    if cfg.date_format == "dayFirst" then return string.format("%d %s %d", c.day, mo, c.year) end
    if cfg.date_format == "iso" then return string.format("%04d-%02d-%02d", c.year, c.month, c.day) end
    return string.format("%s, %s %d, %d", wd, mo, c.day, c.year)
end

local last_clock = nil
local function show_clock(c)
    --  Seconds are their own text: no dot and no colon in front of them.
    text.clock_secs = cfg.show_seconds and string.format("%02d", c.second or 0) or ""
    local h, m
    if cfg.use_12_hour then
        h = c.hour % 12
        if h == 0 then h = 12 end
        text.clock_time = string.format("%d:%02d", h, c.minute)
    else
        h = c.hour
        text.clock_time = string.format("%02d:%02d", h, c.minute)
    end
    --  The glass face is four digit paths; seconds remain a separate text.
    fact.clock_d0 = math.floor(h / 10)
    fact.clock_d1 = h % 10
    fact.clock_d2 = math.floor(c.minute / 10)
    fact.clock_d3 = c.minute % 10
    text.clock_ampm = c.hour >= 12 and "PM" or "AM"
    text.clock_date = date_text(c)
    if tostring(text.clock_lunar or "") == "" then
        local zwd = zh_weekdays[c.weekday + 1] or ""
        if zwd ~= "" then
            text.clock_lunar = zwd
            fact.has_lunar = true
        end
    end
end
sys.watch("clock", function(c)
    local first = (last_clock == nil)
    last_clock = c
    if first or (fact.locked and fact.screen_on) then
        show_clock(c)
    end
end)
-- Keep last_clock fresh every second so locking shows the exact second on
-- frame 0, while updating scene text only when seconds are shown on a live lock.
sys.watch("clock.seconds", function(c)
    last_clock = c
    if cfg.show_seconds and fact.locked and fact.screen_on then
        show_clock(c)
    end
end)
local function truthy(v) return v == true or v == 1 or v == "true" end
on("fact:cfg_secs", function(v)
    cfg.show_seconds = truthy(v)
    save_cfg()
    if last_clock then show_clock(last_clock) end
end)
on("fact:show_power", function(v)
    cfg.show_power = truthy(v)
    save_cfg()
end)
on("fact:clock_px", function(v)
    local n = tonumber(v)
    if not n then return end
    cfg.clock_size = math.max(80, math.min(240, n))
    save_cfg()
end)
-- The power buttons: held for a second in the scene, so when this is called it was meant. They do not undo.
on("lock_power", function(i)
    if not fact.locked then return end
    i = math.floor(i + 0.5)
    if i == 0 then sys.call("session.suspend")
    elseif i == 1 then sys.call("session.reboot")
    elseif i == 2 then sys.call("session.poweroff") end
end)
on("fact:cfg_12h", function(v)
    cfg.use_12_hour = truthy(v)
    fact.show_ampm = cfg.use_12_hour and cfg.show_am_pm
    save_cfg()
    if last_clock then show_clock(last_clock) end
end)
on("fact:cfg_ampm", function(v)
    cfg.show_am_pm = truthy(v)
    fact.show_ampm = cfg.use_12_hour and cfg.show_am_pm
    save_cfg()
end)
on("fact:mask_style", function(v)
    local name = MASK_NAME[v]
    if name then cfg.mask_style = name; save_cfg() end
end)
on("fact:mask_pal", function(v)
    local name = PAL_NAME[v]
    if name then cfg.shape_palette = name; save_cfg() end
end)
on("text:cfg_date", function(t)
    if t == "long" or t == "standard" or t == "dayFirst" or t == "iso" then
        cfg.date_format = t
        save_cfg()
        if last_clock then show_clock(last_clock) end
    end
end)

-- ── Who is locked in ─────────────────────────────────────────────────────────────────────────────────
local home, user, runtime_dir = "", "", ""

local function lock_mark_path()
    if runtime_dir ~= "" then return runtime_dir .. "/pleamar-lock-held" end
    return nil
end

local function set_lock_mark(held)
    local p = lock_mark_path()
    if not p then return end
    if held then
        run("touch", { p }, function() end)
    else
        run("rm", { "-f", p }, function() end)
    end
end

local function unlock_logind_session()
    local ok_s, sid = pcall(sys.ask, "env", "XDG_SESSION_ID")
    if ok_s and type(sid) == "string" and sid ~= "" then
        run("loginctl", { "unlock-session", sid:gsub("%s+$", "") }, function() end)
    else
        run("loginctl", { "unlock-session" }, function() end)
    end
end

-- The lock scene is warmed at shell startup, but wallpaper colours can change
-- afterwards.  Keep the palette in a function so `pleamar-lock sync` can push
-- the current wallpaper colours before every lock.
local function push_palette()
    if home == "" then return end
    run("cat", { home .. "/.config/pleamar-shell/palette.json" }, function(out)
        local ok, pal = pcall(json.decode, out or "")
        if not ok or type(pal) ~= "table" then return end
        local function put(name, key)
            local hx = pal[key]
            if type(hx) ~= "string" then return end
            local r, g, b = hx:match("^#(%x%x)(%x%x)(%x%x)$")
            if not r then return end
            fact["LockPalette.pal_" .. name .. "_r"] = tonumber(r, 16) / 255
            fact["LockPalette.pal_" .. name .. "_g"] = tonumber(g, 16) / 255
            fact["LockPalette.pal_" .. name .. "_b"] = tonumber(b, 16) / 255
        end
        for _, key in ipairs({ "ink", "faint", "mint", "mintlo", "minthi", "panel", "deep", "tint", "off" }) do
            put(key, key)
        end
    end)
end

on("palette_sync", push_palette)

--  Defined below; the HOME callback can run before the file has finished
--  loading, so keep the name in scope here and assign it later.
local prepare_wallpaper

local function init_user(h, u)
    home = (h or ""):gsub("%s+$", "")
    user = (u or ""):gsub("%s+$", "")
    if prepare_wallpaper then prepare_wallpaper(true) end
    if user ~= "" then text.realname = user end
    push_palette()
    if user ~= "" then
        run("getent", { "passwd", user }, function(line)
            local gecos = (line or ""):match("^[^:]*:[^:]*:[^:]*:[^:]*:([^:]*):")
            local name = gecos and gecos:match("^[^,]*") or ""
            if name ~= "" then text.realname = name end
        end)
    end
    local candidates = { home .. "/.face", home .. "/.face.icon", "/var/lib/AccountsService/icons/" .. user }
    local function try(i)
        if i > #candidates then return end
        run("ls", { candidates[i] }, function(_, code)
            if code == 0 then
                text.avatar_path = candidates[i]
                fact.has_avatar = true
            else
                try(i + 1)
            end
        end)
    end
    if home ~= "" then try(1) end
end

do
    local ok_h, env_h = pcall(sys.ask, "env", "HOME")
    local ok_u, env_u = pcall(sys.ask, "env", "USER")
    local ok_r, env_r = pcall(sys.ask, "env", "XDG_RUNTIME_DIR")
    if ok_r and type(env_r) == "string" and env_r ~= "" then
        runtime_dir = env_r:gsub("%s+$", "")
    else
        run("printenv", { "XDG_RUNTIME_DIR" }, function(rout)
            rout = (rout or ""):gsub("%s+$", "")
            if rout ~= "" then runtime_dir = rout end
        end)
    end
    if ok_h and type(env_h) == "string" and env_h ~= "" then
        init_user(env_h, (ok_u and type(env_u) == "string") and env_u or "")
    else
        run("printenv", { "HOME" }, function(out)
            run("printenv", { "USER" }, function(uout)
                init_user(out, uout)
            end)
        end)
    end
end

-- ── What is playing ──────────────────────────────────────────────────────────────────────────────────
local last_media = nil
local function show_media_pill()
    local m = last_media
    fact.has_media = cfg.show_media and m ~= nil and (m.player or "") ~= "" and ((m.title or "") ~= "" or m.playing == true)
end
sys.watch("media", function(m)
    last_media = m
    if fact.locked and fact.screen_on then
        show_media_pill()
    end
end)
on("fact:cfg_media", function(v)
    cfg.show_media = truthy(v)
    save_cfg()
    show_media_pill()
end)
on("media_prev", function() sys.call("media.previous") end)
on("media_play", function() sys.call("media.toggle") end)
on("media_next", function() sys.call("media.next") end)

-- ── The wallpaper, made ready before it is needed ────────────────────────────────────────────────────
-- A lock has to be instant, so the two pictures it uses are made ahead of time, each time the wallpaper
-- changes: a sharp one, and one already blurred (a blur that smooth needs few pixels; one made at a tenth of the
-- screen's showed as round blobs when stretched over it). The names carry a hash of the wallpaper's path, so a new
-- wallpaper is a new file and never a stale cached one.
--
-- An `image` is declared with a fixed size in the scene (1280 x 720 for the sharp one, 960 x 540 for the blur), and
-- the picture is fitted inside that cell and then the cell is stretched over the screen. So both pictures are made
-- exactly 16:9 (the cell), from the wallpaper cropped to the MONITOR's shape and then squashed to fit it: drawn over
-- the screen, the cell stretches them back to the shape they had. They are small on purpose: pleamar keeps images and
-- glyphs in one 2048 x 2048 texture, and two 1920 x 1080 pictures filled it, so the clock's new digits had no room and
-- were not painted. The blur is smooth, so half the pixels lose nothing; the sharp one is only on screen while it
-- blurs away.
local prep_busy = false
local prep_started = 0
local prep_pending = false
local made_key = nil
local failed_key = nil

local function hash(str)
    local h = 5381
    for i = 1, #str do h = (h * 33 + string.byte(str, i)) % 4294967296 end
    return tostring(h)
end

-- What the scene draws is always the same two files, `sharp.jpg` and `blur.jpg`, overwritten with the new
-- wallpaper's pictures and asked for again by a version on the end of the path (`blur.jpg?7`): that is how pleamar
-- is told a file written under the same name has changed. (A scene that instead was pointed at a new file
-- name each time, and had the old files deleted, drew nothing on the lock: it went on asking for a path that
-- was gone.) Both files are bounded (1280x720 sharp, 960x540 blur) so the 2048x2048 atlas is never exhausted.
local publish_count = 0

local function publish(s, b, done)
    local dir = home .. "/.cache/pleamar-shell/lockscreen"
    local fs = dir .. "/sharp.jpg"
    local fb = dir .. "/blur.jpg"
    run("cp", { "-f", s, fs }, function(_, c1)
        run("cp", { "-f", b, fb }, function(_, c2)
            if c1 == 0 and c2 == 0 then
                publish_count = publish_count + 1
                local version = "?" .. (os.time() * 100 + publish_count % 100)
                text.wp_sharp = fs .. version
                text.wp_blur = fb .. version
                fact.has_wall = true
            else
                log("lock wallpaper: publish failed (" .. tostring(c1) .. ", " .. tostring(c2) .. ")")
            end
            if done then done() end
        end)
    end)
end

prepare_wallpaper = function(force)
    --  A `run` callback that never comes (a scene started during a lock race,
    --  a killed helper) used to leave prep_busy true for the rest of the
    --  process: every lock after that had no wallpaper at all.
    if prep_busy then
        if os.time() - prep_started < 15 then
            if force then prep_pending = true end
            return
        end
        prep_busy = false
    end
    if home == "" then
        log("lock wallpaper: HOME is not ready")
        return
    end
    --  A scene started by the keeper is already locked.  It still needs the
    --  wallpaper of the current config; the old code returned here and left
    --  the previous blur (often made for another wallpaper) on the lock.
    if fact.locked and fact.has_wall and not force then return end
    prep_busy = true
    prep_started = os.time()
    local dir = home .. "/.cache/pleamar-shell/lockscreen"
    local function done()
        prep_busy = false
        if prep_pending then
            prep_pending = false
            prepare_wallpaper(true)
        end
    end
    run("cat", { home .. "/.config/pleamar-shell/config.json" }, function(out)
        local ok, data = pcall(json.decode, out or "")
        local path = ok and type(data) == "table" and data.wallpaper or nil
        if type(path) ~= "string" or path == "" then return done() end
        run("niri", { "msg", "outputs" }, function(oout)
            local geo = (oout or ""):match("Logical size: (%d+x%d+)") or "2560x1440"
            local sigma = cfg.blur / 4          -- the blurred picture is made at 480 wide, a quarter of the screen
            local key = hash(string.format("6 %g %s", sigma, geo) .. path)
            if key == made_key or key == failed_key then return done() end
            local s = dir .. "/sharp-" .. key .. ".jpg"
            local b = dir .. "/blur-" .. key .. ".jpg"
            -- the pictures of earlier wallpapers are no longer needed
            local function forget_old()
                run("ls", { dir }, function(listing)
                    for name in (listing or ""):gmatch("[^\n]+") do
                        if (name:match("^sharp%-%d+%.jpg$") or name:match("^blur%-%d+%.jpg$")) and not name:find("-" .. key .. ".jpg", 1, true) then
                            run("rm", { "-f", dir .. "/" .. name }, function() end)
                        end
                    end
                end)
            end
            run("ls", { s, b }, function(_, code)
                if code == 0 then
                    made_key = key
                    failed_key = nil
                    publish(s, b, done)
                    return
                end
                run("mkdir", { "-p", dir }, function()
                    run("magick", {
                        path, "-resize", geo .. "^", "-gravity", "center", "-extent", geo,
                        "-write", "mpr:crop", "+delete",
                        "mpr:crop", "-resize", "1280x720!", "-quality", "92", "-sampling-factor", "4:4:4", "-write", s, "+delete",
                        "mpr:crop", "-resize", "480x", "-blur", "0x" .. sigma, "-resize", "960x540!", "-quality", "95", "-sampling-factor", "4:4:4", b,
                    }, function(_, c2)
                        if c2 == 0 then
                            made_key = key
                            failed_key = nil
                            publish(s, b, function()
                                forget_old()
                                done()
                            end)
                        else
                            failed_key = key
                            log("lock wallpaper: sharp/blur render failed (" .. tostring(c2) .. ")")
                            done()
                        end
                    end)
                end)
            end)
        end)
    end)
end
on("fact:cfg_blur", function(v)
    local n = tonumber(v)
    if not n then return end
    cfg.blur = math.max(0, math.min(120, n))
    save_cfg()
    made_key = nil                          -- the blurred picture is made again, at the new blur
    failed_key = nil
    prepare_wallpaper(true)
end)
--  The cache is the last pair the lock actually drew. Show it immediately on
--  a keeper restart, before `prepare_wallpaper` has finished reading config or
--  running magick; otherwise the lock falls back to the opaque deep box.
local function seed_wallpaper()
    if home == "" then
        after(1000, seed_wallpaper)
        return
    end
    local dir = home .. "/.cache/pleamar-shell/lockscreen"
    run("ls", { dir .. "/blur.jpg" }, function(_, code)
        if code == 0 then
            run("ls", { dir .. "/sharp.jpg" }, function(_, c_sharp)
                text.wp_sharp = (c_sharp == 0) and (dir .. "/sharp.jpg") or (dir .. "/blur.jpg")
                text.wp_blur = dir .. "/blur.jpg"
                fact.has_wall = true
                log("lock wallpaper: cache seed")
                prepare_wallpaper(true)
            end)
        else
            prepare_wallpaper(true)
        end
    end)
end
after(800, seed_wallpaper)
every(5000, function()
    if fact.locked and fact.screen_on and not fact.has_wall then seed_wallpaper() end
end)

--  A DPMS-off monitor must not keep the lock painting: the wall of frames is
--  what grows niri's heap. `screen_on` stops the clock's spin; the keeper pushes
--  changes within 0.5 s, and this relaxed fallback covers standalone runs.
local function check_screen()
    if not fact.locked then return end
    run("ls", { "/sys/class/drm" }, function(listing)
        if not fact.locked then return end
        local any, pending = false, 0
        for name in (listing or ""):gmatch("[^\n]+") do
            if name:match("^card%d+%-") and not name:find("Writeback") then
                pending = pending + 1
                run("cat", { "/sys/class/drm/" .. name .. "/dpms" }, function(out, code)
                    if code == 0 and (out or ""):match("On") then any = true end
                    pending = pending - 1
                    if pending == 0 then fact.screen_on = any end
                end)
            end
        end
        if pending == 0 then fact.screen_on = false end
    end)
end
every(15000, check_screen)
on("fact:screen_on", function(v)
    if truthy(v) and fact.locked then
        if last_clock then show_clock(last_clock) end
        show_media_pill()
        if not fact.has_wall then seed_wallpaper() end
    end
end)

-- ── The password, as shapes ──────────────────────────────────────────────────────────────────────────
-- Every character typed becomes a random shape (one of 16), turned a random quarter and, one time in
-- five, only an outline. The password itself never leaves the input.
local rotations = { 0, 45, 90, 135, 180, 225, 270, 315 }
local symbols = { "!", "@", "#", "$", "%", "^", "&", "*", "~", "?", "§", "+", "=", "<", ">", "/" }
local list = {}
local dying = {}          -- shapes taken back, newest first, still shown while they rewind (about half a second)
local rewinding = 0       -- a clear is unsaying the shapes one by one: counts the ones still to go, so a new password can cut it short

-- A shape taken back is a spring, the one the Unsaid Word Rewind component uses (stiffness .18, friction .8 a frame, nudged in at -.04): it drops past nothing
-- and is gone in about four frames, thin and tall, while the ones after it close up. `life` is how much of it is left, 1 to 0.
local K, D = 0.18, 0.8
local ticking = false

local function life_of(s) return math.max(s.p, 0) end

local function publish()
    -- the list holds at most 40; a longer password shows its last 40
    local shown = {}
    local first = math.max(1, #list - 39)
    for i = first, #list do
        local s = list[i]
        shown[#shown + 1] = { idx = s.idx, rot = s.rot, outline = s.outline, ci = s.ci, sym = s.sym, life = 1, last = (i == #list) }
    end
    for _, s in ipairs(dying) do
        if #shown >= 40 then break end
        shown[#shown + 1] = { idx = s.idx, rot = s.rot, outline = s.outline, ci = s.ci, sym = s.sym, life = life_of(s), last = false }
    end
    model.shapes = shown
end

-- The ones on their way out are sprung here, every frame, only while there are any.
local function tick()
    if #dying == 0 then ticking = false; return end
    for i = #dying, 1, -1 do
        local d = dying[i]
        d.v = (d.v + (0 - d.p) * K) * D
        d.p = d.p + d.v
        if d.p <= 0 then table.remove(dying, i) end
    end
    publish()
    after(16, tick)
end

-- Take the last shape back: it goes to the front of the ones on their way out.
local function unsay_one()
    local s = table.remove(list)
    if not s then return end
    s.p, s.v = 1, -0.04
    table.insert(dying, 1, s)
    if not ticking then ticking = true; after(16, tick) end
end

local function set_shapes(n)
    if n > #list then
        rewinding = 0
        dying = {}                                  -- typing again: what was on its way out is gone
        for _ = #list + 1, n do
            list[#list + 1] = {
                idx = math.random(0, 15),
                rot = rotations[math.random(1, #rotations)],
                outline = math.random() < 0.22,
                ci = math.random(0, 59),                  -- the colour, from whatever palette is chosen (see the scene)
                sym = symbols[math.random(1, #symbols)],  -- and the symbol, for the "special" style
            }
        end
    elseif n == 0 and #list > 1 then
        -- cleared in one go: unsaid from the end, one every 70 ms, like holding Backspace
        rewinding = rewinding + 1
        local mine = rewinding
        local function step()
            if rewinding ~= mine or #list == 0 then return end
            unsay_one()
            publish()
            after(70, step)
        end
        step()
    else
        while #list > n do unsay_one() end
    end
    publish()
    fact.pw_len = n
end

on("text:password", function(t)
    if fact.right then return end
    local n = utf8.len(t) or #t
    if n ~= #list then set_shapes(n) end
end)

local function reset()
    list = {}
    dying = {}
    rewinding = 0
    model.shapes = {}
    fact.pw_len = 0
    fact.authing = false
    fact.wrong = false
    fact.right = false
    text.password = ""
    text.status = "System Locked"
end

on("clear", function()
    if fact.authing or fact.right then return end
    reset()
end)

-- ── Locking and unlocking ────────────────────────────────────────────────────────────────────────────
-- What has to happen once a lock is over, however it ended: nothing of it is left written (the password, its
-- shapes, the verdict). This is called from both ways a lock can end: from outside (`fact:locked`, which only fires
-- for a change made from outside the logic) and from the logic itself, when the password was right, which does not
-- fire it.
local function after_unlock()
    reset()
    fact.settled = false
    fact.safe = false                        -- a test lock (safe: Esc or a minute opens it) is a test of one lock only
    set_lock_mark(false)
    unlock_logind_session()
    --  This also runs when the logic itself unlocks (the password), where the
    --  `fact:locked` handler below does not fire.  The wallpaper may have
    --  changed while the lock was up.
    after(300, function() prepare_wallpaper(false) end)
end

local lock_gen = 0

on("fact:locked", function(v)
    lock_gen = lock_gen + 1
    local gen = lock_gen
    if truthy(v) then
        reset()
        fact.settled = false
        fact.screen_on = true
        if not truthy(fact.safe) then set_lock_mark(true) end
        if last_clock then show_clock(last_clock) end
        show_media_pill()
        check_screen()
        failed_key = nil
        --  A fresh scene can be told to lock before its first wallpaper tick.
        --  Prepare now so the lock never falls back to an older cache.
        prepare_wallpaper(true)
        -- the entrance is 2.2 s; after that only the ambient clock/water remain
        after(2400, function()
            if gen == lock_gen and fact.locked then fact.settled = true end
        end)
    else
        after_unlock()
    end
end)

on("tryauth", function()
    local pw = text.password
    if fact.authing or fact.right or fact.wrong or pw == "" then return end
    fact.authing = true
    text.status = "Verifying..."
    local ok_ask, res = pcall(sys.ask, "auth.check", pw)
    fact.authing = false
    if ok_ask and res == true then
        fact.right = true
        text.status = "Unlocked!"
        set_lock_mark(false)
        unlock_logind_session()
        after(320, function()
            fact.locked = false
            after_unlock()
        end)
    else
        fact.wrong = true
        text.status = "Incorrect password. Try again."
        after(650, function()
            reset()
        end)
    end
end)
