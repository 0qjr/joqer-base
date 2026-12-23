exports('EstCharge', function()
    return Joqer.IsLoaded()
end)

exports('Notifier', function(message, kind, duration)
    if type(message) == 'string' then Joqer.Notify(message:sub(1, 300), type(kind) == 'string' and kind or 'info', tonumber(duration)) end
end)

exports('Aide', function(message)
    if type(message) == 'string' then Joqer.Hud.ShowHelp(message:sub(1, 200)) end
end)
