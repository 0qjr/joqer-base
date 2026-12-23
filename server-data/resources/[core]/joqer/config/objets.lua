local FLASH = 'https://img.flashfa.fr/file/items/%s.png'
local LOCAL = 'https://cfx-nui-joqer/web/img/objets/%s.svg'

local function add(name, def)
    JoqerConfig.Items[name] = def
end

add('menottes', { label = 'Menottes', weight = 0.3, description = 'À utiliser sur une personne proche.', image = LOCAL:format('menottes'), action = 'menottes', police = true })
add('justificatif', { label = 'Justificatif', weight = 0.01, description = 'Un document imprimé. À lire.', image = LOCAL:format('justificatif'), action = 'justificatif', actionLabel = 'Lire', unique = true })
add('serflex', { label = 'Serflex', weight = 0.05, description = 'Un lien en plastique, à usage unique.', image = FLASH:format('zipties'), action = 'serflex' })
add('cle_menottes', { label = 'Clé de menottes', weight = 0.02, description = 'Ouvre toutes les menottes.', image = LOCAL:format('cle_menottes'), action = 'cle_menottes', police = true })
add('cagoule', { label = 'Cagoule', weight = 0.1, description = 'À mettre sur la tête d\'une personne menottée.', image = FLASH:format('cagoule'), action = 'cagoule' })
add('crochet', { label = 'Kit de crochetage', weight = 0.2, description = 'Ouvre une portière ou une serrure simple.', image = FLASH:format('lockpick'), action = 'crochet', illegal = true })
add('radio', { label = 'Radio', weight = 0.4, description = 'Permet de rejoindre une fréquence.', image = FLASH:format('radio'), action = 'radio' })
add('kit_soin', { label = 'Trousse de soin', weight = 0.8, description = 'Soigne les blessures. Un médecin peut réanimer avec.', image = FLASH:format('medikit'), action = 'soin' })
add('antidouleur', { label = 'Antidouleur', weight = 0.05, description = 'Calme la douleur quelques minutes.', image = FLASH:format('pills'), action = 'soin' })
add('atelle', { label = 'Attelle', weight = 0.3, description = 'Pour un bras ou une jambe cassée.', image = FLASH:format('atelle'), action = 'soin' })
add('kit_reparation', { label = 'Kit de réparation', weight = 2.0, description = 'Répare le véhicule le plus proche.', image = FLASH:format('repairkit'), action = 'reparation' })
add('eponge', { label = 'Éponge', weight = 0.1, description = 'Nettoie le véhicule le plus proche.', image = FLASH:format('sponge'), action = 'nettoyage' })
add('scelle', { label = 'Sac de scellé', weight = 0.05, image = FLASH:format('evidence'), police = true })
add('gilet', { label = 'Gilet pare-balles', weight = 3.0, description = 'Protège des balles.', image = FLASH:format('bulletproof'), action = 'gilet' })

add('ammo_pistol', { label = 'Munitions de pistolet', weight = 0.2, description = 'Une boîte pour l\'arme de poing en main.', image = FLASH:format('ammo_pistol'), action = 'munitions' })
add('ammo_smg', { label = 'Munitions de mitraillette', weight = 0.3, description = 'Une boîte pour la mitraillette en main.', image = FLASH:format('ammo_pistol'), action = 'munitions' })
add('ammo_rifle', { label = 'Munitions de fusil', weight = 0.4, description = 'Une boîte pour le fusil en main.', image = FLASH:format('ammo_pistol'), action = 'munitions' })
add('ammo_shotgun', { label = 'Cartouches', weight = 0.4, description = 'Une boîte pour le fusil à pompe en main.', image = FLASH:format('ammo_pistol'), action = 'munitions' })
add('ammo_sniper', { label = 'Munitions de précision', weight = 0.5, description = 'Une boîte pour le fusil de précision en main.', image = FLASH:format('ammo_pistol'), action = 'munitions' })

add('argent_sale', { label = 'Argent sale', weight = 0.0, description = 'À blanchir avant de pouvoir le dépenser.', image = LOCAL:format('argent_sale'), illegal = true })
add('cannabis', { label = 'Feuille de cannabis', weight = 0.1, image = LOCAL:format('cannabis'), illegal = true })
add('joint', { label = 'Joint', weight = 0.02, image = FLASH:format('joint'), illegal = true, action = 'drogue' })
add('coke', { label = 'Coca brute', weight = 0.1, image = FLASH:format('coke'), illegal = true })
add('coke_pooch', { label = 'Pochon de coke', weight = 0.05, image = FLASH:format('coke_pooch'), illegal = true, action = 'drogue' })
add('meth', { label = 'Produits chimiques', weight = 0.1, image = FLASH:format('meth'), illegal = true })
add('meth_pooch', { label = 'Pochon de meth', weight = 0.05, image = FLASH:format('meth_pooch'), illegal = true, action = 'drogue' })
add('perceuse', { label = 'Perceuse', weight = 3.0, description = 'Pour ouvrir un coffre.', image = FLASH:format('drill'), illegal = true })
add('bijoux', { label = 'Bijoux volés', weight = 0.1, image = FLASH:format('jewels'), illegal = true })
add('diamant', { label = 'Diamant', weight = 0.05, image = FLASH:format('diamond'), illegal = true })
add('lingot', { label = 'Lingot d\'or', weight = 1.0, image = FLASH:format('gold'), illegal = true })

add('pierre', { label = 'Pierre', weight = 0.5, image = FLASH:format('stone') })
add('cuivre', { label = 'Cuivre', weight = 0.3, image = FLASH:format('copper') })
add('fer', { label = 'Fer', weight = 0.4, image = FLASH:format('iron') })
add('bois', { label = 'Bois', weight = 0.5, image = FLASH:format('wood') })
add('planche', { label = 'Planche', weight = 0.4, image = FLASH:format('wood') })
add('tissu', { label = 'Tissu', weight = 0.1, image = FLASH:format('fabric') })
add('poisson', { label = 'Poisson', weight = 0.3, image = FLASH:format('fish') })
add('canne_peche', { label = 'Canne à pêche', weight = 1.0, description = 'À utiliser face à l\'eau.', action = 'peche', actionLabel = 'Pêcher', image = FLASH:format('fishingrod') })
add('dechet', { label = 'Déchet', weight = 0.3, image = FLASH:format('garbage') })
add('colis', { label = 'Colis', weight = 1.0, image = FLASH:format('box') })
add('orange', { label = 'Orange', weight = 0.1, image = FLASH:format('orange'), hunger = 8, thirst = 5 })
add('biere', { label = 'Bière', weight = 0.4, image = FLASH:format('beer'), thirst = 15, alcool = 1 })
add('vin', { label = 'Vin', weight = 0.6, image = FLASH:format('wine'), thirst = 10, alcool = 2 })
add('vodka', { label = 'Vodka', weight = 0.6, image = FLASH:format('vodka'), thirst = 5, alcool = 3 })
add('cigarette', { label = 'Cigarette', weight = 0.02, image = FLASH:format('cigarette'), action = 'cigarette' })
add('briquet', { label = 'Briquet', weight = 0.05, image = FLASH:format('lighter') })

JoqerConfig.Armes.Poids = { defaut = 2.0, weapon_rpg = 8.0, weapon_minigun = 15.0, weapon_mg = 7.0, weapon_combatmg = 8.0, weapon_heavysniper = 8.0, weapon_sniperrifle = 6.0, weapon_grenadelauncher = 6.0, weapon_knife = 0.4, weapon_flashlight = 0.4, weapon_knuckle = 0.3, weapon_switchblade = 0.2, weapon_ball = 0.1, weapon_snowball = 0.1 }
JoqerConfig.Armes.Lancer = { weapon_grenade = true, weapon_stickybomb = true, weapon_smokegrenade = true, weapon_bzgas = true, weapon_molotov = true, weapon_flare = true, weapon_ball = true, weapon_snowball = true }
JoqerConfig.Armes.Munitions = {
    ammo_pistol = { balles = 24, maximum = 250, armes = { 'weapon_pistol', 'weapon_combatpistol', 'weapon_appistol', 'weapon_pistol50', 'weapon_snspistol', 'weapon_heavypistol', 'weapon_vintagepistol', 'weapon_revolver' } },
    ammo_smg = { balles = 30, maximum = 250, armes = { 'weapon_microsmg', 'weapon_smg', 'weapon_assaultsmg', 'weapon_minismg', 'weapon_machinepistol', 'weapon_combatpdw' } },
    ammo_rifle = { balles = 30, maximum = 250, armes = { 'weapon_assaultrifle', 'weapon_carbinerifle', 'weapon_advancedrifle', 'weapon_specialcarbine', 'weapon_bullpuprifle', 'weapon_compactrifle', 'weapon_mg', 'weapon_combatmg', 'weapon_gusenberg' } },
    ammo_shotgun = { balles = 12, maximum = 120, armes = { 'weapon_pumpshotgun', 'weapon_sawnoffshotgun', 'weapon_assaultshotgun', 'weapon_bullpupshotgun', 'weapon_heavyshotgun', 'weapon_dbshotgun', 'weapon_musket' } },
    ammo_sniper = { balles = 10, maximum = 60, armes = { 'weapon_sniperrifle', 'weapon_heavysniper', 'weapon_marksmanrifle' } }
}
JoqerConfig.Armes.Depart = { weapon_petrolcan = 4500, weapon_fireextinguisher = 2000 }

for _, weapon in ipairs(JoqerConfig.Armes.Weapons) do
    local thrown = JoqerConfig.Armes.Lancer[weapon.name] == true
    if not JoqerConfig.Items[weapon.name] then
        add(weapon.name, {
            label = weapon.label,
            weight = JoqerConfig.Armes.Poids[weapon.name] or JoqerConfig.Armes.Poids.defaut,
            image = JoqerConfig.Armes.Image:format(weapon.name),
            unique = not thrown or nil,
            weapon = not thrown or nil,
            lancer = thrown or nil,
            munitionsDepart = JoqerConfig.Armes.Depart[weapon.name],
            action = 'arme',
            actionLabel = 'Prendre en main'
        })
    end
end
