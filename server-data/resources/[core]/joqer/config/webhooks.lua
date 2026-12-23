JoqerConfig.Webhooks = {
    IntervalleSecondes = 5,
    Adresses = {},
    Categories = {
        { cle = 'connexions', nom = 'Connexions', modules = { 'core', 'connexion', 'acces', 'joueur', 'personnages', 'vip', 'idcard' }, couleur = 0xFF2E7E },
        { cle = 'staff', nom = 'Staff', modules = { 'admin', 'reports', 'sanctions', 'monde', 'elements', 'evenements', 'persistance', 'props', 'objets' }, couleur = 0xFFD774 },
        { cle = 'argent', nom = 'Argent et factures', modules = { 'banque', 'economie', 'argent', 'superette', 'factures' }, couleur = 0x7DDFA0 },
        { cle = 'inventaire', nom = 'Inventaires et coffres', modules = { 'inventaire', 'coffres', 'craft' }, couleur = 0xFABED4 },
        { cle = 'markers', nom = 'Markers', modules = { 'markers' }, couleur = 0xC9A7FF },
        { cle = 'groupes', nom = 'Groupes et entreprises', modules = { 'groupes', 'jobs' }, couleur = 0x9CC8FF },
        { cle = 'services', nom = 'Police et médecins', modules = { 'police', 'medecins', 'prison', 'dispatch', 'contraintes' }, couleur = 0x6FA8FF },
        { cle = 'vehicules', nom = 'Véhicules', modules = { 'vehicules', 'garage', 'concessionnaire', 'custom' }, couleur = 0xFFB27A },
        { cle = 'illegal', nom = 'Illégal', modules = { 'illegal', 'braquage', 'drogue' }, couleur = 0xFF6B6B },
        { cle = 'proprietes', nom = 'Propriétés', modules = { 'proprietes' }, couleur = 0xE8C7A0 },
        { cle = 'reste', nom = 'Tout le reste', modules = { '*' }, couleur = 0xB0B0B0 }
    }
}
