JoqerConfig.Groupes = {
    MaxMembers = 5,
    MaxRanks = 7,
    InviteDistance = 3.0,
    InviteCheckDistance = 10.0,
    CompanyType = 2,
    ServiceType = 3,
    CompanyPermissions = {
        { key = 'knowledge.duty', label = 'Prise de service' },
        { key = 'knowledge.createbill', label = 'Créer des factures' },
        { key = 'knowledge.displayads', label = 'Publier des annonces' },
        { key = 'knowledge.displayadscustom', label = 'Écrire une annonce libre' },
        { key = 'knowledge.mechanic', label = 'Réparer et retourner un véhicule' }
    },
    ServicePermissions = {
        { key = 'knowledge.displayimportantads', label = 'Publier une annonce importante' },
        { key = 'knowledge.police', label = 'Pouvoirs de police' },
        { key = 'knowledge.medic', label = 'Soigner et réanimer' },
        { key = 'knowledge.addata', label = 'Donner un arrêt d\'activité' },
        { key = 'knowledge.dispatch', label = 'Appeler du renfort' },
        { key = 'knowledge.impound', label = 'Mettre en fourrière' },
        { key = 'knowledge.resetvehiclekeys', label = 'Réinitialiser les clés d\'un véhicule' },
        { key = 'knowledge.pulloutvehicle', label = 'Sortir quelqu\'un d\'un véhicule' },
        { key = 'knowledge.cardealer', label = 'Vendre un véhicule' },
        { key = 'knowledge.estate', label = 'Créer et gérer des propriétés (agence immobilière)' },
        { key = 'knowledge.irs', label = 'Analyser les comptes d\'une personne' },
        { key = 'knowledge.nude', label = 'Fouille à nu' }
    },
    Permissions = {
        { key = 'members.invite', label = 'Inviter des membres' },
        { key = 'members.kick', label = 'Expulser des membres' },
        { key = 'members.ranks', label = 'Attribuer des grades' },
        { key = 'manage.rename', label = 'Renommer le groupe' },
        { key = 'manage.destroy', label = 'Détruire le groupe' },
        { key = 'ranks.create', label = 'Créer les grades' },
        { key = 'ranks.delete', label = 'Supprimer les grades' },
        { key = 'ranks.rename', label = 'Renommer les grades' },
        { key = 'ranks.permissions', label = 'Gérer les permissions des grades' },
        { key = 'bank.access', label = 'Accéder aux comptes bancaires du groupe' },
        { key = 'chest.access', label = 'Ouvrir le coffre du groupe' },
        { key = 'chest.manage', label = 'Ouvrir les casiers des membres' },
        { key = 'property.access', label = 'Entrer dans les propriétés du groupe' },
        { key = 'property.manage', label = 'Acheter, vendre et gérer les propriétés du groupe' }
    }
}

function JoqerConfig.Groupes.Metier(groupType)
    local config = JoqerConfig.Groupes
    if groupType == config.CompanyType then return config.CompanyPermissions end
    if groupType ~= config.ServiceType then return {} end
    local list = {}
    for _, permission in ipairs(config.CompanyPermissions) do list[#list + 1] = permission end
    for _, permission in ipairs(config.ServicePermissions) do list[#list + 1] = permission end
    return list
end
