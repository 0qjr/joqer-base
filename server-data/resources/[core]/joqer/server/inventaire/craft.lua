local Config = JoqerConfig.Craft

local jobs = {}

local function label(name)
    local def = JoqerConfig.Items[name]
    return def and def.label or name
end

local function refuse(src, message)
    Joqer.Notify(src, message, 'error')
    TriggerClientEvent('joqer:craft:cancelled', src)
end

local function cancel(src, message)
    local job = jobs[src]
    if not job then return end
    jobs[src] = nil
    local left = job.runs - job.done
    for name, part in pairs(job.recipe.recipe) do
        Joqer.Inventaire.AddItem(src, name, part.itemAmount * left)
    end
    TriggerClientEvent('joqer:craft:cancelled', src)
    Joqer.Notify(src, message, 'warning')
end

local function run(src, job)
    local recipe = job.recipe
    while job.done < job.runs do
        TriggerClientEvent('joqer:craft:step', src, recipe.time)
        Wait(recipe.time * 1000)
        if jobs[src] ~= job then return end
        if Joqer.Joueur.IsDead(src) then return cancel(src, 'Fabrication interrompue, ingrédients rendus.') end
        if not Joqer.Inventaire.AddItem(src, recipe.item, recipe.itemAmount) then
            return cancel(src, 'Sac plein, fabrication arrêtée et ingrédients rendus.')
        end
        job.done = job.done + 1
        TriggerClientEvent('joqer:craft:stepDone', src)
    end
    jobs[src] = nil
end

RegisterNetEvent('joqer:craft:start', function(index, quantity)
    local src = source
    if jobs[src] then return cancel(src, 'Fabrication annulée, ingrédients rendus.') end
    local recipe = Config.Recipes[math.tointeger(tonumber(index)) or 0]
    local total = math.tointeger(tonumber(quantity))
    if not recipe or not total or total < recipe.itemAmount or total % recipe.itemAmount ~= 0 then
        return refuse(src, 'Fabrication impossible.')
    end
    if not Joqer.GetCharacter(src) or Joqer.Joueur.IsDead(src) then return refuse(src, 'Fabrication impossible.') end
    local runs = total // recipe.itemAmount
    for name, part in pairs(recipe.recipe) do
        local have, need = Joqer.Inventaire.GetCount(src, name), part.itemAmount * runs
        if have < need then
            return refuse(src, ('Il manque %s (%d/%d).'):format(label(name), have, need))
        end
    end
    local removed = {}
    for name, part in pairs(recipe.recipe) do
        local need = part.itemAmount * runs
        if not Joqer.Inventaire.RemoveItem(src, name, need) then
            for taken, count in pairs(removed) do Joqer.Inventaire.AddItem(src, taken, count) end
            return refuse(src, 'Fabrication impossible.')
        end
        removed[name] = need
    end
    local job = { recipe = recipe, runs = runs, done = 0 }
    jobs[src] = job
    TriggerClientEvent('joqer:craft:started', src, runs * recipe.time * 1000)
    CreateThread(function() run(src, job) end)
end)

RegisterNetEvent('joqer:craft:cancel', function()
    cancel(source, 'Fabrication annulée, ingrédients rendus.')
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    cancel(src, 'Fabrication annulée.')
end)
