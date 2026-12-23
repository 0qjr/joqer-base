JoqerConfig.Services = {
    Police = { permission = 'knowledge.police', nom = 'Police', couleur = 3, sprite = 526 },
    Medecins = { permission = 'knowledge.medic', nom = 'Secours', couleur = 1, sprite = 153 },
    AppelMinutes = 15,
    AppelsGardes = 30,
    BlipSecondes = 120,
    DelaiAppelSecondes = 30
}

JoqerConfig.Contraintes = {
    ToucheMains = 'H',
    Distance = 2.5,
    MenotterMs = 3500,
    DemenotterMs = 2500,
    SerflexMs = 5000,
    CouperSerflexMs = 8000,
    CagouleMs = 2500,
    FouilleMs = 3000,
    PlaquerDistance = 3.0,
    PlaquerDelaiSecondes = 8,
    PlaquerDureeMs = 4000
}

JoqerConfig.Prison = {
    Cellule = vector4(1661.05, 2524.68, 45.56, 180.0),
    Sortie = vector4(1847.5, 2586.0, 45.67, 270.0),
    Centre = vector3(1690.0, 2565.0, 45.0),
    Rayon = 150.0,
    MinutesMax = 120
}

JoqerConfig.Police = {
    MontantMax = 100000,
    FourriereMinutesMax = 1440,
    FourriereMs = 8000,
    Amendes = {
        { nom = 'Excès de vitesse', montant = 250 },
        { nom = 'Conduite dangereuse', montant = 500 },
        { nom = 'Stationnement gênant', montant = 100 },
        { nom = 'Refus d\'obtempérer', montant = 1000, minutes = 5 },
        { nom = 'Conduite sans permis', montant = 600 },
        { nom = 'Port de masque interdit', montant = 200 },
        { nom = 'Outrage à agent', montant = 750, minutes = 5 },
        { nom = 'Coups et blessures', montant = 1500, minutes = 10 },
        { nom = 'Port d\'arme illégal', montant = 2500, minutes = 15 },
        { nom = 'Possession de drogue', montant = 2000, minutes = 10 },
        { nom = 'Vente de drogue', montant = 4000, minutes = 20 },
        { nom = 'Vol de véhicule', montant = 1800, minutes = 10 },
        { nom = 'Braquage', montant = 6000, minutes = 25 },
        { nom = 'Prise d\'otage', montant = 8000, minutes = 30 },
        { nom = 'Homicide', montant = 15000, minutes = 45 }
    },
    Armurerie = {
        { item = 'menottes', nombre = 2 },
        { item = 'cle_menottes', nombre = 1 },
        { item = 'radio', nombre = 1 },
        { item = 'scelle', nombre = 5 },
        { item = 'gilet', nombre = 1 },
        { item = 'weapon_nightstick', nombre = 1 },
        { item = 'weapon_flashlight', nombre = 1 },
        { item = 'weapon_stungun', nombre = 1 },
        { item = 'weapon_combatpistol', nombre = 1 },
        { item = 'ammo_pistol', nombre = 4 }
    }
}

JoqerConfig.Medecins = {
    ReanimerMs = 9000,
    SoignerMs = 5000,
    DistanceSoin = 2.5,
    ArretMinutesMax = 240,
    BlessuresAuto = true,
    BlessureMinutes = 10,
    Soins = {
        bandage = { soin = 25, duree = 4000 },
        antidouleur = { soin = 10, duree = 2000, calmeSecondes = 180 },
        atelle = { soin = 0, duree = 5000, repare = true },
        kit_soin = { soin = 100, duree = 6000, repare = true }
    },
    Pharmacie = {
        { item = 'kit_soin', nombre = 5 },
        { item = 'bandage', nombre = 10 },
        { item = 'antidouleur', nombre = 10 },
        { item = 'atelle', nombre = 5 },
        { item = 'radio', nombre = 1 }
    }
}

JoqerConfig.PointsServices = {
    { nom = 'Police - Armurerie', action = 'police_armory', groupe = 'SASP', x = 452.3, y = -980.0, z = 30.7 },
    { nom = 'Police - Scellés', action = 'police_evidence', groupe = 'SASP', x = 461.6, y = -981.1, z = 30.7 },
    { nom = 'Police - Casiers', action = 'multi_chest', groupe = 'SASP', x = 450.6, y = -992.6, z = 30.7 },
    { nom = 'Hôpital - Pharmacie', action = 'medic_pharmacy', groupe = 'SAMS', x = 295.4, y = -581.6, z = 43.2 },
    { nom = 'Hôpital - Casiers', action = 'multi_chest', groupe = 'SAMS', x = 293.6, y = -585.9, z = 43.2 }
}
