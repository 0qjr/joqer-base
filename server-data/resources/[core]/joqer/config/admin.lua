JoqerConfig.Admin = {
    MenuKey = 'F16',
    NoclipKey = 'F2',
    NoclipUpKey = 'Q',
    NoclipDownKey = 'Z',
    NoclipSpeeds = { 'x0.1', 'x0.25', 'x0.5', 'x1', 'x1.5', 'x2.0', 'x3.0', 'x5.0', 'x10.0' },
    NoclipRealSpeeds = { 20, 100, 200, 250, 500, 750, 900, 1100, 1500 },
    MaxGiveItem = 999999,
    GamertagRefreshMs = 5000,
    PlayersRefreshMs = 4000,
    Rangs = {
        tp = 'helper', tpm = 'helper', tpw = 'helper', ['goto'] = 'helper', bring = 'helper', back = 'helper', stuck = 'helper',
        playertotpw = 'helper', playertotpm = 'helper', tpplayertotpw = 'helper', tpplayertotpm = 'helper',
        gotoxcharacter = 'helper', bringxcharacter = 'helper',
        heal = 'helper', revive = 'helper', msg = 'helper',
        kick = 'moderator', ban = 'moderator', unbanid = 'moderator',
        vanish = 'owner', mutevoice = 'moderator', mutechat = 'moderator', avertir = 'moderator'
    },
    TenuesStaff = {},
    PermissionsColors = {
        owner = { index = 193, r = 255, g = 81, b = 1 },
        admin = { index = 194, r = 255, g = 215, b = 116 },
        moderator = { index = 195, r = 242, g = 80, b = 138 },
        helper = { index = 196, r = 250, g = 190, b = 212 }
    },
    Weathers = {
        { 'Clear', 'Clair' },
        { 'Extrasunny', 'Très ensoleilé' },
        { 'Clouds', 'Nuageux' },
        { 'Overcast', 'Lègèrement nuageux' },
        { 'Rain', 'Pluie' },
        { 'Clearing', 'Légère pluie' },
        { 'Thunder', 'Orage' },
        { 'Smog', 'Pollution' },
        { 'Foggy', 'Brumeux' },
        { 'Xmas', 'Noël' },
        { 'Snowlight', 'Neige légère' },
        { 'Blizzard', 'Blizzard' }
    },
    WeatherCycle = {
        SlotMinutes = 30,
        BaseWeights = { Clear = 30, Extrasunny = 18, Clouds = 22, Overcast = 18, Rain = 10, Clearing = 4, Thunder = 2, Smog = 3, Foggy = 3, Xmas = 0, Snowlight = 0, Blizzard = 0 },
        TransitionModifiers = {
            Clouds = { Overcast = 12, Rain = 10, Clearing = 4 },
            Overcast = { Rain = 18, Thunder = 6, Clearing = 3 },
            Clearing = { Clear = 10, Extrasunny = 6 },
            Clear = { Clouds = 6, Overcast = 2 },
            Rain = { Clouds = 14, Clearing = 12, Overcast = 2, Clear = 4 }
        },
        WinterMonths = { [12] = true, [1] = true },
        WinterWeights = { Snowlight = 18, Blizzard = 6, Rain = -4, Clouds = 4, Overcast = 4 }
    },
    WorldLocked = {}
}

do
    local homme = { jackets = { id = 111, tex = 3 }, undershirts = { id = 15, tex = 0 }, torsos = { id = 4, tex = 0 }, pants = { id = 24, tex = 0 }, shoes = { id = 10, tex = 0 } }
    local femme = { jackets = { id = 103, tex = 3 }, undershirts = { id = 14, tex = 0 }, torsos = { id = 3, tex = 0 }, pants = { id = 6, tex = 0 }, shoes = { id = 29, tex = 0 } }
    for _, rang in ipairs({ 'helper', 'moderator', 'admin', 'owner' }) do
        JoqerConfig.Admin.TenuesStaff[rang] = { mp_m_freemode_01 = homme, mp_f_freemode_01 = femme }
    end
end
