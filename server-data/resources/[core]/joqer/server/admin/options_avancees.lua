local EXPLOSIONS = { [0] = true, [2] = true, [3] = true, [4] = true, [9] = true, [18] = true, [20] = true, [22] = true, [29] = true, [38] = true, [59] = true, [70] = true }
local PRESETS, PRESETS_MAX = 'presets-vehicules', 100

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

Joqer.OnDatabaseReady(function()
    GlobalState.InterieursCoupes = Joqer.KV.Get('interieurs-coupes', {})
    GlobalState.EmotesCoupees = Joqer.KV.Get('emotes-coupees', {})
end)

Joqer.Admin.Command('interieur', function(src, args)
    local exists = false
    for _, interior in ipairs(JoqerConfig.Interieurs) do exists = exists or interior.id == args[1] end
    if not exists then return end
    local off = Joqer.KV.Get('interieurs-coupes', {})
    off[args[1]] = args[2] == '0' or nil
    Joqer.KV.Set('interieurs-coupes', off)
    GlobalState.InterieursCoupes = off
end, { hidden = true })

Joqer.Admin.Command('explosion', function(src, args)
    local kind, x, y, z = tonumber(args[1]), tonumber(args[2]), tonumber(args[3]), tonumber(args[4])
    if not EXPLOSIONS[kind] or not x or not y or not z then return end
    local position = vector3(x + 0.0, y + 0.0, z + 0.0)
    if #(GetEntityCoords(GetPlayerPed(src)) - position) > 400.0 then return Joqer.Admin.Say(src, '~r~Trop loin.') end
    TriggerClientEvent('joqer:admin:explosion', src, kind, position, args[5] == '1')
end, { hidden = true })

Joqer.Admin.Command('emotecoupee', function(_, args)
    local ref = type(args[1]) == 'string' and args[1]:lower():match('^[%w_%-%. ]+$')
    if not ref then return end
    local off = Joqer.KV.Get('emotes-coupees', {})
    off[ref] = args[2] == '1' or nil
    Joqer.KV.Set('emotes-coupees', off)
    GlobalState.EmotesCoupees = off
end, { hidden = true })

local function drivenVehicle(src)
    local vehicle = GetVehiclePedIsIn(GetPlayerPed(src), false)
    return vehicle ~= 0 and vehicle or nil
end

Joqer.RegisterCallback('joqer:admin:presets', function(src)
    if not isStaff(src) then return nil end
    local list = {}
    for id, preset in pairs(Joqer.KV.Get(PRESETS, {})) do list[#list + 1] = { id = id, nom = preset.nom } end
    table.sort(list, function(a, b) return a.nom:lower() < b.nom:lower() end)
    return list
end)

Joqer.RegisterCallback('joqer:admin:presetSave', function(src, name)
    name = Joqer.CleanText(name, 40)
    local vehicle = isStaff(src) and name and drivenVehicle(src)
    if not vehicle then return false end
    local props = Joqer.TriggerClientCallback(src, 'joqer:custom:getProperties', NetworkGetNetworkIdFromEntity(vehicle))
    props = Joqer.Custom.Clean(props)
    if not props then return false end
    local saved, count = Joqer.KV.Get(PRESETS, {}), 0
    for _ in pairs(saved) do count = count + 1 end
    if count >= PRESETS_MAX then return false end
    saved[tostring(os.time()) .. '-' .. src] = { nom = name, props = props }
    Joqer.KV.Set(PRESETS, saved)
    Joqer.Log('admin', '%s : présélection de véhicule « %s »', src, name)
    return true
end)

Joqer.RegisterCallback('joqer:admin:presetApply', function(src, id)
    local preset = isStaff(src) and type(id) == 'string' and Joqer.KV.Get(PRESETS, {})[id]
    local vehicle = preset and drivenVehicle(src)
    if not vehicle then return false end
    Joqer.Custom.Apply(vehicle, preset.props)
    return true
end)

Joqer.RegisterCallback('joqer:admin:presetDelete', function(src, id)
    if not isStaff(src) or type(id) ~= 'string' then return false end
    local saved = Joqer.KV.Get(PRESETS, {})
    if not saved[id] then return false end
    saved[id] = nil
    Joqer.KV.Set(PRESETS, saved)
    return true
end)
