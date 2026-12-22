--!strict
-- Regard du pilote : où le canon doit viser, viseur à l'écran, et les deux caméras : première personne
-- sur la tourelle, ou vue de derrière qui suit le robot et se replace dans son dos quand il marche.
-- AnimationController appelle `viser` avant de placer le robot piloté, puis `suivre` une fois placé.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Reglages = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Accent = Reglages.Couleurs.Accent

local ViseeController = {}

local PORTEE = 500
-- Vue de derrière
local HAUTEUR = 8 -- point suivi, au-dessus du corps
local REPLACER = 0.8 -- secondes sans tourner la vue avant qu'elle revienne dans le dos du robot
local REPLACER_MAX = math.rad(125) -- pas quand il recule vers nous
local DISTANCE_MIN = 12
local ENVOIS = 0.1 -- secondes entre deux envois de la visée au serveur

local joueur = Players.LocalPlayer
local racine: BasePart?
local premiere = false
local lacet, site = 0, 0
local canon: CFrame?
local suivi: Vector3? -- point suivi, lissé
local libre = false -- un menu est ouvert : la souris n'est plus prise
local lacetVue, regardeA = 0, 0
local jaugeTir: Frame
local oeil: Part
local viseur: Frame
local traits: { UIStroke } = {}
local ronds: { Frame } = {}
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include
local murs = RaycastParams.new() -- la caméra ne se rapproche que pour l'arène, pas pour les robots
murs.FilterType = Enum.RaycastFilterType.Include
local dernierEnvoi, lacetEnvoye, siteEnvoye = 0, math.huge, math.huge

-- Le viseur s'arrête sur l'arène et sur les autres robots, jamais sur le sien.
local function filtrer()
	local arene, robots = workspace:FindFirstChild("Arene"), workspace:FindFirstChild("Robots")
	local mien = if racine then racine.Parent else nil
	local liste: { Instance } = {}
	if arene then
		table.insert(liste, arene)
	end
	for _, m in if robots then robots:GetChildren() else {} do
		if m ~= mien then
			table.insert(liste, m)
		end
	end
	rayon.FilterDescendantsInstances = liste
end

-- Robot piloté et position de son canon ; nil quand on ne pilote pas.
function ViseeController.tir(): (Model?, CFrame?)
	local modele = if racine then racine.Parent else nil
	if modele and canon and not modele:GetAttribute("Detruit") then
		return modele :: Model, canon
	end
	return nil, nil
end

-- Ce robot est-il celui qu'on pilote à la première personne ?
function ViseeController.cockpit(r: BasePart): boolean
	return premiere and r == racine
end

-- Rend la souris au joueur tant qu'un menu est ouvert.
function ViseeController.liberer(oui: boolean)
	libre = oui
	if oui and not premiere then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

function ViseeController.pilote(r: BasePart): boolean
	return r == racine
end

-- Direction regardée par notre robot, sans le retard du serveur ; nil pour les autres.
function ViseeController.regard(r: BasePart): (number?, number?)
	if r ~= racine then
		return nil, nil
	end
	return lacet, site
end

-- Hauteur visée sur un adversaire : voir Combat.siteRegarde.
function ViseeController.siteVers(cible: BasePart): number
	local camera = workspace.CurrentCamera
	if not (racine and camera) then
		return 0
	end
	local distance = (cible.Position - racine.Position).Magnitude
	local sol = cible.Position.Y - Reglages.Racine.Hauteur
	return Combat.siteRegarde(camera.CFrame.Position, camera.CFrame.LookVector, sol, cible.Position, distance)
end

-- Couleur du viseur : orange prêt, gris en recharge, blanc épais quand on touche.
-- `charge` : 0 vide, 1 prêt.
function ViseeController.etat(charge: number, touche: boolean)
	local pret = charge >= 1
	jaugeTir.Size = UDim2.fromScale(math.clamp(charge, 0, 1), 1)
	;(jaugeTir.Parent :: Frame).Visible = not pret
	local couleur = if touche then Color3.new(1, 1, 1) elseif pret then Accent else Color3.fromRGB(130, 134, 142)
	for _, t in traits do
		t.Color = couleur
		t.Thickness = if touche then 4 else 2
	end
	for _, r in ronds do
		r.BackgroundColor3 = couleur
	end
end

function ViseeController.oeil(): BasePart
	return oeil
end

-- `r` : robot piloté, nil quand on marche avec son personnage.
function ViseeController.regler(r: BasePart?, premierePersonne: boolean)
	if r ~= racine then
		canon = nil
		if r then
			local _, y = r.CFrame:ToOrientation()
			lacet, site = y, 0
			oeil.CFrame = r.CFrame + Vector3.new(0, 7, 0)
		end
	end
	racine, premiere = r, premierePersonne
	filtrer()
	viseur.Visible = false
	suivi = nil
	if not (r and not premierePersonne) and UserInputService.MouseEnabled then
		UserInputService.MouseIconEnabled = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

local function envoyer()
	local evenement = ReplicatedStorage:FindFirstChild("Visee") :: UnreliableRemoteEvent?
	local maintenant = os.clock()
	if not evenement or maintenant - dernierEnvoi < ENVOIS then
		return
	end
	-- Un envoi peut se perdre : on répète la visée chaque seconde même sans changement.
	local change = math.abs(lacet - lacetEnvoye) + math.abs(site - siteEnvoye) > 0.01
	if change or maintenant - dernierEnvoi > 1 then
		dernierEnvoi, lacetEnvoye, siteEnvoye = maintenant, lacet, site
		evenement:FireServer(lacet, site)
	end
end

-- Visée voulue pour ce robot, ou nil si ce n'est pas celui qu'on pilote.
function ViseeController.viser(r: BasePart): (number?, number?)
	local camera = workspace.CurrentCamera
	if r ~= racine or not camera then
		return nil, nil
	end
	local regard = camera.CFrame.LookVector
	local plat = Vector3.new(regard.X, 0, regard.Z).Magnitude
	if plat > 1e-3 then
		lacet = math.atan2(-regard.X, -regard.Z)
	end
	site = math.atan2(regard.Y, plat)
	if canon then
		-- La vue est décalée du canon : on vise le point regardé, pas une ligne parallèle.
		-- De derrière, on part de la tourelle et non du canon : son bras bouge avec la visée et la ferait osciller.
		local depart = if premiere then oeil.Position else camera.CFrame.Position
		local pivot = if premiere then canon.Position else Combat.tourelle(r.Position)
		local recul = (depart - pivot).Magnitude
		local touche = workspace:Raycast(depart, regard * PORTEE, rayon)
		local distance = math.max(if touche then touche.Distance else PORTEE, recul + DISTANCE_MIN)
		local point = depart + regard * distance - pivot
		-- La caméra est toujours dans l'axe du robot : le canon garde son lacet. Un point visé tout près ou sous le
		-- robot change seulement la hauteur ; sinon il passerait derrière et le canon ferait demi-tour.
		site = math.atan2(point.Y, math.max(point:Dot(Combat.direction(lacet, 0)), 0.1))
	end
	envoyer()
	return lacet, site
end

-- Vue de derrière : garde l'orientation choisie avec la souris, le doigt ou le manche, et suit le robot.
local function suivreDerriere(camera: Camera, r: BasePart, corps: CFrame, dt: number)
	local zoom = math.clamp((camera.CFrame.Position - camera.Focus.Position).Magnitude, 16, 34)
	local but = corps.Position + Vector3.new(0, HAUTEUR, 0)
	local avant = suivi or but
	if (avant - but).Magnitude > 15 then
		avant = but
	end
	local point = avant:Lerp(but, 1 - math.exp(-14 * dt))
	suivi = point

	local rotation = camera.CFrame.Rotation
	local regard = rotation.LookVector
	local lacetIci = math.atan2(-regard.X, -regard.Z)
	local function ecart(a: number, b: number): number
		return (a - b + math.pi) % (2 * math.pi) - math.pi
	end
	if math.abs(ecart(lacetIci, lacetVue)) > 0.002 then
		regardeA = os.clock()
	end
	local v = r.AssemblyLinearVelocity
	-- À la souris, c'est le joueur qui tourne la vue : rien ne bouge tout seul.
	local type = UserInputService:GetLastInputType()
	local souris = UserInputService.MouseEnabled and type ~= Enum.UserInputType.Touch and not type.Name:match("^Gamepad")
	if not souris and os.clock() - regardeA > REPLACER and Vector3.new(v.X, 0, v.Z).Magnitude > 2 then
		local reste = ecart(math.atan2(-v.X, -v.Z), lacetIci)
		if math.abs(reste) < REPLACER_MAX then
			rotation = CFrame.Angles(0, reste * (1 - math.exp(-1.6 * dt)), 0) * rotation
			regard = rotation.LookVector
		end
	end
	lacetVue = math.atan2(-regard.X, -regard.Z)

	-- Un mur derrière le robot rapproche la caméra.
	local touche = workspace:Spherecast(point, 0.6, regard * -zoom, murs)
	local distance = if touche then math.max(touche.Distance, 5) else zoom
	camera.CFrame = rotation + point - regard * distance
	camera.Focus = CFrame.new(point)
	if not libre and UserInputService.MouseEnabled and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	end
end

-- Le robot piloté vient d'être placé : la caméra se cale sur l'œil et le viseur sur le point visé.
function ViseeController.suivre(r: BasePart, positionOeil: Vector3, nouveauCanon: CFrame, corps: CFrame, dt: number)
	local camera = workspace.CurrentCamera
	if r ~= racine or not camera then
		return
	end
	canon = nouveauCanon
	if premiere then
		-- Un peu en arrière : les pattes de devant et leurs pinces entrent dans l'image.
		local regard = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		if regard.Magnitude > 1e-3 then
			positionOeil -= regard.Unit * Reglages.Cockpit.Recul
		end
	end
	oeil.CFrame = CFrame.new(positionOeil)
	if premiere then
		-- La vue se penche avec le robot (la caméra de Roblox repart droite à chaque image).
		local roulis = math.asin(math.clamp(corps.UpVector:Dot(camera.CFrame.RightVector), -0.5, 0.5))
		local cf = (camera.CFrame.Rotation + positionOeil) * CFrame.Angles(0, 0, -roulis * 0.6)
		camera.CFrame = cf
		camera.Focus = cf * CFrame.new(0, 0, -1)
	else
		suivreDerriere(camera, r, corps, dt)
	end
	local bouche = nouveauCanon * Vector3.new(0, 0, -Reglages.LongueurCanon)
	local touche = workspace:Raycast(bouche, nouveauCanon.LookVector * PORTEE, rayon)
	local point = if touche then touche.Position else bouche + nouveauCanon.LookVector * PORTEE
	local ecran, visible = camera:WorldToViewportPoint(point)
	viseur.Visible = visible
	viseur.Position = UDim2.fromOffset(ecran.X, ecran.Y)
end

function ViseeController.demarrer()
	oeil = Instance.new("Part")
	oeil.Name = "Oeil"
	oeil.Size = Vector3.one * 0.2
	oeil.Transparency = 1
	oeil.Anchored = true
	oeil.CanCollide = false
	oeil.CanTouch = false
	oeil.CanQuery = false
	oeil.Parent = workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "Viseur"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	viseur = Instance.new("Frame")
	viseur.Name = "Viseur"
	viseur.AnchorPoint = Vector2.new(0.5, 0.5)
	viseur.Size = UDim2.fromOffset(30, 30)
	viseur.BackgroundTransparency = 1
	viseur.Visible = false
	viseur.Parent = gui
	local function rond(taille: number, plein: boolean)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromOffset(taille, taille)
		f.BackgroundColor3 = Accent
		f.BackgroundTransparency = if plein then 0 else 1
		f.BorderSizePixel = 0
		local coin = Instance.new("UICorner")
		coin.CornerRadius = UDim.new(1, 0)
		coin.Parent = f
		if not plein then
			local trait = Instance.new("UIStroke")
			trait.Color = Accent
			trait.Thickness = 2
			trait.Parent = f
			table.insert(traits, trait)
		else
			table.insert(ronds, f)
		end
		f.Parent = viseur
	end
	rond(26, false)
	rond(5, true)
	local fond = Instance.new("Frame")
	fond.AnchorPoint = Vector2.new(0.5, 0)
	fond.Position = UDim2.new(0.5, 0, 1, 6)
	fond.Size = UDim2.fromOffset(44, 5)
	fond.BackgroundColor3 = Color3.fromRGB(24, 27, 33)
	fond.BackgroundTransparency = 0.3
	fond.BorderSizePixel = 0
	fond.Visible = false
	fond.Parent = viseur
	jaugeTir = Instance.new("Frame")
	jaugeTir.BackgroundColor3 = Accent
	jaugeTir.BorderSizePixel = 0
	jaugeTir.Parent = fond
	gui.Parent = joueur:WaitForChild("PlayerGui")

	task.spawn(function()
		murs.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
		local robots = workspace:WaitForChild("Robots")
		robots.ChildAdded:Connect(filtrer)
		robots.ChildRemoved:Connect(filtrer)
		filtrer()
	end)
end

return ViseeController
