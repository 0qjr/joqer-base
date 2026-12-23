Joqer.OnDatabaseReady(function()
    while not Joqer.Markers.Loaded() do Wait(100) end
    Joqer.Once('points-services', function()
        for _, point in ipairs(JoqerConfig.PointsServices) do
            Joqer.Markers.CreateAt({ x = point.x, y = point.y, z = point.z, w = 0.0, routing = 0 }, point.nom, point.action, {}, { point.groupe })
        end
    end)
end)
