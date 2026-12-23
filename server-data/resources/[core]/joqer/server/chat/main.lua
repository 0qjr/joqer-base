local lastMessage = {}

local function isHiddenCommand(name)
    for _, hidden in ipairs(JoqerConfig.Chat.HiddenCommands) do
        if hidden == name then return true end
    end
    return false
end

function Joqer.ChatMessage(src, author, text)
    TriggerClientEvent('chatMessage', src, author or JoqerConfig.Chat.SystemAuthor, JoqerConfig.Chat.SystemColor, tostring(text))
end

Joqer.RegisterCallback('joqer:chat:commands', function(src)
    local commands = {}
    for _, command in ipairs(GetRegisteredCommands()) do
        if not isHiddenCommand(command.name) and IsPlayerAceAllowed(src, ('command.%s'):format(command.name)) then
            commands[#commands + 1] = { name = '/' .. command.name, help = '' }
        end
    end
    return commands
end)

RegisterNetEvent('joqer:chat:message', function(message)
    local src = source
    if not Joqer.GetPlayer(src) or type(message) ~= 'string' then return end
    local now = GetGameTimer()
    if lastMessage[src] and now - lastMessage[src] < JoqerConfig.Chat.CooldownMs then return end
    lastMessage[src] = now
    message = message:gsub('%c', ' '):match('^%s*(.-)%s*$')
    if message == '' or message:sub(1, 1) == '/' then return end
    if #message > JoqerConfig.Chat.MaxLength then message = message:sub(1, JoqerConfig.Chat.MaxLength) end
    if Joqer.Sanctions.ActiveFor(src, 'mute_chat') then return Joqer.Notify(src, '~r~Le staff vous a retiré le chat.', nil, 6000) end
    if not JoqerConfig.Chat.General then
        Joqer.Notify(src, JoqerConfig.Chat.DisabledMessage, nil, 6000)
        return
    end
    local vip = Player(src).state.vip
    local tag, color = '', JoqerConfig.Chat.Color
    if type(vip) == 'table' then
        if (vip.etiquette or '') ~= '' then tag = ('[%s] '):format(vip.etiquette) end
        local red, green, blue = tostring(vip.couleur):match('^#(%x%x)(%x%x)(%x%x)$')
        if red then color = { tonumber(red, 16), tonumber(green, 16), tonumber(blue, 16) } end
    end
    TriggerClientEvent('chatMessage', -1, tag .. GetPlayerName(src), color, message)
end)

AddEventHandler('playerDropped', function()
    lastMessage[source] = nil
end)

local STAFF_COLOR = { 224, 80, 80 }
local ANNOUNCE_COLOR = { 255, 200, 0 }

local function announce(target, text)
    TriggerClientEvent('chatMessage', target, 'ANNONCE', ANNOUNCE_COLOR, text)
end

local function staffMessage(target, text)
    Joqer.Notify(target, '~r~[Staff]~s~ ' .. text, nil, 15000)
end

Joqer.Admin.Command('msg', function(src, args)
    local text = table.concat(args, ' ', 2)
    if not args[1] or text == '' then return Joqer.Admin.Say(src, '~r~Usage : /msg <id perso> <message>') end
    local target = Joqer.Admin.OnlineTarget(src, args[1])
    if not target then return end
    local character = Joqer.GetCharacter(src)
    Joqer.ChatMessage(target, nil, 'Répondez aux messages des staffs en faisant /r <message>')
    TriggerClientEvent('chatMessage', target, ('(%s | %s)'):format(GetPlayerName(src) or '?', character and character.id or '?'), STAFF_COLOR, text)
    Joqer.Admin.Say(src, ('~g~Message envoyé à %s.'):format(Joqer.Admin.Who(target)))
end)

RegisterCommand('r', function(src, args)
    if src == 0 or not Joqer.GetCharacter(src) then return end
    local now = GetGameTimer()
    if lastMessage[src] and now - lastMessage[src] < JoqerConfig.Chat.CooldownMs then return end
    local text = table.concat(args, ' '):gsub('%c', ' '):match('^%s*(.-)%s*$')
    if text == '' then return Joqer.Notify(src, '~r~Usage : /r <message>', nil, 5000) end
    if Joqer.Sanctions.ActiveFor(src, 'mute_chat') then return Joqer.Notify(src, '~r~Le staff vous a retiré le chat.', nil, 6000) end
    lastMessage[src] = now
    if #text > JoqerConfig.Chat.MaxLength then text = text:sub(1, JoqerConfig.Chat.MaxLength) end
    local author = ('[r] %s'):format(Joqer.Admin.Who(src))
    for id in pairs(Joqer.GetPlayers()) do
        if Joqer.Admin.IsStaffMode(id) then TriggerClientEvent('chatMessage', id, author, STAFF_COLOR, text) end
    end
    Joqer.Notify(src, '~g~Message envoyé au staff.', nil, 5000)
end, false)

Joqer.Admin.Command('annonce', function(src, args)
    local text = table.concat(args, ' ')
    if text == '' then return Joqer.Admin.Say(src, '~r~Usage : /annonce <message>') end
    announce(-1, text)
end, { console = true })

Joqer.Admin.Command('annonceradius', function(src, args)
    local text = table.concat(args, ' ', 2)
    if not tonumber(args[1]) or text == '' then return Joqer.Admin.Say(src, '~r~Usage : /annonceradius <rayon, max 100> <message>') end
    local targets = Joqer.Admin.PlayersAround(src, args[1])
    for _, target in ipairs(targets) do announce(target, text) end
    Joqer.Admin.Say(src, ('~g~Annonce envoyée à %d joueur(s).'):format(#targets))
end)

Joqer.Admin.Command('msgzone', function(src, args)
    local text = table.concat(args, ' ', 2)
    if not tonumber(args[1]) or text == '' then return Joqer.Admin.Say(src, '~r~Usage : /msgzone <rayon, max 100> <message>') end
    local targets = Joqer.Admin.PlayersAround(src, args[1])
    for _, target in ipairs(targets) do staffMessage(target, text) end
    Joqer.Admin.Say(src, ('~g~Message envoyé à %d joueur(s).'):format(#targets))
end)
