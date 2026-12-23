JoqerConfig = JoqerConfig or {}

JoqerConfig.Voix = {
    Modes = { { 1.8, 'Doucement' }, { 3.6, 'Parler' }, { 7.0, 'Normal' }, { 15.0, 'Crier' }, { 30.0, 'Hurler' } },
    MaxFrequency = 10000,
    ProximityKey = 'F3',
    BiggerProximityKey = 'F16',
    LowerProximityKey = 'F16',
    MuteKey = 'F16',
    PushMuteKey = 'F16',
    RadioKey = 'F4',
    RadioTalkKey = 'PLUS',
    RadioVolumeUpKey = '',
    RadioVolumeDownKey = '',
    RadioVolumeStep = 5,
    RadioAnim = { dict = 'random@arrests', clip = 'generic_radio_enter' },
    RangeDisplay = {
        duration = 1000,
        growMs = 350,
        hold = 0.6,
        alpha = 220,
        segments = 48,
        height = 0.12,
        groundRefreshMs = 250,
        groundRefreshDist = 0.5,
        color = { 255, 46, 126 }
    }
}
