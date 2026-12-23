Joqer.Interieurs = {}

function Joqer.Interieurs.Get(id)
    for _, interior in ipairs(JoqerConfig.Interieurs) do
        if interior.id == id then return interior end
    end
    return nil
end

local function apply(interior, enabled)
    for _, ipl in ipairs(interior.ipl or {}) do
        if enabled then RequestIpl(ipl) else RemoveIpl(ipl) end
    end
    if not enabled or not interior.decors then return end
    local handle = GetInteriorAtCoords(interior.x, interior.y, interior.z)
    if handle == 0 then return end
    PinInteriorInMemory(handle)
    for _, set in ipairs(interior.decors) do ActivateInteriorEntitySet(handle, set) end
    RefreshInterior(handle)
end

CreateThread(function()
    local applied = {}
    while true do
        local off = GlobalState.InterieursCoupes or {}
        for _, interior in ipairs(JoqerConfig.Interieurs) do
            local enabled = off[interior.id] == nil
            if applied[interior.id] ~= enabled then
                applied[interior.id] = enabled
                apply(interior, enabled)
            end
        end
        Wait(3000)
    end
end)

function Joqer.Interieurs.Teleport(x, y, z, h)
    local ped = PlayerPedId()
    DoScreenFadeOut(300)
    while not IsScreenFadedOut() do Wait(0) end
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(ped, x, y, z + 0.3, false, false, false)
    SetEntityHeading(ped, h)
    local deadline = GetGameTimer() + 6000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < deadline do Wait(50) end
    local interior = GetInteriorAtCoords(x, y, z)
    while interior ~= 0 and not IsInteriorReady(interior) and GetGameTimer() < deadline do Wait(50) end
    Wait(300)
    FreezeEntityPosition(ped, false)
    SetGameplayCamRelativeHeading(0.0)
    DoScreenFadeIn(400)
end

RegisterNetEvent('joqer:monde:interiorTeleport', function(x, y, z, h) Joqer.Interieurs.Teleport(x + 0.0, y + 0.0, z + 0.0, (h or 0.0) + 0.0) end)
