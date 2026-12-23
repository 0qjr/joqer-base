JoqerConfig.Props = {
    ParJoueur = 6,
    DureeMinutes = 120,
    Portee = 6.0,
    Affichage = 90.0,
    Catalogue = {
        { 'Chaise pliante', 'prop_skid_chair_01' }, { 'Chaise de camping', 'prop_chair_08' }, { 'Table de camping', 'prop_table_03' },
        { 'Parasol', 'prop_parasol_01' }, { 'Tente', 'prop_skid_tent_01' }, { 'Glacière', 'prop_coolbox_01' }, { 'Barbecue', 'prop_bbq_5' },
        { 'Feu de camp', 'prop_beach_fire' }, { 'Radio', 'prop_boombox_01' }, { 'Ballon', 'prop_beachball_02' }
    },
    Service = {
        permission = { 'knowledge.police', 'knowledge.medic', 'knowledge.mechanic' },
        objets = {
            { 'Cône', 'prop_roadcone02a' }, { 'Barrière', 'prop_barrier_work05' }, { 'Barrière de police', 'prop_barrier_work06a' },
            { 'Projecteur', 'prop_worklight_03b' }, { 'Herse', 'p_ld_stinger_s' }
        },
        ParJoueur = 20
    },
    ZoneArret = { rayonMax = 60.0, dureeMinutes = 30, permission = { 'knowledge.police', 'knowledge.medic', 'knowledge.mechanic' } }
}
