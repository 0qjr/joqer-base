Joqer.Prison = {}

local Config = JoqerConfig.Prison
local TICK_SECONDS = 5

local function sync(src, character)
    local sentence = character.meta.prison
    TriggerClientEvent('joqer:prison:state', src, sentence and { secondes = sentence.secondes, raison = sentence.raison } or nil)
end

function Joqer.Prison.Send(target, minutes, reason, author)
    local character = Joqer.GetCharacter(target)
    minutes = math.floor(tonumber(minutes) or 0)
    if not character or minutes < 1 then return false end
    minutes = math.min(minutes, Config.MinutesMax)
    character.meta.prison = { secondes = minutes * 60, raison = reason }
    Joqer.Contraintes.Release(target)
    Joqer.Contraintes.SetCuffed(target, nil)
    Joqer.Contraintes.SetHood(target, false)
    Joqer.Admin.Teleport(target, Config.Cellule.x, Config.Cellule.y, Config.Cellule.z)
    sync(target, character)
    Joqer.Notify(target, ('~r~Vous êtes en prison pour %d min : %s'):format(minutes, reason), nil, 10000)
    Joqer.SaveCharacter(target)
    Joqer.Log('prison', '%s : envoie %s en prison (%d min, %s)', author or 0, Joqer.Admin.Who(target), minutes, reason)
    return true
end

function Joqer.Prison.Free(target, author)
    local character = Joqer.GetCharacter(target)
    if not character or not character.meta.prison then return false end
    character.meta.prison = nil
    sync(target, character)
    Joqer.Admin.Teleport(target, Config.Sortie.x, Config.Sortie.y, Config.Sortie.z)
    Joqer.Notify(target, '~g~Vous êtes libre.', nil, 8000)
    Joqer.SaveCharacter(target)
    if author then Joqer.Log('prison', '%s : libère %s', author, Joqer.Admin.Who(target)) end
    return true
end

function Joqer.Prison.Remaining(target)
    local character = Joqer.GetCharacter(target)
    return character and character.meta.prison and character.meta.prison.secondes or nil
end

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    if character.meta.prison then sync(src, character) end
end)

CreateThread(function()
    local rounds = 0
    while true do
        Wait(TICK_SECONDS * 1000)
        rounds = rounds + 1
        for src, player in pairs(Joqer.GetPlayers()) do
            local character = player.character
            local sentence = character and type(character.meta.prison) == 'table' and character.meta.prison
            local ped = sentence and GetPlayerPed(src) or 0
            if ped ~= 0 and not character.isDead then
                sentence.secondes = (tonumber(sentence.secondes) or 0) - TICK_SECONDS
                if sentence.secondes <= 0 then
                    Joqer.Prison.Free(src)
                elseif #(GetEntityCoords(ped) - Config.Centre) > Config.Rayon and not Joqer.Admin.IsStaffMode(src) then
                    Joqer.Admin.Teleport(src, Config.Cellule.x, Config.Cellule.y, Config.Cellule.z)
                elseif rounds % 6 == 0 then
                    sync(src, character)
                end
            end
        end
    end
end)
