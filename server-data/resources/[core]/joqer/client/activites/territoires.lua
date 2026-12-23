Joqer.Territoires = {}

local TITLE = JoqerConfig.ServerName
local NEUTRAL = 4

local state
local blips = {}

local function clear()
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    blips = {}
end

local function refresh()
    state = Joqer.IsLoaded() and Joqer.TriggerCallback('joqer:territoires:list') or nil
    clear()
    if not state or not state.groupe then return end
    for _, zone in ipairs(state.zones) do
        local blip = AddBlipForRadius(zone.x, zone.y, zone.z, zone.rayon + 0.0)
        SetBlipColour(blip, math.tointeger(tonumber(zone.couleur)) or NEUTRAL)
        SetBlipAlpha(blip, zone.groupe and 90 or 45)
        blips[#blips + 1] = blip
    end
end

local pending = false
local function refreshSoon()
    if pending then return end
    pending = true
    SetTimeout(1500, function()
        pending = false
        refresh()
    end)
end

RegisterNetEvent('joqer:territoires:refresh', refreshSoon)
AddEventHandler('joqer:core:characterLoaded', refreshSoon)

function Joqer.Territoires.Known()
    return state ~= nil and state.groupe ~= nil
end

function Joqer.Territoires.Menu(parent)
    local menu = { title = TITLE, subtitle = 'Territoires', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    local function load()
        refresh()
        local items = {}
        for _, zone in ipairs(state and state.zones or {}) do
            local holder = zone.groupe and ('%s, influence %d sur 100'):format(zone.groupe, zone.points) or 'Personne ne tient ce quartier'
            items[#items + 1] = {
                type = 'button', name = (zone.amoi and '~g~' or '') .. zone.nom, rightLabel = zone.groupe or 'Libre',
                description = holder .. (state.staff and parent and zone.groupe and '\nEntrée : libérer le quartier' or '\nEntrée : y aller avec le GPS'),
                onSelect = function()
                    if not (state.staff and parent and zone.groupe) then return SetNewWaypoint(zone.x + 0.0, zone.y + 0.0) end
                    CreateThread(function()
                        if Joqer.Prompt({ title = 'Territoires', description = ('Libérer %s ? Le groupe %s perd toute son influence.'):format(zone.nom, zone.groupe) }) ~= 2 then return end
                        Joqer.TriggerCallback('joqer:territoires:free', zone.id)
                        load()
                    end)
                end
            }
        end
        if #items == 0 then items[1] = { type = 'button', name = 'Aucun quartier', locked = true } end
        menu.items = items
        Joqer.RefreshMenu()
    end
    CreateThread(load)
    return menu
end

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then clear() end
end)
