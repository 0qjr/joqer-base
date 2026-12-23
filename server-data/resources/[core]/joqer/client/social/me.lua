local Config = JoqerConfig.Social

local PELVIS_BONE = 11816
local FOOT_BONE = 14201

local queues = {}
local drawing = false

local function drawText3D(coords, text, color)
    local onScreen, x, y = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z)
    if not onScreen then return end
    local distance = #(coords - GetFinalRenderedCamCoord())
    local scale = (tonumber(Joqer.Options.Get('me3dSize')) or 1) / distance * 2 * (1 / GetGameplayCamFov() * 100)
    SetTextScale(0.0, 0.55 * scale)
    SetTextFont(tonumber(Joqer.Options.Get('me3dFont')) or 0)
    SetTextColour(color.r or 255, color.g or 255, color.b or 255, 255)
    SetTextDropshadow(0, 0, 0, 0, 255)
    SetTextDropShadow()
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

local function drawQueue(queue, camera, color)
    local target = queue.target
    local base, height
    if type(target) == 'number' then
        if not DoesEntityExist(target) then return false end
        if not IsEntityVisible(target) then return true end
        base = GetPedBoneCoords(target, PELVIS_BONE, 0.0, 0.0, 0.0)
        local lying = math.abs(GetPedBoneCoords(target, FOOT_BONE, 0.0, 0.0, 0.0).z - base.z) < 0.09
        height = lying and 0.2 or 1.0
    else
        base, height = target, 0.0
    end
    if #(base - camera) >= Config.MeDrawDistance then return true end
    for index, text in ipairs(queue.lines) do
        local coords = base + vector3(0.0, 0.0, height + index * Config.MeLineSpacing)
        local probe = StartExpensiveSynchronousShapeTestLosProbe(camera.x, camera.y, camera.z, coords.x, coords.y, coords.z, -1, type(target) == 'number' and target or 0, 0)
        local _, hit = GetShapeTestResult(probe)
        if hit ~= 1 and hit ~= true then
            drawText3D(coords, text, color)
        end
    end
    return true
end

local function startDrawing()
    if drawing then return end
    drawing = true
    CreateThread(function()
        while next(queues) do
            if Joqer.Options.Get('me3d') == false then
                Wait(100)
            else
                local camera = GetFinalRenderedCamCoord()
                local color = Joqer.Options.Get('me3dColor') or {}
                for key, queue in pairs(queues) do
                    if not drawQueue(queue, camera, color) then queues[key] = nil end
                end
                Wait(0)
            end
        end
        drawing = false
    end)
end

local function show(target, text, duration)
    local key = type(target) == 'number' and target or tostring(target)
    local queue = queues[key]
    if not queue then
        queue = { target = target, lines = {} }
        queues[key] = queue
    end
    for _, line in ipairs(queue.lines) do
        if line == text then return end
    end
    queue.lines[#queue.lines + 1] = text
    SetTimeout(duration or 10000, function()
        for index, line in ipairs(queue.lines) do
            if line == text then
                table.remove(queue.lines, index)
                break
            end
        end
        if #queue.lines == 0 and queues[key] == queue then queues[key] = nil end
    end)
    startDrawing()
end

function Joqer.Me(text)
    TriggerServerEvent('joqer:social:me', text)
end

AddStateBagChangeHandler('me3d', nil, function(bagName, _, value)
    local entity = GetEntityFromStateBagName(bagName)
    if entity == 0 or type(value) ~= 'table' or type(value.text) ~= 'string' then return end
    show(entity, value.text, tonumber(value.duration))
end)

RegisterNetEvent('joqer:social:disconnect3d', function(text, position, duration)
    if Joqer.Options.Get('hideDisconnect3dMe') == true then return end
    show(vector3(position.x, position.y, position.z), text, duration)
end)
