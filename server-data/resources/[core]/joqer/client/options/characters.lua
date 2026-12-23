local Actions = {
    charactersUpdate = '8da5aaf11832db1b9d35120dbd932531a2a923264187168eb5b02adb3b0ff588'
}

local Callbacks = {
    request = 'dbc6b821226797509f0503686557549bed55a8436ebd46f4d0ec5c862b2cf1d8',
    create = '5d22a992c8494467b51f721457c6d61b5615446af6fec9fd952084ccde6232db',
    play ='4641e87954b941d542206f7ffd0619f3dcd03d6ef84eb3c815c789ad6adaa52d',
    retakePhoto = '3b55dfbe65f48be84adc51b793a7bb9b81aa0d40d140c627b839c4d7d9af0da4',
    unlock = '9b31ca5c1c5838977b7e59ee69dd6963e293c44f98ce4a24eb19222176e99e51',
    delete = 'ff52c196c2dffb6c5d42d6c660f1687c74a023904f58ac00b874113ebd79dc73'
}

local function buildPayload()
    return Joqer.TriggerCallback('joqer:joueur:characters') or { characters = {}, canCreate = false }
end

local function refresh()
    CreateThread(function() Joqer.SendNUI(Actions.charactersUpdate, buildPayload()) end)
end

RegisterNetEvent('joqer:idcard:mugshotStored', function(url)
    local character = Joqer.PlayerData.character
    if not character or type(url) ~= 'string' then return end
    character.meta.joueur = type(character.meta.joueur) == 'table' and character.meta.joueur or {}
    character.meta.joueur.mugshot = url
    refresh()
end)

RegisterNetEvent('joqer:joueur:charactersChanged', refresh)
RegisterNetEvent('joqer:joueur:choose', refresh)

Joqer.RegisterNUI(Callbacks.request, buildPayload)

Joqer.RegisterNUI(Callbacks.create, function()
    CreateThread(Joqer.Joueur.StartCreation)
end)

Joqer.RegisterNUI(Callbacks.play, function(data)
    local character = Joqer.PlayerData.character
    if type(data) ~= 'table' then return end
    if character and data.id == character.id then return Joqer.Hud.ClosePause() end
    CreateThread(function() Joqer.TriggerCallback('joqer:joueur:play', data.id) end)
end)

Joqer.RegisterNUI(Callbacks.retakePhoto, function(data)
    local character = Joqer.PlayerData.character
    if type(data) ~= 'table' or not character or data.id ~= character.id then return Joqer.Notify('Chargez d\'abord ce personnage.', 'error') end
    TriggerServerEvent('joqer:idcard:retakePhoto')
end)

Joqer.RegisterNUI(Callbacks.delete, function(data)
    if type(data) == 'table' then TriggerServerEvent('joqer:joueur:deleteCharacter', data.id) end
end)

Joqer.RegisterNUI(Callbacks.unlock, function(data)
    if type(data) == 'table' then TriggerServerEvent('joqer:personnages:lock', data.id, false) end
end)
