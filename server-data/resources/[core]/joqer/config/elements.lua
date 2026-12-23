JoqerConfig.Elements = {
    PorteeUsage = 2.0,
    Kinds = {
        texte = { titre = '💬 Textes 3D', portee = 60.0, champs = {
            { 'texte', 'Texte', 'texte', 'Nouveau texte' }, { 'distance', 'Visible à (m)', 'nombre', 15, 1, 60 },
            { 'taille', 'Taille', 'nombre', 35, 15, 120 }, { 'couleur', 'Couleur', 'couleur', '#FFFFFF' }
        } },
        lumiere = { titre = '💡 Lumières', portee = 120.0, champs = {
            { 'couleur', 'Couleur', 'couleur', '#FF2E7E' }, { 'rayon', 'Portée (m)', 'nombre', 10, 1, 60 },
            { 'intensite', 'Intensité', 'nombre', 5, 1, 50 }, { 'clignote', 'Clignote', 'bascule', false }
        } },
        particule = { titre = '✨ Particules', portee = 100.0, champs = {
            { 'dictionnaire', 'Dictionnaire', 'texte', 'core' }, { 'nom', 'Effet', 'texte', 'ent_amb_smoke_factory_white' },
            { 'echelle', 'Échelle (x10)', 'nombre', 10, 1, 100 }
        } },
        son = { titre = '🔊 Sons', portee = 60.0, champs = {
            { 'nom', 'Nom du son', 'texte', 'Beep_Red' }, { 'groupe', 'Groupe de sons', 'texte', 'DLC_HEIST_HACKING_SNAKE_SOUNDS' },
            { 'portee', 'Entendu à (m)', 'nombre', 25, 2, 60 }, { 'repeter', 'Toutes les (s), 0 = une seule fois', 'nombre', 10, 0, 600 }
        } },
        zone = { titre = '🚧 Zones', portee = 300.0, champs = {
            { 'rayon', 'Rayon (m)', 'nombre', 30, 3, 300 }, { 'entree', 'Message à l\'entrée', 'texte', '' }, { 'sortie', 'Message à la sortie', 'texte', '' },
            { 'sanscombat', 'Interdire les armes et les coups', 'bascule', true }, { 'vitesse', 'Vitesse max (km/h), 0 = libre', 'nombre', 0, 0, 200 },
            { 'sanspnj', 'Sans passants', 'bascule', false }, { 'carte', 'Afficher sur la carte', 'bascule', false }, { 'couleur', 'Couleur (0 à 85)', 'nombre', 48, 0, 85 }
        } },
        porte = { titre = '🚪 Groupes de portes', portee = 60.0, viser = true, champs = {
            { 'modele', 'Modèle', 'texte', '' }, { 'ensemble', 'Groupe de portes (s\'ouvrent ensemble)', 'texte', '' }, { 'verrouillee', 'Verrouillée', 'bascule', true },
            { 'groupes', 'Groupes autorisés', 'liste', '' }, { 'crochetable', 'Peut être crochetée', 'bascule', false }, { 'portee', 'Distance d\'usage (m)', 'nombre', 2, 1, 15 }
        } },
        camera = { titre = '🎥 Caméras', portee = 0.0, champs = {
            { 'inclinaison', 'Inclinaison', 'nombre', -20, -89, 89 }, { 'zoom', 'Champ de vision', 'nombre', 60, 20, 100 }, { 'groupes', 'Groupes autorisés (vide = police)', 'liste', '' }
        } },
        loot = { titre = '📝 Loots', portee = 60.0, prive = { contenu = true }, champs = {
            { 'contenu', 'Contenu : objet:quantité:chance', 'texte', 'bread:1:50, water:1:50' }, { 'delai', 'Recharge (minutes)', 'nombre', 30, 1, 1440 },
            { 'duree', 'Durée de fouille (s)', 'nombre', 4, 1, 60 }, { 'modele', 'Objet affiché (vide = invisible)', 'texte', 'prop_box_wood02a_pu' }
        } },
        recolte = { titre = '🌱 Récoltables', portee = 60.0, champs = {
            { 'type', 'Type', 'choix', 'recolte', { 'recolte', 'transformation', 'vente', 'blanchiment' } },
            { 'libelle', 'Texte de l\'action', 'texte', 'Récolter' }, { 'outil', 'Outil à avoir sur soi (gardé)', 'texte', '' }, { 'donne', 'Objet donné', 'texte', '' }, { 'quantite', 'Quantité donnée', 'nombre', 1, 1, 100 },
            { 'demande', 'Objet demandé (vente : objet:prix, objet:prix)', 'texte', '' }, { 'cout', 'Quantité demandée', 'nombre', 1, 1, 100000 }, { 'duree', 'Durée (s)', 'nombre', 6, 1, 120 },
            { 'prix', 'Prix de vente (ou % rendu)', 'nombre', 0, 0, 1000000 }, { 'sale', 'Payé en argent sale', 'bascule', false },
            { 'illegal', 'Activité illégale', 'bascule', false }, { 'police', 'Policiers en service requis', 'nombre', 0, 0, 50 }, { 'alerte', 'Police prévenue (% de chance à chaque fois)', 'nombre', 0, 0, 100 }, { 'groupes', 'Groupes autorisés', 'liste', '' }, { 'service', 'En service seulement', 'bascule', false },
            { 'rayon', 'Rayon (m)', 'nombre', 3, 1, 50 }, { 'blip', 'Icône sur la carte (0 = aucune)', 'nombre', 0, 0, 900 }
        } },
        braquage = { titre = '💰 Braquages', portee = 60.0, prive = { gain_min = true, gain_max = true }, champs = {
            { 'gain_min', 'Gain minimum', 'nombre', 800, 0, 5000000 }, { 'gain_max', 'Gain maximum', 'nombre', 2500, 0, 5000000 }, { 'sale', 'Payé en argent sale', 'bascule', true },
            { 'duree', 'Durée (s)', 'nombre', 60, 5, 1800 }, { 'police', 'Policiers en service requis', 'nombre', 2, 0, 50 }, { 'recharge', 'Recharge (minutes)', 'nombre', 45, 1, 10080 },
            { 'objet', 'Objet requis (consommé)', 'texte', '' }, { 'bonus', 'Objets gagnés en plus (objet:nombre, …)', 'texte', '' }, { 'arme', 'Arme en main obligatoire', 'bascule', true }, { 'rayon', 'Rester à moins de (m)', 'nombre', 12, 3, 100 }
        } },
        marche = { titre = '🕶️ Marché noir', portee = 60.0, prive = { articles = true }, champs = {
            { 'articles', 'Articles : objet:prix, objet:prix', 'texte', 'crochet:350', 1000 }, { 'modele', 'Personnage affiché (vide = aucun)', 'texte', 'g_m_y_lost_01' },
            { 'sale', 'Payé en argent sale', 'bascule', true }, { 'police', 'Policiers en service requis', 'nombre', 0, 0, 50 }, { 'groupes', 'Groupes autorisés', 'liste', '' }
        } },
        emote = { titre = '📍 Points d\'emote', portee = 60.0, champs = { { 'emote', 'Emote', 'texte', 'sitchair' }, { 'libelle', 'Texte de l\'action', 'texte', 'S\'installer' } } },
        animal = { titre = '🙊 Animaux', portee = 90.0, champs = {
            { 'modele', 'Modèle', 'choix', 'a_c_cow', { 'a_c_cow', 'a_c_deer', 'a_c_boar', 'a_c_pig', 'a_c_hen', 'a_c_rabbit_01', 'a_c_coyote', 'a_c_mtlion', 'a_c_cat_01', 'a_c_husky', 'a_c_retriever', 'a_c_seagull' } },
            { 'nombre', 'Nombre', 'nombre', 3, 1, 10 }, { 'rayon', 'Zone (m)', 'nombre', 15, 1, 60 }
        } },
        texture = { titre = '🖼️ Textures remplaçables', portee = 0.0, partout = true, champs = {
            { 'dictionnaire', 'Dictionnaire de textures', 'texte', '' }, { 'nom', 'Texture', 'texte', '' }, { 'url', 'Image ou page (https)', 'texte', '' },
            { 'largeur', 'Largeur', 'nombre', 512, 64, 2048 }, { 'hauteur', 'Hauteur', 'nombre', 512, 64, 2048 }
        } },
        lieu = { titre = '🗺️ Maps et lieux', portee = 0.0, champs = {} }
    }
}
