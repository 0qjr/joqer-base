JoqerConfig.Vehicules = {
    InteractDistance = 5.0,
    MarkerDistance = 25.0,
    LockDistance = 20.0,
    LockKey = 'U',
    SpeedometerRefreshMs = 100,
    DefaultFuel = 65.0,
    MileageTickMs = 5000,
    AtelierRapide = { Prix = 500, DureeMs = 12000 },
    ImageUrl = 'https://cfx-nui-joqer/web/img/vignette.svg',
    Garages = {
        {
            name = 'central',
            label = 'Garage central',
            coords = vector3(215.8, -810.06, 30.73),
            spawn = vector4(229.7, -800.11, 29.57, 157.84)
        },
        {
            name = 'vinewood',
            label = 'Garage de Vinewood',
            coords = vector3(364.37, 297.83, 103.49),
            spawn = vector4(367.49, 297.71, 103.43, 340.46)
        },
        {
            name = 'vespucci',
            label = 'Garage de la plage',
            coords = vector3(-1185.32, -1500.64, 4.38),
            spawn = vector4(-1188.14, -1487.95, 3.97, 124.06)
        },
        {
            name = 'aeroport',
            label = 'Garage de l\'aéroport',
            coords = vector3(-773.12, -2033.04, 8.88),
            spawn = vector4(-779.77, -2040.18, 8.88, 315.34)
        },
        {
            name = 'sandy',
            label = 'Garage de Sandy Shores',
            coords = vector3(1726.21, 3707.16, 34.17),
            spawn = vector4(1730.31, 3711.07, 34.2, 20.5)
        },
        {
            name = 'paleto',
            label = 'Garage de Paleto Bay',
            coords = vector3(78.34, 6418.74, 31.28),
            spawn = vector4(70.71, 6425.16, 30.92, 68.5)
        }
    },
    Fourrieres = {
        {
            label = 'Fourrière',
            coords = vector3(193.5, 2787.806, 45.655)
        }
    },
    Wrecked = {
        Reason = 'Véhicule détruit',
        ImpoundSeconds = 0,
        RemoveAfterMs = 60000
    }
}

JoqerConfig.Vehicules.Conduite = {
    { key = 'fInitialDriveForce', label = 'Accélération', min = 0.01, max = 3.0 },
    { key = 'fInitialDriveMaxFlatVel', label = 'Vitesse maximale du moteur', min = 10.0, max = 600.0 },
    { key = 'fDriveInertia', label = 'Montée en régime', min = 0.1, max = 3.0 },
    { key = 'fClutchChangeRateScaleUpShift', label = 'Rapidité des vitesses (montée)', min = 0.1, max = 20.0 },
    { key = 'fBrakeForce', label = 'Freinage', min = 0.05, max = 5.0 },
    { key = 'fHandBrakeForce', label = 'Frein à main', min = 0.05, max = 5.0 },
    { key = 'fSteeringLock', label = 'Angle de braquage', min = 10.0, max = 75.0 },
    { key = 'fTractionCurveMax', label = 'Adhérence en ligne droite', min = 0.2, max = 6.0 },
    { key = 'fTractionCurveMin', label = 'Adhérence en glisse', min = 0.2, max = 6.0 },
    { key = 'fTractionLossMult', label = 'Perte d\'adhérence', min = 0.0, max = 3.0 },
    { key = 'fSuspensionForce', label = 'Dureté des suspensions', min = 0.2, max = 8.0 },
    { key = 'fSuspensionRaise', label = 'Hauteur', min = -0.4, max = 0.4 },
    { key = 'fMass', label = 'Poids du véhicule', min = 50.0, max = 50000.0 },
    { key = 'fCollisionDamageMult', label = 'Dégâts des chocs', min = 0.0, max = 5.0 }
}
