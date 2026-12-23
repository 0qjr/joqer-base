Joqer.Jobs = Joqer.Jobs or {}

local Config = JoqerConfig.Jobs.Ads
local ARROW = '→→→'
local NOTIFY_ID_OFFSET = 1000000

local templates = {}
local draft = { priority = false, modified = false }
local subMenu = nil
local nextNotifyId = 0

local function useTemplate(template)
    draft = { templateId = template.id, name = template.name, content = template.message, priority = template.important == true, modified = false }
end

local function resetDraft()
    draft = { priority = false, modified = false }
end

local buildSubItems

local function refreshSub(jobId)
    if not subMenu then return end
    subMenu.items = buildSubItems(jobId)
    Joqer.RefreshMenu()
end

local function fetchTemplates(jobId)
    templates = Joqer.TriggerCallback('joqer:jobs:getAdTemplates', jobId) or {}
    refreshSub(jobId)
end

buildSubItems = function(jobId)
    local job = Joqer.Jobs.Get(jobId)
    if not job then return {} end
    local used = job.adsUsedThisWeek or 0
    local items = {
        { type = 'button', name = 'Annonces cette semaine', rightLabel = ('%d / %d'):format(math.max(0, used), (job.adsLimit or Config.WeeklyLimit) - math.min(0, used)) },
        { type = 'subtitle', name = 'Messages' }
    }
    for _, template in ipairs(templates) do
        items[#items + 1] = {
            type = 'list',
            name = ('N°%d | %s'):format(template.id, template.name),
            description = template.message,
            options = { draft.templateId == template.id and '✅' or 'Utiliser', 'Supprimer' },
            index = 1,
            onSelect = Joqer.Jobs.Async(function(item)
                if (item.index or 1) == 1 then
                    useTemplate(template)
                    refreshSub(jobId)
                elseif Joqer.TriggerCallback('joqer:jobs:deleteAdTemplate', template.id) then
                    if draft.templateId == template.id then resetDraft() end
                    fetchTemplates(jobId)
                end
            end)
        }
    end
    items[#items + 1] = { type = 'subtitle', name = 'Composer l\'annonce' }
    items[#items + 1] = {
        type = 'list',
        name = 'Contenu',
        description = draft.content or 'Sélectionner pour définir le contenu de l\'annonce',
        options = { 'Texte' },
        index = 1,
        onSelect = Joqer.Jobs.Async(function()
            local content = Joqer.Input('Contenu du message', nil, draft.content)
            if not content then return end
            draft.content = content:sub(1, Config.ContentMaxLength)
            draft.modified = true
            refreshSub(jobId)
        end)
    }
    items[#items + 1] = { type = 'subtitle', name = 'Actions' }
    if Joqer.Jobs.HasPermission('knowledge.displayimportantads') then
        items[#items + 1] = {
            type = 'checkbox',
            name = 'Annonce prioritaire',
            description = 'Cette option vous permet de mettre en avant votre message en bloquant les autres entreprises/groupes de pouvoir faire des annonces durant quelques secondes.',
            checked = draft.priority,
            onChange = function(_, checked) draft.priority = checked end
        }
    end
    local fromTemplate = draft.templateId ~= nil and not draft.modified
    if fromTemplate or Joqer.Jobs.HasPermission('knowledge.displayadscustom') then
        items[#items + 1] = { type = 'button', name = 'Envoyer l\'annonce', rightLabel = ARROW, onSelect = Joqer.Jobs.Async(function()
            if not draft.content then return Joqer.Notify('~r~Aucun message précisé pour l\'annonce') end
            if Joqer.TriggerCallback('joqer:jobs:broadcastAd', jobId, fromTemplate and { templateId = draft.templateId } or { content = draft.content }, draft.priority) then
                refreshSub(jobId)
            end
        end) }
    end
    items[#items + 1] = { type = 'button', name = 'Sauvegarder', rightLabel = ARROW, onSelect = Joqer.Jobs.Async(function()
        if not draft.content then return Joqer.Notify('~r~Aucun message précisé pour l\'annonce') end
        if draft.templateId then
            if Joqer.TriggerCallback('joqer:jobs:updateAdTemplate', draft.templateId, draft.content, draft.priority) then
                draft.modified = false
            end
        else
            local name = Joqer.Input('Titre du message', nil, draft.name)
            if not name then return end
            local id = Joqer.TriggerCallback('joqer:jobs:createAdTemplate', jobId, name, draft.content, draft.priority)
            if id then
                draft.templateId, draft.name, draft.modified = id, name, false
            end
        end
        fetchTemplates(jobId)
    end) }
    return items
end

function Joqer.Jobs.AdsMenu()
    local items = { { type = 'subtitle', name = 'Vos groupes' } }
    for _, job in ipairs(Joqer.Jobs.List()) do
        if job.permissions['knowledge.displayads'] then
            local jobId = job.jobId
            items[#items + 1] = { type = 'button', name = job.name, rightLabel = ARROW, submenu = function()
                templates = {}
                subMenu = { title = JoqerConfig.ServerName, subtitle = '📒 Annonces d\'entreprises', items = buildSubItems(jobId), onClose = function() subMenu = nil end }
                CreateThread(function() fetchTemplates(jobId) end)
                return subMenu
            end }
        end
    end
    if #items == 1 then
        items[#items + 1] = { type = 'button', name = 'Aucun groupe', locked = true }
    end
    return { title = JoqerConfig.ServerName, subtitle = '📒 Annonces d\'entreprises', items = items }
end

RegisterNetEvent('joqer:jobs:showAd', function(ad)
    if type(ad) ~= 'table' then return end
    nextNotifyId = nextNotifyId + 1
    local id = NOTIFY_ID_OFFSET + nextNotifyId
    Joqer.SendNUI(Joqer.UI.NOTIFY_ADD, {
        id = id,
        icon = ad.icon,
        title = ad.title,
        subtitle = ad.subtitle,
        content = ad.content,
        duration = ad.duration,
        important = ad.important,
        untrusted = ad.untrusted,
        groupId = ad.groupId
    })
    SetTimeout(math.floor(ad.duration or Config.Duration) + 1500, function()
        Joqer.RemoveNotify(id)
    end)
end)
