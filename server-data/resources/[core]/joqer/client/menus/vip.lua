local TITLE = JoqerConfig.ServerName

local function describe(offer)
    local lines = {}
    for _, line in ipairs(offer.avantages or {}) do lines[#lines + 1] = '• ' .. line end
    return #lines > 0 and table.concat(lines, '\n') or ('%d personnage(s)'):format(offer.personnages or 1)
end

function Joqer.VipMenu()
    local menu = { title = TITLE, subtitle = 'VIP', items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local data = Joqer.TriggerCallback('joqer:vip:mine') or { offres = {}, emplacements = 1, base = 1 }
        local items, mine = {}, {}
        items[1] = { type = 'subtitle', name = 'Mon statut' }
        for _, offer in ipairs(data.offres) do
            mine[offer.id] = true
            items[#items + 1] = { type = 'button', name = '⭐ ' .. offer.nom, description = 'Fin : ' .. offer.fin, rightLabel = offer.fin }
        end
        if #data.offres == 0 then items[#items + 1] = { type = 'button', name = 'Aucune offre active' } end
        items[#items + 1] = { type = 'button', name = 'Personnages possibles', rightLabel = tostring(data.emplacements) }
        items[#items + 1] = { type = 'subtitle', name = 'Les offres' }
        for _, offer in ipairs(JoqerConfig.Vip.Offres) do
            items[#items + 1] = { type = 'button', name = offer.nom, description = describe(offer), rightLabel = mine[offer.id] and '✅' or ('%d jours'):format(offer.jours or 30) }
        end
        if JoqerConfig.Vip.Lien ~= '' then
            items[#items + 1] = { type = 'button', name = '~b~Ouvrir la boutique', description = 'Affiche l\'adresse à copier : ' .. JoqerConfig.Vip.Lien, rightLabel = '→→→', onSelect = function()
                CreateThread(function() Joqer.Input('Adresse de la boutique (à copier)', nil, JoqerConfig.Vip.Lien) end)
            end }
        end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end
