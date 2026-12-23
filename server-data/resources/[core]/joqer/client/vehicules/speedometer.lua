local Config = JoqerConfig.Vehicules
local SPEEDOMETER_UPDATE = 'ef570b35c85a9a2284fbfd562e6e43a438dd7b74237770a3d0adb9c14c6119b7'

local function fuelPercent(vehicle)
    local maxFuel = GetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fPetrolTankVolume')
    if maxFuel <= 0 then
        return nil
    end
    local level = math.min(Entity(vehicle).state.fuelLevel or 0, maxFuel)
    return math.ceil(level / maxFuel * 100)
end

CreateThread(function()
    local shown = false
    local last = {}
    while true do
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped and Joqer.IsNUIReady() then
            local km = math.ceil((Entity(vehicle).state.mileage or 0) / 1000)
            local fuel = fuelPercent(vehicle)
            local speed = math.ceil(GetEntitySpeed(vehicle) * 3.6)
            if not shown or km ~= last.km or fuel ~= last.fuel or speed ~= last.speed then
                last = { km = km, fuel = fuel, speed = speed }
                Joqer.SendNUI(SPEEDOMETER_UPDATE, last)
            end
            shown = true
            Wait(Config.SpeedometerRefreshMs)
        else
            if shown then
                Joqer.SendNUI(SPEEDOMETER_UPDATE, nil)
                shown = false
            end
            Wait(500)
        end
    end
end)
