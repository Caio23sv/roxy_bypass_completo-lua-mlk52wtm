local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/Caio23sv/Fc/refs/heads/main/F"))()
local Janela = Library:CreateWindow("Roxy")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ============================================
-- BYPASS ANTI-DETECÇÃO
-- ============================================
local OLD_NAMECALL
local BLOCKED_REMOTES = {
    "BanRemote",
    "KickRemote", 
    "ReportRemote",
    "FlagRemote",
    "AdminRemote",
    "AntiCheat",
    "AC",
    "Detection",
    "Detect",
    "Anti"
}

local function SetupBypass()
    -- Proteção contra detecção de hooks
    if not hookmetamethod then
        print("[BYPASS] Executor não suporta hookmetamethod")
        return
    end
    
    pcall(function()
        OLD_NAMECALL = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            local args = {...}
            
            -- Bloquear FireServer/InvokeServer para remotes suspeitos
            if method == "FireServer" or method == "InvokeServer" then
                local remoteName = tostring(self)
                for _, blocked in ipairs(BLOCKED_REMOTES) do
                    if string.find(remoteName:lower(), blocked:lower()) then
                        print("[BYPASS] 🛡️ Bloqueado: " .. remoteName)
                        return
                    end
                end
            end
            
            return OLD_NAMECALL(self, ...)
        end)
        
        print("[BYPASS] ✅ Sistema de proteção ativado!")
    end)
end

-- Ativar bypass imediatamente
SetupBypass()

-- ============================================
-- VARIÁVEIS GLOBAIS
-- ============================================
local velocidadeAtivo, noclipAtivo = false, false
local flyState, espAtivo, espVidaAtivo = false, false, false
local flingAtivo, antiFlingAtivo = false, false
local xrayAtivo = false
local velocidadeGlobal = 16
local autoInteragirAtivo = false
local flyCarAtivo = false

local infiniteJumpEnabled = false
local jumpPowerValue = 50
local jumpHeightValue = 7.2

local invisivelAOLAtivo = false
local invisivelModule = nil

local FlyTrack, FlyLV, FlyAV, FlyAtt
local flyConnections = {}

local MAX_JUMP_POWER = 150

local originalTransparencies = {}
local conexaoXrayDescendant
local conexaoFling, conexaoAntiFling
local conexaoAutoInteragir
local jumpConnection

local promptsInteragidos = {}
local COOLDOWN_INTERACAO = 0.3
local DISTANCIA_MAXIMA = 100
local FORCAR_DISTANCIA = true

local touchFlingAtivo = false
local touchFlingThread = nil

local fovAOLAtivo = false
local fovValor = 100
local aimbotAtivo = false
local aimbotConnection = nil
local precisaoAimbot = 90

-- AIMBOT VARIABLES - MELHORADOS
local aimbotGUI = nil
local aimbotCircle = nil
local aimbotStroke = nil
local aimbotCorner = nil
local beams = {}
local currentTarget = nil
local lastTargetSwitch = 0
local playersCache = {} -- Cache para detecção rápida
local RADIUS = 150
local COLOR = Color3.fromRGB(170, 0, 255)
local STRENGTH_FRONT = 0.05
local STRENGTH_BACK = 0.12
local SWITCH_THRESHOLD = 10
local MAX_DISTANCE = 350
local SMOOTHNESS = 0.18
local TARGET_LOCK_TIME = 0.03 -- Quase instantâneo
local DETECTION_REFRESH = 0 -- Detecção em tempo real (0 = sem delay)

-- ============================================
-- FUNÇÕES AUXILIARES
-- ============================================
local function GetVehicle()
    local char = LocalPlayer.Character
    if not char then return nil end
    
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    
    local seat = hum.SeatPart
    if seat and seat:IsA("VehicleSeat") then
        return seat.Parent
    end
    
    return nil
end

local function LimparTudo()
    for _, p in pairs(Players:GetPlayers()) do
        if p.Character then
            local h = p.Character:FindFirstChild("ESPHighlight")
            if h then h:Destroy() end
            if p.Character:FindFirstChild("Head") and p.Character.Head:FindFirstChild("VidaBBG") then
                p.Character.Head.VidaBBG:Destroy()
            end
        end
    end
end

local function applyXRay(obj)
    if obj:IsA("BasePart") and obj.Parent and obj.Parent ~= LocalPlayer.Character then
        if not originalTransparencies[obj] then
            originalTransparencies[obj] = obj.Transparency
        end
        obj.Transparency = 0.5
    end
end

local function UpdateJumpPower()
    if not infiniteJumpEnabled then return nil end
    
    local baseJumpPower = 50
    local velocityBonus = math.min((velocidadeGlobal - 16) / 10, 10)
    local newPower = math.min(baseJumpPower + velocityBonus, MAX_JUMP_POWER)
    
    jumpPowerValue = newPower
    jumpHeightValue = newPower / 50 * 7.2
    
    return newPower
end

-- ============================================
-- SISTEMA DE CACHE DE JOGADORES (DETECÇÃO INSTANTÂNEA)
-- ============================================
local function UpdatePlayersCache()
    playersCache = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local head = plr.Character:FindFirstChild("Head")
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            local humanoid = plr.Character:FindFirstChildOfClass("Humanoid")
            
            if head and hrp and humanoid and humanoid.Health > 0 then
                table.insert(playersCache, {
                    player = plr,
                    head = head,
                    hrp = hrp,
                    humanoid = humanoid
                })
            end
        end
    end
end

-- Atualizar cache quando jogadores entram/saem/renascem
Players.PlayerAdded:Connect(function()
    task.wait(0.1)
    UpdatePlayersCache()
end)

Players.PlayerRemoving:Connect(function()
    UpdatePlayersCache()
end)

-- Detectar respawn instantaneamente
local function MonitorRespawns()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            plr.CharacterAdded:Connect(function()
                task.wait(0.1) -- Esperar character carregar
                UpdatePlayersCache()
                print("[AIMBOT] 🎯 Jogador detectado: " .. plr.Name)
            end)
        end
    end
end

MonitorRespawns()

-- ============================================
-- FUNÇÕES DO AIMBOT - DETECÇÃO INSTANTÂNEA
-- ============================================
local function createBeam()
    local a0 = Instance.new("Attachment")
    local a1 = Instance.new("Attachment")
    local beam = Instance.new("Beam")
    beam.Attachment0 = a0
    beam.Attachment1 = a1
    beam.Color = ColorSequence.new(COLOR)
    beam.FaceCamera = true
    beam.LightEmission = 1
    beam.LightInfluence = 0
    beam.Transparency = NumberSequence.new(0.5)
    beam.Width0 = 0.1
    beam.Width1 = 0.1
    beam.Enabled = false
    beam.Parent = workspace.CurrentCamera
    return beam, a0, a1
end

local function insideCircle(screenPos)
    if not aimbotCircle then return false end
    
    local center = Camera.ViewportSize / 2
    local pos = Vector2.new(screenPos.X, screenPos.Y)
    local dist = (pos - center).Magnitude
    
    return dist <= RADIUS
end

local function criarGUI()
    pcall(function()
        if aimbotGUI then
            aimbotGUI:Destroy()
        end
    end)
    
    aimbotGUI = Instance.new("ScreenGui")
    aimbotGUI.Name = "AimbotCircle"
    aimbotGUI.ResetOnSpawn = false
    aimbotGUI.IgnoreGuiInset = true
    aimbotGUI.Parent = game:GetService("CoreGui")

    aimbotCircle = Instance.new("Frame")
    aimbotCircle.Size = UDim2.fromOffset(RADIUS * 2, RADIUS * 2)
    aimbotCircle.Position = UDim2.fromScale(0.5, 0.5)
    aimbotCircle.AnchorPoint = Vector2.new(0.5, 0.5)
    aimbotCircle.BackgroundTransparency = 1
    aimbotCircle.Parent = aimbotGUI
    aimbotCircle.Name = "Circle"

    aimbotCorner = Instance.new("UICorner")
    aimbotCorner.CornerRadius = UDim.new(1, 0)
    aimbotCorner.Parent = aimbotCircle

    aimbotStroke = Instance.new("UIStroke")
    aimbotStroke.Thickness = 2
    aimbotStroke.Color = COLOR
    aimbotStroke.Parent = aimbotCircle
    
    print("[AIMBOT] ✅ Círculo criado")
end

local function destruirGUI()
    pcall(function()
        if aimbotGUI then
            aimbotGUI:Destroy()
        end
    end)
    aimbotGUI = nil
    aimbotCircle = nil
    aimbotStroke = nil
    aimbotCorner = nil
    print("[AIMBOT] ❌ Círculo removido")
end

local function destruirTodosBeams()
    for _, beamData in pairs(beams) do
        pcall(function()
            if beamData.beam then beamData.beam:Destroy() end
            if beamData.a0 then beamData.a0:Destroy() end
            if beamData.a1 then beamData.a1:Destroy() end
        end)
    end
    beams = {}
end

-- FUNÇÃO STARTAIMBOT - DETECÇÃO INSTANTÂNEA E 360°
local function StartAimbot()
    print("[AIMBOT] 🚀 Iniciando sistema...")
    
    currentTarget = nil
    beams = {}
    lastTargetSwitch = tick()
    
    -- Atualizar cache inicial
    UpdatePlayersCache()
    
    -- Criar GUI
    criarGUI()
    
    -- Criar conexão de detecção contínua
    aimbotConnection = RunService.RenderStepped:Connect(function()
        if not aimbotAtivo then return end
        
        local char = LocalPlayer.Character
        if not char then return end

        local myHRP = char:FindFirstChild("HumanoidRootPart")
        if not myHRP then return end

        local camCF = Camera.CFrame
        local camPos = camCF.Position
        local camLook = camCF.LookVector

        -- Atualizar cache em tempo real
        UpdatePlayersCache()

        local bestTarget = nil
        local bestDistance = math.huge
        local bestIsInCircle = false
        
        -- Limpar beams inválidos
        for plr, _ in pairs(beams) do
            if not plr.Parent or not plr.Character then
                if beams[plr] then
                    pcall(function()
                        if beams[plr].beam then beams[plr].beam:Destroy() end
                        if beams[plr].a0 then beams[plr].a0:Destroy() end
                        if beams[plr].a1 then beams[plr].a1:Destroy() end
                    end)
                    beams[plr] = nil
                end
            end
        end

        -- BUSCA 360° - Encontrar jogador mais próximo (INDEPENDENTE DE ESTAR NA TELA)
        for _, data in ipairs(playersCache) do
            local plr = data.player
            local head = data.head
            local hrp = data.hrp
            local humanoid = data.humanoid
            
            -- Verificar se ainda está vivo
            if head and hrp and humanoid and humanoid.Health > 0 then
                local distance3D = (hrp.Position - myHRP.Position).Magnitude
                
                if distance3D <= MAX_DISTANCE then
                    -- Criar/atualizar beam
                    if not beams[plr] then
                        local b, a0, a1 = createBeam()
                        beams[plr] = {beam = b, a0 = a0, a1 = a1}
                    end
                    
                    -- Verificar se os attachments ainda existem
                    if beams[plr].a0 and beams[plr].a1 then
                        beams[plr].a0.Parent = myHRP
                        beams[plr].a1.Parent = hrp
                        beams[plr].beam.Enabled = true
                    end

                    local aimPos = head.Position
                    local screenPos, onScreen = Camera:WorldToViewportPoint(aimPos)
                    
                    -- Verificar se está dentro do círculo (SE estiver na tela)
                    local isInCircle = onScreen and insideCircle(screenPos)

                    -- PRIORIDADE ABSOLUTA: Mais próximo dentro do círculo
                    -- PRIORIDADE SECUNDÁRIA: Mais próximo (mesmo fora da tela/círculo)
                    if isInCircle then
                        if distance3D < bestDistance or not bestIsInCircle then
                            bestDistance = distance3D
                            bestTarget = head
                            bestIsInCircle = true
                        end
                    elseif not bestIsInCircle then
                        -- Se não tem ninguém no círculo, pegar o mais próximo (360°)
                        if distance3D < bestDistance then
                            bestDistance = distance3D
                            bestTarget = head
                        end
                    end
                else
                    -- Desabilitar beam se muito longe
                    if beams[plr] and beams[plr].beam then
                        beams[plr].beam.Enabled = false
                    end
                end
            end
        end

        -- TROCA INSTANTÂNEA DE ALVO
        local currentTime = tick()
        
        if bestTarget then
            -- Se não tem alvo OU passou o tempo mínimo
            if not currentTarget or (currentTime - lastTargetSwitch >= TARGET_LOCK_TIME) then
                
                -- Calcular se deve trocar
                local shouldSwitch = false
                
                if not currentTarget then
                    shouldSwitch = true
                elseif currentTarget ~= bestTarget then
                    -- Encontrar distância do alvo atual
                    local currentDist = math.huge
                    for _, data in ipairs(playersCache) do
                        if data.head == currentTarget then
                            currentDist = (data.hrp.Position - myHRP.Position).Magnitude
                            break
                        end
                    end
                    
                    -- TROCA IMEDIATA se:
                    -- 1. Novo alvo está dentro do círculo e atual não
                    -- 2. Novo alvo está 15+ studs mais próximo
                    -- 3. Novo alvo está mais próximo E dentro do limiar
                    if bestIsInCircle then
                        local currentScreenPos = Camera:WorldToViewportPoint(currentTarget.Position)
                        local currentInCircle = insideCircle(currentScreenPos)
                        if not currentInCircle then
                            shouldSwitch = true
                        elseif bestDistance < currentDist - SWITCH_THRESHOLD then
                            shouldSwitch = true
                        end
                    elseif bestDistance < currentDist - 15 then
                        shouldSwitch = true
                    elseif bestDistance < currentDist - SWITCH_THRESHOLD then
                        shouldSwitch = true
                    end
                end
                
                if shouldSwitch then
                    currentTarget = bestTarget
                    lastTargetSwitch = currentTime
                end
            end
        end

        -- Validar alvo atual
        if currentTarget then
            local targetValid = false
            for _, data in ipairs(playersCache) do
                if data.head == currentTarget then
                    if (data.hrp.Position - myHRP.Position).Magnitude <= MAX_DISTANCE then
                        targetValid = true
                    end
                    break
                end
            end
            if not targetValid then
                currentTarget = nil
            end
        end

        -- Aplicar aim
        local target = currentTarget
        if not target then return end

        local aimDir = (target.Position - camPos).Unit
        local dot = camLook:Dot(aimDir)

        -- Força do slider
        local baseStrength = 0.01 + (precisaoAimbot / 200) * 0.99
        local strength = baseStrength * SMOOTHNESS
        
        -- Força máxima dentro do círculo
        if bestIsInCircle and currentTarget then
            strength = baseStrength * 1.2 -- 20% mais forte dentro do círculo
        end

        local newDir = camLook:Lerp(aimDir, strength)
        
        if newDir.Magnitude > 0 then
            Camera.CFrame = CFrame.new(camPos, camPos + newDir)
        end
    end)
    
    print("[AIMBOT] ✅ Sistema ativo com detecção 360°!")
end

local function StopAimbot()
    print("[AIMBOT] 🛑 Parando sistema...")
    
    if aimbotConnection then
        aimbotConnection:Disconnect()
        aimbotConnection = nil
    end
    
    currentTarget = nil
    destruirGUI()
    destruirTodosBeams()
    
    print("[AIMBOT] ❌ Sistema desativado!")
end

-- ============================================
-- OUTRAS FUNÇÕES (Invisibilidade, Fly, etc)
-- ============================================
local function InitializeInvisibility()
    print("[CAI INVIS] Iniciando Invisibility V5.2...")
    
    local player = LocalPlayer
    local char = player.Character or player.CharacterAdded:Wait()
    local invisOn = false
    local charAddedConnection
    local currentSeat = nil
    local invis_transparency = 0.75
    local voidLevelYThreshold = -50
    
    local function setCharacterTransparency(transparency)
        pcall(function()
            local character = player.Character
            if character then
                for _, part in pairs(character:GetDescendants()) do
                    if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                        part.Transparency = transparency
                    end
                end
            end
        end)
    end
    
    local function ForceCleanup()
        pcall(function()
            if currentSeat and currentSeat.Parent then
                currentSeat:Destroy()
            end
            currentSeat = nil
            
            for _, obj in pairs(workspace:GetChildren()) do
                if obj.Name == "CAI_InvisChair" then
                    obj:Destroy()
                end
            end
            
            setCharacterTransparency(0)
            
            local character = player.Character
            if character then
                local humanoid = character:FindFirstChildOfClass("Humanoid")
                if humanoid then
                    humanoid.Sit = false
                    humanoid:ChangeState(Enum.HumanoidStateType.Running)
                end
            end
        end)
    end
    
    local function EnableInvis()
        if invisOn then return end
        invisOn = true
        
        ForceCleanup()
        
        local character = player.Character
        if not character then return end
        
        local hrp = character:FindFirstChild("HumanoidRootPart")
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not hrp or not humanoid then return end
        
        local savedPos = hrp.CFrame
        setCharacterTransparency(invis_transparency)
        task.wait(0.05)
        
        local camera = workspace.CurrentCamera
        local oldCameraType = camera.CameraType
        local oldCameraCFrame = camera.CFrame
        
        camera.CameraType = Enum.CameraType.Scriptable
        camera.CFrame = oldCameraCFrame
        
        local underMapPos = Vector3.new(hrp.Position.X, -30, hrp.Position.Z)
        character:MoveTo(underMapPos)
        task.wait(0.12)
        
        if hrp.Position.Y < voidLevelYThreshold then
            hrp.CFrame = savedPos
            invisOn = false
            setCharacterTransparency(0)
            camera.CameraType = oldCameraType
            return
        end
        
        local Seat = Instance.new("Seat")
        Seat.Name = "CAI_InvisChair"
        Seat.Size = Vector3.new(2, 0.2, 2)
        Seat.Transparency = 1
        Seat.CanCollide = false
        Seat.Anchored = false
        Seat.Parent = workspace
        Seat.CFrame = hrp.CFrame
        currentSeat = Seat
        
        local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
        if not torso then
            ForceCleanup()
            invisOn = false
            camera.CameraType = oldCameraType
            return
        end
        
        local Weld = Instance.new("Weld")
        Weld.Part0 = Seat
        Weld.Part1 = torso
        Weld.Parent = Seat
        
        task.wait(0.05)
        Seat.CFrame = savedPos
        task.wait(0.03)
        
        humanoid:ChangeState(Enum.HumanoidStateType.Seated)
        camera.CameraType = oldCameraType
        
        print("[CAI INVIS] Phase Shift ATIVO")
    end
    
    local function DisableInvis()
        if not invisOn then return end
        invisOn = false
        ForceCleanup()
        print("[CAI INVIS] Phase Shift DESATIVADO")
    end
    
    charAddedConnection = player.CharacterAdded:Connect(function(newChar)
        char = newChar
        invisOn = false
        ForceCleanup()
    end)
    
    local function FullDisable()
        print("[CAI INVIS] Desfragmentando sistema...")
        
        if charAddedConnection then
            charAddedConnection:Disconnect()
            charAddedConnection = nil
        end
        
        ForceCleanup()
        invisOn = false
        print("[CAI INVIS] Sistema de fase completamente desmontado!")
    end
    
    print("[CAI INVIS] Modulo de Quantum Phase carregado")
    
    return {
        Enable = EnableInvis,
        Disable = DisableInvis,
        FullDisable = FullDisable,
        IsActive = function() return invisOn end
    }
end

local function StartInfiniteJump()
    if jumpConnection then
        jumpConnection:Disconnect()
        jumpConnection = nil
    end
    
    UpdateJumpPower()
    
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            if hum:FindFirstChild("JumpPower") then
                hum.JumpPower = jumpPowerValue
            elseif hum:FindFirstChild("JumpHeight") then
                hum.JumpHeight = jumpHeightValue
            end
        end
    end
    
    jumpConnection = UIS.InputBegan:Connect(function(input, processed)
        if not infiniteJumpEnabled or processed then return end
        if input.KeyCode == Enum.KeyCode.Space then
            local c = LocalPlayer.Character
            if c then
                local h = c:FindFirstChildOfClass("Humanoid")
                if h then
                    h:ChangeState(Enum.HumanoidStateType.Jumping)
                end
            end
        end
    end)
    
    print("[CAI HUB] Pulo Infinito ATIVADO (Poder: " .. jumpPowerValue .. ")")
end

local function StopInfiniteJump()
    if jumpConnection then
        jumpConnection:Disconnect()
        jumpConnection = nil
    end
    
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            if hum:FindFirstChild("JumpPower") then
                hum.JumpPower = 50
            elseif hum:FindFirstChild("JumpHeight") then
                hum.JumpHeight = 7.2
            end
        end
    end
    
    print("[CAI HUB] Pulo Infinito DESATIVADO")
end

local function StartFly()
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    
    FlyLV = Instance.new("BodyVelocity", hrp)
    FlyLV.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    FlyLV.Velocity = Vector3.zero
    
    FlyAV = Instance.new("BodyAngularVelocity", hrp)
    FlyAV.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
    FlyAV.AngularVelocity = Vector3.zero
    
    flyConnections.Heartbeat = RunService.Heartbeat:Connect(function()
        if not flyState then return end
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        
        local dir = hum.MoveDirection
        local cam = Camera.CFrame
        
        if dir.Magnitude > 0 then
            FlyLV.Velocity = (cam.LookVector * dir.Z + cam.RightVector * dir.X) * velocidadeGlobal
        else
            FlyLV.Velocity = Vector3.zero
        end
    end)
    
    print("[CAI HUB] Voo ATIVADO")
end

local function StopFly()
    if FlyLV then FlyLV:Destroy() end
    if FlyAV then FlyAV:Destroy() end
    if FlyTrack then FlyTrack:Stop() end
    
    for _, conn in pairs(flyConnections) do
        if conn then conn:Disconnect() end
    end
    flyConnections = {}
    
    print("[CAI HUB] Voo DESATIVADO")
end

local function StartFOVAOL()
    while fovAOLAtivo do
        Camera.FieldOfView = fovValor
        task.wait(0.1)
    end
end

local function StartTouchFling()
    if touchFlingAtivo then return end
    touchFlingAtivo = true
    
    touchFlingThread = task.spawn(function()
        while touchFlingAtivo and task.wait() do
            pcall(function()
                local char = LocalPlayer.Character
                if not char then return end
                
                local hrp = char:FindFirstChild("HumanoidRootPart")
                if not hrp then return end
                
                hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                hrp.AssemblyAngularVelocity = Vector3.new(9e9, 9e9, 9e9)
                
                for _, part in pairs(char:GetDescendants()) do
                    if part:IsA("BasePart") and part ~= hrp then
                        part.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                        part.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
                    end
                end
            end)
        end
    end)
end

local function StopTouchFling()
    touchFlingAtivo = false
    
    if touchFlingThread then
        task.cancel(touchFlingThread)
        touchFlingThread = nil
    end
    
    pcall(function()
        local char = LocalPlayer.Character
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
                hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            end
        end
    end)
end

-- ============================================
-- INTERFACE DO USUÁRIO
-- ============================================
Janela:CreateLabel("SISTEMAS DE LOCOMOCAO")

Janela:CreateSlider("Velocidade", 16, 1000, 16, function(v)
    velocidadeGlobal = v
    
    if infiniteJumpEnabled then
        local newPower = UpdateJumpPower()
        print("[CAI HUB] Velocidade: " .. v .. " | Pulo: " .. newPower)
    end
end)

Janela:CreateToggle("Velocidade", false, function(state)
    velocidadeAtivo = state
    if state then
        print("[CAI HUB] Velocidade ATIVADA: " .. velocidadeGlobal)
    else
        print("[CAI HUB] Velocidade DESATIVADA")
    end
end)

Janela:CreateToggle("Pulo Infinito", false, function(state)
    infiniteJumpEnabled = state
    
    if state then
        StartInfiniteJump()
    else
        StopInfiniteJump()
    end
end)

Janela:CreateToggle("Voo", false, function(state)
    flyState = state
    
    if state then
        if FlyTrack then 
            FlyTrack:Stop()
            FlyTrack = nil
        end
        
        local char = LocalPlayer.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                pcall(function()
                    local anim = Instance.new("Animation")
                    anim.AnimationId = "rbxassetid://" .. (hum.RigType == Enum.HumanoidRigType.R6 and 130025294780390 or 121812367375506)
                    FlyTrack = hum:LoadAnimation(anim)
                    FlyTrack.Priority = Enum.AnimationPriority.Action4
                    FlyTrack:Play()
                end)
            end
        end
        
        StartFly()
    else
        StopFly()
    end
end)

Janela:CreateToggle("Voo com Carro", false, function(state)
    flyCarAtivo = state
    if not state then
        local char = LocalPlayer.Character
        if char then
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                if root:FindFirstChild("StableBV") then root.StableBV:Destroy() end
                if root:FindFirstChild("StableBG") then root.StableBG:Destroy() end
            end
            
            local vehicle = GetVehicle()
            if vehicle then
                for _, part in pairs(vehicle:GetDescendants()) do
                    if part:IsA("BasePart") then
                        if part:FindFirstChild("StableBV") then part.StableBV:Destroy() end
                        if part:FindFirstChild("StableBG") then part.StableBG:Destroy() end
                    end
                end
            end
        end
    end
end)

Janela:CreateToggle("Noclip", false, function(state)
    noclipAtivo = state
    if not state and LocalPlayer.Character then
        for _, part in pairs(LocalPlayer.Character:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = true end
        end
    end
end)

Janela:CreateLabel("SISTEMAS VISUAIS")

Janela:CreateToggle("ESP de Jogadores", false, function(state)
    espAtivo = state
    if not state then LimparTudo() end
end)

Janela:CreateToggle("ESP de Vida", false, function(state)
    espVidaAtivo = state
    if not state then LimparTudo() end
end)

Janela:CreateToggle("Visao Raio-X", false, function(state)
    xrayAtivo = state
    
    if state then
        for _, obj in pairs(Workspace:GetDescendants()) do
            applyXRay(obj)
        end
        
        conexaoXrayDescendant = Workspace.DescendantAdded:Connect(function(desc)
            task.wait(0.1)
            if xrayAtivo then applyXRay(desc) end
        end)
    else
        if conexaoXrayDescendant then conexaoXrayDescendant:Disconnect() end
        for part, originalValue in pairs(originalTransparencies) do
            pcall(function()
                if part and part.Parent then
                    part.Transparency = originalValue
                end
            end)
        end
        originalTransparencies = {}
    end
end)

Janela:CreateToggle("Invisibilidade", false, function(state)
    invisivelAOLAtivo = state
    
    if state then
        if invisivelModule then
            invisivelModule.Disable()
        end
        invisivelModule = InitializeInvisibility()
        invisivelModule.Enable()
        print("[CAI HUB] Invisibilidade ATIVADA")
    else
        if invisivelModule then
            invisivelModule.Disable()
            print("[CAI HUB] Invisibilidade DESATIVADA")
        end
    end
end)

Janela:CreateLabel("SISTEMAS DE COMBATE")

Janela:CreateToggle("Arremessar Jogadores", false, function(state)
    flingAtivo = state
    
    if state then
        StartTouchFling()
        print("[CAI HUB] Touch Fling ATIVADO")
    else
        StopTouchFling()
        print("[CAI HUB] Touch Fling DESATIVADO")
    end
end)

Janela:CreateToggle("Anti-Arremesso", false, function(state)
    antiFlingAtivo = state
    if state then
        conexaoAntiFling = RunService.Stepped:Connect(function()
            if not antiFlingAtivo or not LocalPlayer.Character then return end
            for _, p in pairs(LocalPlayer.Character:GetChildren()) do
                if p:IsA("BasePart") and (p.Velocity.Magnitude > 70 or p.RotVelocity.Magnitude > 70) then
                    p.Velocity, p.RotVelocity = Vector3.zero, Vector3.zero
                end
            end
        end)
    elseif conexaoAntiFling then conexaoAntiFling:Disconnect() end
end)

Janela:CreateLabel("SISTEMAS UTEIS")

Janela:CreateToggle("Interagir Automaticamente", false, function(state)
    autoInteragirAtivo = state
    
    if state then
        if conexaoAutoInteragir then conexaoAutoInteragir:Disconnect() end
        promptsInteragidos = {}
        
        local function encontrarProximityPrompts()
            local char = LocalPlayer.Character
            if not char then return {} end
            
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if not hrp then return {} end
            
            local promptsProximos = {}
            
            for _, obj in pairs(Workspace:GetDescendants()) do
                if obj:IsA("ProximityPrompt") and obj.Enabled then
                    local parent = obj.Parent
                    if parent and parent:IsA("BasePart") then
                        local distancia = (hrp.Position - parent.Position).Magnitude
                        
                        if distancia <= DISTANCIA_MAXIMA then
                            table.insert(promptsProximos, {
                                prompt = obj,
                                distancia = distancia
                            })
                        end
                    end
                end
            end
            
            table.sort(promptsProximos, function(a, b)
                return a.distancia < b.distancia
            end)
            
            return promptsProximos
        end
        
        local function limparHistorico()
            for prompt, _ in pairs(promptsInteragidos) do
                if not prompt or not prompt.Parent then
                    promptsInteragidos[prompt] = nil
                end
            end
        end
        
        conexaoAutoInteragir = RunService.Heartbeat:Connect(function()
            if not autoInteragirAtivo then return end
            
            local tempoAtual = tick()
            local promptsProximos = encontrarProximityPrompts()
            
            if math.random(1, 100) == 1 then
                limparHistorico()
            end
            
            for _, info in ipairs(promptsProximos) do
                local prompt = info.prompt
                local ultimaVez = promptsInteragidos[prompt] or 0
                
                if tempoAtual - ultimaVez >= COOLDOWN_INTERACAO then
                    pcall(function()
                        if FORCAR_DISTANCIA then
                            local distOriginal = prompt.MaxActivationDistance
                            prompt.MaxActivationDistance = DISTANCIA_MAXIMA
                            task.wait(0.01)
                            fireproximityprompt(prompt)
                            task.wait(0.01)
                            prompt.MaxActivationDistance = distOriginal
                        else
                            fireproximityprompt(prompt)
                        end
                        
                        promptsInteragidos[prompt] = tempoAtual
                        print("[AUTO-SYNAPSE]", prompt.Parent.Name, "| Distancia:", math.floor(info.distancia))
                    end)
                    
                    task.wait(0.05)
                end
            end
        end)
        
        print("[AUTO-SYNAPSE] ATIVADO (100 studs)")
    else
        if conexaoAutoInteragir then
            conexaoAutoInteragir:Disconnect()
            conexaoAutoInteragir = nil
        end
        promptsInteragidos = {}
        print("[AUTO-SYNAPSE] DESATIVADO")
    end
end)

-- ============================================
-- SLIDERS
-- ============================================
Janela:CreateSlider("FOV", 60, 120, 100, function(v)
    fovValor = v
    if fovAOLAtivo then
        Camera.FieldOfView = fovValor
        print("[FOV AOL] FOV ajustado para: " .. fovValor)
    end
end)

Janela:CreateSlider("Precisao Aimbot", 0, 200, 90, function(v)
    precisaoAimbot = v
    local forca = 0.01 + (v / 200) * 0.99
    print("[AIMBOT] Precisão: " .. v .. "/200 | Força: " .. string.format("%.2f", forca * 100) .. "%")
end)

-- ============================================
-- TOGGLES FINAIS
-- ============================================
Janela:CreateToggle("FOV AOL", false, function(state)
    fovAOLAtivo = state
    
    if state then
        coroutine.wrap(StartFOVAOL)()
        print("[FOV AOL] ATIVADO - Campo de visao: " .. fovValor)
    else
        Camera.FieldOfView = 70
        print("[FOV AOL] DESATIVADO - FOV restaurado para 70")
    end
end)

Janela:CreateToggle("Aimbot", false, function(state)
    aimbotAtivo = state
    
    if state then
        StartAimbot()
        local forca = 0.01 + (precisaoAimbot / 200) * 0.99
        print("[AIMBOT] ✅ ATIVADO - Precisão: " .. precisaoAimbot .. "/200 | Força: " .. string.format("%.2f", forca * 100) .. "%")
    else
        StopAimbot()
        print("[AIMBOT] ❌ DESATIVADO")
    end
end)

Janela:CreateButton("Limpar Lag", function()
    for _, v in pairs(game:GetDescendants()) do
        if v:IsA("BasePart") then v.Material = Enum.Material.SmoothPlastic end
        if v:IsA("Decal") then v:Destroy() end
    end
    print("[CAI HUB] Limpeza de memoria completa")
end)

-- ============================================
-- LOOPS DE ATUALIZAÇÃO
-- ============================================
RunService.RenderStepped:Connect(function()
    if flyCarAtivo then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local vehicle = GetVehicle()

        if vehicle and hum and hum.SeatPart then
            local seat = hum.SeatPart
            local target = vehicle.PrimaryPart or seat
            
            if not target or not target:IsA("BasePart") then
                target = seat
            end
            
            local cam = workspace.CurrentCamera

            local bv = target:FindFirstChild("StableBV") or Instance.new("BodyVelocity")
            if not bv.Parent then
                bv.Name = "StableBV"
                bv.Parent = target
            end
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)

            local bg = target:FindFirstChild("StableBG") or Instance.new("BodyGyro")
            if not bg.Parent then
                bg.Name = "StableBG"
                bg.Parent = target
            end
            bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            bg.P = 9e4
            bg.D = 500

            local look = cam.CFrame.LookVector
            bg.CFrame = CFrame.new(target.Position, target.Position + Vector3.new(look.X, 0, look.Z))

            if hum.MoveDirection.Magnitude > 0 then
                bv.Velocity = cam.CFrame.LookVector * velocidadeGlobal
            else
                bv.Velocity = Vector3.new(0, 0, 0)
            end

            for _, part in pairs(vehicle:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = true
                    part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5)
                end
            end
            
            hum.Sit = true
            
        elseif not vehicle and flyCarAtivo then
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if root and hum then
                local cam = workspace.CurrentCamera
                
                local bv = root:FindFirstChild("StableBV") or Instance.new("BodyVelocity")
                if not bv.Parent then
                    bv.Name = "StableBV"
                    bv.Parent = root
                end
                bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                
                local bg = root:FindFirstChild("StableBG") or Instance.new("BodyGyro")
                if not bg.Parent then
                    bg.Name = "StableBG"
                    bg.Parent = root
                end
                bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
                bg.P = 9e4
                
                local look = cam.CFrame.LookVector
                bg.CFrame = CFrame.new(root.Position, root.Position + Vector3.new(look.X, 0, look.Z))
                
                if hum.MoveDirection.Magnitude > 0 then
                    bv.Velocity = cam.CFrame.LookVector * velocidadeGlobal
                else
                    bv.Velocity = Vector3.new(0, 0, 0)
                end
                
                root.CanCollide = true
            end
        end
    end
end)

RunService.Heartbeat:Connect(function()
    if velocidadeAtivo and LocalPlayer.Character then
        local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        
        if hrp and hum then
            local moveDir = hum.MoveDirection
            if moveDir.Magnitude > 0 then
                hrp.Velocity = Vector3.new(
                    moveDir.X * velocidadeGlobal,
                    hrp.Velocity.Y,
                    moveDir.Z * velocidadeGlobal
                )
                
                hrp.CFrame = hrp.CFrame + (moveDir * (velocidadeGlobal / 100))
            end
        end
    end
end)

RunService.Stepped:Connect(function()
    if noclipAtivo and LocalPlayer.Character then
        for _, part in pairs(LocalPlayer.Character:GetDescendants()) do
            if part:IsA("BasePart") then 
                part.CanCollide = false 
            end
        end
    end
end)

RunService.Heartbeat:Connect(function()
    if espAtivo or espVidaAtivo then
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                if espAtivo and not p.Character:FindFirstChild("ESPHighlight") then
                    local h = Instance.new("Highlight", p.Character)
                    h.Name = "ESPHighlight"
                    h.FillColor = Color3.fromRGB(140, 60, 255)
                end
                if espVidaAtivo and p.Character:FindFirstChild("Head") then
                    local head = p.Character.Head
                    local bbg = head:FindFirstChild("VidaBBG") or Instance.new("BillboardGui", head)
                    if bbg.Name ~= "VidaBBG" then
                        bbg.Name = "VidaBBG"
                        bbg.AlwaysOnTop = true
                        bbg.Size = UDim2.new(0, 50, 0, 20)
                        bbg.StudsOffset = Vector3.new(0, 3, 0)
                        local t = Instance.new("TextLabel", bbg)
                        t.Name = "Label"
                        t.BackgroundTransparency = 1
                        t.Size = UDim2.new(1,0,1,0)
                        t.Font = Enum.Font.GothamBold
                        t.TextSize = 10
                    end
                    local hum = p.Character:FindFirstChild("Humanoid")
                    if hum then
                        bbg.Label.Text = math.floor(hum.Health) .. "%"
                        bbg.Label.TextColor3 = hum.Health > 50 and Color3.fromRGB(0, 255, 0) or Color3.fromRGB(255, 0, 0)
                    end
                end
            end
        end
    end
end)

LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.5)
    
    local hum = char:WaitForChild("Humanoid")
    
    if infiniteJumpEnabled then
        if hum:FindFirstChild("JumpPower") then
            hum.JumpPower = jumpPowerValue
        elseif hum:FindFirstChild("JumpHeight") then
            hum.JumpHeight = jumpHeightValue
        end
    end
    
    if infiniteJumpEnabled then
        if hum:FindFirstChild("JumpPower") then
            hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
                if infiniteJumpEnabled then
                    task.wait()
                    hum.JumpPower = jumpPowerValue
                end
            end)
        end
        
        if hum:FindFirstChild("JumpHeight") then
            hum:GetPropertyChangedSignal("JumpHeight"):Connect(function()
                if infiniteJumpEnabled then
                    task.wait()
                    hum.JumpHeight = jumpHeightValue
                end
            end)
        end
    end
    
    if flingAtivo and touchFlingAtivo == false then
        task.wait(1)
        StartTouchFling()
    end
    
    if aimbotAtivo then
        task.wait(1.5)
        StartAimbot()
    end
    
    -- Atualizar cache quando o player renascer
    UpdatePlayersCache()
    
    print("[CAI HUB] Sistemas reinicializados")
end)

Janela:CreateLabel("Roxy")

print("[ROXY HUB] ✅ Script carregado com sucesso!")
print("[BYPASS] 🛡️ Proteção anti-ban ativada!")
print("[AIMBOT] 🎯 Sistema pronto - Detecção 360°!")
