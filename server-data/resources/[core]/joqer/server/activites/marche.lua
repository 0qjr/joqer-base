local COUNT_MAX = 50

local function allowed(src, element)
    if Joqer.Activites.Refused(src, element.data.police) then return false end
    if Joqer.Admin.HasBypass(src) or Joqer.Elements.InGroups(src, element.data.groupes) then return true end
    Joqer.Notify(src, '~r~« Je ne te connais pas. Dégage. »')
    return false
end

local function balance(src, dirty)
    return dirty and Joqer.Inventaire.GetCount(src, 'argent_sale') or Joqer.GetMoney(src, 'cash')
end

Joqer.Elements.OnUse('marche', function(src, element)
    if not allowed(src, element) then return end
    local list = {}
    for _, entry in ipairs(Joqer.Activites.Parse(element.data.articles)) do
        if entry.value > 0 then list[#list + 1] = { item = entry.name, label = Joqer.Activites.Label(entry.name), price = entry.value, single = Joqer.Inventaire.IsUnique(entry.name) } end
    end
    TriggerClientEvent('joqer:marche:open', src, element.id, element.name, list, balance(src, element.data.sale), element.data.sale)
end)

Joqer.RegisterCallback('joqer:marche:buy', function(src, id, item, count)
    local element = Joqer.Elements.Get(math.tointeger(tonumber(id)) or -1)
    count = math.tointeger(tonumber(count))
    if not element or element.kind ~= 'marche' or not element.enabled or type(item) ~= 'string' or not count or count < 1 or count > COUNT_MAX then return nil end
    if not Joqer.GetCharacter(src) or Joqer.Joueur.IsDead(src) or not Joqer.Elements.IsNear(src, element, 5.0) or not allowed(src, element) then return nil end
    local price
    for _, entry in ipairs(Joqer.Activites.Parse(element.data.articles)) do
        if entry.name == item and entry.value > 0 then price = entry.value end
    end
    if not price then return nil end
    local def, dirty = JoqerConfig.Items[item], element.data.sale
    if Joqer.Inventaire.IsUnique(item) then count = 1 end
    local total = price * count
    if balance(src, dirty) < total then Joqer.Notify(src, dirty and '~r~Pas assez d\'argent sale.' or '~r~Pas assez d\'argent.') return nil end
    local vars = def.weapon and { serie = 'LIMÉ', munitions = def.munitionsDepart or 0 } or nil
    if not Joqer.Inventaire.AddItem(src, item, count, vars) then Joqer.Notify(src, '~r~Votre sac est plein.') return nil end
    if dirty then Joqer.Inventaire.RemoveItem(src, 'argent_sale', total) else Joqer.RemoveMoney(src, 'cash', total) end
    Joqer.Notify(src, ('~g~%d x %s pour %d $.'):format(count, def.label, total))
    Joqer.Log('illegal', '%s : achète %d x %s au marché noir pour %d', src, count, item, total)
    return balance(src, dirty)
end)
