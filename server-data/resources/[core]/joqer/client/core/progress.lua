local CANCEL_CONTROL = 202
local MAX_MOVE_DISTANCE = 1.5

local active = false
local cancelled = false

function Joqer.IsInProgress()
    return active
end

function Joqer.CancelProgress()
    if active then cancelled = true end
end

local function loadDict(dict)
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > timeout then return false end
        Wait(0)
    end
    return true
end

function Joqer.Progress(duration, options)
    if active then return false end
    options = options or {}
    active, cancelled = true, false
    local ped = PlayerPedId()
    if options.anim and loadDict(options.anim.dict) then
        TaskPlayAnim(ped, options.anim.dict, options.anim.clip, 8.0, -8.0, -1, options.anim.flag or 49, 0.0, false, false, false)
    elseif options.scenario then
        TaskStartScenarioInPlace(ped, options.scenario, 0, true)
    end
    if options.label then
        Joqer.Notify(options.label, 'info', duration)
    end
    local frozen = options.disableMovement == true
    if frozen then FreezeEntityPosition(ped, true) end
    local origin = GetEntityCoords(ped)
    Joqer.SendNUI(Joqer.UI.PROGRESS, { duration = duration, position = options.position })
    local finish = GetGameTimer() + duration
    while GetGameTimer() < finish and not cancelled do
        if options.canCancel then
            if IsControlJustPressed(0, CANCEL_CONTROL) or IsDisabledControlJustPressed(0, CANCEL_CONTROL) then
                cancelled = true
            elseif not frozen and #(GetEntityCoords(ped) - origin) > MAX_MOVE_DISTANCE then
                cancelled = true
            end
        end
        if IsEntityDead(ped) then
            cancelled = true
        end
        Wait(0)
    end
    if frozen then FreezeEntityPosition(ped, false) end
    if cancelled then
        Joqer.SendNUI(Joqer.UI.PROGRESS, {})
    end
    if options.anim then
        StopAnimTask(ped, options.anim.dict, options.anim.clip, 1.0)
        RemoveAnimDict(options.anim.dict)
    elseif options.scenario then
        ClearPedTasks(ped)
    end
    local completed = not cancelled
    active, cancelled = false, false
    return completed
end
