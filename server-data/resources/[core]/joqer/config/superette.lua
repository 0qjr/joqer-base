JoqerConfig.Superette = {
    Name = 'Superette',
    Prompt = 'faire des achats',
    InteractControl = 51,
    Radius = 1.0,
    MaxDistance = 3.0,
    MarkerDistance = 10.0,
    MaxCount = 100,
    CardPayment = true,
    CounterDepth = 1.4,
    Blip = { Sprite = 52, Color = 2, Scale = 0.6, Display = 2 },
    Keepers = {
        vector4(372.7, 327.2, 103.6, -108.6),
        vector4(-2966.3, 391.7, 15.1, 83.6),
        vector4(-3039.7, 584.3, 7.9, 18.4),
        vector4(-3243.0, 1000.0, 12.8, -6.9),
        vector4(-1486.5, -377.7, 40.2, 139.0),
        vector4(-1820.1, 794.3, 138.1, 130.5),
        vector4(-1221.4, -908.0, 12.3, 30.3),
        vector4(-706.0, -914.0, 19.2, 89.8),
        vector4(24.5, -1346.3, 29.5, -85.5),
        vector4(-46.9, -1758.2, 29.4, 56.1),
        vector4(1164.8, -323.0, 69.2, 95.3),
        vector4(1134.3, -983.2, 46.4, -83.4),
        vector4(549.3, 2669.9, 42.2, 101.6),
        vector4(1959.5, 3741.1, 32.3, -60.1),
        vector4(2556.3, 380.8, 108.6, 0.9),
        vector4(2677.2, 3279.9, 55.2, -31.0),
        vector4(1697.7, 4923.1, 42.1, -34.1),
        vector4(1165.6, 2710.9, 38.1, 179.2),
        vector4(1728.2, 6416.2, 35.0, -126.6)
    },
    Items = {
        { item = 'water', price = 3, category = 'Consommable' },
        { item = 'bread', price = 5, category = 'Consommable' },
        { item = 'milk', price = 4, category = 'Ingrédient Alimentaire' },
        { item = 'pomme', price = 2, category = 'Ingrédient Alimentaire' },
        { item = 'cacahuete', price = 3, category = 'Consommable' },
        { item = 'cheesecake', price = 8, category = 'Consommable' },
        { item = 'icecream', price = 6, category = 'Consommable' },
        { item = 'kebab', price = 12, category = 'Consommable' },
        { item = 'fiammifero', price = 2, category = 'Outil' },
        { item = 'canne_peche', price = 60, category = 'Outil' },
        { item = 'phone3', price = 250, category = 'Téléphone' },
        { item = 'sim', price = 50, category = 'Autre' }
    }
}

JoqerConfig.Apres[#JoqerConfig.Apres + 1] = function()
    local config = JoqerConfig.Superette
    config.Counters = {}
    for index, keeper in ipairs(config.Keepers) do
        local rad = math.rad(keeper.w)
        config.Counters[index] = vector3(keeper.x - math.sin(rad) * config.CounterDepth, keeper.y + math.cos(rad) * config.CounterDepth, keeper.z - 0.95)
    end
end
