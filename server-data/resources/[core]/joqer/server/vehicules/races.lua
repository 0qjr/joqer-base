local MAX_CHECKPOINTS = 100
local MAX_DELAY = 60000
local MAX_DURATION = 30 * 60
local JOIN_RANGE = 30.0

local races = {}
local nextRaceId = 0

local function toPoint(value)
    local kind = type(value)
    if kind ~= 'table' and kind ~= 'vector3' then return nil end
    local x, y, z = tonumber(value.x), tonumber(value.y), tonumber(value.z)
    if not x or not y or not z then return nil end
    return { x = x, y = y, z = z }
end

local function tellRacers(race, text)
    for src in pairs(race.racers) do
        if GetPlayerName(src) then Joqer.Notify(src, text, nil, 8000) end
    end
end

local function removeRace(index)
    local race = races[index]
    if not race then return end
    races[index] = nil
    for src in pairs(race.viewers) do
        if GetPlayerName(src) then TriggerClientEvent('joqer:vehicules:raceRemoved', src, index) end
    end
end

RegisterNetEvent('joqer:vehicules:createRace', function(delay, startCoords, checkpoints, nearby)
    local src = source
    if not Joqer.GetCharacter(src) then return end
    delay = math.floor(tonumber(delay) or 0)
    startCoords = toPoint(startCoords)
    if delay < 0 or delay > MAX_DELAY or not startCoords or type(checkpoints) ~= 'table' then return end
    local list = {}
    for _, checkpoint in ipairs(checkpoints) do
        local point = toPoint(checkpoint)
        if point then list[#list + 1] = point end
        if #list >= MAX_CHECKPOINTS then break end
    end
    if #list == 0 then return end
    for index, race in pairs(races) do
        if race.owner == src then removeRace(index) end
    end

    local race = {
        owner = src, startAt = GetGameTimer() + delay, startCoords = startCoords, checkpoints = list,
        viewers = { [src] = true }, racers = {}, finished = 0, createdAt = os.time()
    }
    if type(nearby) == 'table' then
        for _, id in ipairs(nearby) do
            id = tonumber(id)
            if id and GetPlayerName(id) then race.viewers[id] = true end
        end
    end
    nextRaceId = nextRaceId + 1
    races[nextRaceId] = race
    for id in pairs(race.viewers) do
        TriggerClientEvent('joqer:vehicules:raceAdded', id, nextRaceId, delay, startCoords, list)
    end
end)

RegisterNetEvent('joqer:vehicules:joinRace', function(index)
    local src = source
    index = tonumber(index)
    local race = index and races[index]
    if not race or GetGameTimer() >= race.startAt then return end
    local start = race.startCoords
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(start.x, start.y, start.z)) > JOIN_RANGE then return end
    race.racers[src] = true
    race.viewers[src] = true
    TriggerClientEvent('joqer:vehicules:raceJoined', src, index)
end)

RegisterNetEvent('joqer:vehicules:finishRace', function(index)
    local src = source
    index = tonumber(index)
    local race = index and races[index]
    if not race or not race.racers[src] then return end
    race.racers[src] = nil
    race.finished = race.finished + 1
    local elapsed = math.max(0, GetGameTimer() - race.startAt) / 1000.0
    local text = ('~y~%s~s~ termine %d%s en %02d:%06.3f'):format(GetPlayerName(src) or tostring(src), race.finished,
        race.finished == 1 and 'er' or 'e', math.floor(elapsed / 60), elapsed % 60)
    Joqer.Notify(src, text, nil, 8000)
    tellRacers(race, text)
    if not next(race.racers) then removeRace(index) end
end)

RegisterNetEvent('joqer:vehicules:leaveRace', function(index)
    local src = source
    index = tonumber(index)
    local race = index and races[index]
    if not race then return end
    race.racers[src] = nil
    if not next(race.racers) and GetGameTimer() > race.startAt then removeRace(index) end
end)

RegisterNetEvent('joqer:vehicules:cancelRace', function()
    local src = source
    local stopped = false
    for index, race in pairs(races) do
        if race.owner == src then
            tellRacers(race, '~r~La course a été annulée par son organisateur.')
            removeRace(index)
            stopped = true
        end
    end
    if not stopped then
        Joqer.Notify(src, '~r~Seul l\'organisateur peut arrêter la course. Utilisez Quitter la course.')
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    for index, race in pairs(races) do
        race.racers[src] = nil
        race.viewers[src] = nil
        if race.owner == src and GetGameTimer() < race.startAt then removeRace(index) end
    end
end)

CreateThread(function()
    while true do
        Wait(60000)
        local now = os.time()
        for index, race in pairs(races) do
            if now - race.createdAt > MAX_DURATION or (GetGameTimer() > race.startAt and not next(race.racers)) then
                removeRace(index)
            end
        end
    end
end)
