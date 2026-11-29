-- Registers the spellbook and talents window with the core. It ships inside
-- the core addon and is switched by the "enabled" setting, from the options or
-- either window's swap button.

local _, DUI = ...
DUI.Book = DUI.Book or {}   -- the book window's own namespace
local ns = DUI.Book

DUI:RegisterModule("Book", {
    label = "Spellbook",
    order = 126,
    section = "QoL", pageOrder = 130, windowCard = true,   -- shows as a card on Extras > Windows
    ns = ns,
    parts = { "TalentData", "Arrows", "Spend", "Talents", "LoadoutString", "Builds", "SpellData", "Cast", "Spells", "Training", "Fight", "Window" },
    defaults = ns.DEFAULTS,
    options = ns.OPTIONS,
    OnEnable = function(mod)
        ns.module = mod
        DUI.bookOwnWindow = mod.db.enabled == true
        -- Drop a saved talents size smaller than the new retail default so the
        -- first open isn't stuck tiny from an older profile.
        local sizes, S = mod.db.sizes, ns.Window and ns.Window.SIZE
        if type(sizes) == "table" and type(sizes.talents) == "table" and type(S) == "table" and S.talents then
            local tw, th = S.talents[1], S.talents[2]
            if (sizes.talents[1] or 0) < tw or (sizes.talents[2] or 0) < th then sizes.talents = nil end
        end
        if ns.Window then ns.Window.SwapInit() end
        if ns.Window and mod.db.enabled == true then ns.Window.Build(mod) end
    end,
    OnSettingChanged = function()
        if ns.Window then ns.Window.SwapApply() end
        if ns.Window then ns.Window.Apply() end
    end,
    OnStyleChanged = function()
        if ns.Window then ns.Window.Apply() end
    end,
})
