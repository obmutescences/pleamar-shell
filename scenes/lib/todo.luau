--  Todo list controller & JSON persistence (~/.config/pleamar-shell/todos.json).
--  Drives the top-bar unfinished counter (`todo_open_cnt` / `todo_open_txt`)
--  and the liquid-glass Todo drawer (`modules/todo/panel.plm`).

local M = {}

local function truthy(v)
    return v == true or v == 1
end

local function number(v, fallback)
    local n = tonumber(v)
    if n == nil then return fallback end
    return n
end

local function trim(s)
    return tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function sq(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function now_str(ts)
    return os.date("%Y-%m-%d %H:%M", ts)
end

local function fmt_display_time(full_str, ts)
    local s = trim(full_str)
    if s == "" and type(ts) == "number" and ts > 0 then
        s = now_str(ts)
    end
    if s == "" then return "" end
    local cur_year = os.date("%Y") .. "-"
    if s:sub(1, #cur_year) == cur_year then
        return s:sub(#cur_year + 1)
    end
    return s
end

local function row_index(arg)
    if type(arg) == "table" then
        arg = arg.idx or arg.index or arg[1]
    end
    local n = tonumber(arg)
    if n == nil then return -1 end
    return math.floor(n + 0.5)
end

function M.start(opts)
    opts = opts or {}
    local on_open = opts.on_open
    local on_state = opts.on_state
    local play_sound = opts.play_sound

    local items = {}
    local visible_ids = {}
    local id_seq = 0
    local save_running = false
    local save_pending = nil

    local function next_id(ts)
        id_seq = id_seq + 1
        return tostring(ts) .. "-" .. tostring(id_seq)
    end

    local function normalize_item(raw)
        if type(raw) ~= "table" then return nil end
        local title = trim(raw.title)
        if title == "" then return nil end
        local level = math.floor(number(raw.level, 1) + 0.5)
        if level ~= 1 and level ~= 2 then level = 1 end
        local done = truthy(raw.done)
        local created_ts = math.floor(number(raw.created_ts, 0))
        local created_at = trim(raw.created_at)
        if created_at == "" then
            if created_ts <= 0 then created_ts = os.time() end
            created_at = now_str(created_ts)
        end
        local done_ts = done and math.floor(number(raw.done_ts, 0)) or 0
        local done_at = done and trim(raw.done_at) or ""
        if done and done_at == "" then
            if done_ts <= 0 then done_ts = os.time() end
            done_at = now_str(done_ts)
        end
        local id = trim(raw.id)
        if id == "" then id = next_id(created_ts > 0 and created_ts or os.time()) end
        return {
            id = id,
            title = title,
            level = level,
            done = done,
            created_at = created_at,
            created_ts = created_ts,
            done_at = done_at,
            done_ts = done_ts,
        }
    end

    local function flush_save()
        if save_running or not save_pending then return end
        local payload = save_pending
        save_pending = nil
        save_running = true
        local cmd = 'mkdir -p "$HOME/.config/pleamar-shell" 2>/dev/null; '
            .. 'tmp="$HOME/.config/pleamar-shell/.todos.json.tmp"; '
            .. 'printf %s ' .. sq(json.encode(payload))
            .. ' > "$tmp" && mv -f "$tmp" "$HOME/.config/pleamar-shell/todos.json"'
        local wrote, err = pcall(run, "sh", { "-c", cmd }, function()
            save_running = false
            flush_save()
        end)
        if not wrote then
            save_running = false
            log("todos could not be saved: " .. tostring(err))
        end
    end

    local function persist()
        local out = {}
        for i, it in ipairs(items) do
            out[i] = {
                id = it.id,
                title = it.title,
                level = it.level,
                done = it.done,
                created_at = it.created_at,
                created_ts = it.created_ts,
                done_at = it.done_at,
                done_ts = it.done_ts,
            }
        end
        save_pending = out
        flush_save()
    end

    local function sort_items()
        table.sort(items, function(a, b)
            if a.done ~= b.done then
                return not a.done
            end
            if not a.done then
                if a.level ~= b.level then
                    return a.level < b.level
                end
                if a.created_ts ~= b.created_ts then
                    return a.created_ts > b.created_ts
                end
            else
                if a.done_ts ~= b.done_ts then
                    return a.done_ts > b.done_ts
                end
                if a.created_ts ~= b.created_ts then
                    return a.created_ts > b.created_ts
                end
            end
            return a.id > b.id
        end)
    end

    local function empty_hint(flt)
        if flt == 1 then return "All caught up — no active tasks" end
        if flt == 2 then return "No P1 tasks yet" end
        if flt == 3 then return "No P2 tasks yet" end
        if flt == 4 then return "No completed tasks yet" end
        return "No tasks yet — type above and press Enter"
    end

    local function sync_ui()
        sort_items()
        local open_cnt, p1_open, p2_open, done_cnt = 0, 0, 0, 0
        for _, it in ipairs(items) do
            if it.done then
                done_cnt = done_cnt + 1
            else
                open_cnt = open_cnt + 1
                if it.level == 1 then
                    p1_open = p1_open + 1
                else
                    p2_open = p2_open + 1
                end
            end
        end
        local total = #items
        local ratio = total > 0 and (done_cnt / total) or 0

        fact.todo_open_cnt = open_cnt
        fact.todo_p1_open = p1_open
        fact.todo_p2_open = p2_open
        fact.todo_done_cnt = done_cnt
        fact.todo_total_cnt = total
        fact.todo_done_ratio = ratio

        text.todo_open_txt = tostring(open_cnt)
        text.todo_p1_txt = tostring(p1_open)
        text.todo_p2_txt = tostring(p2_open)
        text.todo_done_txt = tostring(done_cnt)
        if total > 0 then
            text.todo_rate_txt = string.format("DONE %d/%d · %d%%", done_cnt, total, math.floor(ratio * 100 + 0.5))
        else
            text.todo_rate_txt = "0/0 · IDLE"
        end

        local flt = math.floor(number(fact.todo_filter, 0) + 0.5)
        text.todo_empty_txt = empty_hint(flt)

        local rows = {}
        visible_ids = {}
        for _, it in ipairs(items) do
            local match = true
            if flt == 1 then
                match = not it.done
            elseif flt == 2 then
                match = (it.level == 1)
            elseif flt == 3 then
                match = (it.level == 2)
            elseif flt == 4 then
                match = it.done
            end
            if match and #rows < 64 then
                visible_ids[#visible_ids + 1] = it.id
                local created_fmt = fmt_display_time(it.created_at, it.created_ts)
                local done_fmt = it.done and fmt_display_time(it.done_at, it.done_ts) or ""
                rows[#rows + 1] = {
                    title = it.title,
                    level = it.level,
                    done = it.done,
                    created_txt = "Added " .. created_fmt,
                    done_txt = it.done and ("Done " .. done_fmt) or "",
                    has_done = it.done and done_fmt ~= "",
                }
            end
        end
        model.todo_rows = rows
    end

    local function find_by_row(idx0)
        local id = visible_ids[idx0 + 1]
        if not id then return nil, nil end
        for i, it in ipairs(items) do
            if it.id == id then return it, i end
        end
        return nil, nil
    end

    local function add_current()
        local title = trim(text.todo_input)
        if title == "" then return end
        local lvl = math.floor(number(fact.todo_new_level, 1) + 0.5)
        if lvl ~= 1 and lvl ~= 2 then lvl = 1 end
        local ts = os.time()
        items[#items + 1] = {
            id = next_id(ts),
            title = title,
            level = lvl,
            done = false,
            created_at = now_str(ts),
            created_ts = ts,
            done_at = "",
            done_ts = 0,
        }
        text.todo_input = ""
        --  If user is currently filtering "DONE" or the other level, switch
        --  to "ALL" so the newly added item is immediately visible.
        local flt = math.floor(number(fact.todo_filter, 0) + 0.5)
        if flt == 4 or (flt == 2 and lvl ~= 1) or (flt == 3 and lvl ~= 2) then
            fact.todo_filter = 0
        end
        sync_ui()
        persist()
        if play_sound then play_sound() end
    end

    local function set_open(v)
        local want = truthy(v)
        if want then
            if on_open then on_open() end
            fact.todo_open = true
            sync_ui()
        else
            fact.todo_open = false
        end
        if on_state then on_state() end
    end

    local function load_disk()
        local cmd = '[ -f "$HOME/.config/pleamar-shell/todos.json" ] && cat "$HOME/.config/pleamar-shell/todos.json"'
        pcall(run, "sh", { "-c", cmd }, function(out, code)
            if code == 0 and out and out ~= "" then
                local ok, decoded = pcall(json.decode, out)
                if ok and type(decoded) == "table" then
                    local loaded = {}
                    for _, raw in ipairs(decoded) do
                        local it = normalize_item(raw)
                        if it then loaded[#loaded + 1] = it end
                    end
                    items = loaded
                else
                    log("todos.json could not be parsed; starting empty")
                end
            end
            sync_ui()
        end)
    end

    --  Event bindings
    on("todo_toggle", function()
        set_open(not truthy(fact.todo_open))
    end)
    on("todo_close", function()
        set_open(false)
    end)
    on("fact:todo_open", function()
        if truthy(fact.todo_open) then
            if on_open then on_open() end
            sync_ui()
        end
        if on_state then on_state() end
    end)
    on("fact:todo_filter", function()
        sync_ui()
    end)
    on("todo_add", function()
        add_current()
    end)
    on("submit:todo_input", function()
        if truthy(fact.todo_open) then
            add_current()
        end
    end)
    on("todo_row_toggle", function(arg)
        local it = find_by_row(row_index(arg))
        if not it then return end
        it.done = not it.done
        if it.done then
            local ts = os.time()
            it.done_ts = ts
            it.done_at = now_str(ts)
        else
            it.done_ts = 0
            it.done_at = ""
        end
        sync_ui()
        persist()
    end)
    on("todo_row_level", function(arg)
        local it = find_by_row(row_index(arg))
        if not it then return end
        it.level = (it.level == 1) and 2 or 1
        sync_ui()
        persist()
    end)
    on("todo_row_del", function(arg)
        local _, pos = find_by_row(row_index(arg))
        if not pos then return end
        table.remove(items, pos)
        sync_ui()
        persist()
    end)
    on("todo_clear_done", function()
        local kept = {}
        local removed = false
        for _, it in ipairs(items) do
            if it.done then
                removed = true
            else
                kept[#kept + 1] = it
            end
        end
        if not removed then return end
        items = kept
        sync_ui()
        persist()
    end)

    sync_ui()
    load_disk()

    return {
        open = function() set_open(true) end,
        close = function() set_open(false) end,
        toggle = function() set_open(not truthy(fact.todo_open)) end,
        refresh = sync_ui,
    }
end

return M
