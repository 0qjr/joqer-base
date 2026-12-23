JoqerConfig.Inventaire = {
    Key = 'F5',
    Slots = 40,
    MaxWeight = 30.0,
    GrandInventaire = 100.0,
    GiveDistance = 4.0,
    NameMaxLength = 64,
    UseDurationMs = 2500,
    EatAnim = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger' },
    DrinkAnim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' },
    DressAnim = { dict = 'clothingtie', clip = 'try_tie_neutral_c' },
    DressPieceMs = 1000,
    DressOutfitMs = 2000,
    Clothes = {
        { item = 'cloth', priority = 2 },
        { item = 'casquette', category = 'hats', placeholder = 'hat', canBeLocked = true },
        { item = 'masque', category = 'masks', placeholder = 'mask', canBeLocked = true },
        { item = 'glasses', category = 'glasses', placeholder = 'glass', canBeLocked = true },
        { item = 'designernecklace', category = 'necks', placeholder = 'echarpe', canBeLocked = true },
        { item = 'torsos', category = 'torsos', placeholder = 'gloves', canBeLocked = true },
        { item = 'jackets', category = 'jackets', placeholder = 'undershirts', priority = 1, canBeLocked = true },
        { item = 'watch', category = 'watches', placeholder = 'watch', canBeLocked = true },
        { item = 'womenpants', category = 'pants', placeholder = 'pants', canBeLocked = true },
        { item = 'headphones', category = 'earrings', placeholder = 'earring', canBeLocked = true },
        { item = 'bag', category = 'bags', placeholder = 'bag', canBeLocked = true },
        { item = 'tshirt', category = 'undershirts', placeholder = 'debardeur', canBeLocked = true },
        { item = 'bulletproof', category = 'vests', placeholder = 'bulletproof', canBeLocked = true },
        { item = 'bracelets', category = 'bracelets', placeholder = 'bracelet', canBeLocked = true },
        { item = 'chaussure', category = 'shoes', placeholder = 'shoes', canBeLocked = true }
    },
    ClothesComponents = { masks = 1, torsos = 3, pants = 4, bags = 5, shoes = 6, necks = 7, undershirts = 8, vests = 9, decals = 10, jackets = 11 },
    ClothesProps = { hats = 0, glasses = 1, earrings = 2, watches = 6, bracelets = 7 },
    NakedComponents = {
        mp_m_freemode_01 = { torsos = 15, undershirts = 15, jackets = 15, pants = 21, shoes = 34 },
        mp_f_freemode_01 = { torsos = 15, undershirts = 14, jackets = 15, pants = 15, shoes = 35 }
    },
    PreviewAnim = { dict = 'anim@amb@nightclub@peds@', clip = 'rcmme_amanda1_stand_loop_cop' },
    PreviewMaxOthers = 12
}
