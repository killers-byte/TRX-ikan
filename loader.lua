--[[
TRX//FISH LOADER  v1.0
Loader fitur untuk experience "Ikan untuk Hewan Rahasia!"
PlaceId 107192230357786 — hasil dump TRX//DUMP v1.0.

Execute file ini langsung. Bila GUI belum ada, loader mengambil TRX-HUB.lua
dari HubURL (raw GitHub). Manifest game sudah ikut ter-upload di GUI,
jadi loader hanya memasang aksi + runner tanpa mendaftar ulang fitur.
Semua remote dipanggil lewat pcall + pattern adaptif.
]]

local LOADER = { Version = "1.0", Running = false, Actions = 0 }

local GENV = (typeof(getgenv) == "function" and getgenv()) or _G

-- Isi dengan raw URL GUI setelah link GitHub dikirim.
-- Contoh: "https://raw.githubusercontent.com/<user>/<repo>/main/TRX-HUB.lua"
local HubURL = "https://raw.githubusercontent.com/killers-byte/TRX-ikan/refs/heads/main/TRX-HUB.lua"

-- Manifest dikirim ke GUI SEBELUM GUI di-load, supaya tab dibuat dari dalam
-- TRX-HUB sendiri. Ini jalur utama; reg() berikutnya hanya fallback.
local manifests = {}
GENV.TRXFISH_MANIFESTS = manifests
GENV.TRXFISH = LOADER

local Hub = nil

local function ensureHub()
    local source = nil
    if type(HubURL) == "string" and HubURL ~= "" then
        local okGet, fetched = pcall(function() return game:HttpGet(HubURL) end)
        if okGet and type(fetched) == "string" and #fetched > 100 then source = fetched end
    end

    if not source and type(GENV.TRXHUB) == "table" and type(GENV.TRXHUB.Register) == "function" then
        return GENV.TRXHUB
    end

    if source then
        if type(GENV.TRXHUB) == "table" and type(GENV.TRXHUB.Destroy) == "function" then
            pcall(function() GENV.TRXHUB:Destroy() end)
        end
        local okLoad, chunk = pcall(function() return loadstring(source) end)
        if okLoad and type(chunk) == "function" then pcall(chunk) end
    end

    if type(GENV.TRXHUB) == "table" and type(GENV.TRXHUB.Register) == "function" then
        return GENV.TRXHUB
    end
    return nil
end

local config = {
    debug   = false,
    safe    = true,
    minGap  = 0.08,
}

local R = {
    remotes = {},
    byName  = {},
    state   = {},
    inventory = {},
    lastAction = 0,
    lastStatus = "idle",
}

local function log(message, force)
    if config.debug or force then
        local line = "[TRX//FISH] " .. tostring(message)
        print(line)
        if force and type(Hub.Notify) == "function" then
            pcall(function() Hub:Notify("TRX//FISH", tostring(message), 3) end)
        end
    end
end

local function isInstance(v)
    if v == nil then return false end
    local ok, t = pcall(function() return typeof(v) end)
    if ok and t == "Instance" then return true end
    local kind = type(v)
    if kind ~= "table" and kind ~= "userdata" then return false end
    local ok2, c = pcall(function() return v.ClassName end)
    return ok2 and type(c) == "string"
end

local function className(v)
    local ok, c = pcall(function() return v.ClassName end)
    return ok and type(c) == "string" and c or "?"
end

local function nameOf(v)
    local ok, n = pcall(function() return v.Name end)
    return ok and type(n) == "string" and n or "?"
end

local function pathOf(v)
    local parts = {}
    local node = v
    local guard = 0
    while isInstance(node) and guard < 10 do
        table.insert(parts, 1, nameOf(node))
        local ok, parent = pcall(function() return node.Parent end)
        node = ok and parent or nil
        guard = guard + 1
    end
    return table.concat(parts, ".")
end

local function waitForService(name, timeout)
    local deadline = os.clock() + (timeout or 5)
    while os.clock() < deadline do
        local ok, service = pcall(function() return game:GetService(name) end)
        if ok and isInstance(service) then return service end
        task.wait(0.2)
    end
    return nil
end

local function refreshRemotes()
    local replicated = waitForService("ReplicatedStorage", 4)
    local found = {}
    if replicated then
        local ok, list = pcall(function()
            local out = {}
            for _, inst in ipairs(replicated:GetDescendants()) do
                local class = className(inst)
                if class == "RemoteEvent" or class == "RemoteFunction"
                    or class == "BindableEvent" or class == "BindableFunction"
                    or class == "UnreliableRemoteEvent" then
                    table.insert(out, inst)
                end
            end
            return out
        end)
        if ok and type(list) == "table" then found = list end
    end

    R.remotes = {}
    R.byName = {}
    for _, remote in ipairs(found) do
        local name = nameOf(remote)
        local class = className(remote)
        local entry = { object = remote, name = name, class = class, path = pathOf(remote) }
        table.insert(R.remotes, entry)
        if not R.byName[name] then
            R.byName[name] = entry
        else
            R.byName[name .. "#" .. tostring(#R.remotes)] = entry
        end
    end

    for _, entry in ipairs(R.remotes) do
        local ok = pcall(function()
            if type(entry.object.OnClientEvent) == "userdata" or type(entry.object.OnClientEvent) == "table" then
                entry.object.OnClientEvent:Connect(function(...)
                    local args = { ... }
                    R.state[entry.name] = args[1]
                end)
            end
        end)
        if not ok then end
    end
    log("remote ditemukan: " .. tostring(#R.remotes))
    return #R.remotes
end

local function getRemote(name)
    local entry = R.byName[name]
    if entry and isInstance(entry.object) then return entry end
    for _, item in ipairs(R.remotes) do
        if string.lower(item.name) == string.lower(name) then
            R.byName[name] = item
            return item
        end
    end
    refreshRemotes()
    entry = R.byName[name]
    return entry
end

local function gap()
    local elapsed = os.clock() - R.lastAction
    if elapsed < config.minGap then task.wait(config.minGap - elapsed) end
end

local function callRemote(name, ...)
    local args = { ... }
    local entry = getRemote(name)
    if not entry then
        log("remote tidak ada: " .. tostring(name))
        return false, nil
    end
    gap()
    local ok, result = pcall(function()
        if entry.class == "RemoteFunction" or entry.class == "BindableFunction" then
            return entry.object:InvokeServer(unpack(args))
        end
        return entry.object:FireServer(unpack(args))
    end)
    if not ok then
        log("gagal " .. name .. ": " .. tostring(result))
        return false, result
    end
    R.lastAction = os.clock()
    LOADER.Actions = LOADER.Actions + 1
    if config.debug then log("ok " .. name .. " -> " .. tostring(result)) end
    return true, result
end

local function tryPatterns(name, patterns)
    for _, args in ipairs(patterns or {}) do
        local ok, result = callRemote(name, unpack(args))
        if ok then return true, result end
        task.wait(0.05)
    end
    return false, nil
end

local function flag(id)
    if type(Hub.Get) ~= "function" then return nil end
    local ok, value = pcall(function() return Hub:Get(id) end)
    return ok and value or nil
end

local function setStatus(text)
    R.lastStatus = tostring(text)
    if type(Hub.Set) == "function" then
        pcall(function() Hub:Set("grind_status", R.lastStatus) end)
    end
end

local function safeModeBlock()
    return config.safe and flag("set_safe") == true
end

--====================================================================
-- GAME STATE / INVENTORY
--====================================================================

local function fetchCreatures()
    local ok, result
    if safeModeBlock() then
        ok, result = callRemote("NeedCreatures")
    else
        ok, result = tryPatterns("NeedCreatures", {
            {}, { "all" }, { true },
        })
    end
    if not ok then return {} end

    local list = {}
    if type(result) == "table" then
        if result.creatures and type(result.creatures) == "table" then
            for _, v in pairs(result.creatures) do table.insert(list, v) end
        elseif result.beasts and type(result.beasts) == "table" then
            for _, v in pairs(result.beasts) do table.insert(list, v) end
        else
            for _, v in pairs(result) do
                if type(v) == "table" then table.insert(list, v) end
            end
        end
    end
    R.inventory = list
    return list
end

local function creatureScore(beast, stat)
    if type(beast) ~= "table" then return 0 end
    local function pick(...)
        for _, key in ipairs({ ... }) do
            local v = beast[key]
            if type(v) == "number" then return v end
        end
        return 0
    end
    if stat == "Rarity" then return pick("rarity", "Rarity", "tier", "Tier", "rank") end
    if stat == "Level" then return pick("level", "Level", "lvl", "Lvl") end
    return pick("power", "Power", "damage", "Damage", "strength", "value", "Value")
end

local function creatureName(beast)
    if type(beast) ~= "table" then return "?" end
    return tostring(beast.name or beast.Name or beast.id or beast.Id or "?")
end

--====================================================================
-- ACTIONS
--====================================================================

local Action = {}

function Action.cast(optimized)
    local strategy = flag("fish_strategy") or "Basic"
    setStatus("casting: " .. tostring(strategy))

    if optimized then
        if strategy == "Fast" then
            callRemote("SetSetting", "castDelay", 0.05)
            callRemote("PlayerCast", true)
        elseif strategy == "Perfect" then
            callRemote("SetSetting", "castPower", 1)
            callRemote("SetSetting", "castDelay", 0.12)
        elseif strategy == "Safe" then
            callRemote("SetSetting", "castDelay", 0.35)
        end
    end

    local okBegin = tryPatterns("CastBegin", {
        {}, { true }, { "normal" },
    })
    if not okBegin and config.debug then log("CastBegin tidak merespons, lanjut Cast") end

    local okCast
    if optimized and strategy == "Fast" then
        okCast = tryPatterns("Cast", {
            {}, { true }, { 1 },
        })
    else
        okCast = tryPatterns("Cast", {
            {}, { true }, { 1 },
        })
    end

    local delay = tonumber(flag("fish_cast_delay")) or 1.4
    task.wait(math.max(0.1, delay))
    callRemote("CastEnd")
    return okCast
end

function Action.claim()
    if flag("fish_claim") == false then return false end
    local ok, result = tryPatterns("ClaimCatch", {
        {}, { true }, { "auto" },
    })
    if ok and config.debug then log("claim: " .. tostring(result)) end
    return ok
end

function Action.store()
    if flag("fish_store") == false then return false end
    local ok = tryPatterns("StoreBeast", {
        {}, { true }, { "all" },
    })
    if ok then tryPatterns("FillPen", { {}, { true } }) end
    return ok
end

function Action.sellAll()
    local ok, result = tryPatterns("SellAll", {
        {}, { true }, { "all" },
    })
    if ok then log("SellAll: " .. tostring(result), true) end
    return ok
end

function Action.sellBeast(beast)
    if type(beast) ~= "table" then return false end
    local id = beast.id or beast.Id or beast.uid or beast.Uid
    if id == nil then return false end
    return tryPatterns("SellBeast", { { id }, { tostring(id) } })
end

function Action.upgrade()
    if flag("up_auto") == false then return false end
    local target = tonumber(flag("up_target")) or 10
    local threshold = tonumber(flag("up_threshold")) or 50
    local ok, state = callRemote("State")
    if ok and type(state) == "table" then
        local currency = state.coins or state.money or state.gold or 0
        if type(currency) == "number" and currency < threshold then return false end
    end
    local bought = tryPatterns("BuyTier", {
        { target }, { "tier", target }, {},
    })
    if bought then setStatus("upgrade -> " .. tostring(target)) end
    return bought
end

function Action.buyTier()
    local target = tonumber(flag("up_target")) or 10
    local ok, result = tryPatterns("BuyTier", { { target }, { "tier", target }, {} })
    if ok then log("BuyTier " .. tostring(target) .. ": " .. tostring(result), true) end
    return ok
end

function Action.redeem()
    local raw = flag("code_list")
    if type(raw) ~= "string" or raw == "" then
        log("code_list kosong", true)
        return false
    end
    local count = 0
    for code in string.gmatch(raw, "[^,;%s]+") do
        local ok, result = tryPatterns("RedeemCode", { { code }, { tostring(code) } })
        if ok then count = count + 1 end
        task.wait(0.2)
    end
    log("redeem sukses: " .. tostring(count), true)
    return count > 0
end

function Action.boost(which)
    if which == "double" then
        return tryPatterns("DoubleRep", { {}, { true } })
    end
    return tryPatterns("StartTraining", { {}, { true }, { "auto" } })
end

function Action.mutateAll()
    local list = fetchCreatures()
    local filter = flag("mut_filter") or {}
    local allowed = {}
    for key, on in pairs(filter) do if on then allowed[string.lower(key)] = true end end
    local mode = "All"
    for key, on in pairs(filter) do if on then mode = key break end end

    local delay = tonumber(flag("mut_delay")) or 0.6
    local done = 0
    for _, beast in ipairs(list) do
        local n = string.lower(creatureName(beast))
        local pass = allowed.all or allowed["all"] or next(allowed) == nil
        for key in pairs(allowed) do
            if string.find(n, key, 1, true) then pass = true end
        end
        if pass then
            local ok = tryPatterns("SecretRespin", {
                { beast }, { creatureName(beast) },
            })
            if not ok then
                ok = tryPatterns("SecretUpgraded", { { beast }, { creatureName(beast) } })
            end
            if ok then done = done + 1 end
            task.wait(math.max(0.1, delay))
        end
    end
    setStatus("mutated " .. tostring(done) .. " (" .. tostring(mode) .. ")")
    log("Mutation All: " .. tostring(done) .. "/" .. tostring(#list), true)
    return done
end

function Action.equipBest()
    local list = fetchCreatures()
    if #list == 0 then
        log("inventory kosong", true)
        return 0
    end
    local stat = flag("equip_stat") or "Power"
    local count = math.floor(tonumber(flag("equip_count")) or 3)
    table.sort(list, function(a, b)
        return creatureScore(a, stat) > creatureScore(b, stat)
    end)

    local done = 0
    for i = 1, math.min(count, #list) do
        local beast = list[i]
        local ok = tryPatterns("PetEquip", {
            { beast }, { creatureName(beast) },
        })
        if not ok then
            ok = tryPatterns("Equip", { { beast }, { creatureName(beast) } })
        end
        if ok then done = done + 1 end
        task.wait(0.12)
    end
    setStatus("equipped " .. tostring(done))
    log("Equip Best: " .. tostring(done), true)
    return done
end

function Action.hatch()
    return tryPatterns("NestHatch", { {}, { true }, { "all" } })
end

function Action.nestInsta()
    return tryPatterns("NestInsta", { {}, { true } })
end

function Action.raid(which)
    if which == "ghost" then
        return tryPatterns("GhostSea", { {}, { true } })
    end
    return tryPatterns("PirateRaid", { {}, { true } })
end

function Action.rejoin()
    return pcall(function()
        game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, game.JobId, game:GetService("Players").LocalPlayer)
    end)
end

--====================================================================
-- RUNNER
--====================================================================

local Runner = { token = 0 }

function Runner.stop()
    Runner.token = Runner.token + 1
    LOADER.Running = false
    setStatus("stopped")
    log("runner stopped", true)
end

function Runner.start()
    if LOADER.Running then return end
    LOADER.Running = true
    Runner.token = Runner.token + 1
    local token = Runner.token
    setStatus("running")

    task.spawn(function()
        while token == Runner.token and LOADER.Running do
            local okLoop, err = pcall(function()
                if flag("fish_auto") == true then
                    Action.cast(flag("fish_bug") == true)
                    if flag("fish_claim") == true then Action.claim() end
                    if flag("fish_store") == true then Action.store() end
                end

                if flag("fish_sell") == true then Action.sellAll() end
                if flag("up_auto") == true then Action.upgrade() end
                if flag("boost_double") == true then Action.boost("double") end
                if flag("boost_training") == true then Action.boost("train") end
                if flag("mut_all") == true then Action.mutateAll() end
                if flag("equip_best") == true then Action.equipBest() end

                if flag("grind_master") == true then
                    if flag("grind_hatch") == true then Action.hatch() end
                    if flag("grind_nest") == true then Action.nestInsta() end
                    if flag("grind_pirate") == true then Action.raid("pirate") end
                    if flag("grind_ghost") == true then Action.raid("ghost") end
                    if flag("grind_rejoin") == true then Action.rejoin() end
                end
            end)
            if not okLoop then log("loop error: " .. tostring(err)) end

            local delay = tonumber(flag("grind_delay")) or 2
            task.wait(math.max(0.5, delay))
        end
        setStatus("idle")
    end)
end

--====================================================================
-- MANIFEST
--====================================================================

local function reg(t)
    table.insert(manifests, t)
end

reg({
    id = "fish_auto", name = "Auto Cast", type = "toggle", tab = "Fishing", group = "Casting",
    order = 1, default = false, badge = "CORE",
    desc = "Otomatis lempar kail, tunggu bite, lalu klaim hasil.",
    callback = function(v) if v then Runner.start() else setStatus("cast off") end end,
})
reg({
    id = "fish_bug", name = "Fish Cast Bug", type = "toggle", tab = "Fishing", group = "Casting",
    order = 2, default = false, badge = "OPT",
    desc = "Optimasi mekanisme cast: delay dipangkas dan setting cast disesuaikan strategi.",
})
reg({
    id = "fish_strategy", name = "Cast Strategy", type = "dropdown", tab = "Fishing", group = "Casting",
    order = 3, default = "Basic", options = { "Basic", "Fast", "Perfect", "Safe" },
    desc = "Basic = aman, Fast = delay minimum, Perfect = power penuh, Safe = delay panjang.",
})
reg({
    id = "fish_cast_delay", name = "Cast Delay", type = "slider", tab = "Fishing", group = "Casting",
    order = 4, default = 1.4, min = 0.2, max = 5, step = 0.1, suffix = "s",
    desc = "Jeda tunggu setelah lempar sebelum CastEnd dipanggil.",
})
reg({
    id = "fish_bite_timeout", name = "Bite Timeout", type = "slider", tab = "Fishing", group = "Casting",
    order = 5, default = 6, min = 1, max = 20, step = 1, suffix = "s",
    desc = "Batas waktu tunggu bite sebelum siklus diulang.",
})
reg({
    id = "fish_castnow", name = "Cast Sekarang", type = "button", tab = "Fishing", group = "Casting",
    order = 6, buttonText = "CAST",
    desc = "Jalankan satu siklus cast tanpa mengaktifkan Auto Cast.",
    callback = function(_, reason)
        if reason == "press" then task.spawn(function() Action.cast(flag("fish_bug") == true) end) end
    end,
})
reg({
    id = "fish_claim", name = "Auto Claim Catch", type = "toggle", tab = "Fishing", group = "Catch",
    order = 1, default = true,
    desc = "Klaim hasil tangkapan otomatis setelah cast selesai.",
})
reg({
    id = "fish_store", name = "Auto Store Beast", type = "toggle", tab = "Fishing", group = "Catch",
    order = 2, default = true,
    desc = "Simpan beast ke pen lalu isi pen otomatis.",
})
reg({
    id = "fish_sell", name = "Auto Sell", type = "toggle", tab = "Fishing", group = "Catch",
    order = 3, default = false,
    desc = "Jual hasil tangkapan setiap siklus.",
})
reg({
    id = "fish_sellall", name = "Sell All", type = "button", tab = "Fishing", group = "Catch",
    order = 4, buttonText = "SELL ALL",
    desc = "Jual seluruh inventory sekali klik.",
    callback = function(_, reason) if reason == "press" then task.spawn(Action.sellAll) end end,
})

reg({
    id = "up_auto", name = "Auto Upgrade", type = "toggle", tab = "Progression", group = "Upgrade",
    order = 1, default = false, badge = "AUTO",
    desc = "Beli tier berikutnya saat currency melewati threshold.",
    callback = function(v) if v then Runner.start() end end,
})
reg({
    id = "up_target", name = "Target Tier", type = "slider", tab = "Progression", group = "Upgrade",
    order = 2, default = 10, min = 1, max = 50, step = 1,
    desc = "Tier yang akan dibeli.",
})
reg({
    id = "up_threshold", name = "Min Currency", type = "slider", tab = "Progression", group = "Upgrade",
    order = 3, default = 50, min = 0, max = 100000, step = 50,
    desc = "Jangan upgrade kalau currency di bawah nilai ini.",
})
reg({
    id = "up_tier", name = "Buy Tier", type = "button", tab = "Progression", group = "Upgrade",
    order = 4, buttonText = "UPGRADE",
    callback = function(_, reason) if reason == "press" then task.spawn(Action.buyTier) end end,
})
reg({
    id = "code_list", name = "Kode Redeem", type = "textbox", tab = "Progression", group = "Boost",
    order = 1, default = "", placeholder = "CODE1, CODE2, CODE3",
    desc = "Pisahkan beberapa kode dengan koma atau spasi.",
})
reg({
    id = "code_redeem", name = "Redeem", type = "button", tab = "Progression", group = "Boost",
    order = 2, buttonText = "REDEEM",
    callback = function(_, reason) if reason == "press" then task.spawn(Action.redeem) end end,
})
reg({
    id = "boost_double", name = "Double Rep", type = "toggle", tab = "Progression", group = "Boost",
    order = 3, default = false,
    callback = function(v) if v then Runner.start() end end,
})
reg({
    id = "boost_training", name = "Auto Training", type = "toggle", tab = "Progression", group = "Boost",
    order = 4, default = false,
    callback = function(v) if v then Runner.start() end end,
})

reg({
    id = "mut_all", name = "Mutation All", type = "toggle", tab = "Inventory", group = "Mutation",
    order = 1, default = false, badge = "MASS",
    desc = "Mutasi seluruh beast yang cocok filter sekaligus.",
    callback = function(v) if v then Runner.start() end end,
})
reg({
    id = "mut_filter", name = "Filter Beast", type = "multi", tab = "Inventory", group = "Mutation",
    order = 2, default = { All = true }, options = { "All", "Frog", "Abyss Crab", "Other" },
    desc = "All = semua beast. Kosong juga berarti semua.",
})
reg({
    id = "mut_delay", name = "Mutation Delay", type = "slider", tab = "Inventory", group = "Mutation",
    order = 3, default = 0.6, min = 0.1, max = 5, step = 0.1, suffix = "s",
})
reg({
    id = "mut_now", name = "Mutasi Sekarang", type = "button", tab = "Inventory", group = "Mutation",
    order = 4, buttonText = "MUTATE ALL",
    callback = function(_, reason) if reason == "press" then task.spawn(Action.mutateAll) end end,
})
reg({
    id = "equip_best", name = "Equip Best", type = "toggle", tab = "Inventory", group = "Equip",
    order = 1, default = false, badge = "SMART",
    desc = "Pasang beast dengan statistik terbaik ke tim.",
    callback = function(v) if v then Runner.start() end end,
})
reg({
    id = "equip_stat", name = "Sort By", type = "dropdown", tab = "Inventory", group = "Equip",
    order = 2, default = "Power", options = { "Power", "Rarity", "Level" },
})
reg({
    id = "equip_count", name = "Slot Count", type = "slider", tab = "Inventory", group = "Equip",
    order = 3, default = 3, min = 1, max = 8, step = 1,
})
reg({
    id = "equip_now", name = "Equip Best Now", type = "button", tab = "Inventory", group = "Equip",
    order = 4, buttonText = "EQUIP BEST",
    callback = function(_, reason) if reason == "press" then task.spawn(Action.equipBest) end end,
})

reg({
    id = "grind_master", name = "Grind Master", type = "toggle", tab = "Grind", group = "Loop",
    order = 1, default = false, badge = "LOOP",
    desc = "Aktifkan loop grinding tanpa pengawasan.",
    callback = function(v)
        if v then
            if flag("fish_auto") ~= true then pcall(function() Hub:Set("fish_auto", true) end) end
            Runner.start()
        end
    end,
})
reg({
    id = "grind_delay", name = "Loop Delay", type = "slider", tab = "Grind", group = "Loop",
    order = 2, default = 2, min = 0.5, max = 15, step = 0.5, suffix = "s",
})
reg({
    id = "grind_hatch", name = "Auto Hatch", type = "toggle", tab = "Grind", group = "Loop",
    order = 3, default = false,
})
reg({
    id = "grind_nest", name = "Nest Insta", type = "toggle", tab = "Grind", group = "Loop",
    order = 4, default = false,
})
reg({
    id = "grind_pirate", name = "Pirate Raid", type = "toggle", tab = "Grind", group = "Loop",
    order = 5, default = false,
})
reg({
    id = "grind_ghost", name = "Ghost Sea", type = "toggle", tab = "Grind", group = "Loop",
    order = 6, default = false,
})
reg({
    id = "grind_rejoin", name = "AFK Rejoin", type = "toggle", tab = "Grind", group = "Loop",
    order = 7, default = false,
    desc = "Rejoin server saat loop berjalan terlalu lama.",
})
reg({
    id = "grind_status", name = "Status", type = "label", tab = "Grind", group = "Loop",
    order = 8,
})

reg({
    id = "set_safe", name = "Safe Mode", type = "toggle", tab = "Settings", group = "Advanced",
    order = 1, default = true, badge = "SAFE",
    desc = "Batasi pattern pemanggilan remote ke signature paling konservatif.",
})
reg({
    id = "set_debug", name = "Debug Log", type = "toggle", tab = "Settings", group = "Advanced",
    order = 2, default = false,
})
reg({
    id = "set_min_gap", name = "Min Gap", type = "slider", tab = "Settings", group = "Advanced",
    order = 3, default = 0.08, min = 0.02, max = 1, step = 0.02, suffix = "s",
    callback = function(v) config.minGap = tonumber(v) or 0.08 end,
})
reg({
    id = "set_masterkey", name = "Master Key", type = "keybind", tab = "Settings", group = "Advanced",
    order = 4, default = "RightControl",
    desc = "Tekan untuk start/stop semua loop.",
})
reg({
    id = "stop_all", name = "Stop Semua", type = "button", tab = "Settings", group = "Advanced",
    order = 5, buttonText = "STOP",
    callback = function(_, reason) if reason == "press" then Runner.stop() end end,
})
reg({
    id = "reload_remote", name = "Refresh Remote", type = "button", tab = "Settings", group = "Advanced",
    order = 6, buttonText = "RESCAN",
    callback = function(_, reason)
        if reason == "press" then task.spawn(function() log("remote: " .. tostring(refreshRemotes()), true) end) end
    end,
})
reg({
    id = "set_info", name = "Info", type = "label", tab = "Settings", group = "Advanced",
    order = 7,
})

Hub = ensureHub()
if type(Hub) ~= "table" or type(Hub.Register) ~= "function" then
    print("[TRX//FISH] GUI belum tersedia. Cek HubURL / koneksi GitHub.")
    return LOADER
end

-- Jalur fallback: kalau GUI GitHub belum membaca GENV.TRXFISH_MANIFESTS,
-- daftarkan manifest lewat API aktif sekarang.
for _, manifest in ipairs(manifests) do
    local exists = false
    if type(Hub.Registry) == "table" and type(Hub.Registry.byId) == "table" then
        exists = Hub.Registry.byId[manifest.id] ~= nil
    end
    if not exists then
        local ok, err = pcall(function() return Hub:Register(manifest) end)
        if not ok then
            pcall(function() return Hub.Registry:register(manifest) end)
        end
    end
end

local function injectTabButtons()
    local gui = Hub.Gui
    if not isInstance(gui) then return 0 end
    local okRoot, root = pcall(function() return gui:FindFirstChild("TRX_Root") end)
    if not okRoot or not isInstance(root) then return 0 end
    local okSide, sidebar = pcall(function() return root:FindFirstChild("Sidebar") end)
    if not okSide or not isInstance(sidebar) then return 0 end
    local okList, list = pcall(function() return sidebar:FindFirstChildOfClass("ScrollingFrame") end)
    if not okList or not isInstance(list) then return 0 end

    local added = 0
    for _, tab in ipairs({ "Fishing", "Progression", "Inventory", "Grind", "Settings" }) do
        local exists = false
        pcall(function()
            exists = list:FindFirstChild("Tab_" .. tab) ~= nil
                or list:FindFirstChild("TRXFISH_Tab_" .. tab) ~= nil
        end)
        if not exists then
            pcall(function()
                local btn = Instance.new("Frame")
                btn.Name = "TRXFISH_Tab_" .. tab
                btn.Size = UDim2.new(1, 0, 0, 38)
                btn.BackgroundColor3 = Color3.fromRGB(27, 27, 39)
                btn.BorderSizePixel = 0
                btn.Parent = list

                local label = Instance.new("TextLabel")
                label.Size = UDim2.fromScale(1, 1)
                label.BackgroundTransparency = 1
                label.Font = Enum.Font.GothamBold
                label.TextSize = 13
                label.TextColor3 = Color3.fromRGB(245, 245, 250)
                label.Text = tab
                label.Parent = btn

                btn.InputBegan:Connect(function(input)
                    local click = input.UserInputType == Enum.UserInputType.MouseButton1
                        or input.UserInputType == Enum.UserInputType.Touch
                    if click then pcall(function() Hub:OpenTab(tab) end) end
                end)
                added = added + 1
            end)
        end
    end
    return added
end

local function selfCheck()
    local missing = {}
    for _, manifest in ipairs(manifests) do
        local exists = false
        if type(Hub.Registry) == "table" and type(Hub.Registry.byId) == "table" then
            exists = Hub.Registry.byId[manifest.id] ~= nil
        end
        if not exists then
            pcall(function() return Hub.Registry:register(manifest) end)
            if not Hub.Registry.byId[manifest.id] then table.insert(missing, manifest.id) end
        end
    end
    for _, tab in ipairs({ "Fishing", "Progression", "Inventory", "Grind", "Settings" }) do
        pcall(function() Hub:OpenTab(tab) end)
    end
    local injected = injectTabButtons()
    if injected > 0 then log("tab fallback ditambahkan: " .. tostring(injected), true) end
    if #missing > 0 then
        log("fitur gagal dipasang: " .. table.concat(missing, ", "), true)
    else
        log("fitur aktif: " .. tostring(#manifests) .. " | tab: Fishing, Progression, Inventory, Grind, Settings", true)
    end
end
selfCheck()

if type(Hub.Set) == "function" then
    pcall(function()
        Hub:Set("set_info", "TRX//FISH v" .. LOADER.Version .. " | Place 107192230357786")
        Hub:Set("grind_status", "idle")
    end)
end

if type(Hub.OnChanged) == "function" then
    pcall(function()
        Hub:OnChanged("set_debug", function(v) config.debug = v == true end)
        Hub:OnChanged("set_safe", function(v) config.safe = v ~= false end)
    end)
end

if type(Hub.OnPress) == "function" then
    pcall(function()
        Hub:OnPress("set_masterkey", function()
            if LOADER.Running then Runner.stop() else Runner.start() end
        end)
    end)
end

task.spawn(function()
    refreshRemotes()
    setStatus("ready")
end)

LOADER.Hub = Hub
LOADER.Action = Action
LOADER.Runner = Runner
LOADER.Remotes = R
LOADER.Refresh = refreshRemotes
GENV.TRXFISH = LOADER

print("[TRX//FISH] loader v" .. LOADER.Version .. " terpasang. Fishing / Progression / Inventory / Grind / Settings.")
return LOADER
