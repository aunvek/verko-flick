-- verko. / flick v1.0-beta | by aunvek & GPT-6.2
-- Separate Flick build. Runtime compatibility is not yet verified.
if game.PlaceId ~= 136801880565837 and game.GameId ~= 8795154789 then
    warn('[verko/flick] Unsupported experience')
    return
end
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UIS = game:GetService('UserInputService')
local HttpService = game:GetService('HttpService')
local me = Players.LocalPlayer
if not me then return end
local env = _G
pcall(function() if type(getgenv) == 'function' then env = getgenv() end end)
if type(env.verko_flick_cleanup) == 'function' then pcall(env.verko_flick_cleanup) end
local connections, pageConnections, highlights, overlays, alive = {}, {}, {}, {}, true
local function disconnectAll(list)
    for _, c in ipairs(list) do pcall(function() c:Disconnect() end) end
    table.clear(list)
end
local function pageConnect(signal, callback)
    local c = signal:Connect(callback)
    pageConnections[#pageConnections + 1] = c
    return c
end
local function connect(signal, callback)
    local c = signal:Connect(callback)
    connections[#connections + 1] = c
    return c
end
local function ui(class, parent, props)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end
local C = {
    bg = Color3.fromRGB(12, 12, 13),
    item = Color3.fromRGB(27, 27, 29),
    edge = Color3.fromRGB(54, 50, 51),
    text = Color3.fromRGB(232, 225, 217),
    mute = Color3.fromRGB(139, 134, 132),
    red = Color3.fromRGB(149, 35, 46),
}
local state = { Aim = false, ESP = false, Team = false, Wall = true,
    Crosshair = true, FPS = true, ShowFOV = true, ESPTeam = false, ESPBox = true,
    Radius = 100, Smooth = 8, AimPart = 'Head',
    MaxDistance = 250, MaxAngle = 12, MaxSpeed = 90,
    ESPHighlight = true, ESPName = true, ESPHealth = true,
    CrossStyle = 'Cross', CrossSize = 20, CrossColor = 'White',
    FOVOpacity = 65, FrameTime = false, FPSPosition = 'Right', MenuKey = 'Insert' }

-- Configuration is local to this Roblox account and executor workspace.
local configKey = 'verko_flick_config_' .. tostring(me.UserId)
local configFile = configKey .. '.json'
local defaults = table.clone(state)
local limits = {
    Radius = {20, 250}, Smooth = {1, 30}, MaxDistance = {25, 500},
    MaxAngle = {2, 25}, MaxSpeed = {20, 180},
    CrossSize = {8, 40}, FOVOpacity = {10, 100},
}
local choices = {
    AimPart = {'Head', 'Body'}, CrossStyle = {'Cross', 'Dot', 'X'},
    CrossColor = {'White', 'Red', 'Green'}, FPSPosition = {'Right', 'Left'},
    MenuKey = {'Insert', 'RightShift', 'F8'},
}
local layout = { x = 35, y = 90, page = 'combat' }
local function finite(n)
    return type(n) == 'number' and n == n and math.abs(n) < math.huge
end
local function applyConfig(data)
    if type(data) ~= 'table' or data.schema ~= 1 or type(data.settings) ~= 'table' then
        return false
    end
    for key, default in pairs(defaults) do
        local value = data.settings[key]
        if type(default) == 'boolean' and type(value) == 'boolean' then
            state[key] = value
        elseif limits[key] and finite(value) then
            state[key] = math.clamp(math.floor(value + .5), limits[key][1], limits[key][2])
        elseif choices[key] and table.find(choices[key], value) then
            state[key] = value
        end
    end
    if type(data.layout) == 'table' then
        if finite(data.layout.x) then layout.x = math.clamp(math.floor(data.layout.x), 0, 10000) end
        if finite(data.layout.y) then layout.y = math.clamp(math.floor(data.layout.y), 0, 10000) end
        local page = data.layout.page
        if page == 'combat' or page == 'visual' or page == 'hud' or page == 'misc' then layout.page = page end
    end
    return true
end
local fileReader, fileWriter = readfile, writefile
local diskAvailable = type(fileReader) == 'function' and type(fileWriter) == 'function'
local configStatus = diskAvailable and 'local' or 'sessão'
local configLabel
local function setConfigStatus(value)
    configStatus = value
    if configLabel and configLabel.Parent then configLabel.Text = value end
end
local function readConfig(path)
    if type(fileReader) ~= 'function' then return nil end
    local ok, raw = pcall(fileReader, path)
    if not ok or type(raw) ~= 'string' or #raw > 32768 then return nil end
    local decoded, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not decoded or type(data) ~= 'table' or data.schema ~= 1
        or type(data.settings) ~= 'table' then return nil end
    return data, raw
end
local lastSignature
local configKeys = {}
for key in pairs(defaults) do configKeys[#configKeys + 1] = key end
table.sort(configKeys)
local function signature()
    local values = {}
    for _, key in ipairs(configKeys) do values[#values + 1] = key .. '=' .. tostring(state[key]) end
    values[#values + 1] = tostring(layout.x)
    values[#values + 1] = tostring(layout.y)
    values[#values + 1] = layout.page
    return table.concat(values, '|')
end
local function loadConfig()
    if applyConfig(env[configKey]) then return end
    if applyConfig(readConfig(configFile)) then return end
    if applyConfig(readConfig(configFile .. '.bak')) then
        setConfigStatus('recuperada')
    end
end
local function saveConfig()
    local data = {schema = 1, settings = table.clone(state), layout = table.clone(layout)}
    env[configKey] = data
    if not diskAvailable then
        setConfigStatus('sessão')
        return false
    end
    local fingerprint = signature()
    if lastSignature == fingerprint then return true end
    local ok = pcall(function()
        local raw = HttpService:JSONEncode(data)
        local _, previous = readConfig(configFile)
        if previous and previous ~= raw then
            -- Keep the last readable snapshot; do not overwrite it with corrupt JSON.
            pcall(fileWriter, configFile .. '.bak', previous)
        end
        fileWriter(configFile, raw)
        assert(fileReader(configFile) == raw, 'configuration verification failed')
    end)
    if ok then
        lastSignature = fingerprint
    else
        -- A subsequent change or shutdown can retry a failed write.
        lastSignature = nil
    end
    setConfigStatus(ok and 'salva' or 'sessão / erro')
    return ok
end
loadConfig()
local parent = me:WaitForChild('PlayerGui', 10)
if not parent then warn('[verko] PlayerGui unavailable'); return end
local old = parent:FindFirstChild('verko_flick_gui')
if old then old:Destroy() end
local oldHUD = parent:FindFirstChild('verko_flick_hud')
if oldHUD then oldHUD:Destroy() end
local gui = ui('ScreenGui', parent, {
    Name = 'verko_flick_gui', IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 20,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local espLayer = ui('Frame', gui, {
    Name = 'ESPOverlay', Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, ZIndex = 1,
})
local panel = ui('Frame', gui, {
    Position = UDim2.fromOffset(layout.x, layout.y), Size = UDim2.fromOffset(340, 470),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ZIndex = 3,
})
local panelScale = ui('UIScale', panel, {Scale = 1})
local function clampPanel()
    local camera = workspace.CurrentCamera
    if camera then
        local view = camera.ViewportSize
        if view.X > 0 and view.Y > 0 then
            local scale = math.min(1, math.max(.2, (view.X - 16) / 340), math.max(.2, (view.Y - 16) / 470))
            panelScale.Scale = scale
            layout.x = math.clamp(layout.x, 0, math.max(0, view.X - 340 * scale))
            layout.y = math.clamp(layout.y, 0, math.max(0, view.Y - 470 * scale))
        end
    end
    panel.Position = UDim2.fromOffset(layout.x, layout.y)
end
clampPanel()
ui('UIStroke', panel, { Color = C.edge, Thickness = 1 })
local header = ui('Frame', panel, {
    Size = UDim2.new(1, 0, 0, 78), BackgroundTransparency = 1, Active = true,
})
ui('TextLabel', header, {
    Position = UDim2.fromOffset(14, 3), Size = UDim2.fromOffset(245, 45),
    Text = 'verko.', TextSize = 34, Font = Enum.Font.GothamBlack,
    TextColor3 = C.text, BackgroundTransparency = 1,
    TextXAlignment = Enum.TextXAlignment.Left,
})
ui('TextLabel', header, {
    Position = UDim2.fromOffset(16, 46), Size = UDim2.fromOffset(240, 18),
    Text = 'flick / by aunvek & GPT-6.2', TextSize = 11, Font = Enum.Font.Code,
    TextColor3 = C.mute, BackgroundTransparency = 1,
    TextXAlignment = Enum.TextXAlignment.Left,
})
ui('TextLabel', header, {
    Position = UDim2.new(1, -54, 0, 6), Size = UDim2.fromOffset(42, 48),
    Text = '✿', TextSize = 39, Font = Enum.Font.GothamBold,
    TextColor3 = C.red, BackgroundTransparency = 1,
})
ui('Frame', panel, {
    Position = UDim2.fromOffset(14, 74), Size = UDim2.new(1, -28, 0, 2),
    BackgroundColor3 = C.red, BorderSizePixel = 0,
})
local tabs = ui('Frame', panel, {
    Position = UDim2.fromOffset(14, 84), Size = UDim2.new(1, -28, 0, 34),
    BackgroundTransparency = 1,
})
local area = ui('ScrollingFrame', panel, {
    Position = UDim2.fromOffset(14, 128), Size = UDim2.new(1, -28, 1, -171),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.red, CanvasSize = UDim2.fromOffset(0, 420),
    ScrollingDirection = Enum.ScrollingDirection.Y,
})
local tabButtons = {}
local function caption(value, y)
    return ui('TextLabel', area, {
        Position = UDim2.fromOffset(2, y), Size = UDim2.new(1, -4, 0, 24),
        Text = value, Font = Enum.Font.Code, TextSize = 12,
        TextColor3 = C.mute, BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
end
local function toggle(key, title, y)
    local btn = ui('TextButton', area, {
        Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, -6, 0, 35),
        BackgroundColor3 = C.item, BorderSizePixel = 0, Text = '',
        AutoButtonColor = false,
    })
    ui('UIStroke', btn, { Color = C.edge, Thickness = 1 })
    ui('TextLabel', btn, {
        Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -87, 1, 0),
        Text = title, Font = Enum.Font.Gotham, TextSize = 13,
        TextColor3 = C.text, BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local value = ui('TextLabel', btn, {
        Position = UDim2.new(1, -67, 0, 7), Size = UDim2.fromOffset(56, 21),
        TextSize = 12, Font = Enum.Font.Code, TextColor3 = C.text,
        BorderSizePixel = 0,
    })
    local function paint()
        value.Text = state[key] and 'ON' or 'OFF'
        value.BackgroundColor3 = state[key] and C.red or C.edge
    end
    pageConnect(btn.Activated, function() state[key] = not state[key]; paint(); saveConfig() end)
    paint()
end
local function numeric(title, key, y, low, high)
    caption(title, y)
    local input = ui('TextBox', area, {
        Position = UDim2.new(1, -84, 0, y), Size = UDim2.fromOffset(82, 26),
        Text = tostring(state[key]), TextSize = 13, Font = Enum.Font.Code,
        TextColor3 = C.text, BackgroundColor3 = C.item,
        ClearTextOnFocus = false, BorderSizePixel = 0,
    })
    ui('UIStroke', input, { Color = C.edge })
    pageConnect(input.FocusLost, function()
        local x = tonumber(input.Text)
        if x and x == x and math.abs(x) < math.huge then state[key] = math.clamp(math.floor(x + .5), low, high) end
        input.Text = tostring(state[key])
        saveConfig()
    end)
end
local function cycle(key, title, y, labels)
    local btn = ui('TextButton', area, {
        Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, -6, 0, 35),
        TextColor3 = C.text, BackgroundColor3 = C.item, Font = Enum.Font.Code,
        TextSize = 12, BorderSizePixel = 0, AutoButtonColor = false,
    })
    ui('UIStroke', btn, {Color = C.edge})
    local function paint()
        btn.Text = title .. ': ' .. (labels and labels[state[key]] or state[key]) .. '  >'
    end
    pageConnect(btn.Activated, function()
        local options = choices[key]
        local index = table.find(options, state[key]) or 1
        state[key] = options[index % #options + 1]
        paint()
        saveConfig()
    end)
    paint()
end
local renderPage
renderPage = function(page)
    local focus = UIS:GetFocusedTextBox()
    if focus and focus:IsDescendantOf(area) then focus:ReleaseFocus() end
    layout.page = page
    disconnectAll(pageConnections)
    area.CanvasPosition = Vector2.zero
    local heights = {combat = 345, visual = 240, hud = 350, misc = 155}
    area.CanvasSize = UDim2.fromOffset(0, heights[page] or 345)
    for _, child in ipairs(area:GetChildren()) do child:Destroy() end
    for name, btn in pairs(tabButtons) do
        btn.BackgroundColor3 = name == page and C.red or C.item
    end
    if page == 'combat' then
        toggle('Aim', 'Aimbot', 0)
        cycle('AimPart', 'Alvo', 40, {Head = 'Cabeça', Body = 'Corpo'})
        toggle('Team', 'Team check', 80)
        toggle('Wall', 'Wall check', 120)
        numeric('FOV (px)', 'Radius', 165, 20, 250)
        numeric('Smooth', 'Smooth', 200, 1, 30)
        numeric('Distância (studs)', 'MaxDistance', 235, 25, 500)
        numeric('Ângulo (°)', 'MaxAngle', 270, 2, 25)
        numeric('Velocidade (°/s)', 'MaxSpeed', 305, 20, 180)
    elseif page == 'visual' then
        toggle('ESP', 'ESP', 0)
        toggle('ESPHighlight', 'Highlight', 40)
        toggle('ESPBox', 'Box', 80)
        toggle('ESPName', 'Nome', 120)
        toggle('ESPHealth', 'Vida', 160)
        toggle('ESPTeam', 'Team check', 200)
    elseif page == 'hud' then
        toggle('Crosshair', 'Crosshair', 0)
        cycle('CrossStyle', 'Estilo', 40, {Cross = '+', Dot = '•', X = '×'})
        cycle('CrossColor', 'Cor', 80, {White = 'Branco', Red = 'Vermelho', Green = 'Verde'})
        numeric('Tamanho', 'CrossSize', 122, 8, 40)
        toggle('ShowFOV', 'Círculo FOV', 155)
        numeric('Opacidade FOV (%)', 'FOVOpacity', 197, 10, 100)
        toggle('FPS', 'FPS', 230)
        toggle('FrameTime', 'Frame time', 270)
        cycle('FPSPosition', 'FPS', 310, {Right = 'Direita', Left = 'Esquerda'})
        area.CanvasSize = UDim2.fromOffset(0, 350)
    else
        cycle('MenuKey', 'Tecla do menu', 0)
        local reset = ui('TextButton', area, {
            Position = UDim2.fromOffset(0, 45), Size = UDim2.new(1, -6, 0, 35),
            Text = 'Restaurar padrões', TextColor3 = C.text, BackgroundColor3 = C.item,
            Font = Enum.Font.Code, TextSize = 12, BorderSizePixel = 0,
        })
        pageConnect(reset.Activated, function()
            for key, value in pairs(defaults) do state[key] = value end
            layout.x, layout.y = 35, 90
            clampPanel()
            renderPage('misc')
            saveConfig()
        end)
    end
end
for i, page in ipairs({'combat', 'visual', 'hud', 'misc'}) do
    local btn = ui('TextButton', tabs, {
        Position = UDim2.new((i - 1)/4, 2, 0, 0),
        Size = UDim2.new(1/4, -5, 1, 0), Text = page,
        TextColor3 = C.text, TextSize = 12, Font = Enum.Font.Code,
        BackgroundColor3 = C.item, BorderSizePixel = 0, AutoButtonColor = false,
    })
    tabButtons[page] = btn
    connect(btn.Activated, function() renderPage(page); saveConfig() end)
end
local hud
local function cleanup()
    if not alive then return end
    local focus = UIS:GetFocusedTextBox()
    if focus and focus:IsDescendantOf(area) then focus:ReleaseFocus() end
    alive = false
    saveConfig()
    disconnectAll(pageConnections)
    disconnectAll(connections)
    RunService:UnbindFromRenderStep('verko_flick_render')
    for _, h in pairs(highlights) do pcall(function() h:Destroy() end) end
    if hud then pcall(function() hud:Destroy() end) end
    pcall(function() gui:Destroy() end)
    table.clear(highlights)
    table.clear(overlays)
    if env.verko_flick_cleanup == cleanup then env.verko_flick_cleanup = nil end
end
env.verko_flick_cleanup = cleanup
configLabel = ui('TextLabel', panel, {
    Position = UDim2.new(0, 14, 1, -32), Size = UDim2.new(1, -110, 0, 26),
    Text = configStatus, Font = Enum.Font.Code, TextSize = 11,
    TextColor3 = C.mute, BackgroundTransparency = 1,
    TextXAlignment = Enum.TextXAlignment.Left,
})
local version = ui('TextLabel', panel, {
    Position = UDim2.new(1, -165, 1, -32), Size = UDim2.fromOffset(58, 26),
    Text = 'v1.0b', Font = Enum.Font.Code, TextSize = 11,
    TextColor3 = C.mute, BackgroundTransparency = 1,
    TextXAlignment = Enum.TextXAlignment.Right,
})
local close = ui('TextButton', panel, {
    Position = UDim2.new(1, -90, 1, -32), Size = UDim2.fromOffset(76, 25),
    Text = 'fechar', TextSize = 12, Font = Enum.Font.Code,
    TextColor3 = C.text, BackgroundColor3 = C.red, BorderSizePixel = 0,
})
connect(close.Activated, cleanup)
hud = ui('ScreenGui', parent, {
    Name = 'verko_flick_hud', IgnoreGuiInset = false, ResetOnSpawn = false,
    DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local fps = ui('TextLabel', hud, {
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12),
    Size = UDim2.fromOffset(104, 25), ZIndex = 10,
    Text = 'FPS: --', TextSize = 13, Font = Enum.Font.Code,
    TextColor3 = C.text, BackgroundColor3 = C.bg, BackgroundTransparency = .08,
    BorderSizePixel = 0, TextStrokeTransparency = .7,
})
ui('UIStroke', fps, {Color = C.red, Thickness = 1})
ui('UICorner', fps, {CornerRadius = UDim.new(0, 4)})
local ring = ui('Frame', gui, {
    AnchorPoint = Vector2.new(.5, .5), BackgroundTransparency = 1,
    BorderSizePixel = 0,
})
ui('UICorner', ring, { CornerRadius = UDim.new(1, 0) })
local ringStroke = ui('UIStroke', ring, { Color = C.red, Thickness = 1, Transparency = .35 })
local crossSymbols = {Cross = '+', Dot = '•', X = '×'}
local crossColors = {White = C.text, Red = Color3.fromRGB(230, 65, 75), Green = Color3.fromRGB(91, 220, 133)}
local cross = ui('TextLabel', gui, {
    AnchorPoint = Vector2.new(.5, .5), Size = UDim2.fromOffset(22, 22),
    Text = '+', TextSize = 20, Font = Enum.Font.Code,
    TextColor3 = C.text, BackgroundTransparency = 1,
})
local function opponent(p, checkTeam)
    if p == me then return false end
    if not checkTeam or me.Neutral or p.Neutral or not me.Team or not p.Team then return true end
    return p.Team ~= me.Team
end
local bodyParts = {'UpperTorso', 'Torso', 'LowerTorso', 'HumanoidRootPart'}
local function aimParts(ch)
    local parts = {}
    for _, name in ipairs(state.AimPart == 'Head' and {'Head'} or bodyParts) do
        local part = ch:FindFirstChild(name)
        if part and part:IsA('BasePart') then parts[#parts + 1] = part end
    end
    return parts
end
local function wallClear(cam, character, part)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = me.Character and { me.Character } or {}
    local hit = workspace:Raycast(cam.CFrame.Position, part.Position - cam.CFrame.Position, params)
    return not hit or hit.Instance:IsDescendantOf(character)
end
local function effectiveRadius(cam)
    return math.min(math.clamp(state.Radius, 20, 250),
        math.max(1, math.min(cam.ViewportSize.X, cam.ViewportSize.Y) * .28))
end
local function aimAngle(cam, part)
    local delta = part.Position - cam.CFrame.Position
    if delta.Magnitude < .01 or delta.Magnitude > state.MaxDistance then return nil end
    local angle = math.acos(math.clamp(cam.CFrame.LookVector:Dot(delta.Unit), -1, 1))
    if angle > math.rad(state.MaxAngle) then return nil end
    return angle
end
local function nearest(cam)
    local radius = effectiveRadius(cam)
    local chosen, smallest = nil, radius
    local middle = cam.ViewportSize * .5
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p.Character
        local hum = ch and ch:FindFirstChildOfClass('Humanoid')
        if opponent(p, state.Team) and ch and ch:IsDescendantOf(workspace) and hum and hum.Health > 0 then
            for _, part in ipairs(aimParts(ch)) do
                local point, onScreen = cam:WorldToViewportPoint(part.Position)
                local distance = (Vector2.new(point.X, point.Y) - middle).Magnitude
                if onScreen and point.Z > 0 and distance <= radius and aimAngle(cam, part)
                    and (not state.Wall or wallClear(cam, ch, part)) then
                    if distance < smallest then chosen, smallest = part, distance end
                    break -- Prefer chest/torso before alternate body parts.
                end
            end
        end
    end
    return chosen
end
local function clearESP(p)
    if highlights[p] then highlights[p]:Destroy(); highlights[p] = nil end
    if overlays[p] then overlays[p].frame:Destroy(); overlays[p] = nil end
end
local function makeOverlay(p)
    local frame = ui('Frame', espLayer, {
        Name = 'ESP_' .. p.UserId, BackgroundTransparency = 1,
        BorderSizePixel = 0, Visible = false, Active = false,
    })
    local border = ui('UIStroke', frame, {Color = C.red, Thickness = 1.5, Transparency = 0})
    local name = ui('TextLabel', frame, {
        Position = UDim2.new(.5, 0, 0, -18), AnchorPoint = Vector2.new(.5, 0),
        Size = UDim2.new(1, 100, 0, 16), Text = p.Name,
        TextColor3 = C.text, TextStrokeTransparency = .3, TextSize = 12,
        Font = Enum.Font.Code, BackgroundTransparency = 1,
    })
    local track = ui('Frame', frame, {
        Position = UDim2.fromOffset(-5, 0), Size = UDim2.new(0, 3, 1, 0),
        BorderSizePixel = 0, BackgroundColor3 = C.edge,
    })
    local health = ui('Frame', track, {
        AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 205, 125),
        BorderSizePixel = 0,
    })
    return {frame = frame, name = name, health = health, track = track, border = border}
end
local function refreshESP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= me then
            local ch = p.Character
            local hum = ch and ch:FindFirstChildOfClass('Humanoid')
            local active = state.ESP and opponent(p, state.ESPTeam) and ch
                and ch:IsDescendantOf(workspace) and hum and hum.Health > 0
            if not active then
                clearESP(p)
            else
                local marker = highlights[p]
                if state.ESPHighlight and (not marker or not marker.Parent or marker.Adornee ~= ch) then
                    if marker then marker:Destroy() end
                    marker = ui('Highlight', ch, {
                        Name = 'verko_flick_esp', Adornee = ch, Enabled = true,
                        FillColor = C.red, OutlineColor = C.text,
                        FillTransparency = .67, OutlineTransparency = 0,
                        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                    })
                    highlights[p] = marker
                elseif not state.ESPHighlight and marker then
                    marker:Destroy()
                    highlights[p] = nil
                end
                local useOverlay = state.ESPBox or state.ESPName or state.ESPHealth
                if useOverlay and not overlays[p] then
                    overlays[p] = makeOverlay(p)
                elseif not useOverlay and overlays[p] then
                    overlays[p].frame:Destroy()
                    overlays[p] = nil
                end
            end
        end
    end
end
local function renderESP(cam)
    for p, overlay in pairs(overlays) do
        local ch = p.Character
        local hum = ch and ch:FindFirstChildOfClass('Humanoid')
        overlay.frame.Visible = false
        if state.ESP and (state.ESPBox or state.ESPName or state.ESPHealth) and opponent(p, state.ESPTeam)
            and ch and hum and hum.Health > 0 then
            local cf, size = ch:GetBoundingBox()
            local center = cam:WorldToViewportPoint(cf.Position)
            if center.Z > 0 then
                local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
                local valid = true
                for _, x in ipairs({-1, 1}) do
                    for _, y in ipairs({-1, 1}) do
                        for _, z in ipairs({-1, 1}) do
                            local point = cam:WorldToViewportPoint(cf:PointToWorldSpace(
                                Vector3.new(size.X*x, size.Y*y, size.Z*z)*.5))
                            if point.Z <= .05 then
                                valid = false
                            else
                                minX, minY = math.min(minX, point.X), math.min(minY, point.Y)
                                maxX, maxY = math.max(maxX, point.X), math.max(maxY, point.Y)
                            end
                        end
                    end
                end
                local view = cam.ViewportSize
                if valid and maxX > 0 and maxY > 0 and minX < view.X and minY < view.Y then
                    overlay.frame.Position = UDim2.fromOffset(minX, minY)
                    overlay.frame.Size = UDim2.fromOffset(math.max(2, maxX-minX), math.max(2, maxY-minY))
                    overlay.border.Enabled = state.ESPBox
                    overlay.name.Visible = state.ESPName
                    overlay.track.Visible = state.ESPHealth
                    overlay.health.Size = UDim2.fromScale(1, math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1))
                    overlay.frame.Visible = true
                end
            end
        end
    end
end
local dragging, start, origin = false, nil, nil
connect(header.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging, start, origin = true, input.Position, panel.Position
    end
end)
connect(UIS.InputChanged, function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - start
        local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        if view then
            local x = math.clamp(origin.X.Offset + delta.X, 0, math.max(0, view.X - 340 * panelScale.Scale))
            local y = math.clamp(origin.Y.Offset + delta.Y, 0, math.max(0, view.Y - 470 * panelScale.Scale))
            layout.x, layout.y = x, y
            panel.Position = UDim2.fromOffset(x, y)
        end
    end
end)
connect(UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 and dragging then
        dragging = false
        saveConfig()
    end
end)
connect(UIS.InputBegan, function(input, captured)
    if not captured and not UIS:GetFocusedTextBox() and input.KeyCode == Enum.KeyCode[state.MenuKey] then
        panel.Visible = not panel.Visible
    end
end)
connect(Players.PlayerRemoving, function(p)
    clearESP(p)
end)
local elapsed, frames, espElapsed = 0, 0, 0
local lastView
local lastHudSignature
local lastWarnings = {}
local function guarded(name, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and (not lastWarnings[name] or os.clock() - lastWarnings[name] >= 5) then
        lastWarnings[name] = os.clock()
        warn('[verko/' .. name .. '] ' .. tostring(err))
    end
end
local function steer(cam, dt)
    if not state.Aim or not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        or UIS:GetFocusedTextBox() or dragging then return end
    local part = nearest(cam)
    if not part or not part.Parent then return end
    local angle = aimAngle(cam, part)
    if not angle or angle < .0001 then return end
    local current = cam.CFrame
    local direction = (part.Position - current.Position).Unit
    -- Rotate about the shortest arc; never translate the camera or reset its roll.
    local axis = current.LookVector:Cross(direction)
    if axis.Magnitude < .000001 then return end
    local step = math.min(angle, angle * (1 - math.exp(-dt * 25 / state.Smooth)),
        math.rad(state.MaxSpeed) * math.min(dt, .05))
    cam.CFrame = CFrame.new(current.Position) * CFrame.fromAxisAngle(axis.Unit, step) * current.Rotation
end
local function frame(dt)
    if not alive or not finite(dt) or dt <= 0 then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    if lastView ~= cam.ViewportSize then
        lastView = cam.ViewportSize
        clampPanel()
    end
    local middle = cam.ViewportSize * .5
    cross.Position = UDim2.fromOffset(middle.X, middle.Y)
    ring.Position = UDim2.fromOffset(middle.X, middle.Y)
    local radius = effectiveRadius(cam)
    ring.Size = UDim2.fromOffset(radius * 2, radius * 2)
    local hudSignature = table.concat({
        tostring(state.Crosshair), state.CrossStyle, state.CrossColor, tostring(state.CrossSize),
        tostring(state.ShowFOV), tostring(state.FOVOpacity), tostring(state.FPS),
        state.FPSPosition, tostring(state.FrameTime),
    }, '|')
    if hudSignature ~= lastHudSignature then
        cross.Visible = state.Crosshair
        cross.Text = crossSymbols[state.CrossStyle]
        cross.TextColor3 = crossColors[state.CrossColor]
        cross.TextSize = state.CrossSize
        cross.Size = UDim2.fromOffset(state.CrossSize + 6, state.CrossSize + 6)
        ring.Visible = state.ShowFOV
        ringStroke.Transparency = 1 - state.FOVOpacity / 100
        fps.Visible = state.FPS
        local right = state.FPSPosition == 'Right'
        fps.AnchorPoint = Vector2.new(right and 1 or 0, 0)
        fps.Position = UDim2.new(right and 1 or 0, right and -14 or 14, 0, 12)
        fps.Size = UDim2.fromOffset(state.FrameTime and 180 or 104, 25)
        lastHudSignature = hudSignature
    end
    elapsed, frames, espElapsed = elapsed + dt, frames + 1, espElapsed + dt
    if elapsed >= .5 then
        local count = math.floor(frames / elapsed + .5)
        fps.Text = state.FrameTime and string.format('%d FPS  |  %.1f ms', count, elapsed / math.max(1, frames) * 1000)
            or string.format('%d FPS', count)
        frames, elapsed = 0, 0
    end
    guarded('aim', steer, cam, dt)
    if espElapsed >= .1 then
        if state.ESP or next(highlights) or next(overlays) then guarded('esp-refresh', refreshESP) end
        espElapsed = 0
    end
    if next(overlays) then guarded('esp-render', renderESP, cam) end
end
RunService:UnbindFromRenderStep('verko_flick_render')
RunService:BindToRenderStep('verko_flick_render', Enum.RenderPriority.Camera.Value + 1, function(dt)
    guarded('render', frame, dt)
end)
renderPage(layout.page)
saveConfig()
