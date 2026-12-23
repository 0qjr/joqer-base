Joqer.Coffres = {}

local current = nil

local function slotOf(index)
    return (math.tointeger(tonumber(index)) or -1) + 1
end

local function mine(prefix)
    local character = Joqer.PlayerData.character
    return prefix .. tostring(character and character.id or 0)
end

local function layoutOf(data)
    local items = {}
    for slot = 1, data.slots do items[slot] = 'empty' end
    for _, entry in ipairs(data.items) do
        items[entry.slot] = { item = entry.name, quantity = entry.count, vars = entry.vars }
    end
    return { type = 'inventory', owner = data.owner, title = data.title, size = 'full', items = items, maxWeight = data.maxWeight, readOnly = data.readOnly }
end

local function onMove(data)
    local moved, target = data.movedItem, data.droppedTo
    if not current or type(moved) ~= 'table' or type(target) ~= 'table' then return false end
    local fromStash, toStash = moved.owner == current.owner, target.owner == current.owner
    if not fromStash and not toStash then return false end
    if target.dropType ~= 'case' or (fromStash and not toStash and target.owner ~= mine('character-')) or (toStash and not fromStash and moved.owner ~= mine('character-')) then
        if toStash and moved.owner == mine('clothes-') then Joqer.Notify('~o~Enlevez d\'abord ce vêtement.') end
        Joqer.Inventaire.SetPanel(layoutOf(current), onMove)
        return true
    end
    TriggerServerEvent('joqer:coffres:move', fromStash and 'coffre' or 'sac', slotOf(moved.index), toStash and 'coffre' or 'sac', slotOf(target.index), tonumber(data.quantity))
    return true
end

function Joqer.Coffres.Current()
    return current and current.owner
end

RegisterNetEvent('joqer:coffres:open', function(data)
    if Joqer.Inventaire.IsOpen() then
        Joqer.Inventaire.Close()
        Wait(100)
    end
    Joqer.CloseMenu()
    current = data
    Joqer.Inventaire.SetPanel(layoutOf(data), onMove)
    ExecuteCommand('inventaire')
    CreateThread(function()
        local owner = data.owner
        local timeout = GetGameTimer() + 1500
        while not Joqer.Inventaire.IsOpen() and GetGameTimer() < timeout do Wait(50) end
        while Joqer.Inventaire.IsOpen() and current and current.owner == owner do Wait(100) end
        if current and current.owner == owner then
            current = nil
            TriggerServerEvent('joqer:coffres:closed')
        end
    end)
end)

RegisterNetEvent('joqer:coffres:update', function(data)
    if not current or current.owner ~= data.owner then return end
    current = data
    Joqer.Inventaire.SetPanel(layoutOf(data), onMove)
end)

RegisterNetEvent('joqer:coffres:close', function()
    if not current then return end
    current = nil
    Joqer.Inventaire.Close()
end)

RegisterNetEvent('joqer:coffres:boot', function(netId, open)
    local vehicle = NetworkDoesEntityExistWithNetworkId(netId) and NetToVeh(netId) or 0
    if vehicle == 0 then return end
    if open then SetVehicleDoorOpen(vehicle, 5, false, false) else SetVehicleDoorShut(vehicle, 5, false) end
end)

RegisterNetEvent('joqer:coffres:lockers', function(markerId, title, lockers)
    local items = {}
    for _, locker in ipairs(lockers) do
        items[#items + 1] = { type = 'button', name = locker.name, rightLabel = '→→→', onSelect = function()
            Joqer.CloseMenu()
            TriggerServerEvent('joqer:coffres:locker', markerId, locker.charId)
        end }
    end
    Joqer.OpenMenu({ title = JoqerConfig.ServerName, subtitle = title, items = items })
end)
