-- Fox_PhysProfile.lua — Global Player & Team Physical Profiling System (v0.2.0)
-- Loads 7 archetypes (mapped to FL_2027.exe 9 stamina buckets @ 0x141E801D0
-- and injury damage/symptom tiers @ 0x141E78EB0), all clubs (teams.json),
-- full Transfermarkt-derived global database (players_all.tsv, fast TSV parser),
-- and overlays curated Arsenal/Chelsea entries (players.json).
-- Pure-Lua (zero pcall/require/dkjson needed in Sider's sandbox).
-- Safe by design: zero cached arena pointers across set_teams / context_reset,
-- zero .rdata edits, zero writes until PlayerMatch offsets are probe-verified.
-- Hotkey: [P] toggles overlay visibility.

local M = { version = "0.2.0" }

local show_overlay = false
local state = {
    archetypes = {},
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
    local pp, pe = try_load_json(dir .. "players.json")
    local lg = try_load_json(dir .. "ledger.json")
    local all_n, all_e = load_players_tsv(dir .. "players_all.tsv")

    state.archetypes = (ap and ap.archetypes) or {}
    state.teams      = (tp and tp.teams) or {}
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

function M.set_teams(ctx)
    -- Strict TLSF UAF safety: drop all match-scoped state on fixture change.
    state.match_active = false
end

function M.context_reset(ctx)
    state.match_active = false
end

function M.key_down(ctx, k)
    if k == 0x50 then -- [P]
        show_overlay = not show_overlay
        return true
    end
end

function M.overlay_on(ctx)
    if not show_overlay then return "" end
    return string.format("PhysProfile %s | arch:%d teams:%d players:%d curated:%d ledger:%d | P hide",
        M.version, state.counts.arch, state.counts.team, state.counts.player, state.counts.curated, state.counts.ledger)
end

function M.init(ctx)
    M.load_profiles(ctx)
    if ctx and ctx.register then
        ctx.register("set_teams", M.set_teams)
        ctx.register("context_reset", M.context_reset)
        ctx.register("key_down", M.key_down)
        ctx.register("overlay_on", M.overlay_on)
    end
end

return M
