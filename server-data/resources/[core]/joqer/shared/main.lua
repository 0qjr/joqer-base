Joqer = Joqer or {}

Joqer.Groups = { user = 0, helper = 1, moderator = 2, admin = 3, owner = 4 }

function Joqer.GroupRank(group)
    return Joqer.Groups[group] or 0
end

function Joqer.CommandGroup(command)
    local changed = GlobalState.StaffRangs
    return changed and changed[command] or JoqerConfig.Admin.Rangs[command] or 'admin'
end
