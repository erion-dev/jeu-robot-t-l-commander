--!strict
-- Le joueur à pied, dans le hangar, ou dans une arène quand son robot est détruit : sa course (dans le hangar seulement), son dash (Eclair : il s'arrête net devant un mur), le trait de lumière que tout
-- le monde voit derrière quelqu'un qui dashe, et la sensibilité de la vue de Roblox à la manette et au doigt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Eclair = require(ReplicatedStorage.Shared.Robots.Eclair)
local Regard = require(ReplicatedStorage.Shared.Reglages.Regard)
local DecorController = require(script.Parent.DecorController)
local EffetsController = require(script.Parent.EffetsController)
local Habillage = require(script.Parent.Habillage)
local PreferencesController = require(script.Parent.PreferencesController)
local VisionController = require(script.Parent.VisionController)

local MarcheController = {}

local SERRE: Murs.Corps = { Rayon = 0.7, Bas = 2.4, Haut = 4.6, Bord = 0.9 } -- en marchant : Roblox l'arrête avant, ceci n'est qu'une sécurité
local PLAT = Vector3.new(1, 0, 1)
local REPOS = 1.1 -- secondes entre deux dashs
local FUITE = 5 -- et dans une arène, tombé de son robot : sinon personne ne pourrait le rattraper
local RAPIDE = 60 -- studs/s : seul un dash va aussi vite ; un joueur marche à 16 et court à 26
local COURSE = 1.6 -- fois plus vite en courant
local ARRET = 0.35 -- au doigt : secondes sans bouger avant de ne plus courir

local joueur = Players.LocalPlayer
local dernier = -FUITE
local bouton: Habillage.Bouton
local boutonCourse: Habillage.Bouton
local tenue = false -- touche de course enfoncée
local doigt = false -- course lancée au doigt : elle dure jusqu'à l'arrêt, ou un second appui
local bouge = 0 -- dernière fois qu'il a bougé
local murs = Murs.nouveau(Liste.Cartes[Liste.Accueil]) -- ceux de la carte où l'on est
local bon: Vector3? -- dernière place sûre, au niveau des pieds
local avant: Vector3? -- direction regardée à l'image d'avant
local aPied = false
local traines: { [Player]: number } = {} -- dernier dash vu de chacun
local vus: { [Player]: Vector3 } = {} -- et sa place à l'image d'avant

local function racineDe(j: Player): (BasePart?, Humanoid?)
	local p = j.Character
	if not p then
		return nil, nil
	end
	return p:FindFirstChild("HumanoidRootPart") :: BasePart?, p:FindFirstChildOfClass("Humanoid")
end

-- Ses pieds, vus du centre de la carte.
local function pieds(racine: BasePart, h: Humanoid): Vector3
	local haut = if h.RigType == Enum.HumanoidRigType.R15 then h.HipHeight + racine.Size.Y / 2 else 3
	return racine.Position - murs.Carte.Centre - Vector3.new(0, haut, 0)
end

-- `oui` : le joueur dirige son personnage, pas un robot.
function MarcheController.marcher(oui: boolean)
	aPied = oui
	avant = nil
	if not oui then
		doigt = false
		local _, h = racineDe(joueur)
		if h and h.WalkSpeed > StarterPlayer.CharacterWalkSpeed then
			h.WalkSpeed = StarterPlayer.CharacterWalkSpeed
		end
	end
end

-- Touche de course enfoncée, ou relâchée.
function MarcheController.courir(oui: boolean)
	tenue = oui
end

-- Tombé de son robot, il ne peut que marcher : celui qui l'a fait sortir doit pouvoir le rattraper.
local function sprinte(): boolean
	return aPied and not DecorController.arene()
end

local function repos(): number
	return if sprinte() then REPOS else FUITE
end

-- Vrai tant qu'il court pour de bon.
function MarcheController.court(): boolean
	local _, h = racineDe(joueur)
	return sprinte() and (tenue or doigt) and h ~= nil and h.MoveDirection.Magnitude > 0.1 and not PreferencesController.bloque()
end

local function allure()
	local _, h = racineDe(joueur)
	if not (aPied and h) then
		return
	end
	local maintenant = os.clock()
	if h.MoveDirection.Magnitude > 0.1 then
		bouge = maintenant
	elseif maintenant - bouge > ARRET then
		doigt = false
	end
	local vitesse = StarterPlayer.CharacterWalkSpeed * (if MarcheController.court() then COURSE else 1)
	if math.abs(h.WalkSpeed - vitesse) > 0.01 then
		h.WalkSpeed = vitesse
	end
end

local function corpsVisible(personnage: Model): { BasePart }
	local parts: { BasePart } = {}
	for _, d in personnage:GetChildren() do
		if d:IsA("BasePart") and d.Transparency < 0.9 and d.LocalTransparencyModifier < 0.5 then
			table.insert(parts, d)
		end
	end
	return parts
end

-- Dash là où on marche, ou tout droit : un éclair (Eclair). On est à l'arrivée d'un coup, rien à traverser.
function MarcheController.dash()
	local racine, h = racineDe(joueur)
	local maintenant = os.clock()
	if not (aPied and racine and h) or h.Health <= 0 or h.Sit or racine.Anchored or joueur:GetAttribute("Mort") or maintenant - dernier < repos() or PreferencesController.bloque() then
		return
	end
	local vers = h.MoveDirection
	if vers.Magnitude < 0.1 then
		vers = racine.CFrame.LookVector
	end
	vers *= PLAT
	vers = if vers.Magnitude > 0.01 then vers.Unit else Vector3.zAxis
	local place = bon or pieds(racine, h)
	local places = Eclair.tracer(murs, place, vers)
	if not Eclair.utile(places) then
		return
	end
	dernier = maintenant
	local arrive = places[#places]
	EffetsController.eclairer(Eclair.resume(places, racine.Position - place), vers, corpsVisible(racine.Parent :: Model))
	racine.CFrame = CFrame.lookAlong(racine.Position + arrive - place, vers)
	racine.AssemblyLinearVelocity = vers * h.WalkSpeed + Vector3.new(0, math.max(racine.AssemblyLinearVelocity.Y, 0), 0)
	bon = arrive
	vus[joueur] = racine.Position
	VisionController.elancer()
end

-- Après chaque image de physique : les murs tiennent, même si l'image saccade.
local function garder(dt: number)
	local racine, h = racineDe(joueur)
	local carte = DecorController.carte()
	if murs.Carte ~= carte then
		murs, bon = Murs.nouveau(carte), nil
	end
	if not (aPied and racine and h) or racine.Anchored or h.Health <= 0 or (racine.Position - carte.Centre).Magnitude > 700 then
		bon = nil
		return
	end
	local ici = pieds(racine, h)
	local v = racine.AssemblyLinearVelocity
	local place, permise, gene = murs:conduire(bon, ici, v, dt, SERRE)
	bon = place
	local ecart = (place - ici) * PLAT
	if ecart.Magnitude > 0.02 then
		racine.CFrame += ecart
	end
	if gene and (v * PLAT).Magnitude > 20 then
		racine.AssemblyLinearVelocity = Vector3.new(permise.X, v.Y, permise.Z)
	end
end

-- Les autres joueurs qui dashent : on le voit à leur déplacement, personne n'a rien à envoyer.
local function trainer(dt: number)
	local camera = workspace.CurrentCamera
	local maintenant = os.clock()
	for _, j in Players:GetPlayers() do
		local racine = racineDe(j)
		local personnage = j.Character
		local ancienne = vus[j]
		vus[j] = if racine then racine.Position else nil
		if j ~= joueur and racine and personnage and camera and ancienne and not racine.Anchored then
			local fait = (racine.Position - ancienne) * PLAT
			-- Un dash le déplace d'un coup sans lui donner de vitesse ; lancé par un robot, il en a.
			local vite = racine.AssemblyLinearVelocity.Magnitude < 45 and fait.Magnitude > math.max(RAPIDE * dt, 1.2) and fait.Magnitude < 20
			if vite and maintenant - (traines[j] or 0) > 0.6 and (camera.CFrame.Position - racine.Position).Magnitude < 160 then
				traines[j] = maintenant
				-- Il n'est encore qu'au début de son trajet : le trait part de là où on l'a vu en dernier.
				EffetsController.eclairer({ ancienne, racine.Position, racine.Position + fait.Unit * 4 }, fait.Unit, corpsVisible(personnage))
			end
		end
	end
end

-- Vue de Roblox, à pied : la manette et le doigt n'ont pas de réglage de sensibilité à eux.
local function regarder()
	local camera = workspace.CurrentCamera
	if not (aPied and camera) or camera.CameraType ~= Enum.CameraType.Custom then
		avant = nil
		return
	end
	local ici = camera.CFrame.LookVector
	local facteur, inverse = PreferencesController.sensibilite()
	if avant and (facteur ~= 1 or inverse) and (avant - ici).Magnitude > 1e-4 then
		local lacet, site = Regard.ajuster(avant, ici, facteur, inverse)
		local recul = (camera.CFrame.Position - camera.Focus.Position).Magnitude
		local tour = CFrame.fromOrientation(site, lacet, 0)
		camera.CFrame = tour + camera.Focus.Position - tour.LookVector * recul
		ici = tour.LookVector
	end
	avant = ici
end

local function interface()
	local gui = Habillage.ecran("Marche")
	bouton = Habillage.tactile(gui, "Dash", "Dash", "DASH", Habillage.Couleurs.Mouvement)
	boutonCourse = Habillage.tactile(gui, "Sprint", "Sprint", "SPRINT", Habillage.Couleurs.Mouvement)
	bouton.Objet.Visible, boutonCourse.Objet.Visible = false, false
	bouton.Objet.Activated:Connect(MarcheController.dash)
	boutonCourse.Objet.Activated:Connect(function()
		doigt = not doigt
		bouge = os.clock()
	end)
	gui.Parent = joueur:WaitForChild("PlayerGui")
	-- À gauche du bouton de saut de Roblox, qui grandit sur tablette.
	local function placer()
		local petit = math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) <= 500
		local k = PreferencesController.valeurs().BoutonsTactiles / 100
		local cote = (if petit then 62 else 92) * k
		bouton.Objet.Size, boutonCourse.Objet.Size = UDim2.fromOffset(cote, cote), UDim2.fromOffset(cote, cote)
		Habillage.grossir(bouton.Texte, math.max(cote * 0.2, 13))
		Habillage.grossir(boutonCourse.Texte, math.max(cote * 0.2, 13))
		bouton.Objet.Position = if petit then UDim2.new(1, -108 - cote / 2, 1, -52) else UDim2.new(1, -186 - cote / 2, 1, -140)
		-- La course au-dessus du dash.
		boutonCourse.Objet.Position = bouton.Objet.Position - UDim2.fromOffset(0, cote + 10)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placer)
	PreferencesController.surChangement(placer)
end

function MarcheController.demarrer()
	interface()
	RunService.Heartbeat:Connect(garder)
	Players.PlayerRemoving:Connect(function(j)
		traines[j], vus[j] = nil, nil
	end)
	RunService:BindToRenderStep("Marche", Enum.RenderPriority.Camera.Value + 1, function(dt)
		regarder()
		trainer(dt)
		allure()
		local vu = aPied and UserInputService.TouchEnabled and PreferencesController.appareil() == "Tactile"
		bouton.Objet.Visible, boutonCourse.Objet.Visible = vu, vu and sprinte()
		Habillage.allumer(boutonCourse, if doigt then Habillage.Couleurs.Accent else Habillage.Couleurs.Mouvement, true)
		Habillage.allumer(bouton, Habillage.Couleurs.Mouvement, os.clock() - dernier >= repos())
	end)
end

return MarcheController
