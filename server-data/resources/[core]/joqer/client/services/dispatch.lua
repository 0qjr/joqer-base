Joqer.Dispatch = {}

local ARROW = '→→→'

local function route(coords)
    SetNewWaypoint(coords.x + 0.0, coords.y + 0.0)
end

RegisterNetEvent('joqer:dispatch:route', route)

RegisterNetEvent('joqer:dispatch:call', function(call, service)
    local street = GetStreetNameFromHashKey(GetStreetNameAtCoord(call.coords.x, call.coords.y, call.coords.z))
    Joqer.Notify(('~b~%s~s~ | %s%s\n%s'):format(service.nom, call.title, call.text and ('\n' .. call.text) or '', street), nil, 12000)
    PlaySoundFrontend(-1, 'Event_Start_Text', 'GTAO_FM_Events_Soundset', true)
    local blip = AddBlipForCoord(call.coords.x, call.coords.y, call.coords.z)
    SetBlipSprite(blip, service.sprite)
    SetBlipColour(blip, service.couleur)
    SetBlipFlashes(blip, true)
    Joqer.SetBlipName(blip, call.title)
    SetTimeout(JoqerConfig.Services.BlipSecondes * 1000, function()
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end)
end)

function Joqer.Dispatch.Menu(service, parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Appels', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local items = {}
        for _, call in ipairs(Joqer.TriggerCallback('joqer:dispatch:list', service) or {}) do
            local distance = #(GetEntityCoords(PlayerPedId()) - vector3(call.coords.x, call.coords.y, call.coords.z))
            items[#items + 1] = {
                type = 'button', name = call.title, description = (call.text or '') .. (call.taken and ('\nPris par ' .. call.taken) or ''), rightLabel = ('%d m, %d min'):format(math.floor(distance), call.minutes),
                onSelect = function() TriggerServerEvent('joqer:dispatch:take', call.id) end
            }
        end
        if #items == 0 then items[1] = { type = 'button', name = 'Aucun appel en cours', locked = true } end
        menu.items = items
        Joqer.RefreshMenu()
    end)
    return menu
end

function Joqer.Dispatch.Backup(service)
    TriggerServerEvent('joqer:dispatch:backup', service)
end

Joqer.Dispatch.Arrow = ARROW
