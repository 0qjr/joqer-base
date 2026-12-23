JoqerConfig.Activites = {
    Recolte = {
        Serie = 15,
        AlerteDelai = 90
    },
    Braquages = {
        Simultanes = 2,
        DelaiJoueurMinutes = 15,
        ArmesRefusees = { 'weapon_unarmed', 'weapon_flashlight', 'weapon_fireextinguisher', 'weapon_petrolcan', 'weapon_snowball', 'weapon_ball' }
    },
    Rue = {
        Prix = { joint = { 45, 75 }, coke_pooch = { 120, 180 }, meth_pooch = { 140, 210 } },
        QuantiteMax = 3,
        RefusPourcent = 25,
        AlertePourcent = 20,
        PoliciersMini = 0,
        DelaiSecondes = 15,
        DureeMs = 5000,
        PassantMinutes = 30
    },
    Territoires = {
        Actif = true,
        PointsParVente = 2,
        BonusPourcent = 15,
        TaxePourcent = 10,
        BaisseParHeure = 1,
        Zones = {
            { id = 'davis', nom = 'Davis', x = 100.0, y = -1900.0, z = 21.0, rayon = 190.0 },
            { id = 'rancho', nom = 'Rancho', x = 430.0, y = -1800.0, z = 28.0, rayon = 180.0 },
            { id = 'chamberlain', nom = 'Chamberlain Hills', x = -170.0, y = -1590.0, z = 34.0, rayon = 180.0 },
            { id = 'strawberry', nom = 'Strawberry', x = 200.0, y = -1450.0, z = 29.0, rayon = 170.0 },
            { id = 'mirror', nom = 'Mirror Park', x = 1130.0, y = -520.0, z = 64.0, rayon = 230.0 },
            { id = 'vespucci', nom = 'Vespucci', x = -1160.0, y = -1450.0, z = 4.0, rayon = 230.0 },
            { id = 'vinewood', nom = 'Vinewood', x = 330.0, y = 180.0, z = 103.0, rayon = 230.0 },
            { id = 'sandy', nom = 'Sandy Shores', x = 1850.0, y = 3700.0, z = 33.0, rayon = 330.0 },
            { id = 'grapeseed', nom = 'Grapeseed', x = 1690.0, y = 4850.0, z = 42.0, rayon = 280.0 },
            { id = 'paleto', nom = 'Paleto Bay', x = -150.0, y = 6350.0, z = 31.0, rayon = 330.0 }
        }
    },
    Peche = {
        AttenteMin = 9,
        AttenteMax = 18,
        Serie = 15,
        Prises = { { 'poisson', 62 }, { 'dechet', 18 } }
    },
    TourneesGeneral = {
        DureeMinutes = 60,
        DistanceArret = 3.0,
        DistanceBus = 14.0,
        DistanceVehicule = 80.0,
        DistanceRetour = 40.0,
        VitesseMax = 45.0
    },
    Tournees = {
        livreur = {
            nom = 'Livreur', description = 'Déposez les colis chez les clients.', blip = 477,
            depot = vector3(78.9, 112.5, 81.17), vehicule = 'boxville2', sortie = vector4(66.5, 121.0, 79.1, 160.0),
            caution = 500, arrets = 8, paye = { 95, 150 }, prime = 350, duree = 5, action = 'livrer le colis',
            anim = { dict = 'mp_common', clip = 'givetake1_a', flag = 49 },
            points = {
                vector3(-34.3, -1847.0, 26.2), vector3(-20.6, -1858.7, 25.4), vector3(21.2, -1844.7, 24.6), vector3(-5.0, -1871.6, 24.2), vector3(46.1, -1864.2, 23.3),
                vector3(115.4, -1887.7, 23.9), vector3(103.9, -1885.2, 24.3), vector3(171.5, -1871.4, 24.4), vector3(150.0, -1864.7, 24.6), vector3(192.3, -1883.1, 25.1),
                vector3(8.7, -243.1, 47.7), vector3(113.8, -277.7, 50.5), vector3(201.6, -148.6, 61.5), vector3(206.8, -86.0, 69.1), vector3(38.8, -71.6, 63.8),
                vector3(-14.4, -9.9, 71.1), vector3(-598.7, 147.4, 61.7), vector3(-526.0, 517.2, 112.9), vector3(-580.2, 491.9, 108.9), vector3(-640.7, 519.8, 109.7)
            }
        },
        eboueur = {
            nom = 'Éboueur', description = 'Videz les poubelles de la ville.', blip = 318,
            depot = vector3(-322.2, -1545.9, 31.02), vehicule = 'trash', sortie = vector4(-313.8, -1522.8, 27.56, 260.0),
            caution = 500, arrets = 10, paye = { 80, 125 }, prime = 400, duree = 6, action = 'ramasser les déchets', objet = { 'dechet', 1 },
            anim = { dict = 'amb@prop_human_bum_bin@base', clip = 'base', flag = 1 },
            points = {
                vector3(114.8, -1462.3, 29.3), vector3(-6.0, -1566.2, 29.2), vector3(-1.9, -1729.6, 29.3), vector3(159.1, -1816.7, 27.9), vector3(358.9, -1805.1, 28.9),
                vector3(481.4, -1274.8, 29.6), vector3(254.7, -985.3, 29.2), vector3(240.1, -826.9, 30.1), vector3(342.8, -1036.5, 29.2), vector3(462.2, -949.5, 27.9),
                vector3(317.5, -737.9, 29.2), vector3(410.2, -795.3, 29.2), vector3(398.4, -716.3, 29.2), vector3(444.0, -574.3, 28.5)
            }
        },
        bus = {
            nom = 'Chauffeur de bus', description = 'Suivez la ligne et arrêtez-vous à chaque arrêt.', blip = 513,
            depot = vector3(454.2, -600.6, 28.6), vehicule = 'bus', sortie = vector4(466.7, -606.5, 28.5, 174.0),
            caution = 500, arrets = 5, paye = { 130, 190 }, prime = 300, duree = 8, action = 'faire monter les passagers', auVolant = true,
            points = {
                vector3(304.4, -764.6, 29.3), vector3(-110.3, -1686.3, 29.3), vector3(-712.8, -824.6, 23.5), vector3(-692.6, -670.4, 30.9), vector3(-250.1, -886.8, 30.6),
                vector3(115.0, -785.0, 31.4), vector3(-505.0, -668.0, 33.1)
            }
        }
    }
}

JoqerConfig.Activites.Points = {
    recolte = {
        { 'Carrière', 2962.4, 2746.2, 43.3, { type = 'recolte', libelle = 'Miner', donne = 'pierre', quantite = 1, duree = 7, rayon = 12, blip = 618 } },
        { 'Lavage de pierres', 289.2, 2862.9, 43.6, { type = 'transformation', libelle = 'Laver les pierres (fer)', demande = 'pierre', cout = 2, donne = 'fer', quantite = 1, duree = 5, rayon = 4, blip = 618 } },
        { 'Fonderie', 1109.0, -2007.6, 31.0, { type = 'transformation', libelle = 'Fondre les pierres (cuivre)', demande = 'pierre', cout = 2, donne = 'cuivre', quantite = 1, duree = 5, rayon = 4, blip = 618 } },
        { 'Acheteur de métaux', -169.5, -2659.2, 6.0, { type = 'vente', libelle = 'Vendre vos métaux', demande = 'fer:26, cuivre:24', cout = 5, duree = 4, blip = 618 } },
        { 'Coupe de bois', -534.3, 5373.8, 70.5, { type = 'recolte', libelle = 'Couper du bois', donne = 'bois', quantite = 1, duree = 7, rayon = 12, blip = 77 } },
        { 'Scierie', -552.2, 5326.9, 73.6, { type = 'transformation', libelle = 'Faire des planches', demande = 'bois', cout = 1, donne = 'planche', quantite = 1, duree = 5, rayon = 4, blip = 77 } },
        { 'Acheteur de planches', 1201.4, -1327.5, 35.2, { type = 'vente', libelle = 'Vendre vos planches', demande = 'planche:22', cout = 5, duree = 4, blip = 77 } },
        { 'Verger', 355.0, 6517.0, 28.6, { type = 'recolte', libelle = 'Cueillir des oranges', donne = 'orange', quantite = 2, duree = 5, rayon = 15, blip = 285 } },
        { 'Acheteur de fruits', 1088.0, 6510.0, 21.4, { type = 'vente', libelle = 'Vendre vos oranges', demande = 'orange:6', cout = 10, duree = 4, blip = 285 } },
        { 'Poissonnerie', -1012.6, -1354.6, 5.9, { type = 'vente', libelle = 'Vendre vos poissons', demande = 'poisson:32', cout = 5, duree = 4, blip = 68 } },
        { 'Champ de cannabis', 2220.0, 5577.0, 53.8, { type = 'recolte', libelle = 'Couper du cannabis', donne = 'cannabis', quantite = 2, duree = 7, rayon = 12, illegal = true, alerte = 4 } },
        { 'Roulage', 2329.0, 2571.3, 47.6, { type = 'transformation', libelle = 'Rouler des joints', demande = 'cannabis', cout = 2, donne = 'joint', quantite = 1, duree = 6, illegal = true, alerte = 2 } },
        { 'Champ de coca', 2604.0, 4407.0, 41.0, { type = 'recolte', libelle = 'Récolter de la coca', donne = 'coke', quantite = 1, duree = 9, rayon = 12, illegal = true, police = 1, alerte = 6 } },
        { 'Labo de coke', 1391.8, 3605.9, 38.9, { type = 'transformation', libelle = 'Préparer des pochons', demande = 'coke', cout = 3, donne = 'coke_pooch', quantite = 1, duree = 9, illegal = true, police = 1, alerte = 4 } },
        { 'Produits chimiques', 817.5, -3192.8, 5.9, { type = 'recolte', libelle = 'Voler des produits', donne = 'meth', quantite = 1, duree = 10, rayon = 5, illegal = true, police = 1, alerte = 8 } },
        { 'Labo de meth', 2434.0, 4969.2, 42.35, { type = 'transformation', libelle = 'Cuisiner', demande = 'meth', cout = 3, donne = 'meth_pooch', quantite = 1, duree = 10, illegal = true, police = 1, alerte = 5 } },
        { 'Blanchisserie', 716.8, -962.1, 30.4, { type = 'blanchiment', libelle = 'Blanchir', cout = 1500, prix = 65, duree = 12, illegal = true, alerte = 3 } },
        { 'Receleur', 412.4, 314.7, 103.1, { type = 'vente', libelle = 'Vendre au receleur', demande = 'bijoux:140, diamant:900, lingot:2600', cout = 5, duree = 5, sale = true, illegal = true, alerte = 3 } }
    },
    braquage = {
        { 'Bijouterie Vangelico', -622.2, -230.6, 38.06, { gain_min = 1000, gain_max = 3000, duree = 150, police = 3, recharge = 120, bonus = 'bijoux:25, diamant:2', rayon = 14 } },
        { 'Banque Fleeca - Centre', 147.0, -1044.9, 29.37, { gain_min = 18000, gain_max = 32000, duree = 240, police = 4, recharge = 180, objet = 'perceuse', rayon = 12 } },
        { 'Banque de Blaine County', -107.1, 6474.8, 31.63, { gain_min = 22000, gain_max = 38000, duree = 270, police = 4, recharge = 180, objet = 'perceuse', rayon = 12 } },
        { 'Pacific Standard', 255.0, 225.9, 101.9, { gain_min = 60000, gain_max = 110000, duree = 420, police = 6, recharge = 360, objet = 'perceuse', bonus = 'lingot:6', rayon = 18 } }
    },
    marche = {
        { 'Marché noir', -443.0, -1692.0, 19.0, { articles = 'crochet:350, serflex:120, cagoule:200, perceuse:4500, gilet:3500, ammo_pistol:400, weapon_switchblade:1800, weapon_snspistol:14000, weapon_pistol:19000', modele = 'g_m_y_lost_01' } }
    }
}

JoqerConfig.Activites.BraquageSuperette = { gain_min = 700, gain_max = 2200, duree = 60, police = 2, recharge = 45, rayon = 10 }
