Joqer.Prison = {}

local remaining, reason = 0, ''
local running = false

function Joqer.Prison.Active()
    return remaining > 0
end

RegisterNetEvent('joqer:prison:state', function(sentence)
    remaining, reason = sentence and sentence.secondes or 0, sentence and sentence.raison or ''
    if running or remaining <= 0 then return end
    running = true
    CreateThread(function()
        local last = GetGameTimer()
        while remaining > 0 do
            Wait(0)
            local now = GetGameTimer()
            if now - last >= 1000 then
                remaining, last = remaining - 1, now
            end
            SetTextFont(4)
            SetTextScale(0.0, 0.45)
            SetTextColour(255, 214, 230, 255)
            SetTextOutline()
            SetTextCentre(true)
            BeginTextCommandDisplayText('STRING')
            AddTextComponentSubstringPlayerName(('Prison : %02d:%02d  |  %s'):format(remaining // 60, remaining % 60, reason))
            EndTextCommandDisplayText(0.5, 0.93)
        end
        running = false
    end)
end)
