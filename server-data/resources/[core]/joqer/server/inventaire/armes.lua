local Config = JoqerConfig.Armes
local GILET = 100

local ammoOf = {}
for ammo, def in pairs(Config.Munitions) do
    for _, weapon in ipairs(def.armes) do ammoOf[weapon] = ammo end
end

local function weaponEntry(src, name)
    for _, entry in ipairs(Joqer.Inventaire.Get(src) or {}) do
        if entry.name == name and entry.slot <= JoqerConfig.Inventaire.Slots then return entry end
    end
end

RegisterNetEvent('joqer:armes:ammo', function(report)
    local src = source
    if type(report) ~= 'table' or not Joqer.GetCharacter(src) then return end
    local changed = false
    local seen = 0
    for name, ammo in pairs(report) do
        seen = seen + 1
        if seen > 20 then break end
        ammo = math.tointeger(tonumber(ammo))
        local entry = type(name) == 'string' and ammo and ammo >= 0 and weaponEntry(src, name)
        local def = entry and Joqer.Inventaire.Define(name)
        if def and def.lancer then
            local count = Joqer.Inventaire.GetCount(src, name)
            if ammo < count then Joqer.Inventaire.RemoveItem(src, name, count - ammo) end
        elseif def and def.weapon then
            entry.vars = type(entry.vars) == 'table' and entry.vars or {}
            if ammo < (tonumber(entry.vars.munitions) or 0) then
                entry.vars.munitions = ammo
                changed = true
            end
        end
    end
    if changed then Joqer.Inventaire.Sync(src) end
end)

CreateThread(function()
    Joqer.Inventaire.RegisterAction('arme', function(src, entry)
        TriggerClientEvent('joqer:armes:draw', src, entry.name)
    end)

    Joqer.Inventaire.RegisterAction('munitions', function(src, entry)
        local ammo = Config.Munitions[entry.name]
        local held = Joqer.TriggerClientCallback(src, 'joqer:armes:held')
        if type(held) ~= 'string' or ammoOf[held] ~= entry.name then
            return Joqer.Notify(src, '~r~Prenez en main une arme qui accepte ces munitions.')
        end
        local weapon = weaponEntry(src, held)
        if not ammo or not weapon or Joqer.Inventaire.GetCount(src, entry.name) < 1 then return end
        weapon.vars = type(weapon.vars) == 'table' and weapon.vars or {}
        local current = tonumber(weapon.vars.munitions) or 0
        if current >= ammo.maximum then return Joqer.Notify(src, '~o~Cette arme est déjà pleine.') end
        weapon.vars.munitions = math.min(ammo.maximum, current + ammo.balles)
        Joqer.Inventaire.RemoveItem(src, entry.name, 1)
        Joqer.Notify(src, ('~g~%d balles ajoutées.'):format(weapon.vars.munitions - current))
    end)

    Joqer.Inventaire.RegisterAction('gilet', function(src)
        Joqer.Action(src, 4000, { label = 'Vous enfilez le gilet...', canCancel = true, anim = { dict = 'clothingtie', clip = 'try_tie_neutral_c' } }, function(player)
            return Joqer.Inventaire.GetCount(player, 'gilet') > 0
        end, function(player)
            if Joqer.Inventaire.RemoveItem(player, 'gilet', 1) then TriggerClientEvent('joqer:admin:setArmor', player, GILET) end
        end)
    end)
end)

AddEventHandler('joqer:core:characterLoaded', function(src)
    Player(src).state:set('armesInterdites', Joqer.Sanctions.ActiveFor(src, 'weapons'), true)
end)
AddEventHandler('joqer:core:sanction', function(license, kind, active)
    if kind ~= 'weapons' then return end
    for id, player in pairs(Joqer.GetPlayers()) do
        if player.license == license then Player(id).state:set('armesInterdites', active, true) end
    end
end)
