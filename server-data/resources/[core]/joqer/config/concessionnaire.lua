JoqerConfig.Concessionnaire = {
    InteractDistance = 2.0,
    MarkerDistance = 15.0,
    BuyerDistance = 10.0,
    ImageUrl = 'https://cfx-nui-joqer/web/img/vignette.svg',
    Blip = { sprite = 326, color = 3, scale = 0.7, label = 'Concessionnaire' },
    Margins = {
        ['1'] = { min = 0, max = 100000 }
    },
    Test = {
        DurationSeconds = 300,
        BucketBase = 30000,
        Track = vector4(-1336.0, -3044.0, 13.9, 330.0),
        Water = vector4(-850.0, -1470.0, 0.5, 110.0)
    },
    Vehicles = {
        ['1'] = {
            { model = 'faggio', price = 1800, weight = 20 },
            { model = 'asea', price = 4620, weight = 40, staffMax = 1000000 },
            { model = 'blista', price = 4800, weight = 30 },
            { model = 'issi2', price = 5805, weight = 30 },
            { model = 'granger', price = 17831, weight = 160 },
            { model = 'asterope', price = 17900, weight = 40 },
            { model = 'alpha', price = 18650, weight = 50 },
            { model = 'baller', price = 19300, weight = 125 },
            { model = 'bison', price = 21500, weight = 300 },
            { model = 'bati', price = 22770, weight = 5 },
            { model = 'buffalo', price = 37000, weight = 50 },
            { model = 'felon', price = 43000, weight = 70 },
            { model = 'dominator', price = 49500, weight = 40 },
            { model = 'adder', price = 334000, weight = 30 }
        }
    }
}
