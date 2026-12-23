Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Admin
local ARROW = '→→→'
local TITLE = 'Admin'
local DENSITY_STEPS = { 0, 1, 2, 3, 5, 7, 10, 15, 20, 25, 30, 40, 50, 60, 70, 80, 90, 100 }

local function run(name, ...)
    local args = { ... }
    CreateThread(function() Joqer.TriggerCallback('joqer:admin:run', name, args) end)
end

local function entry(id, item)
    if not Config.WorldLocked[id] then return item end
    item.locked = true
    item.description = 'Désactivé dans la configuration'
    item.onSelect, item.onChange, item.submenu = nil, nil, nil
    return item
end

local function toggle(id, key, name, description)
    return entry(id, { type = 'checkbox', name = name, description = description, checked = GlobalState[key] == true, onChange = function(_, checked)
        run('worldstate', key, checked and 1 or 0)
    end })
end

local function layersOf(weather)
    return (weather:find('SnowLayer') and 'SnowLayer' or '') .. (weather:find('WetLayer') and 'WetLayer' or '')
end

local function baseOf(weather)
    return (weather:gsub('SnowLayer', ''):gsub('WetLayer', ''))
end

local function cycleMenu(parent)
    local menu = { title = TITLE, subtitle = 'Cycle météo', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local cycle = Joqer.TriggerCallback('joqer:monde:cycle')
        if not cycle then return end
        local function ask(section, key, name, value)
            local item = { type = 'button', name = name, rightLabel = tostring(value) }
            item.onSelect = function()
                CreateThread(function()
                    local answer = tonumber(Joqer.Input(name, nil, item.rightLabel) or '')
                    if not answer then return end
                    Joqer.TriggerCallback('joqer:admin:run', 'worldcycle', { section, key, answer })
                    item.rightLabel = tostring(math.floor(answer))
                    Joqer.RefreshMenu()
                end)
            end
            return item
        end
        local items = { ask('creneau', '', 'Durée d\'un créneau (minutes de jeu)', cycle.creneau) }
        for _, section in ipairs({ { 'base', 'Chances toute l\'année' }, { 'hiver', 'Ajouté en décembre et janvier' } }) do
            items[#items + 1] = { type = 'subtitle', name = section[2] }
            for _, definition in ipairs(Config.Weathers) do
                items[#items + 1] = ask(section[1], definition[1], definition[2], cycle[section[1]][definition[1]] or 0)
            end
        end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

local function sandyItem()
    local water = JoqerConfig.Monde.EauSandy
    local options, index = {}, 1
    for level = water.Mini, water.Maxi do
        options[#options + 1] = ('%.1f'):format(level)
        if math.abs(level - (GlobalState.SandyWater or water.Normal)) < 0.5 then index = #options end
    end
    return { type = 'list', name = 'Niveau de l\'eau à Sandy', description = ('%.1f = normal'):format(water.Normal), options = options, index = index, onChange = function(_, position) run('sandywater', options[position]) end }
end

local function buildWeatherItems(menu, weather)
    local function setWeather(value)
        run('worldweather', value)
        buildWeatherItems(menu, value)
    end
    local items = {
        entry('DynamicWeather', { type = 'checkbox', name = 'Météo dynamique', description = 'Active/désactive le cycle météo automatique', checked = GlobalState.DynamicWeatherEnabled == true, onChange = function(_, checked)
            run('worlddynamic', checked and 1 or 0)
        end }),
        { type = 'button', name = 'Configurer le cycle météo', description = 'Durée d\'un créneau et chances de chaque météo', rightLabel = ARROW, submenu = function() return cycleMenu(menu) end },
        entry('ForceLightning', { type = 'button', name = 'Forcer un éclair', description = 'Declenche un eclair visible par tout le monde', rightLabel = ARROW, onSelect = function()
            run('worldlightning')
        end })
    }
    for _, definition in ipairs(Config.Weathers) do
        local key = definition[1]
        items[#items + 1] = entry('Weather', { type = 'checkbox', name = definition[2], description = key, checked = baseOf(weather) == key, onChange = function(_, checked)
            setWeather(layersOf(weather) .. (checked and key or (key == 'Clear' and 'Extrasunny' or 'Clear')))
        end })
    end
    items[#items + 1] = entry('SnowLayer', { type = 'checkbox', name = 'Couche de neige', description = 'Ajoute une couche de neige au sol, en plus de la meteo choisie', checked = weather:find('SnowLayer') ~= nil, onChange = function(_, checked)
        setWeather((checked and 'SnowLayer' or '') .. (weather:find('WetLayer') and 'WetLayer' or '') .. baseOf(weather))
    end })
    items[#items + 1] = entry('WetLayer', { type = 'checkbox', name = 'Sol mouillé', description = 'Rend le sol mouille (reflets de pluie), en plus de la meteo choisie', checked = weather:find('WetLayer') ~= nil, onChange = function(_, checked)
        setWeather((weather:find('SnowLayer') and 'SnowLayer' or '') .. (checked and 'WetLayer' or '') .. baseOf(weather))
    end })
    menu.items = items
end

local function buildWeatherMenu()
    local menu = { title = TITLE, subtitle = 'Météo' }
    buildWeatherItems(menu, GlobalState.Weather or 'Clear')
    return menu
end

local function densityItem()
    local current = math.floor(math.max(0.0, math.min(1.0, GlobalState.NpcDensity or 1.0)) * 100 + 0.5)
    local values, index = {}, 1
    for position, step in ipairs(DENSITY_STEPS) do
        values[position] = step
        if math.abs(step - current) < math.abs(DENSITY_STEPS[index] - current) then index = position end
    end
    if values[index] ~= current then
        index = index + (current > values[index] and 1 or 0)
        table.insert(values, index, current)
    end
    local labels = {}
    for position, value in ipairs(values) do labels[position] = value .. ' %' end
    return entry('NpcDensity', { type = 'list', name = 'Densité des PNJ', description = 'Piétons, circulation et voitures garées pour tout le serveur (100 % = GTA normal). Entrée : valeur exacte.', options = labels, index = index,
        onChange = function(_, position) run('worlddensity', values[position]) end,
        onSelect = function()
            CreateThread(function()
                local value = tonumber(Joqer.Input('Densite des PNJ (0 a 100 %)') or '')
                if value then Joqer.TriggerCallback('joqer:admin:run', 'worlddensity', { math.max(0, math.min(100, value)) }) end
            end)
        end })
end

function Joqer.Admin.BuildWorldMenu()
    local hours = { 'Minuit' }
    for hour = 1, 23 do hours[#hours + 1] = hour .. 'h' end
    local menu
    menu = {
        title = TITLE,
        subtitle = 'Gestion du monde',
        items = {
            entry('Weather', { type = 'button', name = 'Météo', description = 'Meteo du serveur : cycle automatique, meteo forcee, neige et sol mouille', rightLabel = ARROW, submenu = buildWeatherMenu }),
            { type = 'button', name = 'Braquages', description = 'Points de braquage : gains, police requise, durée', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('braquage', menu) end },
            { type = 'button', name = 'Marché noir', description = 'Vendeurs cachés : articles, prix, personnage', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('marche', menu) end },
            { type = 'subtitle', name = 'Temps et lumière' },
            entry('TimeHour', { type = 'list', name = 'Heure', description = 'Change l\'heure du jeu pour tout le serveur', options = hours, index = (GlobalState.TimeHour or 0) + 1,
                onChange = function(_, index) run('worldhour', index - 1) end }),
            entry('FreezeTime', { type = 'checkbox', name = 'Figer l\'heure', description = 'Bloque l\'heure du jeu pour tout le serveur, conservé après un redémarrage', checked = GlobalState.FreezeTime == true, onChange = function(_, checked)
                run('worldfreeze', checked and 1 or 0)
            end }),
            entry('Blackout', { type = 'checkbox', name = 'Blackout', description = 'Coupe toutes les lumieres de la ville (lampadaires, batiments) pour tout le monde', checked = GlobalState.Blackout == true, onChange = function()
                run('worldblackout')
            end }),
            { type = 'subtitle', name = 'PNJ et circulation' },
            toggle('NpcBlocked', 'NpcBlocked', 'Désactiver le spawn des PNJ', 'Prends un peu de temps avant d\'être actif.'),
            densityItem(),
            toggle('DisableCarjacking', 'DisableCarjacking', 'Désactiver le carjacking', 'Coché : impossible de sortir un passant de sa voiture'),
            toggle('DisableCarjackEvents', 'DisableCarjackEvents', 'Ne pas signaler les vols de voiture', 'Coché : la police n\'est plus prévenue quand un conducteur est sorti de force'),
            toggle('DisableTrain', 'DisableTrain', 'Désactiver les trains', 'Retire les trains et metros qui circulent sur la carte'),
            toggle('VehicleAlarmPolice', 'VehicleAlarmPolice', 'Alerter la police en cas d\'alarme de véhicule', 'Un véhicule crocheté apparaît chez les policiers en service'),
            { type = 'subtitle', name = 'Combat' },
            toggle('NoRightPeek', 'NoRightPeek', 'Désactiver les décales droites', 'Impossible de tirer quand la caméra voit la cible mais qu\'un mur bloque le personnage'),
            toggle('AllowStrafe', 'AllowStrafe', 'Autoriser le straff', 'Décoché : pas de course ni de roulade en visant'),
            toggle('AutoReload', 'AutoReload', 'Rechargement automatique', 'Coche : les armes se rechargent seules quand le chargeur est vide. Decoche : il faut appuyer sur R pour recharger'),
            toggle('RagdollDamage', 'RagdollDamage', 'Chute aux jambes', 'Une balle dans la jambe fait tomber le joueur'),
            toggle('Headshot', 'Headshot', 'Headshot', 'Une balle dans la tete tue sur le coup (degats critiques actives)'),
            toggle('AntiCarkill', 'AntiCarkill', 'Anti carkill', 'Se faire renverser ne fait plus de dégâts'),
            toggle('BikeHit', 'BikeHit', 'Coup à moto', 'Autorise les coups de pied et de poing depuis une moto'),
            toggle('ExplosionOpens', 'ExplosionOpens', 'Explosion = ouverture', 'Une explosion ouvre les portes verrouillées qui peuvent être crochetées'),
            { type = 'subtitle', name = 'Joueurs' },
            toggle('SearchAnim', 'SearchAnim', 'Animation pour fouiller', 'La fouille prend quelques secondes et se voit'),
            toggle('DisableAfk', 'DisableAfk', 'Désactiver le mode AFK', 'Coché : les joueurs inactifs ne sont plus notés absents'),
            toggle('HideDisconnected', 'HideDisconnected', 'Masquer les déconnexions', 'Coché : plus de texte à l\'endroit où un joueur se déconnecte'),
            toggle('DisableSelling', 'DisableSelling', 'Désactiver la vente de drogue', 'Coché : plus de vente aux passants'),
            toggle('DisableIllegalEvents', 'DisableIllegalEvents', 'Désactiver les événements illégaux', 'Coché : plus de largages illégaux ni de braquages'),
            { type = 'button', name = 'Lancer un événement illégal', description = 'Une caisse tombe à un endroit au hasard', rightLabel = ARROW, onSelect = function() run('largage', 'illegal', 'hasard') end },
            toggle('DisableVehicleKers', 'DisableVehicleKers', 'Pas de boost F1', 'Desactive le boost KERS des vehicules de course type F1'),
            { type = 'subtitle', name = 'Communications' },
            toggle('DisableAds', 'DisableAds', 'Désactiver les annonces d\'entreprises', 'Coché : les entreprises ne peuvent plus publier'),
            toggle('DisableDispatch', 'DisableDispatch', 'Désactiver le dispatch', 'Coché : plus d\'appels automatiques à la police et aux médecins'),
            toggle('DisableRadios', 'DisableRadios', 'Couper les radios', 'Coché : plus personne n\'entend sa radio'),
            { type = 'subtitle', name = 'Constructions' },
            toggle('StaffOnlyProps', 'StaffOnlyProps', 'Props réservés au staff', 'Coché : seuls les membres du staff posent des objets'),
            toggle('StaffOnlyTexts', 'StaffOnlyTexts', 'Textes 3D réservés au staff', 'Coché : seuls les membres du staff posent des textes'),
            { type = 'subtitle', name = 'Carte et décors' },
            toggle('CayoIsland', 'CayoIsland', 'Ile de Cayo Perico', 'Charge ou retire l\'ile de Cayo Perico sur la carte'),
            toggle('CarrierIpls', 'CarrierIpls', 'Porte avion', 'Fait apparaitre ou retire le porte-avions au large'),
            sandyItem(),
            { type = 'subtitle', name = 'Alarmes' },
            toggle('AlarmPrison', 'AlarmPrison', 'Activer l\'alarme de la Prison', 'Declenche la sirene de la prison de Bolingbroke, audible par tout le monde autour'),
            toggle('AlarmZancudo', 'AlarmZancudo', 'Activer l\'alarme de Fort Zancudo', 'Déclenche la sirène de la base militaire'),
            { type = 'subtitle', name = 'Neige' },
            toggle('DisableSnowballs', 'DisableSnowballs', 'Désactiver les activités de neige', 'Coché : plus de boules de neige (commande /bouledeneige)'),
            { type = 'subtitle', name = 'Urgence' },
            { type = 'button', name = 'Arrêter tous les sons', description = 'Coupe les alarmes et les sons en cours chez tout le monde', rightLabel = '❗', onSelect = function() run('stopsons') end },
            { type = 'button', name = 'Tornade', rightLabel = ARROW, submenu = function() return Joqer.Admin.TornadoMenu(menu) end }
        }
    }
    return menu
end
