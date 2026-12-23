JoqerConfig.Identite = {
    Nom = GetConvar('joqer_nom', '') ~= '' and GetConvar('joqer_nom', '') or 'Joqer',
    Couleur = GetConvar('joqer_couleur', '') ~= '' and GetConvar('joqer_couleur', '') or '#FF2E7E',
    Logo = GetConvar('joqer_logo_url', ''),
    LogoTaille = tonumber(GetConvar('joqer_logo_zoom', '1')) or 1.0
}

JoqerConfig.Apres[#JoqerConfig.Apres + 1] = function()
    JoqerConfig.ServerName = JoqerConfig.Identite.Nom
end

JoqerConfig.Chargement = {
    Video = '',
    Volume = 0.25,
    Musiques = {
        { fichier = 'black-bleu.ogg', titre = 'BLACK BLEU', artiste = 'LGZ', gain = 0.6 },
        { fichier = 'la-donneuse.ogg', titre = 'La donneuse', artiste = 'Lagui ft. Gazo', gain = 1.0 },
        { fichier = 'toujours-le-meme.ogg', titre = 'Toujours Le Même', artiste = 'GMT', gain = 0.75 }
    },
    Conseils = {
        'Toute interaction hostile doit être précédée d\'un jeu de rôle clair.',
        'F1 ouvre le menu principal, F5 ouvre l\'inventaire.',
        'Maintenez Alt pour interagir avec ce qui vous entoure.',
        'F3 change la portée de votre voix.'
    }
}

JoqerConfig.Discord = {
    Application = '',
    Texte = '{joueurs}/{max} joueurs',
    GrandeImage = '',
    GrandTexte = '{nom}',
    PetiteImage = '',
    PetitTexte = '',
    Boutons = {},
    ActualiserSecondes = 60
}
