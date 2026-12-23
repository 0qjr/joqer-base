Joqer.Tenues = {}

local CATEGORIES = {}
for _, slot in ipairs(JoqerConfig.Inventaire.Clothes) do
    if slot.category then CATEGORIES[slot.category] = true end
end
CATEGORIES.decals = true

local outfits = {}

local function parse(row)
    local ok, pieces = pcall(json.decode, row.pieces or '')
    return { id = row.id, name = row.name, model = row.model, kind = row.kind, ref = row.ref, pieces = ok and type(pieces) == 'table' and pieces or {} }
end

function Joqer.Tenues.Get(id)
    return outfits[id]
end

function Joqer.Tenues.List(kind, ref, model)
    local list = {}
    for _, outfit in pairs(outfits) do
        if outfit.kind == kind and (not ref or outfit.ref == ref) and (not model or outfit.model == model) then list[#list + 1] = outfit end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

function Joqer.Tenues.ModelOf(src)
    local character = Joqer.GetCharacter(src)
    local model = character and type(character.appearance) == 'table' and character.appearance.model
    return model or (character and character.sex == 'f' and 'mp_f_freemode_01' or 'mp_m_freemode_01')
end

function Joqer.Tenues.Save(src, name, kind, ref)
    name = Joqer.CleanText(name, 40)
    local pieces = Joqer.Inventaire.Worn(src)
    if not name or not next(pieces) then return nil end
    local model = Joqer.Tenues.ModelOf(src)
    local character = Joqer.GetCharacter(src)
    local id = MySQL.insert.await('INSERT INTO `joqer_outfits` (`name`, `model`, `kind`, `ref`, `pieces`, `created_by`) VALUES (?, ?, ?, ?, ?, ?)', { name, model, kind, ref, json.encode(pieces), character.id })
    if not id then return nil end
    outfits[id] = { id = id, name = name, model = model, kind = kind, ref = ref, pieces = pieces }
    return outfits[id]
end

function Joqer.Tenues.Delete(id)
    outfits[id] = nil
    MySQL.update('DELETE FROM `joqer_outfits` WHERE `id` = ?', { id })
end

function Joqer.Tenues.Wear(src, id)
    local outfit = outfits[id]
    if not outfit then return false end
    if outfit.model ~= Joqer.Tenues.ModelOf(src) then
        Joqer.Notify(src, '~r~Cette tenue n\'est pas faite pour votre personnage.')
        return false
    end
    local pieces = {}
    for category, piece in pairs(outfit.pieces) do
        if CATEGORIES[category] then pieces[category] = piece end
    end
    return Joqer.Inventaire.WearPieces(src, pieces)
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_outfits` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `name` VARCHAR(64) NOT NULL,
        `model` VARCHAR(64) NOT NULL,
        `kind` VARCHAR(16) NOT NULL,
        `ref` INT UNSIGNED NULL DEFAULT NULL,
        `pieces` LONGTEXT NOT NULL,
        `created_by` INT UNSIGNED NULL DEFAULT NULL,
        PRIMARY KEY (`id`),
        KEY `kind` (`kind`, `ref`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_outfits`') or {}) do outfits[row.id] = parse(row) end
end)

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

Joqer.RegisterCallback('joqer:tenues:staff', function(src)
    return isStaff(src) and Joqer.Tenues.List('staff') or nil
end)

RegisterNetEvent('joqer:tenues:staffSave', function(name)
    local src = source
    if not isStaff(src) then return end
    local outfit = Joqer.Tenues.Save(src, name, 'staff')
    Joqer.Notify(src, outfit and ('~g~Tenue n°%d enregistrée.'):format(outfit.id) or '~r~Tenue non enregistrée : habillez-vous d\'abord.')
    if outfit then Joqer.Log('admin', '%s : tenue n°%d enregistrée (%s)', src, outfit.id, outfit.name) end
end)

RegisterNetEvent('joqer:tenues:staffDelete', function(id)
    local src = source
    local outfit = isStaff(src) and outfits[tonumber(id) or -1]
    if not outfit or outfit.kind ~= 'staff' then return end
    Joqer.Tenues.Delete(outfit.id)
    Joqer.Log('admin', '%s : tenue n°%d supprimée (%s)', src, outfit.id, outfit.name)
end)

RegisterNetEvent('joqer:tenues:staffWear', function(id)
    local src = source
    if not Joqer.HasGroup(src, 'helper') then return end
    if id == nil then return Joqer.Inventaire.RefreshClothes(src) end
    local outfit = isStaff(src) and outfits[tonumber(id) or -1]
    if outfit then TriggerClientEvent('joqer:tenues:montrer', src, outfit.pieces) end
end)

local function uniformOf(rank, model)
    local saved = Joqer.KV.Get('tenue-staff-' .. rank, {})
    local config = JoqerConfig.Admin.TenuesStaff[rank] or {}
    return saved[model] or config[model]
end

RegisterNetEvent('joqer:tenues:uniform', function(enabled)
    local src = source
    if not Joqer.HasGroup(src, 'helper') or not Joqer.Admin.IsStaffMode(src) then return end
    if enabled ~= true then return Joqer.Inventaire.RefreshClothes(src) end
    local pieces = uniformOf(Joqer.GetPlayer(src).group, Joqer.Tenues.ModelOf(src))
    if not pieces then return Joqer.Notify(src, '~o~Aucune tenue staff pour votre personnage.') end
    TriggerClientEvent('joqer:tenues:montrer', src, pieces)
end)

RegisterNetEvent('joqer:tenues:uniformSave', function(rank)
    local src = source
    if not Joqer.HasGroup(src, 'owner') or not Joqer.Admin.IsStaffMode(src) or not Joqer.Groups[rank] or rank == 'user' then return end
    local pieces = Joqer.Inventaire.Worn(src)
    if not next(pieces) then return Joqer.Notify(src, '~r~Habillez-vous d\'abord.') end
    local saved = Joqer.KV.Get('tenue-staff-' .. rank, {})
    saved[Joqer.Tenues.ModelOf(src)] = pieces
    Joqer.KV.Set('tenue-staff-' .. rank, saved)
    Joqer.Notify(src, ('~g~Tenue du rang %s enregistrée.'):format(rank))
    Joqer.Log('admin', '%s : tenue staff du rang %s enregistrée', src, rank)
end)

RegisterNetEvent('joqer:tenues:uniformReset', function(rank)
    local src = source
    if not Joqer.HasGroup(src, 'owner') or not Joqer.Admin.IsStaffMode(src) or not Joqer.Groups[rank] then return end
    Joqer.KV.Set('tenue-staff-' .. rank, {})
    Joqer.Notify(src, ('~g~Le rang %s reprend la tenue de la config.'):format(rank))
end)
