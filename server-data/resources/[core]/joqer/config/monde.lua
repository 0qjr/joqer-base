JoqerConfig = JoqerConfig or {}

JoqerConfig.Monde = {
    DensitePnj = 1.0,
    JoueursMaxAvecPnj = 400,
    DispatchServices = 12,
    ScenarioTypesOff = { 'world_vehicle_military_planes_small', 'world_vehicle_military_planes_big' },
    ScenarioGroupsOff = {
        'ARMY_HELI', 'LSA_Planes', 'MP_POLICE', 'POLICE_POUND1', 'POLICE_POUND2', 'POLICE_POUND3',
        'POLICE_POUND4', 'POLICE_POUND5', 'SANDY_PLANES', 'BLIMP'
    },
    ScenarioGroupsOn = { 'Heist_Island_Peds' },
    Relations = {
        { 1, 'COP', 'PLAYER' },
        { 1, 'AMBIENT_GANG_BALLAS', 'PLAYER' },
        { 1, 'AMBIENT_GANG_CULT', 'PLAYER' },
        { 1, 'AMBIENT_GANG_FAMILY', 'PLAYER' },
        { 1, 'AMBIENT_GANG_HILLBILLY', 'PLAYER' },
        { 1, 'AMBIENT_GANG_LOST', 'PLAYER' },
        { 1, 'AMBIENT_GANG_MARABUNTE', 'PLAYER' },
        { 1, 'AMBIENT_GANG_MEXICAN', 'PLAYER' },
        { 1, 'AMBIENT_GANG_SALVA', 'PLAYER' },
        { 1, 'AMBIENT_GANG_WEICHENG', 'PLAYER' },
        { 1, 'ARMY', 'PLAYER' },
        { 1, 'CIVFEMALE', 'PLAYER' },
        { 1, 'CIVMALE', 'PLAYER' },
        { 1, 'DEALER', 'PLAYER' },
        { 3, 'DOMESTIC_ANIMAL', 'PLAYER' },
        { 1, 'FIREMAN', 'PLAYER' },
        { 1, 'GANG_1', 'PLAYER' },
        { 1, 'GANG_2', 'PLAYER' },
        { 1, 'GANG_9', 'PLAYER' },
        { 1, 'GANG_10', 'PLAYER' },
        { 1, 'GUARD_DOG', 'PLAYER' },
        { 1, 'HEN', 'PLAYER' },
        { 1, 'MEDIC', 'PLAYER' },
        { 1, 'PLAYER', 'PLAYER' },
        { 1, 'PRISONER', 'PLAYER' },
        { 1, 'PRIVATE_SECURITY', 'PLAYER' },
        { 1, 'SECURITY_GUARD', 'PLAYER' },
        { 1, 'HATES_PLAYER', 'PLAYER' },
        { 1, 'AGGRESSIVE_INVESTIGATE', 'PLAYER' },
        { 1, 'CAT', 'PLAYER' },
        { 4, 'WILD_ANIMAL', 'PRIVATE_SECURITY' },
        { 4, 'WILD_ANIMAL', 'ARMY' },
        { 4, 'PRIVATE_SECURITY', 'WILD_ANIMAL' },
        { 4, 'ARMY', 'COUGAR' },
        { 5, -2108083355, 'PLAYER' },
        { 5, 'SHARK', 'PLAYER' },
        { 5, 'WILD_ANIMAL', 'PLAYER' },
        { 5, 'HATES_PLAYER', 'PLAYER' },
        { 5, 'PLAYER', 'HATES_PLAYER' },
        { 0, 'COMPANION', 'PLAYER' },
        { 5, 'HATE', 'PLAYER' },
        { 0, 'PLAYER', 'COMPANION' },
        { 5, 'PLAYER', 'HATE' }
    },
    NewRelationGroups = { 'HATES_PLAYER', 'COMPANION', 'HATE' },
    StealthKills = { -752147593, -1552399342, -1230148996, -1998352663, 784239871, 283991950 },
    HiddenHud = { 1, 3, 4, 13 },
    RadioUnlocks = {
        { 'RADIO_03_HIPHOP_NEW', 'RADIO_03_HIPHOP_NEW_DD_DJSOLO_POST_LAUNCH' },
        { 'RADIO_03_HIPHOP_NEW', 'RADIO_03_HIPHOP_NEW_DD_MUSIC_POST_LAUNCH_UPDATE' },
        { 'RADIO_09_HIPHOP_OLD', 'RADIO_09_HIPHOP_OLD_DJSOLO' },
        { 'RADIO_09_HIPHOP_OLD', 'RADIO_09_HIPHOP_OLD_IDENTS' },
        { 'RADIO_09_HIPHOP_OLD', 'RADIO_09_HIPHOP_OLD_MUSIC' },
        { 'RADIO_09_HIPHOP_OLD', 'RADIO_09_HIPHOP_OLD_MUSIC_NEW' },
        { 'RADIO_09_HIPHOP_OLD', 'RADIO_09_HIPHOP_OLD_DD_DJSOLO_POST_LAUNCH' },
        { 'RADIO_09_HIPHOP_OLD', 'RADIO_09_HIPHOP_OLD_DD_MUSIC_POST_LAUNCH' },
        { 'RADIO_09_HIPHOP_OLD', 'RADIO_09_HIPHOP_OLD_CORE_MUSIC' },
        { 'RADIO_16_SILVERLAKE', 'MIRRORPARK_LOCKED' },
        { 'RADIO_36_AUDIOPLAYER', 'TUNER_AP_SILENCE_MUSIC' },
        { 'RADIO_36_AUDIOPLAYER', 'TUNER_AP_MIX3_PARTC' },
        { 'RADIO_36_AUDIOPLAYER', 'TUNER_AP_MIX3_PARTD' },
        { 'RADIO_36_AUDIOPLAYER', 'FIXER_AP_LOWRIDERS_MIX' }
    },
    PedFlags = { [184] = true, [438] = true, [448] = true }
}

JoqerConfig.Monde.Afk = { AbsentMinutes = 10, ExpulsionMinutes = 0 }

JoqerConfig.Monde.EauSandy = { Normal = 30.0, Mini = 20.0, Maxi = 45.0, Points = {
    { 1300.0, 4200.0 }, { 700.0, 4000.0 }, { 200.0, 4100.0 }, { -300.0, 4300.0 }, { 1900.0, 4250.0 }, { 2150.0, 4450.0 }, { 400.0, 3800.0 }, { 1500.0, 3950.0 }, { -900.0, 4400.0 }
} }
