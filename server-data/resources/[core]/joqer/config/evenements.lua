JoqerConfig.Evenements = {
    Largages = {
        civil = {
            nom = 'Largage de provisions', modele = 'prop_box_wood02a_pu', blip = 478, couleur = 48, ouverture = 12, minutes = 20, argent = { 300, 900 },
            objets = { { 'bread', 2, 5, 100 }, { 'water', 2, 5, 100 }, { 'bandage', 1, 4, 80 }, { 'kit_reparation', 1, 1, 35 } }
        },
        illegal = {
            nom = 'Largage illégal', modele = 'prop_mil_crate_01', blip = 478, couleur = 1, ouverture = 25, minutes = 25, sale = { 2000, 6000 }, illegal = true,
            objets = { { 'weapon_pistol', 1, 1, 45 }, { 'ammo_pistol', 1, 3, 70 }, { 'coke_pooch', 2, 6, 40 }, { 'crochet', 1, 3, 60 } }
        }
    },
    LieuxLargage = {
        { x = 2352.0, y = 2580.0, z = 46.6 }, { x = 1532.0, y = 1728.0, z = 109.9 }, { x = -2172.0, y = 4289.0, z = 49.1 },
        { x = 2683.0, y = 1505.0, z = 24.5 }, { x = -1130.0, y = 4925.0, z = 219.7 }, { x = 1235.0, y = -2914.0, z = 25.3 }
    },
    AutomatiqueHeures = 0,
    AutomatiqueJoueursMini = 6,
    AutomatiquePoliciersMini = 1,
    Tornade = { Rayon = 45.0, Vitesse = 7.0, Minutes = 4 },
    Soleil = { Longueur = 60.0, Rayon = 25.0, Tolerance = 0.35, Minutes = 8 },
    FeuArtifice = { Tirs = 14, Intervalle = 900 }
}
