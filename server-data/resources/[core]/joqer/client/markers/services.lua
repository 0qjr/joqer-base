local TITLE = 'Vestiaire'

RegisterNetEvent('joqer:markers:wardrobe', function(markerId, name, outfits, manage)
    local menu = { title = TITLE, subtitle = name, items = {} }
    for index, outfit in ipairs(outfits) do
        menu.items[index] = {
            type = manage and 'list' or 'button', name = outfit.name, options = manage and { 'Enfiler', '~r~Supprimer' } or nil, index = manage and 1 or nil,
            description = 'Vos vêtements actuels passent dans votre sac',
            onSelect = function(item)
                TriggerServerEvent(item.index == 2 and 'joqer:markers:wardrobeDelete' or 'joqer:markers:wardrobeWear', markerId, outfit.id)
            end
        }
    end
    if #outfits == 0 then menu.items[1] = { type = 'button', name = 'Aucune tenue ici...', locked = true } end
    if manage then
        menu.items[#menu.items + 1] = { type = 'button', name = '~g~Ajouter la tenue portée', description = 'Enregistre ce que vous portez pour les personnes autorisées', onSelect = function()
            CreateThread(function()
                local label = Joqer.Input('Nom de la tenue')
                if label and label ~= '' then TriggerServerEvent('joqer:markers:wardrobeSave', markerId, label) end
            end)
        end }
    end
    Joqer.OpenMenu(menu)
end)
