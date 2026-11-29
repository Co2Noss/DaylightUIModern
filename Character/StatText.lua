-- Stat tooltips. Out of combat it's the game's own (StatText.GameTip), which is
-- localized and has every number, like armor's damage reduction. Otherwise a
-- plain sentence per stat plus where it comes from. Secret or dimmed rows get none.

local _, DUI = ...
DUI.Char = DUI.Char or {}   -- the character window's own namespace
local ns = DUI.Char
local L = DUI.L

local StatText = {}
ns.StatText = StatText

-- "1 in N" for a chance in percent; nil at 0.
local function oneIn(pct)
    if type(pct) ~= "number" or pct <= 0 then return nil end
    return math.max(1, math.floor(100 / pct + 0.5))
end
local function chance(text)
    return function(v)
        local n = oneIn(v)
        return n and string.format(text, n) or nil
    end
end
-- What each stat does, once the picked language is on.
DUI.WithLanguage(function()
    local GEAR = L["From your gear, buffs and race."]

    -- say is a string or a function of the row's values. If the function
    -- returns nil, `none` is shown instead. from says where the stat comes from.
    StatText.SAY = {
        str = { say = L["Your primary Strength. Damage and some tank tools scale with it."], from = GEAR },
        agi = { say = L["Your primary Agility. Damage, crit and some dodge scale with it."], from = GEAR },
        sta = { say = function(v) return string.format(L["Your health. You have %.0f Stamina."], v) end, from = GEAR },
        int = { say = L["Your primary Intellect. Spell damage, heals and some mana scale with it."], from = GEAR },
        armor = { say = L["Lowers the physical damage you take."], from = L["From your gear, Agility and buffs."] },
        stagger = { say = function(v) return string.format(L["You stagger %.1f%% of damage taken as a DoT instead."], v) end,
                    from = L["From your Brewmaster mastery and gear."] },
        regen = { say = function(v) return string.format(L["You get back %.0f mana every 5 seconds while casting."], v) end,
                  from = L["From your gear, talents and buffs."] },
        health = { say = function(v) return string.format(L["You can take %.0f damage before you die."], v) end, from = L["From Stamina, gear and buffs."] },
        power = { say = L["The most you can hold for your abilities."], from = L["From your class, gear and buffs."] },
        movespeed = { say = function(v) return string.format(L["You move at %.0f%% of a normal run: on foot, mounted, swimming or flying, by what you're doing."], v) end,
                      from = L["From your mount, talents, gear and buffs."] },
        crit = { say = chance(L["About 1 in %d of your hits is a critical strike."]), none = L["You don't crit yet."],
                 from = L["From your gear, talents and buffs."] },
        haste = { say = function(v) return string.format(L["You cast, swing and tick %.1f%% faster."], v) end,
                  from = L["From your gear, talents and buffs."] },
        mastery = { say = function(v) return string.format(L["Your mastery effect is %.1f%% strong."], v) end,
                    from = L["From your gear, talents and buffs."] },
        vers = { say = function(v) return string.format(L["You deal %.1f%% more damage and healing, and take less."], v) end,
                 from = L["From your gear, talents and buffs."] },
        lifesteal = { say = function(v) return string.format(L["You heal for %.1f%% of the damage you deal."], v) end,
                      from = L["From your gear and buffs."] },
        avoidance = { say = function(v) return string.format(L["Area damage against you is reduced by %.1f%%."], v) end,
                      from = L["From your gear and buffs."] },
        speed = { say = function(v) return string.format(L["You move %.1f%% faster in combat."], v) end,
                  from = L["From your gear and buffs."] },
        dodge = { say = chance(L["You dodge about 1 in %d attacks."]), none = L["You don't dodge attacks yet."],
                  from = L["From Agility, gear and talents."] },
        parry = { say = chance(L["You parry about 1 in %d attacks from the front."]), none = L["You can't parry yet."],
                  from = L["From your gear and talents."] },
        block = { say = chance(L["You block about 1 in %d attacks with your shield."]), none = L["You don't block yet."],
                  from = L["From your shield, gear and talents."] },
    }
end)

function StatText.For(row)
    if row.secret or row.stale or not row.values then return nil end
    local e = StatText.SAY[row.id]
    if not e then return nil end
    local say = e.say
    if type(say) == "function" then say = say(unpack(row.values, 1, table.maxn(row.values))) or e.none end
    return say, e.from
end

-- Swaps the game's color codes for the window's. White and gold are dropped so
-- the line color shows, green and red become the up and down colors, and
-- anything else is kept.
local function hex(c) return string.format("ff%02x%02x%02x", c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) end
function StatText.Recode(text, look)
    return (string.gsub(text, "|c(%x%x%x%x%x%x%x%x)", function(code)
        code = string.lower(code)
        if code == "ffffffff" or code == "ffffd200" then return "" end
        if code == "ff20ff20" and look.up then return "|c" .. hex(look.up) end
        if code == "ffff2020" and look.down then return "|c" .. hex(look.down) end
    end))
end

-- Colors standalone numbers in a sentence ("by 11.8") with `c`. Skips lines
-- that already have color codes, since the added |r would end theirs early.
function StatText.Numbers(text, c)
    if text:find("|c", 1, true) then return text end
    local open = DUI.Win.Parts.Hex(c)
    local inCode = DUI.Tips.CodeSpans(text)
    return (text:gsub("()%f[%w](%d[%d,]*%.?%d*)", function(at, n)
        if inCode(at) then return nil end
        local tail = ""
        if n:sub(-1) == "." then n, tail = n:sub(1, -2), "." end
        return open .. n .. "|r" .. tail
    end))
end

-- Recolors the game's tooltip after it's drawn. Only runs out of combat, so
-- the text is never secret.
function StatText.Restyle(tip, look)
    if type(look) ~= "table" or type(tip.NumLines) ~= "function" or type(tip.GetName) ~= "function" then return end
    local name = tip:GetName()
    if type(name) ~= "string" then return end
    for i = 1, tip:NumLines() or 0 do
        for _, side in ipairs({ "Left", "Right" }) do
            local fs = _G[name .. "Text" .. side .. i]
            local text = type(fs) == "table" and fs.GetText and fs:GetText()
            if type(text) == "string" and text ~= "" then
                local c = (i > 1 and side == "Left") and look.body or look.title
                text = StatText.Recode(text, look)
                if c == look.body and look.value then
                    -- "pop" colors each number by meaning: heals green, damage red, else the accent
                    if look.value == "pop" then text = DUI.Tips.Numbers(text)
                    else text = StatText.Numbers(text, look.value) end
                end
                fs:SetText(text)
                fs:SetTextColor(c[1], c[2], c[3])
            end
        end
    end
    tip:Show()   -- re-measure, since the widths may have changed
end

-- The game's sheet functions write to a Value text. Give them one that does nothing.
local SINK = { SetText = function() end }

-- Shows the game's own tooltip for a row. Its sheet function fills
-- owner.tooltip (and sometimes owner.onEnterFunc), then it's shown the way the
-- game's sheet does it. Never with secret numbers, since the game's code does
-- math on them. Returns false when it can't. look holds the window's colors.
-- The game's expertise hover picks its sentence from a global `category` that
-- nothing sets, so it always shows the ranged one. This is the same tooltip
-- with the melee sentence.
function StatText.ExpertiseTip(owner)
    local main, off = GetExpertise()
    local text = string.format("%.1f%%", main)
    if IsDualWielding() then text = text .. " / " .. string.format("%.1f%%", off) end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(HIGHLIGHT_FONT_COLOR_CODE .. string.format(PAPERDOLLFRAME_TOOLTIP_FORMAT, _G["COMBAT_RATING_NAME" .. CR_EXPERTISE])
        .. " " .. text .. FONT_COLOR_CODE_CLOSE)
    GameTooltip:AddLine(string.format(CR_EXPERTISE_TOOLTIP, text), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, true)
    GameTooltip:Show()
end

-- The game's spell power hover leads with the lowest school and lists only the
-- schools that differ from it, so the best one went missing once the row showed
-- the best. This leads with the best, lists every school when they differ and
-- says the top number is the best one. Only out of combat: it compares numbers.
function StatText.SpellPowerTip(owner)
    local dmg, last = owner.bonusDamage, type(MAX_SPELL_SCHOOLS) == "number" and MAX_SPELL_SCHOOLS or 7
    local best, low
    for i = 2, last do
        local v = dmg[i]
        if type(v) == "number" then
            best = math.max(best or v, v)
            low = math.min(low or v, v)
        end
    end
    if not best then return end
    local function line(name, n) return string.format(PAPERDOLLFRAME_TOOLTIP_FORMAT, name) .. " " .. BreakUpLargeNumbers(n) end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(HIGHLIGHT_FONT_COLOR_CODE .. line(owner.tooltip, best) .. FONT_COLOR_CODE_CLOSE)
    if best ~= low then
        for i = 2, last do
            if type(dmg[i]) == "number" then
                GameTooltip:AddLine(line(_G["DAMAGE_SCHOOL" .. i] or "", dmg[i]), nil, nil, nil, true)
                GameTooltip:AddTexture("Interface\\PaperDollInfoFrame\\SpellSchoolIcon" .. i)
            end
        end
        GameTooltip:AddLine(L["The top number is your best school."], nil, nil, nil, true)
    end
    if type(owner.tooltip2) == "string" then GameTooltip:AddLine(owner.tooltip2, nil, nil, nil, true) end
    -- A warlock's demon gains from fire or shadow, whichever is higher, as in the game's hover.
    local fire, shadow = dmg[3], dmg[6]
    if owner.unit == "player" and type(ComputePetBonus) == "function" and type(fire) == "number" and type(shadow) == "number" then
        local petStr, damage
        if fire == low and shadow == low then petStr, damage = PET_BONUS_TOOLTIP_WARLOCK_SPELLDMG, low
        elseif shadow > fire then petStr, damage = PET_BONUS_TOOLTIP_WARLOCK_SPELLDMG_SHADOW, shadow
        else petStr, damage = PET_BONUS_TOOLTIP_WARLOCK_SPELLDMG_FIRE, fire end
        local ap = math.floor(ComputePetBonus("PET_BONUS_SPELLDMG_TO_AP", damage) or 0)
        local bonus = math.floor(ComputePetBonus("PET_BONUS_SPELLDMG_TO_SPELLDMG", damage) or 0)
        if (ap > 0 or bonus > 0) and type(petStr) == "string" then
            GameTooltip:AddLine(string.format(petStr, ap, bonus), nil, nil, nil, true)
        end
    end
    GameTooltip:Show()
end

-- What the game's sheet functions leave on a stat frame. Rows are reused for
-- other stats, so a main-hand row must not keep an off-hand row's title.
local LEFTOVERS = { "tooltip", "tooltip2", "tooltip3", "tooltip4", "onEnterFunc", "UpdateTooltip", "tooltipLabel",
    "offhandDamage", "offhandAttackSpeed", "bonusDamage", "minModifier", "lineWrap" }

function StatText.GameTip(owner, row, look)
    if row.secret or row.stale or type(row.game) ~= "string" then return false end
    local fn, show = _G[row.game], _G.PaperDollStatTooltip
    if type(fn) ~= "function" or type(show) ~= "function" or type(GameTooltip) ~= "table" then return false end
    for _, k in ipairs(LEFTOVERS) do owner[k] = nil end
    owner.Value = SINK
    local ok, unit = nil, row.unit or "player"
    if row.gameArg ~= nil then ok = pcall(fn, owner, unit, row.gameArg) else ok = pcall(fn, owner, unit) end
    -- Damage rows set no text. Their hover function (CharacterDamageFrame_OnEnter)
    -- builds the tooltip instead.
    if not ok or (type(owner.tooltip) ~= "string" and type(owner.onEnterFunc) ~= "function") then return false end
    if owner.onEnterFunc ~= nil and owner.onEnterFunc == _G.PaperDollFrame_ExpertiseOnEnter
        and type(_G.CR_EXPERTISE_TOOLTIP) == "string" then
        owner.onEnterFunc = StatText.ExpertiseTip
    end
    if owner.onEnterFunc ~= nil and owner.onEnterFunc == _G.CharacterSpellBonusDamage_OnEnter and type(owner.bonusDamage) == "table" then
        owner.onEnterFunc = StatText.SpellPowerTip
    end
    if not pcall(owner.onEnterFunc or show, owner) then return false end
    StatText.Restyle(GameTooltip, look)
    StatText.KeepStyled(owner, look)
    return true
end

-- Some hovers redraw themselves while shown (movement speed sets
-- UpdateTooltip, which the tooltip calls every moment). Each redraw would
-- bring back the game's colors, so restyle after it. In a fight the numbers
-- are secret, so the tooltip just stays as it was.
function StatText.KeepStyled(owner, look)
    local redraw = owner.UpdateTooltip
    if type(redraw) ~= "function" then return end
    local function update(self)
        if InCombatLockdown() or DUI.Restricted() then return end
        if pcall(redraw, self) then StatText.Restyle(GameTooltip, look) end
        self.UpdateTooltip = update   -- the game's redraw sets itself back
    end
    owner.UpdateTooltip = update
end
