-- Reads stats into plain rows per group. No frames.
--
-- In combat almost every stat is secret. Secrets can't be compared or added,
-- but the engine can still format them, so a row is a format string plus its
-- values. Rows that need a sum (attack power is base + buffs) keep their last
-- plain value while secret and are drawn dimmed (`stale`). Secret and stale
-- rows get no buff coloring and no explanation.

local _, DUI = ...
DUI.Char = DUI.Char or {}   -- the character window's own namespace
local ns = DUI.Char
local L = DUI.L

local Stats = {}
ns.Stats = Stats

-- Midnight retail sheet: Attributes + Enhancements (Standard PaperDollFrameConstants).
Stats.GROUPS = { "attributes", "enhancements" }
DUI.WithLanguage(function()
    Stats.LABEL = { attributes = L["Attributes"], enhancements = L["Enhancements"] }
end)

-- The group that opens beside Attributes.
Stats.ROLE_OPEN = { TANK = "enhancements", HEALER = "enhancements", DAMAGER = "enhancements", MELEE = "enhancements" }
-- Damage specs of a caster class that fight in melee: Enhancement and Feral.
Stats.MELEE_SPECS = { [263] = true, [103] = true }
Stats.CLASS_OPEN = { WARRIOR = "enhancements", ROGUE = "enhancements", PALADIN = "enhancements",
    HUNTER = "enhancements", MAGE = "enhancements", WARLOCK = "enhancements", PRIEST = "enhancements",
    DRUID = "enhancements", SHAMAN = "enhancements", MONK = "enhancements", DEMONHUNTER = "enhancements",
    DEATHKNIGHT = "enhancements", EVOKER = "enhancements" }
Stats.NO_MANA = { WARRIOR = true, ROGUE = true, DEATHKNIGHT = true, DEMONHUNTER = true }

local isSecret = DUI.IsSecret

-- Calls a game function that may be missing or error. Returns nothing on failure.
local function call(name, ...)
    local fn = _G[name]
    if type(fn) ~= "function" then return nil end
    local res = { pcall(fn, ...) }
    if not res[1] then return nil end
    return unpack(res, 2, table.maxn(res))
end

-- Only called with plain numbers (Stats.Row checks first).
local function buffOf(plus, minus)
    if type(minus) == "number" and minus < 0 then return "down" end
    if type(plus) == "number" and plus > 0 then return "up" end
end
-- Armor and resistances return no bonus values on this client, only base and
-- current. Higher than base means buffed, lower means debuffed.
local function overBase(now, base)
    if type(now) ~= "number" or type(base) ~= "number" then return nil end
    if now < base then return "down" end
    if now > base then return "up" end
end
local function sum(...)
    local t = 0
    for i = 1, select("#", ...) do t = t + (select(i, ...) or 0) end
    return t
end
local function biggest(...)
    local m = 0
    for i = 1, select("#", ...) do m = math.max(m, select(i, ...) or 0) end
    return m
end
local function className() local _, c = UnitClass("player"); return c end
-- The game's own word for a unit's power (Mana, Rage, Energy, Focus).
local function powerName(unit)
    local _, token = call("UnitPowerType", unit)
    return type(token) == "string" and type(_G[token]) == "string" and _G[token] or L["Power"]
end
-- Role helpers for Standard PaperDoll categories (tank / healer only rows).
local function isTank() return Stats.Role() == "TANK" end
local function isHealer() return Stats.Role() == "HEALER" end
local function hasShield()
    return C_PaperDollInfo and C_PaperDollInfo.OffhandHasShield and C_PaperDollInfo.OffhandHasShield() == true
end

-- Midnight retail sheet (Standard PaperDollFrameConstants): Attributes + Enhancements.
DUI.WithLanguage(function()
    -- Row fields:
    --   id, label, fmt   format string for the values
    --   read()           returns the values
    --   show             how many values fmt uses (default all)
    --   compute(...)     one number when the values need a sum
    --   buff(...)        "up" or "down"
    --   skip()           true leaves the row out
    --   indent           sits one step in, under the row above it
    --   game, gameArg    the game's sheet function for this stat, for its tooltip
    Stats.ROWS = {
        attributes = {},
        enhancements = {
            { id = "crit", label = L["Critical strike"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetCritChance",
              read = function() return call("GetCritChance") end },
            { id = "haste", label = L["Haste"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetHaste",
              read = function() return call("GetHaste") end },
            { id = "mastery", label = L["Mastery"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetMastery",
              read = function() return call("GetMasteryEffect") end,
              skip = function() return type(GetMasteryEffect) ~= "function" end },
            { id = "vers", label = L["Versatility"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetVersatility",
              read = function()
                  return call("GetCombatRatingBonus", CR_VERSATILITY_DAMAGE_DONE or 29)
              end,
              skip = function() return type(GetCombatRatingBonus) ~= "function" end },
            { id = "lifesteal", label = L["Leech"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetLifesteal",
              read = function() return call("GetLifesteal") end,
              skip = function() return type(GetLifesteal) ~= "function" end },
            { id = "avoidance", label = L["Avoidance"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetAvoidance",
              read = function() return call("GetAvoidance") end,
              skip = function() return type(GetAvoidance) ~= "function" end },
            { id = "speed", label = L["Speed"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetSpeed",
              read = function() return call("GetSpeed") end,
              skip = function() return type(GetSpeed) ~= "function" end },
            { id = "dodge", label = L["Dodge"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetDodge",
              read = function() return call("GetDodgeChance") end, skip = function() return not isTank() end },
            { id = "parry", label = L["Parry"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetParry",
              read = function() return call("GetParryChance") end, skip = function() return not isTank() end },
            { id = "block", label = L["Block"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetBlock",
              read = function() return call("GetBlockChance") end, skip = function() return not hasShield() end },
        },
    }

    -- Retail UnitStat order: Strength, Agility, Stamina, Intellect (no Spirit).
    local ATTRIBUTES = {
        { "str", L["Strength"], 1 },
        { "agi", L["Agility"], 2 },
        { "sta", L["Stamina"], 3 },
        { "int", L["Intellect"], 4 },
    }
    for i, a in ipairs(ATTRIBUTES) do
        local idx = a[3]
        Stats.ROWS.attributes[i] = { id = a[1], label = a[2], fmt = "%.0f", show = 1, game = "PaperDollFrame_SetStat", gameArg = idx,
            read = function() local _, total, plus, minus = call("UnitStat", "player", idx); return total, plus, minus end,
            buff = function(_, plus, minus) return buffOf(plus, minus) end }
    end
    local function pct(base, rate) return (base or 0) / (rate or 1) * 100 end

    -- Movement speed: run, swim or flight as a percent of BASE_MOVEMENT_SPEED.
    local function moveSpeed(unit)
        return { id = unit == "pet" and "pet_speed" or "movespeed", label = L["Movement speed"], fmt = "%.0f%%", unit = unit,
            game = "PaperDollFrame_SetMovementSpeed",
            read = function()
                local _, run, fly, swim = call("GetUnitSpeed", unit)
                return run, fly, swim
            end,
            compute = function(run, fly, swim)
                local v = run
                if unit ~= "pet" and call("IsSwimming", unit) then v = swim
                elseif unit ~= "pet" and call("IsFlying", unit) then v = fly end
                return pct(v, BASE_MOVEMENT_SPEED or 7)
            end }
    end
    local function maxPower(unit)
        return { id = unit == "pet" and "pet_power" or "power", label = function() return powerName(unit) end, fmt = "%.0f", unit = unit,
            game = "PaperDollFrame_SetPower", read = function() return call("UnitPowerMax", unit) end }
    end

    local A = Stats.ROWS.attributes
    A[#A + 1] = { id = "armor", label = L["Armor"], fmt = "%.0f", show = 1, game = "PaperDollFrame_SetArmor",
        read = function() local base, eff = call("UnitArmor", "player"); return eff, base end, buff = overBase }
    A[#A + 1] = { id = "stagger", label = L["Stagger"], fmt = "%.2f%%", hideAt = 0, game = "PaperDollFrame_SetStagger",
        read = function()
            local info = C_PaperDollInfo
            if not (info and info.GetStaggerPercentage) then return nil end
            local ok, v = pcall(info.GetStaggerPercentage, "player")
            return ok and v or nil
        end,
        skip = function() return not isTank() or not (C_PaperDollInfo and C_PaperDollInfo.GetStaggerPercentage) end }
    A[#A + 1] = { id = "regen", label = L["Mana regen"], fmt = L["%.0f every 5 s"], game = "PaperDollFrame_SetManaRegen",
        read = function() return call("GetManaRegen") end,
        compute = function(_, casting) return math.floor((casting or 0) * 5) end,
        skip = function() return not isHealer() or Stats.NO_MANA[className() or ""] == true end }
    A[#A + 1] = { id = "health", label = L["Health"], fmt = "%.0f", game = "PaperDollFrame_SetHealth",
        read = function() return call("UnitHealthMax", "player") end }
    A[#A + 1] = maxPower("player")
    A[#A + 1] = moveSpeed("player")

    -- Pet page: general combat stats only (no classic hit / expertise / resists).
    Stats.PET_GROUPS = { "pet" }
    Stats.LABEL.pet = L["General"]
    Stats.PET_OPEN = { pet = true }
    Stats.COLOR = { pet = "enhancements" }
    Stats.ROWS.pet = {
        { id = "pet_health", label = L["Health"], fmt = "%.0f", unit = "pet", game = "PaperDollFrame_SetHealth",
          read = function() return call("UnitHealthMax", "pet") end },
        { id = "pet_armor", label = L["Armor"], fmt = "%.0f", show = 1, unit = "pet", game = "PaperDollFrame_SetArmor",
          read = function() local base, eff = call("UnitArmor", "pet"); return eff, base end, buff = overBase },
        { id = "pet_dmg", label = L["Damage"], fmt = "%.0f - %.0f", show = 2, unit = "pet", game = "PaperDollFrame_SetDamage",
          read = function() return call("UnitDamage", "pet") end },
        { id = "pet_atkspeed", label = L["Attack speed"], fmt = L["%.2f s"], show = 1, unit = "pet", game = "PaperDollFrame_SetAttackSpeed",
          read = function() return call("UnitAttackSpeed", "pet") end },
        { id = "pet_ap", label = L["Attack power"], fmt = "%.0f", unit = "pet", game = "PaperDollFrame_SetAttackPower",
          read = function() return call("UnitAttackPower", "pet") end, compute = sum, buff = function(_, plus, minus) return buffOf(plus, minus) end },
        { id = "pet_crit", label = L["Critical strike"], fmt = "%.2f%%", unit = "pet", game = "PaperDollFrame_SetCritChance",
          read = function() return call("GetPetCritChance") end, compute = biggest, hideAt = 0,
          skip = function() return type(GetPetCritChance) ~= "function" end },
        { id = "pet_haste", label = L["Haste"], fmt = "%.2f%%", unit = "pet", game = "PaperDollFrame_SetHaste",
          read = function() return call("GetPetMeleeHaste"), call("UnitSpellHaste", "pet") end, compute = biggest, hideAt = 0 },
        moveSpeed("pet"),
    }
end)

local last = {}   -- row id -> its last plain sum

function Stats.Row(def)
    local raw = { def.read() }
    local n = table.maxn(raw)
    local secret = false
    for i = 1, n do if isSecret(raw[i]) then secret = true end end
    local label = def.label
    if type(label) == "function" then label = label() end
    local row = { id = def.id, label = label, fmt = def.fmt, secret = secret, game = def.game, gameArg = def.gameArg, unit = def.unit,
                  indent = def.indent }
    if def.compute then
        if secret then
            row.stale = true
            if last[def.id] ~= nil then row.values = { last[def.id] } end
        else
            local v = def.compute(unpack(raw, 1, n))
            last[def.id] = v
            row.values = { v }
        end
    elseif type(raw[1]) ~= "nil" then
        row.values = {}
        for i = 1, (def.show or n) do row.values[i] = raw[i] end
    end
    if not secret and def.buff then row.buff = def.buff(unpack(raw, 1, n)) end
    return row
end

-- A row with hideAt is hidden while its value equals it (a pet with no spell
-- power), as on the game's sheet. Secrets can't be compared, so the last plain
-- answer holds until combat ends.
local gone = {}   -- row id -> left out at its last plain read
local function hidden(def, row)
    if def.hideAt == nil then return false end
    if not row.secret and not row.stale and row.values then gone[def.id] = row.values[1] == def.hideAt end
    return gone[def.id] == true
end

function Stats.Read(group)
    local out = {}
    for _, def in ipairs(Stats.ROWS[group] or {}) do
        if not (def.skip and def.skip()) then
            local row = Stats.Row(def)
            if not hidden(def, row) then out[#out + 1] = row end
        end
    end
    return out
end

-- The value as a string. Plain rows only.
function Stats.Text(row)
    if not row.values then return "--" end
    return string.format(row.fmt, unpack(row.values, 1, table.maxn(row.values)))
end

-- Writes the value with SetFormattedText, which accepts secrets, so nothing
-- here ever compares or adds them.
function Stats.Paint(fs, row)
    if not row.values then
        fs:SetText("--")
        return
    end
    fs:SetFormattedText(row.fmt, unpack(row.values, 1, table.maxn(row.values)))
end

-- Your role if the client knows it (same calls as Installer.lua), else nil.
-- A melee damage spec of a caster class says "MELEE", so Attack opens for it.
function Stats.Role()
    if type(GetSpecialization) ~= "function" or type(GetSpecializationRole) ~= "function" then return nil end
    local ok, spec = pcall(GetSpecialization)
    if not ok or isSecret(spec) or type(spec) ~= "number" then return nil end
    local ok2, role = pcall(GetSpecializationRole, spec)
    if not ok2 or isSecret(role) or type(role) ~= "string" then return nil end
    if role == "DAMAGER" and type(GetSpecializationInfo) == "function" then
        local ok3, id = pcall(GetSpecializationInfo, spec)
        if ok3 and not isSecret(id) and Stats.MELEE_SPECS[id] then return "MELEE" end
    end
    return role
end

function Stats.DefaultOpen(class, role)
    local second = Stats.ROLE_OPEN[role or ""] or Stats.CLASS_OPEN[class or ""] or "enhancements"
    return { attributes = true, [second] = true }
end

-- Open and folded groups are saved per character, so profile swaps keep them
-- and share strings never carry them. An older profile's entry for this
-- character is moved over once.
function Stats.Folds(cfg)
    local c = DUI.DB.Character()
    if type(c.statFolds) ~= "table" then
        c.statFolds = {}
        local old = type(cfg) == "table" and type(cfg.folded) == "table" and cfg.folded[Stats.Who()]
        if type(old) == "table" then
            for g, v in pairs(old) do c.statFolds[g] = v end
            cfg.folded[Stats.Who()] = nil
        end
    end
    return c.statFolds
end

-- Open or folded: the saved choice for this character, else the setting.
function Stats.IsOpen(cfg, folds, group, class, role)
    if type(folds) == "table" and type(folds[group]) == "boolean" then return folds[group] end
    if cfg.statsOpen == "all" or Stats.PET_OPEN[group] then return true end
    return Stats.DefaultOpen(class, role)[group] == true
end

function Stats.Who()
    return DUI.DB.CharKey() or "?-?"
end
