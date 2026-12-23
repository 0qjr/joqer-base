local Config = JoqerConfig.Jobs.Ads

local LastAdAt = {}

local function clean(text, maxLength)
    return (tostring(text or ''):gsub('%c', ''):sub(1, maxLength))
end

local function can(src, jobId, permission)
    if Joqer.HasGroup(src, 'admin') then return true end
    return Joqer.Jobs.HasPermission(jobId, Joqer.Jobs.CharId(src), permission)
end

local function getTemplate(id)
    id = tonumber(id)
    return id and MySQL.single.await('SELECT * FROM `joqer_ad_templates` WHERE `id` = ?', { id })
end

Joqer.RegisterCallback('joqer:jobs:getAdTemplates', function(src, jobId)
    jobId = tonumber(jobId)
    if not jobId or not can(src, jobId, 'knowledge.displayads') then return {} end
    local out = {}
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `name`, `message`, `important` FROM `joqer_ad_templates` WHERE `group_id` = ? ORDER BY `id`', { jobId }) or {}) do
        out[#out + 1] = { id = row.id, name = row.name, message = row.message, important = Joqer.Jobs.Flag(row.important) }
    end
    return out
end)

Joqer.RegisterCallback('joqer:jobs:createAdTemplate', function(src, jobId, name, content, priority)
    jobId = tonumber(jobId)
    if not jobId or not Joqer.Jobs.Get(jobId) then return false end
    if not can(src, jobId, 'knowledge.displayads') then
        Joqer.Notify(src, 'tu ne peux pas publier pour ce groupe')
        return false
    end
    local message = clean(content, Config.ContentMaxLength)
    if message == '' then return false end
    local id = MySQL.insert.await('INSERT INTO `joqer_ad_templates` (`group_id`, `character_id`, `name`, `message`, `important`) VALUES (?, ?, ?, ?, ?)', { jobId, Joqer.Jobs.CharId(src), clean(name, Config.NameMaxLength), message, priority == true and 1 or 0 })
    if not id then return false end
    Joqer.Log('jobs', '%d : modèle d\'annonce #%d enregistré pour l\'entreprise #%d', src, id, jobId)
    return id
end)

Joqer.RegisterCallback('joqer:jobs:updateAdTemplate', function(src, templateId, content, priority)
    local template = getTemplate(templateId)
    if not template then return false end
    if not can(src, template.group_id, 'knowledge.displayads') then
        Joqer.Notify(src, 'tu ne peux pas modifier ce modèle')
        return false
    end
    local message = clean(content, Config.ContentMaxLength)
    if message == '' then return false end
    MySQL.update.await('UPDATE `joqer_ad_templates` SET `message` = ?, `important` = ? WHERE `id` = ?', { message, priority == true and 1 or 0, template.id })
    Joqer.Notify(src, ('modèle #%d enregistré'):format(template.id))
    return true
end)

Joqer.RegisterCallback('joqer:jobs:deleteAdTemplate', function(src, templateId)
    local template = getTemplate(templateId)
    if not template or not can(src, template.group_id, 'knowledge.displayads') then return false end
    MySQL.update.await('DELETE FROM `joqer_ad_templates` WHERE `id` = ?', { template.id })
    Joqer.Notify(src, ('annonce #%d supprimée'):format(template.id))
    return true
end)

local function usedThisWeek(job)
    return job.adsWeek == os.date('%Y-%W') and job.adsUsed or 0
end

Joqer.RegisterCallback('joqer:jobs:broadcastAd', function(src, jobId, ad, priority)
    jobId = tonumber(jobId)
    local job = Joqer.Jobs.Get(jobId)
    if not job or type(ad) ~= 'table' then return false end
    if not can(src, job.id, 'knowledge.displayads') then
        Joqer.Notify(src, 'tu ne peux pas publier pour ce groupe')
        return false
    end
    local content
    if ad.templateId ~= nil then
        local template = getTemplate(ad.templateId)
        if not template or template.group_id ~= job.id then
            Joqer.Notify(src, 'modèle d\'annonce introuvable')
            return false
        end
        content = clean(template.message, Config.ContentMaxLength)
    else
        if not can(src, job.id, 'knowledge.displayadscustom') then
            Joqer.Notify(src, 'annonce personnalisée non autorisée')
            return false
        end
        content = clean(ad.content, Config.ContentMaxLength)
    end
    if content == '' then return false end
    if not Joqer.Monde.Actif('annonces') then
        Joqer.Notify(src, 'Les annonces sont coupées par le staff')
        return false
    end
    local used, limit = usedThisWeek(job), job.adsLimit or Config.WeeklyLimit
    if used >= limit then
        Joqer.Notify(src, ('limite hebdomadaire atteinte (%d annonces)'):format(limit))
        return false
    end
    if os.time() - (LastAdAt[job.id] or 0) < Config.DelayMinutes * 60 then
        Joqer.Notify(src, ('Impossible de faire plus d\'une annonce toutes les %g minutes'):format(Config.DelayMinutes))
        return false
    end
    LastAdAt[job.id] = os.time()
    local important = priority == true and can(src, job.id, 'knowledge.displayimportantads')
    TriggerClientEvent('joqer:jobs:showAd', -1, {
        icon = job.iconUrl or Config.DefaultIcon,
        title = job.name,
        subtitle = Config.Subtitle,
        content = content,
        duration = Config.Duration,
        important = important,
        untrusted = ad.templateId == nil,
        groupId = job.id
    })
    job.adsWeek, job.adsUsed = os.date('%Y-%W'), used + 1
    MySQL.update.await('UPDATE `joqer_groups` SET `ads_week` = ?, `ads_used` = ? WHERE `id` = ?', { job.adsWeek, job.adsUsed, job.id })
    Joqer.Jobs.Refresh(job)
    Joqer.Notify(src, ('annonce diffusée (%d / %d cette semaine)'):format(job.adsUsed, limit))
    Joqer.Log('jobs', '%d : annonce diffusée pour l\'entreprise #%d (%d/%d)', src, job.id, job.adsUsed, limit)
    Joqer.Webhooks.Push('groupe-' .. job.id, ('Annonce diffusée : %s'):format(content))
    return true
end)
