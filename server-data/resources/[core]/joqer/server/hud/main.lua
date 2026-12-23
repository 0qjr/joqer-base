Joqer.RegisterCallback('joqer:hud:pauseData', function(src)
    return {
        routing = GetPlayerRoutingBucket(src),
        discord = (GetPlayerIdentifierByType(tostring(src), 'discord') or ''):gsub('^discord:', ''),
        players = #GetPlayers(),
        maxPlayers = GetConvarInt('sv_maxclients', 48)
    }
end)
