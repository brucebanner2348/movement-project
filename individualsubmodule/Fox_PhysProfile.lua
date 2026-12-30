-- Movement Project 2.0 | Independent submodule: Fox_PhysProfile.lua
-- Extracted from: Fox_Core.lua :: Fox_PhysProfile (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_PhysProfile.lua — Global Player & Team Physical Profiling System (v0.2.0)
-- Loads 7 archetypes (mapped to FL_2027.exe 9 stamina buckets @ 0x141E801D0
-- and injury damage/symptom tiers @ 0x141E78EB0), all clubs (teams.json),
-- full Transfermarkt-derived global database (players_all.tsv, fast TSV parser),
-- and overlays curated Arsenal/Chelsea entries (players.json).
-- Pure-Lua (zero pcall/require/dkjson needed in Sider's sandbox).
-- Safe by design: zero cached arena pointers across set_teams / context_reset,
-- zero .rdata edits, zero writes until PlayerMatch offsets are probe-verified.
-- Hotkey: [F6] toggles overlay visibility (avoids PassLab [P]).

local M = { version = "0.2.3" }

local show_overlay = true
local state = {
    archetypes = {},
    role_overrides = {},
    team_styles = {},
    teams = {},
    players = {},       -- curated players.json overrides
    players_all = {},   -- norm_key -> compact TSV record (all active players)
    ledger = {},
    counts = { arch = 0, team = 0, player = 0, curated = 0, ledger = 0 },
    match_active = false,
}

local function base_dir(ctx)
    local root = (ctx and ctx.sider_dir) or ""
    if root ~= "" and not root:match("[\\/]$") then
        root = root .. "\\"
    end
    return root .. "modules\\PhysProfile\\"
end

-- Simple ASCII-safe normalizer for player/club lookups (matches Python norm_key)
local function norm_key(s)
    if type(s) ~= "string" then return "" end
    local out = s:lower()
    out = out:gsub("[^a-z0-9]+", " ")
    out = out:gsub("^%s+", ""):gsub("%s+$", "")
    return out
end

-- Minimal pure-Lua JSON decoder (objects, arrays, strings, numbers, bool, null)
local function json_decode(s)
    if type(s) ~= "string" then return nil, "not a string" end
    local len = #s
    local i = 1

    local function skip_ws()
        local _, e = s:find("^[ \t\r\n]+", i)
        if e then i = e + 1 end
    end

    local parse_value

    local function parse_string()
        i = i + 1
        local out = {}
        while i <= len do
            local c = s:sub(i, i)
            if c == '"' then
                i = i + 1
                return table.concat(out)
            elseif c == "\\" then
                local n = s:sub(i + 1, i + 1)
                if n == '"' or n == "\\" or n == "/" then out[#out + 1] = n; i = i + 2
                elseif n == "b" then out[#out + 1] = "\b"; i = i + 2
                elseif n == "f" then out[#out + 1] = "\f"; i = i + 2
                elseif n == "n" then out[#out + 1] = "\n"; i = i + 2
                elseif n == "r" then out[#out + 1] = "\r"; i = i + 2
                elseif n == "t" then out[#out + 1] = "\t"; i = i + 2
                elseif n == "u" then
                    local hex = s:sub(i + 2, i + 5)
                    local code = tonumber(hex, 16)
                    if code and code < 128 then
                        out[#out + 1] = string.char(code)
                    else
                        out[#out + 1] = "?"
                    end
                    i = i + 6
                else
                    out[#out + 1] = n; i = i + 2
                end
            else
                local _, e = s:find('^[^"\\]+', i)
                if e then
                    out[#out + 1] = s:sub(i, e)
                    i = e + 1
                else
                    out[#out + 1] = c
                    i = i + 1
                end
            end
        end
        return nil, "unterminated string"
    end

    local function parse_number()
        local _, e = s:find("^-?%d+%.?%d*[eE]?[+-]?%d*", i)
        if not e then return nil, "bad number at " .. i end
        local n = tonumber(s:sub(i, e))
        i = e + 1
        if n == nil then return nil, "bad number" end
        return n
    end

    local function parse_array()
        i = i + 1
        local arr = {}
        skip_ws()
        if s:sub(i, i) == "]" then i = i + 1; return arr end
        while i <= len do
            local v, err = parse_value()
            if err then return nil, err end
            arr[#arr + 1] = v
            skip_ws()
            local c = s:sub(i, i)
            if c == "]" then i = i + 1; return arr end
            if c ~= "," then return nil, "expected , or ] at " .. i end
            i = i + 1
            skip_ws()
        end
        return nil, "unterminated array"
    end

    local function parse_object()
        i = i + 1
        local obj = {}
        skip_ws()
        if s:sub(i, i) == "}" then i = i + 1; return obj end
        while i <= len do
            if s:sub(i, i) ~= '"' then return nil, "expected string key at " .. i end
            local k, kerr = parse_string()
            if kerr then return nil, kerr end
            skip_ws()
            if s:sub(i, i) ~= ":" then return nil, "expected : at " .. i end
            i = i + 1
            skip_ws()
            local v, verr = parse_value()
            if verr then return nil, verr end
            obj[k] = v
            skip_ws()
            local c = s:sub(i, i)
            if c == "}" then i = i + 1; return obj end
            if c ~= "," then return nil, "expected , or } at " .. i end
            i = i + 1
            skip_ws()
        end
        return nil, "unterminated object"
    end

    parse_value = function()
        skip_ws()
        local c = s:sub(i, i)
        if c == "{" then return parse_object()
        elseif c == "[" then return parse_array()
        elseif c == '"' then return parse_string()
        elseif c == "t" and s:sub(i, i + 3) == "true" then i = i + 4; return true
        elseif c == "f" and s:sub(i, i + 4) == "false" then i = i + 5; return false
        elseif c == "n" and s:sub(i, i + 3) == "null" then i = i + 4; return nil
        else return parse_number()
        end
    end

    local val, err = parse_value()
    if err then return nil, err end
    return val, nil
end

local function try_load_json(path)
    if not io or not io.open then return nil, "io unavailable" end
    local f = io.open(path, "r")
    if not f then return nil, "missing" end
    local raw = f:read("*a")
    f:close()
    return json_decode(raw)
end

-- Fast TSV splitter preserving empty fields
local function split_tsv(line)
    local fields = {}
    local start = 1
    local n = 0
    while true do
        local pos = line:find("\t", start, true)
        n = n + 1
        if not pos then
            fields[n] = line:sub(start)
            break
        end
        fields[n] = line:sub(start, pos - 1)
        start = pos + 1
    end
    return fields
end

-- Loads compact players_all.tsv into state.players_all[norm_key] = compact table
-- Columns: 1=norm_key 2=name 3=tm_id 4=club 5=pos 6=height 7=age 8=arch
--          9=contact_win 10=jostle_resist 11=bully 12=balance_evasion 13=stagger_thr
--          14=metabolism 15=dashTired 16=defenceTired 17=dribbleTired 18=contactTired
--          19=recovery_mult 20=fatigue_inj_thr 21=tear_muscle 22=ligament 23=inflammation
--          24=w_inj_days 25=recent_mins 26=mv_eur
local function load_players_tsv(path)
    if not io or not io.open then return 0, "io unavailable" end
    local f = io.open(path, "r")
    if not f then return 0, "missing" end
    local map = {}
    local count = 0
    local first = true
    for line in f:lines() do
        if first then
            first = false
        elseif #line > 0 then
            local c = split_tsv(line)
            local nk = c[1]
            if nk and #nk > 0 then
                -- Store compact array: [1]=name,[2]=club,[3]=pos,[4]=height,[5]=age,[6]=arch,
                -- [7..11]=duel,[12..16]=stamina,[17..21]=injury,[22]=tm_id
                map[nk] = {
                    c[2], c[4], c[5], tonumber(c[6]) or 0, tonumber(c[7]) or 25, c[8] or "Balanced_Default",
                    tonumber(c[9]) or 1, tonumber(c[10]) or 1, tonumber(c[11]) or 1, tonumber(c[12]) or 1, tonumber(c[13]) or 1,
                    tonumber(c[14]) or 1, tonumber(c[15]) or 1, tonumber(c[16]) or 1, tonumber(c[17]) or 1, tonumber(c[18]) or 1,
                    tonumber(c[19]) or 1, tonumber(c[20]) or 0.35, tonumber(c[21]) or 1, tonumber(c[22]) or 1, tonumber(c[23]) or 1,
                    c[3] or "",
                }
                count = count + 1
            end
        end
    end
    f:close()
    state.players_all = map
    return count, nil
end

local function count_keys(t)
    if type(t) ~= "table" then return 0 end
    local n = 0
    for _ in pairs(t) do
        n = n + 1
    end
    return n
end

local function expand_tsv_overrides(rec)
    return {
        duel = {
            contact_win_mult = rec[7],
            jostle_resist = rec[8],
            back_to_goal_bully = rec[9],
            balance_evasion = rec[10],
            stagger_threshold = rec[11],
        },
        stamina_drain_mult = {
            metabolism = rec[12],
            dashTired = rec[13],
            defenceTired = rec[14],
            dribbleTired = rec[15],
            contactTired = rec[16],
        },
        injury = {
            recovery_rate_mult = rec[17],
            fatigue_injury_threshold = rec[18],
            symptom_risk_mult = {
                symptomDamageTearMuscle = rec[19],
                symptomDamageLigament = rec[20],
                symptomDamageInflammation = rec[21],
            },
        },
    }
end

function M.load_profiles(ctx)
    local t0 = (os and os.clock and os.clock()) or nil
    local dir = base_dir(ctx)
    local ap, ae = try_load_json(dir .. "phys_profiles.json")
    local tp, te = try_load_json(dir .. "teams.json")
    local tsp, tse = try_load_json(dir .. "team_profiles.json")
    local pp, pe = try_load_json(dir .. "players.json")
    local lg = try_load_json(dir .. "ledger.json")
    -- Disabled read-only 57,856-player TSV load (~29 MB permanent GC heap; unused by Fox_* modules).
    local all_n, all_e = 0, nil
    state.players_all = {}

    state.archetypes     = (ap and ap.archetypes) or {}
    state.role_overrides = (ap and ap.role_overrides) or {}
    state.team_styles    = (tsp and tsp.team_styles) or {}
    state.teams          = (tp and tp.teams) or {}
    state.players    = (pp and pp.players) or {}
    state.ledger     = (lg and lg.players) or {}

    -- Build normalized index for curated players.json
    state.curated_norm = {}
    for k, v in pairs(state.players) do
        state.curated_norm[norm_key(k)] = v
    end

    state.counts.arch    = count_keys(state.archetypes)
    state.counts.team    = count_keys(state.teams)
    state.counts.curated = count_keys(state.players)
    state.counts.player  = (all_n > 0) and all_n or state.counts.curated
    state.counts.ledger  = count_keys(state.ledger)

    local dt_ms = (t0 and os and os.clock) and math.floor((os.clock() - t0) * 1000) or -1

    if log then
        local errs = {}
        if ae then errs[#errs + 1] = "phys:" .. tostring(ae) end
        if te then errs[#errs + 1] = "teams:" .. tostring(te) end
        if tse then errs[#errs + 1] = "tstyles:" .. tostring(tse) end
        if pe then errs[#errs + 1] = "players:" .. tostring(pe) end
        if all_e then errs[#errs + 1] = "tsv:" .. tostring(all_e) end
        local suffix = (#errs > 0) and (" [warn: " .. table.concat(errs, ", ") .. "]") or ""
        local tstr = (dt_ms >= 0) and string.format(" in %dms", dt_ms) or ""
        log(string.format("[PhysProfile] v%s loaded%s: arch=%d teams=%d players=%d curated=%d ledger=%d (read-only scaffold)%s",
            M.version, tstr, state.counts.arch, state.counts.team, state.counts.player, state.counts.curated, state.counts.ledger, suffix))
    end
end

-- Lookup priority: curated players.json -> players_all.tsv -> Balanced_Default
function M.get_profile(player_key, team_name)
    local def = state.archetypes["Balanced_Default"]
    local pe = player_key and state.players[player_key] or nil
    local nk = norm_key(player_key)
    if not pe and nk ~= "" then
        pe = state.curated_norm and state.curated_norm[nk] or nil
    end

    local ts = (team_name and state.teams[team_name]) or state.teams["Balanced"]

    if pe then
        local arch = state.archetypes[pe.archetype] or def
        return arch, pe.overrides, ts, pe
    end

    local rec = (nk ~= "") and state.players_all[nk] or nil
    if rec then
        local arch = state.archetypes[rec[6]] or def
        return arch, expand_tsv_overrides(rec), ts, rec
    end

    return def, nil, ts, nil
end

-- Computes effective 9-bucket stamina drain multipliers combining:
--   player archetype * team_style (Possession fresher than Counter/HighPress)
--   capped by role_overrides (LB=2 / RB=3 Modern_Fullback endurance floor).
function M.get_effective_drain(player_key, team_name, role_id)
    local arch, ov, tinfo = M.get_profile(player_key, team_name)
    local style_name = (tinfo and tinfo.style) or (team_name and state.team_styles[team_name] and team_name) or "Balanced"
    local ts = state.team_styles[style_name] or state.team_styles["Balanced"] or { drain_mult = {} }
    local ad = (ov and ov.stamina_drain_mult) or (arch and arch.stamina_drain_mult) or {}
    local td = ts.drain_mult or {}
    local ro = (role_id ~= nil) and state.role_overrides[tostring(role_id)] or nil
    local cap = (ro and ro.stamina_drain_cap) or nil
    local out = {}
    local buckets = {
        "metabolism", "dashTired", "speedTired", "defenceTired", "defenceTiredOwnSide",
        "dribbleTired", "contactTired", "jostleTired", "fallDownTired", "staggerTired",
    }
    for _, b in ipairs(buckets) do
        local av = ad[b] or (b == "defenceTiredOwnSide" and ad["defenceTired"]) or 1.0
        local tv = td[b] or 1.0
        local v = av * tv
        if cap and cap[b] and v > cap[b] then v = cap[b] end
        out[b] = v
    end
    return out, style_name, (ro and ro.name) or nil
end

-- One-shot read-only [F5] stamina-offset probe v2 (zero game writes, no Admin needed).
-- Scans PlayerMoveRef (0x0000..0x3000, chunked) AND Team Roster player entries (stride 0x128)
-- for unit floats [0..1.05], pct floats [1..100.5], and small monotonic ints (|delta|<=500)
-- across >=12/22 players — both decreasing AND increasing (fatigue).
local probe = { armed = false, snap0 = nil, r0 = nil, t0 = 0, mi0 = 0, base = 0x140000000 }
local PM_SCAN_LEN = 0x3000
local PM_CHUNK = 0x800
local function p_read(a, n)
    if not memory or not memory.read or not a or a < 65536 or a > 0x7ffffffff000 then return nil end
    return memory.read(a, n)
end
local function p_read_chunks(a, total)
    local parts = {}
    local got = 0
    for off = 0, total - 1, PM_CHUNK do
        local c = p_read(a + off, PM_CHUNK)
        if not c or #c ~= PM_CHUNK then break end
        parts[#parts + 1] = c
        got = got + PM_CHUNK
    end
    return got > 0 and table.concat(parts) or nil, got
end
local function p_u64(a)
    local b = p_read(a, 8)
    if not b or #b ~= 8 then return 0 end
    return tonumber(memory.unpack("i64", b)) or 0
end
local function p_i32(a)
    local b = p_read(a, 4)
    if not b or #b ~= 4 then return nil end
    return tonumber(memory.unpack("i32", b))
end
local function p_u32(a)
    local b = p_read(a, 4)
    if not b or #b ~= 4 then return nil end
    return tonumber(memory.unpack("u32", b))
end
local function p_body(m, off, vt, bias)
    local a = p_read(m + off, 40)
    if not a or #a < 40 then return 0 end
    if tonumber(memory.unpack("i64", a:sub(1, 8))) ~= (probe.base + vt) then return 0 end
    local link = tonumber(memory.unpack("i64", a:sub(17, 24)))
    if not link or link < 65536 then return 0 end
    local b = p_u64(link + 16)
    return (b and b >= 65536) and (b + bias) or 0
end
local function snap_all_pms(m)
    local out = {}
    local min_len = PM_SCAN_LEN
    for pid = 0, 21 do
        local pm = p_body(m, 0x1DC0 + 40 * pid, 0x259B150, 4)
        if pm ~= 0 then
            local d, got = p_read_chunks(pm, PM_SCAN_LEN)
            if d and got > 0 then
                out[pid] = d
                if got < min_len then min_len = got end
            end
        end
    end
    return out, min_len
end
local function snap_rosters(m)
    local out = {}
    for s = 0, 1 do
        local w = p_read(m + 0x1960 + s * 40, 40)
        if w and #w == 40 then
            local res = tonumber(memory.unpack("i64", w:sub(17, 24)))
            local b = (res and res >= 65536) and p_u64(res + 16) or 0
            if b and b >= 65536 then
                local rp = b + 8
                local map = p_read(rp + 4, 44)
                if map and #map == 44 then
                    for slot = 0, 10 do
                        local v = tonumber(memory.unpack("u32", map:sub(slot * 4 + 1, slot * 4 + 4)))
                        if v and v < 40 then
                            local ent = p_read(rp + 0xDC + v * 0x128, 0x128)
                            if ent and #ent == 0x128 then out[s * 11 + slot] = ent end
                        end
                    end
                end
            end
        end
    end
    return out
end
local function scan_table(label, s0, s1, scan_len)
    local unit_c, pct_c, int_c = {}, {}, {}
    local changed_dwords = 0
    for off = 0, scan_len - 4, 4 do
        local un_n, un_dec, un_inc, un_min, un_max = 0, 0, 0, 99.0, -99.0
        local pc_n, pc_dec, pc_inc, pc_min, pc_max = 0, 0, 0, 999.0, -999.0
        local in_n, in_dec, in_inc, in_min, in_max = 0, 0, 0, 1e12, -1e12
        local any_chg = false
        local us0, us1, ps0, ps1, is0, is1 = {}, {}, {}, {}, {}, {}
        for pid = 0, 21 do
            local d0, d1 = s0[pid], s1[pid]
            if d0 and d1 and #d0 >= off + 4 and #d1 >= off + 4 then
                local b0 = d0:sub(off + 1, off + 4)
                local b1 = d1:sub(off + 1, off + 4)
                if b0 ~= b1 then any_chg = true end
                local v0 = tonumber(memory.unpack("f", b0))
                local v1 = tonumber(memory.unpack("f", b1))
                if v0 and v1 and v0 == v0 and v1 == v1 then
                    if v0 >= 0.0 and v0 <= 1.05 and v1 >= 0.0 and v1 <= 1.05 then
                        un_n = un_n + 1
                        if v0 < un_min then un_min = v0 end
                        if v0 > un_max then un_max = v0 end
                        if v1 < v0 - 1e-5 then un_dec = un_dec + 1
                        elseif v1 > v0 + 1e-5 then un_inc = un_inc + 1 end
                        if #us0 < 4 then us0[#us0 + 1] = string.format("%.4f", v0); us1[#us1 + 1] = string.format("%.4f", v1) end
                    end
                    if v0 > 1.05 and v0 <= 100.5 and v1 >= 0.0 and v1 <= 100.5 then
                        pc_n = pc_n + 1
                        if v0 < pc_min then pc_min = v0 end
                        if v0 > pc_max then pc_max = v0 end
                        if v1 < v0 - 1e-4 then pc_dec = pc_dec + 1
                        elseif v1 > v0 + 1e-4 then pc_inc = pc_inc + 1 end
                        if #ps0 < 4 then ps0[#ps0 + 1] = string.format("%.2f", v0); ps1[#ps1 + 1] = string.format("%.2f", v1) end
                    end
                end
                local i0 = tonumber(memory.unpack("i32", b0))
                local i1 = tonumber(memory.unpack("i32", b1))
                if i0 and i1 and i0 >= 0 and i0 <= 10000 and i1 >= 0 and i1 <= 10000 then
                    local dv = i1 - i0
                    if dv >= -500 and dv <= 500 then
                        in_n = in_n + 1
                        if i0 < in_min then in_min = i0 end
                        if i0 > in_max then in_max = i0 end
                        if dv < 0 then in_dec = in_dec + 1
                        elseif dv > 0 then in_inc = in_inc + 1 end
                        if #is0 < 4 then is0[#is0 + 1] = tostring(i0); is1[#is1 + 1] = tostring(i1) end
                    end
                end
            end
        end
        if any_chg then changed_dwords = changed_dwords + 1 end
        if un_n >= 12 and (un_dec >= 6 or un_inc >= 6) then
            local mono = math.max(un_dec, un_inc)
            unit_c[#unit_c + 1] = { score = mono - math.min(un_dec, un_inc), off = off, n = un_n, dec = un_dec, inc = un_inc, vmin = un_min, vmax = un_max, s0 = table.concat(us0, ","), s1 = table.concat(us1, ",") }
        end
        if pc_n >= 12 and (pc_dec >= 6 or pc_inc >= 6) then
            local mono = math.max(pc_dec, pc_inc)
            pct_c[#pct_c + 1] = { score = mono - math.min(pc_dec, pc_inc), off = off, n = pc_n, dec = pc_dec, inc = pc_inc, vmin = pc_min, vmax = pc_max, s0 = table.concat(ps0, ","), s1 = table.concat(ps1, ",") }
        end
        if in_n >= 12 and (in_dec >= 6 or in_inc >= 6) and in_max >= 20 then
            local mono = math.max(in_dec, in_inc)
            int_c[#int_c + 1] = { score = mono - math.min(in_dec, in_inc), off = off, n = in_n, dec = in_dec, inc = in_inc, vmin = in_min, vmax = in_max, s0 = table.concat(is0, ","), s1 = table.concat(is1, ",") }
        end
    end
    local function cmp(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.n > b.n
    end
    table.sort(unit_c, cmp); table.sort(pct_c, cmp); table.sort(int_c, cmp)
    if log then
        log(string.format("[PhysProfile/Probe] %s len=0x%X changed_dw=%d | unit=%d pct=%d int=%d",
            label, scan_len, changed_dwords, #unit_c, #pct_c, #int_c))
        for k = 1, math.min(10, #unit_c) do
            local c = unit_c[k]
            log(string.format("[PhysProfile/Probe]  %s UNIT +0x%04X n=%d dec=%d inc=%d [%.4f..%.4f] [%s]->[%s]",
                label, c.off, c.n, c.dec, c.inc, c.vmin, c.vmax, c.s0, c.s1))
        end
        for k = 1, math.min(8, #pct_c) do
            local c = pct_c[k]
            log(string.format("[PhysProfile/Probe]  %s PCT  +0x%04X n=%d dec=%d inc=%d [%.2f..%.2f] [%s]->[%s]",
                label, c.off, c.n, c.dec, c.inc, c.vmin, c.vmax, c.s0, c.s1))
        end
        for k = 1, math.min(8, #int_c) do
            local c = int_c[k]
            log(string.format("[PhysProfile/Probe]  %s INT  +0x%04X n=%d dec=%d inc=%d [%d..%d] [%s]->[%s]",
                label, c.off, c.n, c.dec, c.inc, c.vmin, c.vmax, c.s0, c.s1))
        end
    end
end
function M.display_frame(ctx)
    if not probe.armed then return end
    if memory and memory.base_address then
        local b = tonumber(memory.base_address)
        if b and b > 65536 then probe.base = b end
    end
    local m = p_u64(probe.base + 0x36F3DC8)
    if m == 0 then return end
    local mi = p_body(m, 0x258, 0x25969B8, 8)
    if mi == 0 or p_i32(mi + 0x116C) ~= 1 then return end
    local tk = p_i32(mi + 0x1198)
    if not tk or tk <= 0 then return end
    if not probe.snap0 then
        local s0, min_len = snap_all_pms(m)
        local r0 = snap_rosters(m)
        local n = count_keys(s0)
        if n >= 20 then
            probe.snap0 = s0; probe.r0 = r0; probe.len = min_len; probe.t0 = tk; probe.mi0 = mi
            if log then log(string.format("[PhysProfile/Probe] v2 snap0 (%d/22 PMs len=0x%X, %d/22 roster) at tick=%d — keep playing ~10s",
                n, min_len, count_keys(r0), tk)) end
        end
        return
    end
    if mi ~= probe.mi0 or tk < probe.t0 then
        probe.armed = false; probe.snap0 = nil; probe.r0 = nil
        if log then log("[PhysProfile/Probe] aborted (match changed)") end
        return
    end
    if tk - probe.t0 < 600 then return end
    local s1, len1 = snap_all_pms(m)
    local r1 = snap_rosters(m)
    probe.armed = false
    local slen = math.min(probe.len or PM_SCAN_LEN, len1)
    if log then log(string.format("[PhysProfile/Probe] v2 snap1 tick=%d (dt=%d)", tk, tk - probe.t0)) end
    scan_table("PM", probe.snap0, s1, slen)
    scan_table("ROSTER", probe.r0, r1, 0x128)
    probe.snap0 = nil; probe.r0 = nil
end

function M.set_teams(ctx)
    -- Strict TLSF UAF safety: drop all match-scoped state on fixture change.
    state.match_active = false
    probe.armed = false; probe.snap0 = nil
end

function M.context_reset(ctx)
    state.match_active = false
    probe.armed = false; probe.snap0 = nil
end

function M.key_down(ctx, k)
    if k == 0x75 then -- [F6]
        show_overlay = not show_overlay
        return true
    elseif k == 0x74 then -- [F5] read-only stamina offset probe
        probe.armed = true; probe.snap0 = nil
        if log then log("[PhysProfile/Probe] armed (F5) — waiting for live play...") end
        return true
    end
end

function M.overlay_on(ctx)
    if not show_overlay then return "" end
    return string.format("Phys Profiles  [v%s]   %d players  |  %d teams  |  FB Cap %s\n[F5] Stamina Probe   [F6] Hide",
        M.version, state.counts.player, state.counts.team, (state.role_overrides['2'] and 'ON' or 'OFF'))
end

function M.init(ctx)
    M.load_profiles(ctx)
    if ctx and ctx.register then
        ctx.register("set_teams", M.set_teams)
        ctx.register("context_reset", M.context_reset)
        ctx.register("key_down", M.key_down)
        ctx.register("display_frame", M.display_frame)
        ctx.register("overlay_on", M.overlay_on)
    end
end

return M
