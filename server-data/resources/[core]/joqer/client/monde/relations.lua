local Config = JoqerConfig.Monde
local PLAYER = joaat('PLAYER')

local function groupHash(group)
    return type(group) == 'string' and joaat(group) or group
end

CreateThread(function()
    for _, name in ipairs(Config.NewRelationGroups) do
        AddRelationshipGroup(name)
    end
    for _, relation in ipairs(Config.Relations) do
        SetRelationshipBetweenGroups(relation[1], groupHash(relation[2]), groupHash(relation[3]))
    end
end)

CreateThread(function()
    local hostile = false
    while true do
        if IsPedInAnyVehicle(PlayerPedId(), false) then
            local aiming = IsAimCamActive()
            if aiming ~= hostile then
                hostile = aiming
                SetRelationshipBetweenGroups(hostile and 5 or 1, PLAYER, PLAYER)
            end
            Wait(0)
        else
            if hostile then
                hostile = false
                SetRelationshipBetweenGroups(1, PLAYER, PLAYER)
            end
            Wait(100)
        end
    end
end)
