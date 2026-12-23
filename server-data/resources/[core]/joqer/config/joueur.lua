JoqerConfig.Joueur = {
    Models = { m = 'mp_m_freemode_01', f = 'mp_f_freemode_01' },
    CreatorPosition = vector4(-811.73, 175.19, 75.75, 109.0),
    NameMaxLength = 32,
    StarterItems = {
        { item = 'bmx', count = 1 },
        { item = 'skateboard', count = 1 },
        { item = 'water', count = 5 },
        { item = 'bread', count = 5 }
    },
    NeedsTickMs = 60 * 1000,
    HungerPerTick = 0.125,
    ThirstPerTick = 0.125,
    StarvingTickMs = 5 * 1000,
    StarvingDamage = 10,
    StarvingMinHealth = 110,
    NeedsEffectBelow = 5.0,
    RespawnDelaySec = 600,
    NoMedicRespawnSec = 300,
    RespawnNeeds = 15,
    UnfitToDriveSec = 300,
    EmsCallCooldownSec = 60,
    DeathRestoreDelayMs = 10000,
    Hospital = vector4(298.62, -584.57, 43.26, 70.0),
    Shops = {
        OutfitQuota = 10,
        OutfitNameMaxLength = 48,
        ClothesPrices = {
            torsos = 0, pants = 5, shoes = 5, undershirts = 5, decals = 5, jackets = 5, bags = 5, vests = 5,
            masks = 5, necks = 5, hats = 5, glasses = 5, watches = 5, bracelets = 5, earrings = 5
        },
        BarberPrices = { hairdresser = 4, makeup = 5 },
        PrixTatouage = 150,
        TatouagesMaximum = 15,
        Blips = {
            MergeRadius = 60.0,
            Exclude = { 'event', 'temporaire' },
            Kinds = {
                buy_clothes = { name = 'Magasin de vêtements', sprite = 73, color = 3 },
                hairdresser = { name = 'Coiffeur', sprite = 71, color = 2 },
                tattoos = { name = 'Tatoueur', sprite = 75, color = 1 },
                customize_vehicle = { name = 'LS Customs', sprite = 72, color = 8 }
            }
        }
    }
}
