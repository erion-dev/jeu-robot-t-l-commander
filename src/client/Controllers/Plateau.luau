--!strict
-- Le plateau de tournage : ce que partagent les scènes filmées (FilmController, la cinématique du début ; EntreeController, l'entrée du
-- robot dans une arène). L'écran de la scène, tout ce qu'on range pendant qu'elle passe, la caméra qui tremble, les projecteurs.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Habillage = require(script.Parent.Habillage)
local PreferencesController = require(script.Parent.PreferencesController)
local RobotPieces = require(script.Parent.RobotPieces)

local Plateau = {}

export type Apres = (() -> ()) -> () -- garde ce qu'il faudra remettre comme avant
export type Ecran = { Gui: ScreenGui, Noir: Frame, Haut: Frame, Bas: Frame, Passer: Habillage.Bouton }
export type Lampe = { Place: Vector3, Vers: Vector3?, Angle: number?, Couleur: Color3, Portee: number }

local joueur = Players.LocalPlayer
local secousse = 0

local function cadre(parent: Instance, ordre: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new()
	f.BorderSizePixel = 0
	f.ZIndex = ordre
	f.Parent = parent
	return f
end

-- Bandes noires, fondu au noir et bouton PASSER, en bas à droite. Il reste à le mettre dans PlayerGui.
function Plateau.ecran(nom: string, passer: () -> ()): Ecran
	local gui = Habillage.ecran(nom, 30)
	gui.IgnoreGuiInset = true
	local haut, bas = cadre(gui, 2), cadre(gui, 2)
	bas.AnchorPoint = Vector2.new(0, 1)
	bas.Position = UDim2.fromScale(0, 1)
	local noir = cadre(gui, 4)
	noir.Size = UDim2.fromScale(1, 1)
	local bouton = Habillage.bouton(gui, "Passer", "PASSER", UDim2.new(1, -18, 1, -18), UDim2.fromOffset(150, 44), Habillage.Couleurs.Acier) -- il se détache aussi de la bande noire
	bouton.Objet.AnchorPoint = Vector2.new(1, 1)
	bouton.Objet.Selectable = false
	bouton.Objet.ZIndex = 5
	bouton.Objet.Activated:Connect(function()
		passer()
	end)
	return { Gui = gui, Noir = noir, Haut = haut, Bas = bas, Passer = bouton }
end

-- `bandes` : 0 plein écran, 1 cinéma. `noir` : 1, plus rien.
function Plateau.montrer(e: Ecran, bandes: number, noir: number)
	local bande = UDim2.fromScale(1, 0.105 * bandes)
	e.Haut.Size, e.Bas.Size = bande, bande
	e.Noir.BackgroundTransparency = 1 - noir
	e.Passer.Texte.Text = if PreferencesController.appareil() == "Manette" then "PASSER (B)" else "PASSER"
end

-- Plus rien d'autre à l'écran, et le joueur ne commande plus rien.
function Plateau.isoler(gui: ScreenGui, apres: Apres)
	PreferencesController.bloquer("Film", true)
	apres(function()
		PreferencesController.bloquer("Film", false)
	end)
	local eteints: { ScreenGui } = {}
	for _, g in joueur:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Name ~= "TouchGui" and g.Name ~= "Chargement" and g.Enabled then
			g.Enabled = false
			table.insert(eteints, g)
		end
	end
	apres(function()
		for _, g in eteints do
			g.Enabled = true
		end
	end)
	local tactile = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	apres(function()
		GuiService.TouchControlsEnabled = tactile
	end)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	apres(function()
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	end)
	local noms: { { H: Humanoid, Nom: number, Vie: number } } = {}
	for _, j in Players:GetPlayers() do
		local h = j.Character and j.Character:FindFirstChildOfClass("Humanoid")
		if h then
			table.insert(noms, { H = h, Nom = h.NameDisplayDistance, Vie = h.HealthDisplayDistance })
			h.NameDisplayDistance, h.HealthDisplayDistance = 0, 0
		end
	end
	apres(function()
		for _, x in noms do
			x.H.NameDisplayDistance, x.H.HealthDisplayDistance = x.Nom, x.Vie
		end
	end)
end

-- Un projecteur, éteint.
function Plateau.projecteur(parent: Instance, l: Lampe, ombres: boolean): (BasePart, Light)
	local p = RobotPieces.forme(parent, Enum.PartType.Block, Vector3.one * 0.2, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CFrame = CFrame.new(l.Place)
	local lumiere: Light
	if l.Vers then
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = l.Angle or 60
		spot.Range = math.min(l.Portee, 60)
		p.CFrame = CFrame.lookAt(l.Place, l.Vers)
		lumiere = spot
	else
		local point = Instance.new("PointLight")
		point.Range = math.min(l.Portee, 60)
		lumiere = point
	end
	lumiere.Color = l.Couleur
	lumiere.Brightness = 0
	lumiere.Shadows = ombres
	lumiere.Parent = p
	return p, lumiere
end

function Plateau.trembler(force: number)
	secousse = math.max(secousse, force * PreferencesController.valeurs().Secousses / 100)
end

-- Fait avancer la scène à chaque image. `scene` : avant AnimationController, qui place le robot ; `vue` rend la caméra de l'image (cadre,
-- champ, distance de ce qu'elle regarde), posée en dernier pour que rien ne la change ensuite. Attend que `finie` dise oui, ou une erreur.
function Plateau.tourner(nom: string, scene: (number) -> (), vue: () -> (CFrame, number, number), finie: () -> boolean, apres: Apres)
	local camera = workspace.CurrentCamera :: Camera
	local arret = false
	local function garder(faire: (number) -> ())
		return function(dt: number)
			if arret or finie() then
				return
			end
			local ok, erreur = pcall(faire, dt)
			if not ok then
				warn(`[Plateau] {nom} : {erreur}`)
				arret = true
			end
		end
	end
	secousse = 0
	RunService:BindToRenderStep(nom .. "Scene", Enum.RenderPriority.Camera.Value, garder(scene))
	RunService:BindToRenderStep(nom .. "Camera", Enum.RenderPriority.Last.Value, garder(function(dt)
		secousse = math.max(0, secousse - dt * (1 + secousse * 2.2))
		local f = secousse * secousse * 0.3 + secousse * 0.12
		local s = os.clock() * 31
		local place, champ, net = vue()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = place
			* CFrame.new(math.noise(s, 0.5) * f, math.noise(0.5, s) * f, 0)
			* CFrame.Angles(math.noise(s, s) * f * 0.03, math.noise(s, 7) * f * 0.03, math.noise(7, s) * f * 0.06)
		camera.Focus = place * CFrame.new(0, 0, -net)
		camera.FieldOfView = champ
	end))
	apres(function()
		RunService:UnbindFromRenderStep(nom .. "Scene")
		RunService:UnbindFromRenderStep(nom .. "Camera")
	end)
	while not arret and not finie() do
		task.wait()
	end
end

-- Joue une scène, puis remet tout comme avant, du dernier changement au premier, même si elle s'est arrêtée sur une erreur. `rideau` :
-- appelé entre les deux, pour qu'on ne voie pas le rangement.
function Plateau.jouer(nom: string, scene: (Apres) -> (), rideau: (() -> ())?)
	local retours: { () -> () } = {}
	local ok, erreur = pcall(scene, function(faire: () -> ())
		table.insert(retours, faire)
	end)
	if not ok then
		warn(`[Plateau] {nom} : {erreur}`)
	end
	if rideau then
		rideau()
	end
	for n = #retours, 1, -1 do
		local range, pourquoi = pcall(retours[n])
		if not range then
			warn(`[Plateau] {nom} : {pourquoi}`)
		end
	end
end

return Plateau
