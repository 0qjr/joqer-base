local Config = JoqerConfig.Craft

local UI = {
    OPEN = 'b6c348a836b56c912ed4682a25aa14ace01fd5e4a0627c27a1583033265ecfdd',
    BACK = 'cf6c00cda15e2ad28714bb8172777c91cb17737164f99c441313bb5931a0cec4',
    CRAFT = '44b8b9d81ff2aaada467bafe08a1637c35003ba4d5ca846d47ac57c657573c77',
    START = '4604785b7e494e3bc1873f354200f3bc94cfe7f7b254a3e520be2d337dd23d69',
    STEP_DONE = '17a8653af4d0c9161f44db655c48d1f2eff6beeba001ce40296ae8f84191b63a',
    CANCELLED = '7a5d4545b49d3cfbbdd4550d9a6442bb3131e9a625a154211f61e3715d490692'
}

local running = false

Joqer.RegisterNUI(UI.OPEN, function()
    Joqer.Inventaire.SetPanel({ type = 'craft', owner = 'craft', items = {}, tableName = Config.TableName, crafts = Config.Recipes })
end)

Joqer.RegisterNUI(UI.BACK, function()
    Joqer.Inventaire.SetPanel(nil)
end)

Joqer.RegisterNUI(UI.CRAFT, function(data)
    if type(data) ~= 'table' or type(data.selectedCraft) ~= 'number' then return end
    TriggerServerEvent('joqer:craft:start', data.selectedCraft + 1, data.quantity)
end)

RegisterNetEvent('joqer:craft:started', function(duration)
    CreateThread(function()
        running = true
        local done = Joqer.Progress(duration, { canCancel = true, disableMovement = true, disableCombat = true, anim = Config.Anim })
        local cancelledHere = running and not done
        running = false
        if cancelledHere then TriggerServerEvent('joqer:craft:cancel') end
    end)
end)

RegisterNetEvent('joqer:craft:step', function(time)
    Joqer.SendNUI(UI.START, { time = time })
end)

RegisterNetEvent('joqer:craft:stepDone', function()
    Joqer.SendNUI(UI.STEP_DONE, 0)
end)

RegisterNetEvent('joqer:craft:cancelled', function()
    Joqer.SendNUI(UI.CANCELLED, 0)
    if running then
        running = false
        Joqer.CancelProgress()
    end
end)
