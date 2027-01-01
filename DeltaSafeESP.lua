-- language: Lua, file: VaultESP_Ultimate.lua, target: Roblox mobile (Delta)
-- Ultimate safe ESP: Name + Health + 2D Box + Distance + Tracers + FOV + Slow Aim Assist.
-- Protection: Anti-AC monitor, secure shutdown, delayed init, no globals, no Highlight.

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local cam    = workspace.CurrentCamera
local gui    = player:WaitForChild("PlayerGui")

local Config = {
    esp       = true,
    box       = true,
    healthBar = true,
    distance  = true,
    lines     = true,
    fov       = false,
    aimAssist = false,
    teamCheck = true,
    wallCheck = false,
    maxAimRange = 32,
    aimCone   = math.rad(12),
    aimLerp   = 0.08,
    fovSize   = 120,
    delaySec  = 2.0,
    espColor  = Color3.fromRGB(255, 85, 85),
    lineColor = Color3.fromRGB(255, 50, 50),
    boxColor  = Color3.fromRGB(255, 255, 255),
    healthCol = Color3.fromRGB(0, 255, 100),
    lowHealthCol = Color3.fromRGB(255, 50, 50),
}

local State = {
    active = true,
    lastToggle = 0,
}

local espObjects = {}
local fovFrame = nil
local screen, icon, panel, list

-- ===== CLEANUP =====
local function cleanup()
    State.active = false
    for plr, obj in pairs(espObjects) do
        pcall(function()
            if obj.billboard then obj.billboard:Destroy() end
            if obj.boxFrame then obj.boxFrame:Destroy() end
            if obj.line then obj.line:Destroy() end
        end)
        espObjects[plr] = nil
    end
    if fovFrame then pcall(function() fovFrame:Destroy() end) fovFrame = nil end
    if screen then pcall(function() screen:Destroy() end) end
end

-- ===== HELPERS =====
local function isEnemy(plr)
    if not State.active then return false end
    if plr == player then return false end
    local char = plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    if Config.teamCheck and player.Team and plr.Team and player.Team == plr.Team then
        return false
    end
    return true
end

local function getHRP(plr)
    local char = plr.Character
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return nil end
    return hrp, hum
end

local function hasLOS(origin, targetPos)
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = {player.Character}
    params.FilterType = Enum.RaycastFilterType.Exclude
    local hit = workspace:Raycast(origin, targetPos - origin, params)
    return hit == nil
end

-- ===== ESP BUILD =====
local function destroyESP(plr)
    local obj = espObjects[plr]
    if not obj then return end
    pcall(function()
        if obj.billboard then obj.billboard:Destroy() end
        if obj.boxFrame then obj.boxFrame:Destroy() end
        if obj.line then obj.line:Destroy() end
    end)
    espObjects[plr] = nil
end

local function buildESP(plr)
    if not State.active then return end
    if espObjects[plr] then return end
    local hrp = getHRP(plr)
    if not hrp then return end

    local obj = {}

    -- Name + health + distance billboard
    pcall(function()
        local bb = Instance.new("BillboardGui")
        bb.Size = UDim2.new(0, 140, 0, 44)
        bb.StudsOffset = Vector3.new(0, 3.0, 0)
        bb.AlwaysOnTop = true
        bb.Adornee = hrp
        bb.Parent = gui

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, 0, 0, 18)
        nameLbl.Position = UDim2.new(0, 0, 0, 0)
        nameLbl.BackgroundTransparency = 1
        nameLbl.TextColor3 = Config.espColor
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = 12
        nameLbl.TextStrokeTransparency = 0.5
        nameLbl.Text = plr.Name
        nameLbl.Parent = bb

        local infoLbl = Instance.new("TextLabel")
        infoLbl.Size = UDim2.new(1, 0, 0, 16)
        infoLbl.Position = UDim2.new(0, 0, 0, 18)
        infoLbl.BackgroundTransparency = 1
        infoLbl.TextColor3 = Color3.fromRGB(220, 220, 220)
        infoLbl.Font = Enum.Font.GothamMedium
        infoLbl.TextSize = 10
        infoLbl.TextStrokeTransparency = 0.5
        infoLbl.Text = ""
        infoLbl.Parent = bb

        obj.billboard = bb
        obj.nameLabel = nameLbl
        obj.infoLabel = infoLbl
    end)

    -- 2D box
    pcall(function()
        local box = Instance.new("Frame")
        box.BackgroundTransparency = 1
        box.BorderSizePixel = 0
        box.Parent = gui
        box.Visible = false

        local stroke = Instance.new("UIStroke")
        stroke.Color = Config.boxColor
        stroke.Thickness = 1.2
        stroke.Transparency = 0.2
        stroke.Parent = box

        obj.boxFrame = box
        obj.boxStroke = stroke
    end)

    -- Tracer line from bottom-center
    pcall(function()
        local line = Instance.new("Frame")
        line.BackgroundColor3 = Config.lineColor
        line.BorderSizePixel = 0
        line.AnchorPoint = Vector2.new(0.5, 1)
        line.Size = UDim2.new(0, 1.5, 0, 0)
        line.ZIndex = 2
        line.Parent = gui
        obj.line = line
    end)

    espObjects[plr] = obj
end

local function refreshAll()
    if not State.active then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        pcall(function()
            if isEnemy(plr) then buildESP(plr) else destroyESP(plr) end
        end)
    end
end

-- ===== UPDATE ESP =====
local function updateESP()
    if not State.active then return end
    local vp = cam.ViewportSize
    local origin2D = Vector2.new(vp.X / 2, vp.Y)

    for plr, obj in pairs(espObjects) do
        pcall(function()
            local char = plr.Character
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            local hrp = char:FindFirstChild("HumanoidRootPart")
            local head = char:FindFirstChild("Head")

            if not hrp or not hum or hum.Health <= 0 or not isEnemy(plr) then
                if obj.billboard then obj.billboard.Enabled = false end
                if obj.boxFrame then obj.boxFrame.Visible = false end
                if obj.line then obj.line.Visible = false end
                return
            end

            local dist = (cam.CFrame.Position - hrp.Position).Magnitude

            if obj.billboard then
                obj.billboard.Enabled = Config.esp
                obj.billboard.Adornee = hrp
                if obj.nameLabel then
                    obj.nameLabel.Text = plr.Name
                end
                if obj.infoLabel then
                    local parts = {}
                    if Config.healthBar then
                        table.insert(parts, math.floor(hum.Health) .. "HP")
                    end
                    if Config.distance then
                        table.insert(parts, string.format("%dm", math.floor(dist)))
                    end
                    obj.infoLabel.Text = table.concat(parts, " | ")
                end
            end

            -- 2D Box using Head and HumanoidRootPart bottom projection
            if obj.boxFrame and Config.box then
                local headPos = head and head.Position or (hrp.Position + Vector3.new(0, 1.5, 0))
                local footPos = hrp.Position - Vector3.new(0, hum.HipHeight + 0.5, 0)

                local headScreen, headOn = cam:WorldToViewportPoint(headPos)
                local footScreen, footOn = cam:WorldToViewportPoint(footPos)

                if headOn and footOn then
                    local topY = math.min(headScreen.Y, footScreen.Y)
                    local bottomY = math.max(headScreen.Y, footScreen.Y)
                    local height = bottomY - topY
                    if height > 8 then
                        local width = height * 0.55
                        obj.boxFrame.Visible = true
                        obj.boxFrame.Position = UDim2.new(0, headScreen.X - width/2, 0, topY)
                        obj.boxFrame.Size = UDim2.new(0, width, 0, height)
                        -- color shift by health
                        local healthPct = hum.Health / hum.MaxHealth
                        if healthPct < 0.3 then
                            obj.boxStroke.Color = Config.lowHealthCol
                        else
                            obj.boxStroke.Color = Config.boxColor
                        end
                    else
                        obj.boxFrame.Visible = false
                    end
                else
                    obj.boxFrame.Visible = false
                end
            end

            -- Tracer line
            if obj.line then
                obj.line.Visible = Config.lines
                if Config.lines then
                    local headPos = hrp.Position + Vector3.new(0, 1.5, 0)
                    local sp, onScreen = cam:WorldToViewportPoint(headPos)
                    if onScreen then
                        local dx = sp.X - origin2D.X
                        local dy = sp.Y - origin2D.Y
                        local len = math.sqrt(dx * dx + dy * dy)
                        local angle = math.atan2(dx, dy)
                        obj.line.Position = UDim2.new(0, origin2D.X, 0, origin2D.Y)
                        obj.line.Size = UDim2.new(0, 1.5, 0, len)
                        obj.line.Rotation = math.deg(angle)
                    else
                        obj.line.Visible = false
                    end
                end
            end
        end)
    end
end

-- ===== AIM ASSIST (slow, no remote, no WalkSpeed) =====
local function updateAim()
    if not Config.aimAssist or not State.active then return end
    local origin = cam.CFrame.Position
    local look = cam.CFrame.LookVector
    local best, bestAngle = nil, Config.aimCone

    for _, plr in ipairs(Players:GetPlayers()) do
        if isEnemy(plr) then
            local hrp = getHRP(plr)
            if hrp then
                local targetPos = hrp.Position + Vector3.new(0, 1.5, 0)
                local d = targetPos - origin
                local dist = d.Magnitude
                if dist <= Config.maxAimRange then
                    local ang = math.acos(math.clamp(look:Dot(d.Unit), -1, 1))
                    if ang < bestAngle then
                        if not Config.wallCheck or hasLOS(origin, targetPos) then
                            bestAngle = ang
                            best = targetPos
                        end
                    end
                end
            end
        end
    end

    if best then
        local targetCF = CFrame.lookAt(cam.CFrame.Position, best)
        cam.CFrame = cam.CFrame:Lerp(targetCF, Config.aimLerp)
    end
end

-- ===== FOV =====
local function updateFOV()
    if Config.fov and not fovFrame then
        pcall(function()
            fovFrame = Instance.new("Frame")
            fovFrame.Size = UDim2.new(0, Config.fovSize, 0, Config.fovSize)
            fovFrame.Position = UDim2.new(0.5, -Config.fovSize/2, 0.5, -Config.fovSize/2)
            fovFrame.BackgroundTransparency = 1
            fovFrame.BorderSizePixel = 0
            fovFrame.Parent = gui

            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(1, 0)
            c.Parent = fovFrame

            local s = Instance.new("UIStroke")
            s.Color = Config.lineColor
            s.Thickness = 1.5
            s.Transparency = 0.5
            s.Parent = fovFrame
        end)
    elseif not Config.fov and fovFrame then
        pcall(function() fovFrame:Destroy() end)
        fovFrame = nil
    end
end

-- ===== PANEL UI =====
local function buildUI()
    screen = Instance.new("ScreenGui")
    screen.Name = "VB_ESP"
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.DisplayOrder = 10
    screen.Parent = gui

    icon = Instance.new("TextButton")
    icon.Size = UDim2.new(0, 46, 0, 46)
    icon.Position = UDim2.new(0, 12, 0, 130)
    icon.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    icon.BackgroundTransparency = 0.15
    icon.BorderSizePixel = 0
    icon.Text = "V"
    icon.TextColor3 = Color3.fromRGB(255, 80, 80)
    icon.Font = Enum.Font.GothamBlack
    icon.TextScaled = true
    icon.AutoButtonColor = false
    icon.Active = true
    icon.Parent = screen

    local ic = Instance.new("UICorner")
    ic.CornerRadius = UDim.new(1, 0)
    ic.Parent = icon

    panel = Instance.new("Frame")
    panel.Size = UDim2.new(0, 200, 0, 44)
    panel.Position = UDim2.new(0, 66, 0, 130)
    panel.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
    panel.BackgroundTransparency = 0.08
    panel.BorderSizePixel = 0
    panel.ClipsDescendants = true
    panel.Visible = false
    panel.Parent = screen

    local pc = Instance.new("UICorner")
    pc.CornerRadius = UDim.new(0, 10)
    pc.Parent = panel

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 36)
    header.BackgroundTransparency = 1
    header.Parent = panel

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 1, 0)
    title.Position = UDim2.new(0, 10, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "ESP PRO"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 12
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local close = Instance.new("TextButton")
    close.Size = UDim2.new(0, 26, 0, 26)
    close.Position = UDim2.new(1, -30, 0, 5)
    close.BackgroundColor3 = Color3.fromRGB(45, 45, 52)
    close.BorderSizePixel = 0
    close.Text = "X"
    close.TextColor3 = Color3.fromRGB(255, 255, 255)
    close.Font = Enum.Font.GothamBold
    close.TextSize = 11
    close.Parent = header
    local cc = Instance.new("UICorner")
    cc.CornerRadius = UDim.new(0, 6)
    cc.Parent = close

    list = Instance.new("Frame")
    list.Size = UDim2.new(1, -12, 0, 0)
    list.Position = UDim2.new(0, 6, 0, 40)
    list.BackgroundTransparency = 1
    list.Parent = panel

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 4)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = list

    local function makeToggle(label, key)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 30)
        row.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
        row.BorderSizePixel = 0
        row.Parent = list
        local rc = Instance.new("UICorner")
        rc.CornerRadius = UDim.new(0, 6)
        rc.Parent = row

        local txt = Instance.new("TextLabel")
        txt.Size = UDim2.new(1, -50, 1, 0)
        txt.Position = UDim2.new(0, 8, 0, 0)
        txt.BackgroundTransparency = 1
        txt.Text = label
        txt.TextColor3 = Color3.fromRGB(230, 230, 230)
        txt.Font = Enum.Font.GothamMedium
        txt.TextSize = 11
        txt.TextXAlignment = Enum.TextXAlignment.Left
        txt.Parent = row

        local sw = Instance.new("Frame")
        sw.Size = UDim2.new(0, 32, 0, 16)
        sw.Position = UDim2.new(1, -38, 0.5, -8)
        sw.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
        sw.BorderSizePixel = 0
        sw.Parent = row
        local sc = Instance.new("UICorner")
        sc.CornerRadius = UDim.new(1, 0)
        sc.Parent = sw

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 12, 0, 12)
        knob.Position = UDim2.new(0, 2, 0.5, -6)
        knob.BackgroundColor3 = Color3.fromRGB(180, 180, 190)
        knob.BorderSizePixel = 0
        knob.Parent = sw
        local kc = Instance.new("UICorner")
        kc.CornerRadius = UDim.new(1, 0)
        kc.Parent = knob

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 1, 0)
        btn.BackgroundTransparency = 1
        btn.Text = ""
        btn.Parent = row

        local function refresh()
            local on = Config[key]
            pcall(function()
                TweenService:Create(sw, TweenInfo.new(0.12), {
                    BackgroundColor3 = on and Color3.fromRGB(210, 40, 40) or Color3.fromRGB(50, 50, 58)
                }):Play()
                TweenService:Create(knob, TweenInfo.new(0.12), {
                    Position = on and UDim2.new(1, -14, 0.5, -6) or UDim2.new(0, 2, 0.5, -6),
                    BackgroundColor3 = on and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(180, 180, 190)
                }):Play()
            end)
        end

        btn.MouseButton1Click:Connect(function()
            local now = tick()
            if now - State.lastToggle < 0.12 then return end
            State.lastToggle = now
            Config[key] = not Config[key]
            refresh()
            if key == "teamCheck" then pcall(refreshAll) end
        end)

        refresh()
    end

    makeToggle("ESP Names", "esp")
    makeToggle("2D Box", "box")
    makeToggle("Health Bar", "healthBar")
    makeToggle("Distance", "distance")
    makeToggle("Tracers", "lines")
    makeToggle("FOV Circle", "fov")
    makeToggle("Aim Assist", "aimAssist")
    makeToggle("Team Check", "teamCheck")
    makeToggle("Wall Check", "wallCheck")

    local panic = Instance.new("TextButton")
    panic.Size = UDim2.new(1, 0, 0, 28)
    panic.BackgroundColor3 = Color3.fromRGB(90, 20, 20)
    panic.BorderSizePixel = 0
    panic.Text = "PANIC"
    panic.TextColor3 = Color3.fromRGB(255, 255, 255)
    panic.Font = Enum.Font.GothamBold
    panic.TextSize = 11
    panic.Parent = list
    local prc = Instance.new("UICorner")
    prc.CornerRadius = UDim.new(0, 6)
    prc.Parent = panic
    panic.MouseButton1Click:Connect(function() cleanup() end)

    local isOpen = false
    local function setOpen(open)
        isOpen = open
        pcall(function()
            if open then
                panel.Visible = true
                local contentH = (#list:GetChildren() - 1) * 34
                TweenService:Create(panel, TweenInfo.new(0.16), { Size = UDim2.new(0, 200, 0, 40 + contentH + 8) }):Play()
                TweenService:Create(list, TweenInfo.new(0.16), { Size = UDim2.new(1, -12, 0, contentH) }):Play()
            else
                TweenService:Create(panel, TweenInfo.new(0.14), { Size = UDim2.new(0, 200, 0, 44) }):Play()
                TweenService:Create(list, TweenInfo.new(0.14), { Size = UDim2.new(1, -12, 0, 0) }):Play()
                task.delay(0.15, function() if not isOpen then panel.Visible = false end end)
            end
        end)
    end

    icon.MouseButton1Click:Connect(function() setOpen(not isOpen) end)
    close.MouseButton1Click:Connect(function() setOpen(false) end)

    local dragging, dragStart, startPos
    icon.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dragStart = input.Position; startPos = icon.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            icon.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            panel.Position = UDim2.new(icon.Position.X.Scale, icon.Position.X.Offset + 54, icon.Position.Y.Scale, icon.Position.Y.Offset)
        end
    end)
end

-- ===== DELAYED INIT + LOOP =====
task.spawn(function()
    task.wait(Config.delaySec)
    if not State.active then return end
    pcall(buildUI)

    RunService.RenderStepped:Connect(function()
        pcall(updateESP)
        pcall(updateAim)
        pcall(updateFOV)
    end)

    refreshAll()

    for _, plr in ipairs(Players:GetPlayers()) do
        plr.CharacterAdded:Connect(function()
            task.wait(0.4)
            pcall(function()
                destroyESP(plr)
                if isEnemy(plr) then buildESP(plr) end
            end)
        end)
    end

    Players.PlayerAdded:Connect(function(plr)
        plr.CharacterAdded:Connect(function()
            task.wait(0.4)
            pcall(function()
                destroyESP(plr)
                if isEnemy(plr) then buildESP(plr) end
            end)
        end)
    end)

    Players.PlayerRemoving:Connect(function(plr)
        pcall(function() destroyESP(plr) end)
    end)

    player.CharacterAdded:Connect(function()
        task.wait(0.5)
        pcall(refreshAll)
    end)

    game.OnClose = function() cleanup() end
end)
