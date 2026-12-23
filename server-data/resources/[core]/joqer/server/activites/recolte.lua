Joqer.Activites = {}

local Config = JoqerConfig.Activites
local ANIMS = {
    recolte = { dict = 'amb@world_human_gardener_plant@male@base', clip = 'base', flag = 1 },
    transformation = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 },
    vente = { dict = 'mp_common', clip = 'givetake1_a', flag = 49 },
    blanchiment = { dict = 'mp_common', clip = 'givetake1_a', flag = 49 }
}

function Joqer.Activites.Parse(text, fallback)
    local list = {}
    for word in tostring(text or ''):gmatch('[^,]+') do
        local name, value = word:match('^%s*([%w_]+)%s*:?%s*(%d*)%s*$')
        value = math.tointeger(tonumber(value)) or math.floor(fallback or 0)
        if name and JoqerConfig.Items[name] then list[#list + 1] = { name = name, value = value } end
    end
    return list
end

function Joqer.Activites.IsPolice(src)
    return Joqer.Jobs.Can(src, 'knowledge.police', true) ~= nil
end

function Joqer.Activites.Refused(src, police)
    if not Joqer.Monde.Actif('evenements_illegaux') then Joqer.Notify(src, '~o~Il ne se passe rien ici en ce moment.') return true end
    if Joqer.Activites.IsPolice(src) then Joqer.Notify(src, '~r~Pas pendant votre service.') return true end
    if (police or 0) > 0 and #Joqer.Dispatch.OnDuty('Police') < police then Joqer.Notify(src, '~o~C\'est trop calme en ville, revenez plus tard.') return true end
    return false
end

function Joqer.Activites.Alert(src, chance, title)
    if chance <= 0 or math.random() * 100 >= chance or not Joqer.Dispatch.Cooldown(src, 'alerte', Config.Recolte.AlerteDelai) then return end
    Joqer.Dispatch.Send('Police', { title = title, text = 'Signalé par un passant', coords = GetEntityCoords(GetPlayerPed(src)), automatique = true })
end

function Joqer.Activites.Pay(src, amount, dirty)
    amount = math.floor(amount)
    if amount < 1 then return false end
    if dirty then return Joqer.Inventaire.AddItem(src, 'argent_sale', amount) end
    return Joqer.AddMoney(src, 'cash', amount)
end

local function label(name)
    local def = JoqerConfig.Items[name]
    return def and def.label or name
end
Joqer.Activites.Label = label

local function moduleOf(data)
    return data.illegal and 'illegal' or 'metiers'
end

local function giveBack(src, given)
    for _, entry in ipairs(given) do Joqer.Inventaire.AddItem(src, entry.name, entry.count) end
end

local function missing(src, data)
    if data.outil ~= '' and JoqerConfig.Items[data.outil] and Joqer.Inventaire.GetCount(src, data.outil) < 1 then return ('~r~Il vous faut : %s.'):format(label(data.outil)) end
    if data.type == 'blanchiment' then
        return Joqer.Inventaire.GetCount(src, 'argent_sale', true) < 1 and '~r~Vous n\'avez pas d\'argent sale.' or nil
    elseif data.type == 'vente' then
        for _, entry in ipairs(Joqer.Activites.Parse(data.demande, data.prix)) do
            if entry.value > 0 and Joqer.Inventaire.GetCount(src, entry.name, true) > 0 then return nil end
        end
        return '~r~Vous n\'avez rien à vendre ici.'
    end
    if not JoqerConfig.Items[data.donne] then return '~r~Ce point n\'est pas encore réglé.' end
    local need = Joqer.Activites.Parse(data.demande)[1]
    if need and Joqer.Inventaire.GetCount(src, need.name, true) < data.cout then return ('~r~Il vous faut %d x %s.'):format(math.floor(data.cout), label(need.name)) end
    if data.type == 'transformation' and not need then return '~r~Ce point n\'est pas encore réglé.' end
    return nil
end

local function exchange(src, data)
    if data.type == 'blanchiment' then
        local amount = math.min(Joqer.Inventaire.GetCount(src, 'argent_sale', true), math.floor(data.cout))
        local clean = math.floor(amount * math.min(100, data.prix) / 100)
        if clean < 1 or not Joqer.Inventaire.RemoveItem(src, 'argent_sale', amount, true) then return nil end
        Joqer.AddMoney(src, 'cash', clean)
        Joqer.Notify(src, ('~g~%d $ propres reçus.'):format(clean), nil, 3000)
        return ('blanchit %d, reçoit %d'):format(amount, clean)
    elseif data.type == 'vente' then
        for _, entry in ipairs(Joqer.Activites.Parse(data.demande, data.prix)) do
            local count = math.min(Joqer.Inventaire.GetCount(src, entry.name, true), math.floor(data.cout))
            if entry.value > 0 and count > 0 and Joqer.Inventaire.RemoveItem(src, entry.name, count, true) then
                local total = count * entry.value
                if not Joqer.Activites.Pay(src, total, data.sale) then giveBack(src, { { name = entry.name, count = count } }) return nil end
                Joqer.Notify(src, ('~g~%d $ reçus.'):format(total), nil, 3000)
                return ('vend %d x %s pour %d%s'):format(count, entry.name, total, data.sale and ' (sale)' or '')
            end
        end
        return nil
    end
    local need, cost = Joqer.Activites.Parse(data.demande)[1], math.floor(data.cout)
    if need and not Joqer.Inventaire.RemoveItem(src, need.name, cost, true) then return nil end
    local count = math.floor(data.quantite)
    if not Joqer.Inventaire.AddItem(src, data.donne, count) then
        if need then giveBack(src, { { name = need.name, count = cost } }) end
        Joqer.Notify(src, '~r~Votre sac est plein.')
        return nil
    end
    return ('%s %d x %s'):format(data.type, count, data.donne)
end

local function work(src, element, step)
    local data = element.data
    local function near(player)
        return Joqer.Elements.Get(element.id) == element and element.enabled and not Joqer.Joueur.IsDead(player) and Joqer.Elements.IsNear(player, element, data.rayon + 2.5)
    end
    Joqer.Action(src, math.floor(data.duree * 1000), { label = step == 1 and (data.libelle .. '... (X pour arrêter)') or nil, canCancel = true, anim = ANIMS[data.type] }, near, function(player)
        local reason = missing(player, data)
        if reason then return Joqer.Notify(player, reason) end
        if data.illegal and Joqer.Activites.Refused(player, data.police) then return end
        local done = exchange(player, data)
        if not done then return end
        Joqer.Log(moduleOf(data), '%s : %s (%s)', player, done, element.name)
        if data.illegal then Joqer.Activites.Alert(player, data.alerte, 'Activité suspecte') end
        if step < Config.Recolte.Serie and not missing(player, data) then work(player, element, step + 1) end
    end)
end

Joqer.Elements.OnUse('recolte', function(src, element)
    local data = element.data
    if Joqer.IsBusy(src) then return end
    if not Joqer.Admin.HasBypass(src) and not Joqer.Elements.InGroups(src, data.groupes, data.service) then return Joqer.Notify(src, '~r~Ce n\'est pas pour vous.') end
    if data.illegal and Joqer.Activites.Refused(src, data.police) then return end
    local reason = missing(src, data)
    if reason then return Joqer.Notify(src, reason) end
    work(src, element, 1)
end, function(element) return element.data.rayon end)

AddEventHandler('joqer:elements:ready', function()
    Joqer.Once('points-activites', function()
        for kind, points in pairs(Config.Points) do
            for _, point in ipairs(points) do Joqer.Elements.Create(kind, point[1], { x = point[2], y = point[3], z = point[4] }, point[5]) end
        end
        for index, counter in ipairs(JoqerConfig.Superette.Counters) do
            Joqer.Elements.Create('braquage', ('Superette n°%d'):format(index), { x = counter.x, y = counter.y, z = counter.z + 0.95 }, Config.BraquageSuperette)
        end
        local jobs = {}
        for id in pairs(Config.Tournees) do jobs[#jobs + 1] = id end
        table.sort(jobs)
        while not Joqer.Markers.Loaded() do Wait(100) end
        for _, id in ipairs(jobs) do
            local job = Config.Tournees[id]
            Joqer.Markers.CreateAt({ x = job.depot.x, y = job.depot.y, z = job.depot.z, w = 0.0, routing = 0 }, 'Dépôt - ' .. job.nom, 'tournee', { tournee = id, pushFor = 'travailler : ' .. job.nom })
        end
    end)
end)
