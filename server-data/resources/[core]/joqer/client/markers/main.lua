Joqer.Markers = {}

local INTERACT_CONTROL = 51
local SCAN_MS = 250
local FAR_SCAN_MS = 1000
local FAR_MARGIN = 200.0
local ROUTING_MS = 5000
local INTERACT_LIMIT, INTERACT_WINDOW_MS = 2, 1000
local TARGET_DISTANCE = 20.0
local GROUND_OFFSETS = { [1] = -0.99, [8] = -0.99, [9] = -0.99, [23] = -0.96, [25] = -0.99, [26] = -0.99, [27] = -0.99, [43] = -0.99 }

local markers = {}
local routing = 0
local insideId = nil
local visible = {}
local recentInteracts = 0

local function sameRouting(marker)
    return marker.position.routing == nil or marker.position.routing == routing
end

local function inZone(zone, coords)
    if type(zone) ~= 'table' or type(zone.coord) ~= 'table' then return false end
    if zone.minZ and coords.z < zone.minZ then return false end
    if zone.maxZ and coords.z > zone.maxZ then return false end
    local dx, dy = coords.x - zone.coord.x, coords.y - zone.coord.y
    if zone.type == 'CircleZone' then
        return dx * dx + dy * dy <= (zone.radiusX or 0.0) ^ 2
    end
    if zone.type == 'BoxZone' then
        local angle = math.rad(zone.heading or 0.0)
        local across = dx * math.cos(angle) + dy * math.sin(angle)
        local along = -dx * math.sin(angle) + dy * math.cos(angle)
        return math.abs(along) <= (zone.radiusX or 0.0) / 2 and math.abs(across) <= (zone.radiusY or 0.0) / 2
    end
    return false
end

function Joqer.Markers.Get(id)
    return markers[id]
end

function Joqer.Markers.All()
    return markers
end

function Joqer.Markers.Routing()
    return routing
end

function Joqer.Markers.Nearest(coords, radius)
    local best, bestDistance = nil, radius
    for _, marker in pairs(markers) do
        local distance = #(vector3(marker.position.x, marker.position.y, marker.position.z) - coords)
        if distance < bestDistance and sameRouting(marker) then
            best, bestDistance = marker, distance
        end
    end
    return best
end

function Joqer.Markers.TargetItems(ctx, list)
    if not ctx.hit then return end
    local here = GetEntityCoords(PlayerPedId())
    for id, marker in pairs(markers) do
        if sameRouting(marker) and inZone(marker.polyzoneTarget, ctx.coords)
            and #(here - vector3(marker.position.x, marker.position.y, marker.position.z)) <= TARGET_DISTANCE then
            local prompt = type(marker.actionDetails) == 'table' and marker.actionDetails.pushFor or marker.pushFor or '?'
            local text = prompt:byte(1) and prompt:byte(1) >= 128 and prompt or '📦' .. prompt:sub(1, 1):upper() .. prompt:sub(2)
            list[#list + 1] = { type = 'button', text = text, icon = 'marker', onClick = function()
                TriggerServerEvent('joqer:markers:interact', id, true)
            end }
        end
    end
end

local function setMarker(id, marker)
    markers[id] = marker or nil
    if not marker and insideId == id then insideId = nil end
    TriggerEvent('joqer:markers:changed', id)
end

RegisterNetEvent('joqer:markers:setAll', function(list)
    markers = {}
    for id, marker in pairs(list or {}) do
        markers[tonumber(id)] = marker
    end
    insideId = nil
    TriggerEvent('joqer:markers:changed')
end)

RegisterNetEvent('joqer:markers:update', function(id, marker)
    setMarker(tonumber(id), marker)
end)

RegisterNetEvent('joqer:markers:garage', function(markerId)
    Joqer.Vehicules.OpenGarage(markerId)
end)

RegisterNetEvent('joqer:markers:emote', function(emote)
    if type(emote) == 'string' and emote:match('^[%w_%-]+$') then
        ExecuteCommand('e ' .. emote)
    end
end)

CreateThread(function()
    while true do
        if Joqer.IsLoaded() then
            routing = Joqer.TriggerCallback('joqer:markers:routing') or routing
        end
        Wait(ROUTING_MS)
    end
end)

CreateThread(function()
    while true do
        local camera = GetFinalRenderedCamCoord()
        local here = GetEntityCoords(PlayerPedId())
        local inside, shown, far = nil, {}, true
        for id, marker in pairs(markers) do
            if sameRouting(marker) then
                if not inside and inZone(marker.polyzone, here) then inside = id end
                local position = marker.position
                local cx, cy, cz = position.x - camera.x, position.y - camera.y, position.z - camera.z
                local cameraDistance = cx * cx + cy * cy + cz * cz
                local reach = 100.0
                local display = marker.displayedMarker
                if type(display) == 'table' and (display.type or -1) >= 0 and (display.alpha or 0) > 0 then
                    reach = 100.0 + 20.0 * math.max(display.scaleX or 1.0, display.scaleY or 1.0, display.scaleZ or 1.0)
                    if cameraDistance < reach * reach then
                        shown[#shown + 1] = marker
                    end
                end
                if far then
                    local px, py, pz = position.x - here.x, position.y - here.y, position.z - here.z
                    far = cameraDistance > (reach + FAR_MARGIN) ^ 2 and px * px + py * py + pz * pz > FAR_MARGIN * FAR_MARGIN
                end
            end
        end
        insideId, visible = inside, shown
        Wait(far and FAR_SCAN_MS or SCAN_MS)
    end
end)

CreateThread(function()
    while true do
        if not insideId and #visible == 0 then
            Wait(SCAN_MS)
        else
            for _, marker in ipairs(visible) do
                local display, position = marker.displayedMarker, marker.position
                DrawMarker(display.type, position.x, position.y, position.z + (GROUND_OFFSETS[display.type] or 0.0), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    display.scaleX or 1.0, display.scaleY or 1.0, display.scaleZ or 1.0, display.red or 127, display.green or 127, display.blue or 127, display.alpha or 127,
                    display.bobUpAndDown == true, display.faceCamera == true, 0, false, nil, nil, false)
            end
            local marker = insideId and markers[insideId]
            if marker then
                local prompt = type(marker.actionDetails) == 'table' and marker.actionDetails.pushFor or marker.pushFor
                local prompted = prompt ~= nil and prompt ~= ''
                if prompted then
                    Joqer.Hud.ShowHelp(('Appuyez sur ~%d~ pour %s'):format(INTERACT_CONTROL, prompt))
                end
                if IsControlJustPressed(0, INTERACT_CONTROL) and not Joqer.HasFocus() and not (Joqer.Joueur and Joqer.Joueur.IsDead()) then
                    if recentInteracts >= INTERACT_LIMIT then
                        if prompted then Joqer.Notify('~r~Vous faites ça trop vite !') end
                    else
                        recentInteracts = recentInteracts + 1
                        SetTimeout(INTERACT_WINDOW_MS, function() recentInteracts = recentInteracts - 1 end)
                        TriggerServerEvent('joqer:markers:interact', insideId)
                    end
                end
            end
            Wait(0)
        end
    end
end)

local IDS_KVP = 'joqer:debug:ShowMarkerId'
local IDS_RANGE = 150.0
local IDS_LIMIT = 32
local showIds = GetResourceKvpInt(IDS_KVP) == 1

function Joqer.Markers.ShowIds(state)
    if state ~= nil then
        showIds = state == true
        SetResourceKvpInt(IDS_KVP, showIds and 1 or 0)
    end
    return showIds
end

local function drawId(coords, text, color, alpha)
    local onScreen, x, y = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z)
    if not onScreen then return end
    SetTextScale(0.0, 0.2)
    SetTextFont(0)
    SetTextColour(color[1], color[2], color[3], alpha)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

CreateThread(function()
    local nearest, refreshedAt = {}, 0
    while true do
        if not showIds then
            Wait(500)
        else
            if GetGameTimer() - refreshedAt > 500 then
                local here = GetEntityCoords(PlayerPedId())
                nearest, refreshedAt = {}, GetGameTimer()
                for _, marker in pairs(markers) do
                    local coords = vector3(marker.position.x, marker.position.y, marker.position.z)
                    local distance = #(coords - here)
                    if distance < IDS_RANGE then
                        nearest[#nearest + 1] = { marker = marker, coords = coords, distance = distance }
                    end
                end
                table.sort(nearest, function(a, b) return a.distance < b.distance end)
            end
            local alpha = #nearest > IDS_LIMIT and 128 or 255
            for index = 1, math.min(#nearest, IDS_LIMIT) do
                local entry = nearest[index]
                local marker = entry.marker
                local color = marker.position.routing == nil and { 0, 255, 0 } or not sameRouting(marker) and { 127, 127, 127 } or { 255, 255, 255 }
                drawId(entry.coords, ('MarkerId %d\n(%s)'):format(marker.markerId, tostring(marker.action)), color, alpha)
            end
            Wait(0)
        end
    end
end)
