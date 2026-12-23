Joqer.Admin = Joqer.Admin or {}

local ARROW, TITLE = '→→→', 'Admin'

local function async(fn)
    return function(item) CreateThread(function() fn(item) end) end
end

local function lineItem(line)
    return {
        type = 'button', name = ('%s  %s'):format(line.heure, line.texte), rightLabel = line.module,
        description = ('%s\n%s'):format(line.auteur, line.texte),
        onSelect = async(function() Joqer.Input('Ligne complète', nil, ('%s | %s | %s | %s'):format(line.heure, line.module, line.auteur, line.texte)) end)
    }
end

local function dayMenu(parent, day)
    local menu = { title = TITLE, subtitle = 'Journal du ' .. day, parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    local filter, module, page = '', nil, 1
    local function load()
        local result = Joqer.TriggerCallback('joqer:admin:logs', day, filter, module, page)
        if not result then return Joqer.Notify('~o~Patientez une seconde avant de relancer la recherche.') end
        local options, index = { 'Tout' }, 1
        for position, name in ipairs(result.modules) do
            options[position + 1] = name
            if name == module then index = position + 1 end
        end
        local items = {
            { type = 'button', name = 'Rechercher', description = 'Nom, numéro de personnage, objet...', rightLabel = filter ~= '' and filter or '-', onSelect = async(function()
                local text = Joqer.Input('Texte à chercher (vide = tout)', nil, filter)
                if text == nil then return end
                filter, page = text, 1
                load()
            end) },
            { type = 'list', name = 'Module', options = options, index = index, onSelect = async(function(item)
                module, page = (item.index or 1) > 1 and options[item.index] or nil, 1
                load()
            end), description = 'Entrée pour appliquer' },
            { type = 'subtitle', name = ('%d ligne(s) · page %d / %d'):format(result.total, page, result.pages or 1) }
        }
        for _, line in ipairs(result.lignes) do items[#items + 1] = lineItem(line) end
        if page > 1 then items[#items + 1] = { type = 'button', name = 'Page précédente', rightLabel = '←', onSelect = async(function() page = page - 1 load() end) } end
        if page < (result.pages or 1) then items[#items + 1] = { type = 'button', name = 'Page suivante', rightLabel = '→', onSelect = async(function() page = page + 1 load() end) } end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end
    CreateThread(load)
    return menu
end

function Joqer.Admin.LogsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Logs', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local days = Joqer.TriggerCallback('joqer:admin:logDays') or {}
        local items = {}
        for _, day in ipairs(days) do
            items[#items + 1] = { type = 'button', name = day.jour, rightLabel = ('%d Ko'):format(day.ko), submenu = function() return dayMenu(menu, day.jour) end }
        end
        if #items == 0 then items[1] = { type = 'button', name = 'Aucun journal...', locked = true } end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

function Joqer.Admin.WebhookItem(key, name, known)
    local item = { type = 'button', name = name or 'Webhooks', description = 'Copie du journal vers un salon Discord : collez l\'adresse du webhook, vide pour retirer, TEST pour un essai', rightLabel = known == nil and '...' or known and '✅' or 'Aucun' }
    if known == nil then
        CreateThread(function()
            item.rightLabel = Joqer.TriggerCallback('joqer:webhooks:has', key) and '✅' or 'Aucun'
            if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
        end)
    end
    item.onSelect = async(function()
        local url = Joqer.Input('Adresse du webhook (vide = retirer, TEST = essai)')
        if url == nil then return end
        if url:upper() == 'TEST' then
            return Joqer.Notify(Joqer.TriggerCallback('joqer:webhooks:test', key) and '~g~Message d\'essai envoyé.' or '~r~Aucun webhook enregistré.')
        end
        local done = Joqer.TriggerCallback('joqer:webhooks:set', key, url)
        if not done then return Joqer.Notify('~r~Adresse refusée : il faut une adresse de webhook Discord.') end
        item.rightLabel = url ~= '' and '✅' or 'Aucun'
        Joqer.Notify(url ~= '' and '~g~Webhook enregistré.' or 'Webhook retiré.')
        Joqer.RefreshMenu()
    end)
    return item
end

function Joqer.Admin.WebhooksMenu(parent)
    local menu = { title = TITLE, subtitle = 'Webhooks Discord', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local items = {}
        for _, category in ipairs(Joqer.TriggerCallback('joqer:webhooks:list') or {}) do items[#items + 1] = Joqer.Admin.WebhookItem(category.cle, category.nom, category.actif) end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end
