local URL = GetConvar('joqer_pont_url', '')
local TOKEN = GetConvar('joqer_pont_jeton', '')
local INTERVAL_MS = 2000
local RETRY_MS = 10000

if not URL:match('^http://127%.0%.0%.1:%d+$') or #TOKEN < 32 then return end

local lastLine = 0
local results = {}

local function exchange(body)
    local wait = promise.new()
    PerformHttpRequest(URL .. '/pont', function(status, text)
        local ok, answer = pcall(json.decode, text or '')
        wait:resolve(status == 200 and ok and type(answer) == 'table' and answer or false)
    end, 'POST', json.encode(body), { ['Content-Type'] = 'application/json', ['Authorization'] = 'Bearer ' .. TOKEN })
    return Citizen.Await(wait) or nil
end

CreateThread(function()
    while true do
        local state = exports.joqer:PontEtat()
        local lines = state and exports.joqer:PontJournal(lastLine) or {}
        local sent = results
        results = {}
        local answer = state and exchange({ etat = state, journal = lines, resultats = sent })
        if answer then
            if #lines > 0 then lastLine = lines[#lines].n end
            for _, action in ipairs(type(answer.actions) == 'table' and answer.actions or {}) do
                local ok, result = exports.joqer:PontAction(action.nom, action.donnees)
                results[#results + 1] = { id = action.id, ok = ok == true, resultat = result }
            end
        else
            results = sent
        end
        Wait(not answer and RETRY_MS or #results > 0 and 0 or INTERVAL_MS)
    end
end)
