JoqerConfig.Reports = {
    CooldownSeconds = 20,
    MaxMessageLength = 1000,
    MaxClosed = 100,
    RemindIntervalMs = 30000,
    MaxVehicles = 30,
    Categories = {
        vehicle = 'Véhicule',
        revive = 'Soins',
        map = 'Bloqué',
        reskin = 'Skin',
        other = 'Autre'
    },
    Keywords = {
        { category = 'vehicle', words = { 'véhicule', 'vehicule', 'voiture', 'caisse', 'moto', 'garage', 'fourrière', 'fourriere', 'plaque', 'camion', 'bateau', 'hélico', 'helico', 'avion' } },
        { category = 'revive', words = { 'mort', 'coma', 'à terre', 'a terre', 'soin', 'réa', 'rea', 'revive', 'bless', 'médecin', 'medecin', 'ems', 'hôpital', 'hopital' } },
        { category = 'map', words = { 'bloqu', 'coinc', 'sous la map', 'tombé', 'tombe', 'mur', 'vide', 'glitch', 'téléport', 'teleport' } },
        { category = 'reskin', words = { 'skin', 'apparence', 'visage', 'tenue', 'vêtement', 'vetement', 'tatou', 'cheveux', 'personnage', 'héritage', 'heritage' } }
    }
}
