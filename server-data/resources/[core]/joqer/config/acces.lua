JoqerConfig.Acces = {
    Mode = 'libre',
    MessageRefus = 'Ce serveur est réservé aux joueurs acceptés. Demandez l\'accès sur notre Discord.',
    Joueurs = {}
}

JoqerConfig.Personnages = {
    Emplacements = 1,
    Maximum = 8,
    ChoixAutomatique = true,
    SuppressionParJoueur = false,
    DelaiChangementSec = 60
}

JoqerConfig.Vip = {
    Lien = '',
    Offres = {
        { id = 'vip', nom = 'VIP', personnages = 3, jours = 30, etiquette = 'VIP', couleur = '#FF2E7E', avantages = { '3 personnages', 'Étiquette VIP dans le chat' } }
    }
}
