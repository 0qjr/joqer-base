local Config = JoqerConfig.Discord
if Config.Application == '' then return end

local function fill(text)
    local character = Joqer.PlayerData.character
    local values = {
        joueurs = tostring(GlobalState.joueurs or 1),
        max = tostring(GetConvarInt('sv_maxclients', 32)),
        nom = JoqerConfig.Identite.Nom,
        personnage = character and ('%s %s'):format(character.firstname, character.lastname) or 'En chargement'
    }
    return (text:gsub('{(%l+)}', values))
end

CreateThread(function()
    SetDiscordAppId(Config.Application)
    for index, button in ipairs(Config.Boutons) do
        SetDiscordRichPresenceAction(index - 1, button.nom, button.lien)
    end
    while true do
        if Config.GrandeImage ~= '' then
            SetDiscordRichPresenceAsset(Config.GrandeImage)
            SetDiscordRichPresenceAssetText(fill(Config.GrandTexte))
        end
        if Config.PetiteImage ~= '' then
            SetDiscordRichPresenceAssetSmall(Config.PetiteImage)
            SetDiscordRichPresenceAssetSmallText(fill(Config.PetitTexte))
        end
        SetRichPresence(fill(Config.Texte))
        Wait(math.max(15, Config.ActualiserSecondes) * 1000)
    end
end)
