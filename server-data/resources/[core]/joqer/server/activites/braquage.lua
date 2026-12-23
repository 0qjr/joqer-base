local Config = JoqerConfig.Activites.Braquages

local active = {}
local ready = {}
local rested = {}
local refusedWeapons = {}
for _, name in ipairs(Config.ArmesRefusees) do refusedWeapons[joaat(name)] = true end

local function isArmed(src)
    local weapon = GetSelectedPedWeapon(GetPlayerPed(src))
    return weapon ~= nil and weapon ~= 0 and not refusedWeapons[weapon] and not refusedWeapons[weapon & 0xFFFFFFFF]
end

local function failure(src, element, robbery)
    if Joqer.GetCharacter(src) ~= robbery.character then return 'déconnecté' end
    if Joqer.Elements.Get(element.id) ~= element or not element.enabled then return 'point retiré' end
    if Joqer.Joueur.IsDead(src) then return 'inconscient' end
    if Player(src).state.menotte then return 'menotté' end
    if not Joqer.Elements.IsNear(src, element, element.data.rayon) then return 'parti trop loin' end
    return nil
end

local function reward(src, element)
    local data = element.data
    local low, high = math.floor(math.min(data.gain_min, data.gain_max)), math.floor(math.max(data.gain_min, data.gain_max))
    local amount = math.random(low, high)
    local parts = {}
    if Joqer.Activites.Pay(src, amount, data.sale) then parts[1] = ('%d $%s'):format(amount, data.sale and ' (sale)' or '') end
    for _, bonus in ipairs(Joqer.Activites.Parse(data.bonus, 1)) do
        if bonus.value > 0 and Joqer.Inventaire.AddItem(src, bonus.name, bonus.value) then parts[#parts + 1] = ('%d x %s'):format(bonus.value, Joqer.Activites.Label(bonus.name)) end
    end
    Joqer.Notify(src, #parts > 0 and ('~g~Butin : %s. Filez !'):format(table.concat(parts, ', ')) or '~r~Vous n\'avez pas pu emporter le butin.', nil, 10000)
    Joqer.Log('illegal', '%s : réussit le braquage %s (%s)', src, element.name, table.concat(parts, ', '))
end

local function run(src, element)
    local robbery = { src = src, character = Joqer.GetCharacter(src), left = math.floor(element.data.duree) }
    active[element.id] = robbery
    ready[element.id] = os.time() + math.floor(element.data.recharge * 60)
    rested[robbery.character.id] = os.time() + Config.DelaiJoueurMinutes * 60
    Joqer.Dispatch.Send('Police', { title = 'Braquage en cours', text = element.name, coords = vector3(element.x, element.y, element.z), automatique = true })
    TriggerClientEvent('joqer:braquage:start', src, element.id, element.name, robbery.left)
    Joqer.Log('illegal', '%s : commence le braquage %s', src, element.name)
    CreateThread(function()
        local reason
        while robbery.left > 0 and not reason do
            Wait(1000)
            robbery.left = robbery.left - 1
            reason = failure(src, element, robbery)
        end
        active[element.id] = nil
        if Joqer.GetCharacter(src) == robbery.character then TriggerClientEvent('joqer:braquage:stop', src) end
        if not reason then return reward(src, element) end
        Joqer.Log('illegal', '%s : braquage %s raté (%s)', src, element.name, reason)
        if Joqer.GetCharacter(src) == robbery.character then Joqer.Notify(src, '~r~Braquage raté : ' .. reason .. '.') end
    end)
end

Joqer.Elements.OnUse('braquage', function(src, element)
    local data, now = element.data, os.time()
    if active[element.id] or Joqer.IsBusy(src) then return end
    if Joqer.Activites.Refused(src, data.police) then return end
    if (ready[element.id] or 0) > now then return Joqer.Notify(src, '~o~La caisse est vide, il faut attendre.') end
    if (rested[Joqer.GetCharacter(src).id] or 0) > now then return Joqer.Notify(src, '~o~Faites-vous oublier un moment avant de recommencer.') end
    local running = 0
    for _ in pairs(active) do running = running + 1 end
    if running >= Config.Simultanes then return Joqer.Notify(src, '~o~La police est déjà sur les dents, attendez un peu.') end
    if data.arme and not isArmed(src) then return Joqer.Notify(src, '~r~Prenez une arme en main.') end
    local tool = Joqer.Activites.Parse(data.objet)[1]
    if tool and not Joqer.Inventaire.RemoveItem(src, tool.name, 1, true) then return Joqer.Notify(src, ('~r~Il vous faut : %s.'):format(Joqer.Activites.Label(tool.name))) end
    run(src, element)
end)
