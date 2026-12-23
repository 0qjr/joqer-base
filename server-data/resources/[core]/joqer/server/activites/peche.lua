local Config = JoqerConfig.Activites.Peche

local function cast(src, step)
    local wait = math.random(Config.AttenteMin * 1000, math.max(Config.AttenteMin, Config.AttenteMax) * 1000)
    Joqer.Action(src, wait, { label = step == 1 and 'Vous pêchez... (X pour arrêter)' or nil, canCancel = true, scenario = 'WORLD_HUMAN_STAND_FISHING' }, function(player)
        return not Joqer.Joueur.IsDead(player) and Joqer.Inventaire.GetCount(player, 'canne_peche') > 0 and GetVehiclePedIsIn(GetPlayerPed(player), false) == 0
    end, function(player)
        local roll, caught = math.random(100), nil
        for _, catch in ipairs(Config.Prises) do
            roll = roll - catch[2]
            if roll <= 0 then caught = catch[1] break end
        end
        if not caught then
            Joqer.Notify(player, '~o~Ça n\'a pas mordu.', nil, 3000)
        elseif Joqer.Inventaire.AddItem(player, caught, 1) then
            Joqer.Log('metiers', '%s : pêche 1 x %s', player, caught)
        else
            return Joqer.Notify(player, '~r~Votre sac est plein.')
        end
        if step < Config.Serie then cast(player, step + 1) end
    end)
end

Joqer.Inventaire.RegisterAction('peche', function(src)
    if Joqer.IsBusy(src) or Player(src).state.menotte then return end
    CreateThread(function()
        if Joqer.TriggerClientCallback(src, 'joqer:peche:water') ~= true then return Joqer.Notify(src, '~r~Mettez-vous face à l\'eau.') end
        cast(src, 1)
    end)
end)
