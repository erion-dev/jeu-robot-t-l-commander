--!strict
-- Regard du pilote : où le canon doit viser, viseur à l'écran, et caméra : une vue de derrière
-- qui suit le robot et se replace dans son dos quand il marche.
-- AnimationController appelle `viser` avant de placer le robot piloté, puis `suivre` une fois placé.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Reglages = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Regard = require(ReplicatedStorage.Shared.Reglages.Regard)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local Habillage = require(script.Parent.Habillage)
local PreferencesController = require(script.Parent.PreferencesController)
local Reticule = require(script.Parent.Reticule)

local ViseeController = {}

local PORTEE = 500
-- Vue de derrière
local SERRE = 0.6 -- grosseur de la caméra, pour les murs
local REPLACER = 0.8 -- secondes sans tourner la vue avant qu'elle revienne dans le dos du robot
local REPLACER_MAX = math.rad(125) -- pas quand il recule vers nous
local DISTANCE_MIN = 12
local ENVOIS = 0.1 -- secondes entre deux envois de la visée au serveur

local joueur = Players.LocalPlayer
local racine: BasePart?
local taille, eloigne = 1, 1 -- du robot piloté, et recul de la caméra (Robots/Taille)
local lacet, site = 0, 0
local canon: CFrame?
local suivi: Vector3? -- sol sous le robot, lissé
local libre = false -- un menu est ouvert : la souris n'est plus prise
local lacetVue, regardeA = 0, 0
local regardAvant: Vector3? -- direction de la vue à l'image d'avant
local jaugeTir: Habillage.Jauge
local jaugeBouclier: Habillage.Jauge
local viseur: Frame
local reticule: Reticule.Reticule
local marque: Frame -- croix qui s'ouvre quand un de nos coups porte
local barres: { Frame } = {}
local recul = 0 -- le viseur s'écarte d'un coup au tir, puis revient
local ouverture = 0
local vise = false -- un adversaire est au bout du viseur
local pretAvant = true -- le canon était prêt à l'image d'avant
local grandeur: UIScale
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
	-- Le géant casse le décor : sa caméra ne se colle qu'à ce qui tient toujours.
	if arene and taille > 1 then
		local tient: { Instance } = {}
		for _, carte in arene:GetChildren() do
			for _, p in carte:GetChildren() do
				if p:GetAttribute("Element") == nil then
					table.insert(tient, p)
				end
			end
		end
		murs.FilterDescendantsInstances = tient
	elseif arene then
		murs.FilterDescendantsInstances = { arene }
	end
end

-- Ce que touche le viseur est-il un robot adverse encore debout ?
local function adverse(objet: Instance?): boolean
	local robots = workspace:FindFirstChild("Robots")
	local m = objet
	while m and m.Parent ~= robots do
		m = m.Parent
	end
	local mien = if racine then racine.Parent else nil
	if not (m and mien) or m:GetAttribute("Detruit") then
		return false
	end
	local camp = m:GetAttribute("Equipe") or 0
	return camp == 0 or camp ~= mien:GetAttribute("Equipe")
end

-- Robot piloté et position de son canon ; nil quand on ne pilote pas.
function ViseeController.tir(): (Model?, CFrame?)
	local modele = if racine then racine.Parent else nil
	if modele and canon and not modele:GetAttribute("Detruit") then
		return modele :: Model, canon
	end
	return nil, nil
end

-- La caméra vient d'être posée ailleurs : le prochain mouvement part d'ici.
function ViseeController.caler()
	suivi, regardAvant = nil, nil
	regardeA = os.clock()
end

-- Rend la souris au joueur tant qu'un menu est ouvert.
function ViseeController.liberer(oui: boolean)
	libre = oui
	if oui then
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
	local sienne = Taille.de(cible.Parent)
	local distance = Taille.ecart(racine.Position, taille, cible.Position, sienne, Reglages.Racine.Hauteur).Magnitude
	local sol = cible.Position.Y - Reglages.Racine.Hauteur * sienne
	return Combat.siteRegarde(camera.CFrame.Position, camera.CFrame.LookVector, sol, cible.Position, distance)
end

-- Un de nos coups porte : la croix claque autour du viseur. `fort` : plus grande.
function ViseeController.marquer(couleur: Color3, fort: boolean)
	grandeur.Scale = if fort then 1.7 else 1.25
	TweenService:Create(grandeur, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if fort then 1.15 else 0.9 }):Play()
	for _, b in barres do
		b.BackgroundColor3 = couleur
		b.BackgroundTransparency = 0
		TweenService:Create(b, TweenInfo.new(if fort then 0.45 else 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
	end
end

-- Couleur du viseur : celle des réglages quand on peut tirer, gris en recharge. `charge` : 0 vide, 1 prêt.
function ViseeController.etat(charge: number)
	local pret = charge >= 1
	Habillage.remplir(jaugeTir, charge)
	jaugeTir.Fond.Visible = not pret
	reticule.Peindre(pret, vise)
	if pretAvant and not pret then
		recul = 1
		reticule.Tirer()
	end
	pretAvant = pret
end

-- Vie du bouclier sous le viseur, seulement quand elle compte : en garde ou entamé.
function ViseeController.bouclier(part: number, couleur: Color3, vu: boolean)
	Habillage.remplir(jaugeBouclier, part, couleur)
	jaugeBouclier.Fond.Visible = vu
end

-- `r` : robot piloté, nil quand on marche avec son personnage.
function ViseeController.regler(r: BasePart?)
	if r ~= racine then
		canon = nil
		if r then
			local _, y = r.CFrame:ToOrientation()
			lacet, site = y, 0
		end
	end
	racine = r
	taille = Taille.de(if r then r.Parent else nil)
	eloigne = Taille.recul(taille)
	filtrer()
	viseur.Visible = false
	suivi, regardAvant = nil, nil
	if not r and UserInputService.MouseEnabled then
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
		-- On part de la tourelle et non du canon : son bras bouge avec la visée et la ferait osciller.
		local depart = camera.CFrame.Position
		local pivot = Combat.tourelle(r.Position, taille)
		local recul = (depart - pivot).Magnitude
		-- Un mur peut être entre le géant et sa caméra : pour lui, on ne vise que ce qui est plus loin que lui.
		local passe = if taille > 1 then recul else 0
		local touche = workspace:Raycast(depart + regard * passe, regard * PORTEE, rayon)
		local distance = math.max(if touche then touche.Distance + passe else PORTEE, recul + DISTANCE_MIN)
		local point = depart + regard * distance - pivot
		-- La caméra est toujours dans l'axe du robot : le canon garde son lacet. Un point visé tout près ou sous le
		-- robot change seulement la hauteur ; sinon il passerait derrière et le canon ferait demi-tour.
		site = math.atan2(point.Y, math.max(point:Dot(Combat.direction(lacet, 0)), 0.1))
	end
	envoyer()
	return lacet, site
end

-- Place libre depuis un point, dans une direction (longueur comprise), pour une caméra.
function ViseeController.place(de: Vector3, vers: Vector3): number
	local touche = workspace:Spherecast(de, SERRE, vers, murs)
	return if touche then touche.Distance else vers.Magnitude
end

-- La vue de jeu d'un robot debout sur `sol`, et le point qu'elle regarde. Ce point est au-dessus du robot ; un plafond ou un mur l'en
-- rapproche, un mur derrière lui rapproche la caméra.
function ViseeController.vue(sol: Vector3, rotation: CFrame, zoom: number, k: number?): (CFrame, Vector3)
	local regard = rotation.LookVector
	local milieu = sol + Vector3.new(0, (Regard.Corps + 1) * (k or 1), 0)
	local point = Regard.point(sol, regard, zoom, k, Taille.recul(k or 1))
	point = milieu + (point - milieu).Unit * ViseeController.place(milieu, point - milieu)
	local libre = ViseeController.place(point, regard * -zoom)
	return rotation + point - regard * (if libre < zoom then math.max(libre, 5) else zoom), point
end

-- Vue de derrière : garde l'orientation choisie avec la souris, le doigt ou le manche, et suit le robot.
local function suivreDerriere(camera: Camera, r: BasePart, corps: CFrame, dt: number)
	local zoom = math.clamp((camera.CFrame.Position - camera.Focus.Position).Magnitude, Regard.Pres * eloigne, Regard.Loin * eloigne)
	local but = corps.Position
	local avant = suivi or but
	if (avant - but).Magnitude > 22 * taille then -- plus loin qu'un dash : il a changé de place
		avant = but
	end
	local sol = avant:Lerp(but, 1 - math.exp(-14 * dt))
	suivi = sol

	local rotation = camera.CFrame.Rotation
	local regard = rotation.LookVector
	local facteur, inverse = PreferencesController.sensibilite()
	if regardAvant and (facteur ~= 1 or inverse) and (regardAvant - regard).Magnitude > 1e-4 then
		local l, s = Regard.ajuster(regardAvant, regard, facteur, inverse)
		rotation = CFrame.fromOrientation(s, l, 0)
		regard = rotation.LookVector
	end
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
	regardAvant = regard

	local cadre, point = ViseeController.vue(sol, rotation, zoom, taille)
	camera.CFrame = cadre
	camera.Focus = CFrame.new(point)
	if not libre and UserInputService.MouseEnabled and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	end
end

-- Le robot piloté vient d'être placé : la caméra le suit et le viseur se cale sur le point visé.
function ViseeController.suivre(r: BasePart, nouveauCanon: CFrame, corps: CFrame, dt: number)
	local camera = workspace.CurrentCamera
	if r ~= racine or not camera then
		return
	end
	canon = nouveauCanon
	suivreDerriere(camera, r, corps, dt)
	local bouche = nouveauCanon * Vector3.new(0, 0, -Reglages.LongueurCanon * taille)
	local touche = workspace:Raycast(bouche, nouveauCanon.LookVector * PORTEE, rayon)
	local point = if touche then touche.Position else bouche + nouveauCanon.LookVector * PORTEE
	local ecran, visible = camera:WorldToViewportPoint(point)
	viseur.Visible = visible
	vise = touche ~= nil and adverse(touche.Instance)
	viseur.Position = UDim2.fromOffset(ecran.X, ecran.Y)
	-- S'il le veut, le viseur du joueur s'écarte quand son robot court et quand il tire.
	recul *= math.exp(-4.5 * dt)
	local allure = (r.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude / Reglages.Vitesse
	ouverture += (math.max(math.min(allure, 1.4) * 0.5, recul) - ouverture) * (1 - math.exp(-16 * dt))
	reticule.Avancer(dt, ouverture)
end

function ViseeController.demarrer()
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
	marque = Instance.new("Frame")
	marque.AnchorPoint = Vector2.new(0.5, 0.5)
	marque.Position = UDim2.fromScale(0.5, 0.5)
	marque.Size = UDim2.fromOffset(52, 52)
	marque.BackgroundTransparency = 1
	marque.Rotation = 45
	marque.Parent = viseur
	grandeur = Instance.new("UIScale")
	grandeur.Parent = marque
	for i = 0, 3 do
		local couche = i % 2 == 0
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Size = if couche then UDim2.fromOffset(14, 4) else UDim2.fromOffset(4, 14)
		b.Position = if couche then UDim2.fromScale(if i == 0 then 0.13 else 0.87, 0.5) else UDim2.fromScale(0.5, if i == 1 then 0.13 else 0.87)
		b.BackgroundTransparency = 1
		b.BorderSizePixel = 0
		b.Parent = marque
		table.insert(barres, b)
	end
	local function jauge(y: number, large: number, haut: number): Habillage.Jauge
		local j = Habillage.jauge(viseur, UDim2.new(0.5, 0, 1, y), UDim.new(0, large), haut)
		j.Fond.AnchorPoint = Vector2.new(0.5, 0)
		j.Fond.Visible = false
		return j
	end
	jaugeTir = jauge(6, 48, 6)
	jaugeBouclier = jauge(16, 88, 8)
	PreferencesController.surChangement(function(v)
		reticule = Reticule.dessiner(viseur, v)
		-- Les jauges et la croix des coups portés restent autour du dessin.
		local large = math.clamp(reticule.Rayon * 2, 30, 170)
		viseur.Size = UDim2.fromOffset(large, large)
		local t = v.ViseurToucheTaille / 100
		marque.Visible = v.ViseurTouche
		marque.Size = UDim2.fromOffset(large + 22 * t, large + 22 * t)
		local forme = v.ViseurToucheForme
		marque.Rotation = if forme == 1 or forme == 3 then 45 else 0
		for i, b in barres do
			local long, fin = 14 * t, 4 * t
			if forme == 4 then
				long, fin = 7 * t, 7 * t
			elseif forme == 3 then
				long, fin = fin, long
			end
			b.Size = if i % 2 == 1 then UDim2.fromOffset(long, fin) else UDim2.fromOffset(fin, long)
			b.Rotation = if forme == 4 then 45 else 0
		end
	end)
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
