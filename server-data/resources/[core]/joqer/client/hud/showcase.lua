local SHOT_MS = 9000
local DRIFT_DEGREES = 25.0

local active = false

local function createShotCam(ped, angle, distance, height, fov)
    local origin = GetEntityCoords(ped)
    local radians = math.rad(angle)
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', origin.x + math.cos(radians) * distance, origin.y + math.sin(radians) * distance, origin.z + height, 0.0, 0.0, 0.0, fov, false, 2)
    PointCamAtEntity(cam, ped, 0.0, 0.0, 0.3, true)
    return cam
end

local function showcaseLoop()
    local cams = {}
    local nextShotAt = 0
    while active do
        local now = GetGameTimer()
        local ped = PlayerPedId()
        if now >= nextShotAt then
            local angle = math.random() * 360.0
            local distance = 2.0 + math.random() * 4.5
            local height = -0.4 + math.random() * 2.2
            local fov = 30.0 + math.random() * 25.0
            local from = createShotCam(ped, angle, distance, height, fov)
            local to = createShotCam(ped, angle + (math.random() < 0.5 and -DRIFT_DEGREES or DRIFT_DEGREES), distance * (0.8 + math.random() * 0.3), height, fov)
            SetCamActive(from, true)
            RenderScriptCams(true, false, 0, true, true)
            SetCamActiveWithInterp(to, from, SHOT_MS, 1, 1)
            for _, cam in ipairs(cams) do DestroyCam(cam, false) end
            cams = { from, to }
            nextShotAt = now + SHOT_MS
        end
        HideHudAndRadarThisFrame()
        DisplayHud(false)
        Wait(0)
    end
    RenderScriptCams(false, false, 0, true, true)
    for _, cam in ipairs(cams) do DestroyCam(cam, false) end
    DisplayHud(true)
end

RegisterCommand('showcase', function()
    active = not active
    if active then CreateThread(showcaseLoop) end
end, false)
