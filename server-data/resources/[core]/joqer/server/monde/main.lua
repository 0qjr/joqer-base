local function syncPlayerCount()
    GlobalState.joueurs = #GetPlayers()
end

AddEventHandler('playerJoining', syncPlayerCount)
AddEventHandler('playerDropped', function()
    SetTimeout(0, syncPlayerCount)
end)
CreateThread(syncPlayerCount)
