--!strict
-- Dans le hangar, on marche avec son personnage. Dans une arène, télécommande : les commandes habituelles de Roblox
-- (clavier, manche tactile, manette) dirigent le robot par rapport à la caméra ; le personnage est assis dedans (PosteController).
-- Robot détruit, on marche dans l'arène jusqu'au suivant (SortieController). Pour partir, retour au hangar. Les autres touches sont celles des paramètres : retour au hangar, sauter
-- (encore en l'air : double saut ; maintenir : voler), élan et course (à pied aussi).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Reglages = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Conduite = require(ReplicatedStorage.Shared.Robots.Conduite)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local Regard = require(ReplicatedStorage.Shared.Reglages.Regard)
local Demolition = require(ReplicatedStorage.Shared.Cartes.Demolition)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Turbo = require(ReplicatedStorage.Shared.Robots.Turbo)
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local EffetsController = require(script.Parent.EffetsController)
local Habillage = require(script.Parent.Habillage)
local MarcheController = require(script.Parent.MarcheController)
local MenuController = require(script.Parent.MenuController)
local PartieController = require(script.Parent.PartieController)
local PreferencesController = require(script.Parent.PreferencesController)
local SonController = require(script.Parent.SonController)
local SortieController = require(script.Parent.SortieController)
local ViseeController = require(script.Parent.ViseeController)
local VisionController = require(script.Parent.VisionController)

local PilotageController = {}

local joueur = Players.LocalPlayer
local commandes: any
local racine: BasePart?
local pilote = false -- dans une arène, aux commandes ou dans le public ; sinon on marche
local conduite: Conduite.Conduite?
local boutonHangar: Habillage.Bouton
local sauts: { [any]: boolean } = {} -- ce qui maintient le saut
local tenue = false -- touche de course enfoncée
local doigt = false -- course lancée au doigt : elle dure jusqu'à l'arrêt, ou un second appui
local bouge = 0 -- dernière fois que le manche a bougé
local ARRET = 0.35 -- au doigt : secondes sans bouger avant de ne plus courir
local marcheAvant: { Vitesse: number, Saut: number, Puissance: number }?
local lieu: Conduite.Lieu? -- les murs de l'arène où l'on est
local lieuTaille = 1 -- pour un robot de cette taille
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function humanoide(): Humanoid?
	return joueur.Character and joueur.Character:FindFirstChildOfClass("Humanoid")
end

-- Le personnage reste sur place pendant qu'on pilote : ses commandes servent au robot.
local function appliquer()
	local camera = workspace.CurrentCamera
	local h = humanoide()
	pilote = DecorController.arene() and not SortieController.aPied()
	local enPilotage = pilote and racine ~= nil
	MarcheController.marcher(not pilote) -- d'abord : il rend sa vitesse normale à celui qui courait
	if h then
		if pilote and not marcheAvant then
			marcheAvant = { Vitesse = h.WalkSpeed, Saut = h.JumpHeight, Puissance = h.JumpPower }
			h.WalkSpeed, h.JumpHeight, h.JumpPower, h.AutoRotate = 0, 0, 0, false
		elseif not pilote and marcheAvant then
			h.WalkSpeed, h.JumpHeight, h.JumpPower = marcheAvant.Vitesse, marcheAvant.Saut, marcheAvant.Puissance
			h.AutoRotate = true
			marcheAvant = nil
		end
	end
	local detruit = racine ~= nil and racine.Parent ~= nil and racine.Parent:GetAttribute("Detruit") == true
	ViseeController.regler(if enPilotage and not detruit then racine else nil)
	-- Plus de robot pendant une partie : on en regarde un autre.
	local vu = if pilote and not racine then PartieController.vu() else nil
	if camera then
		camera.CameraSubject = if enPilotage then racine else vu or h
	end
	-- L'ordre compte : le minimum ne doit jamais dépasser le maximum.
	if enPilotage or vu then
		local k = Taille.recul(Taille.de((if enPilotage then racine :: BasePart else vu :: BasePart).Parent))
		joueur.CameraMinZoomDistance = math.min(joueur.CameraMinZoomDistance, Regard.Pres)
		joueur.CameraMaxZoomDistance = Regard.Loin * k
		joueur.CameraMinZoomDistance = Regard.Pres * k
	else
		joueur.CameraMinZoomDistance = 0.5
		joueur.CameraMaxZoomDistance = 30
	end
	boutonHangar.Texte.Text = "Hangar" .. PreferencesController.indice("Hangar")
	boutonHangar.Objet.Visible = DecorController.arene()
end

-- Coup reçu par notre robot. `haut` : rebond, après avoir écrasé quelqu'un.
function PilotageController.pousser(poussee: Vector3, haut: number?)
	if conduite then
		Conduite.pousser(conduite, poussee)
		if haut then
			Turbo.rebondir(conduite.Turbo, haut)
		end
	end
end

-- La chaîne d'un harpon nous tire.
function PilotageController.trainer(traine: Conduite.Traine, haut: number?)
	if conduite then
		Conduite.trainer(conduite, traine, haut)
	end
end

-- L'élan vient de percuter un robot.
function PilotageController.arreter(poussee: Vector3)
	if conduite then
		conduite.Turbo.Dash = 0
		conduite.Vitesse = poussee
	end
end

local function direction(): Vector3
	local camera = workspace.CurrentCamera
	if not (pilote and commandes and camera) or PreferencesController.bloque() then
		return Vector3.zero
	end
	local m = commandes:GetMoveVector()
	local avant = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if avant.Magnitude < 1e-3 or m.Magnitude < 0.08 then
		return Vector3.zero
	end
	avant = avant.Unit
	local voulu = Vector3.new(-avant.Z, 0, avant.X) * m.X - avant * m.Z
	return if voulu.Magnitude > 1 then voulu.Unit else voulu
end

-- `cle` : touche ou doigt qui maintient le saut.
function PilotageController.sauter(cle: any, appuye: boolean)
	sauts[cle] = if appuye and pilote and racine and not PreferencesController.bloque() then true else nil
	if sauts[cle] and racine and conduite then
		Conduite.sauter(conduite, racine)
	end
end

-- Au doigt : un appui lance la course, un autre l'arrête.
function PilotageController.courir()
	doigt = not doigt
	bouge = os.clock()
end

-- La course lancée au doigt est-elle en marche ?
function PilotageController.lance(): boolean
	return doigt
end

-- Élan dans la direction du manche, ou tout droit.
function PilotageController.dash()
	local camera, r, c, ici = workspace.CurrentCamera, racine, conduite, lieu
	if not (pilote and r and c and ici and camera) or PreferencesController.bloque() then
		return
	end
	local vers = direction()
	if vers.Magnitude < 0.1 then
		vers = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	-- Une patte ennemie dans la pince : l'élan part toujours en arrière et l'arrache.
	vers = AnimationController.recul(r) or vers
	if Conduite.dash(c, r, vers, ici) then
		SonController.jouer("Dash", r)
		local evenement = ReplicatedStorage:FindFirstChild("Dash") :: RemoteEvent?
		if evenement then
			evenement:FireServer(vers)
		end
	end
end

-- Turbos restants et élan prêt, de 0 à 1.
function PilotageController.turbo(): (number, number)
	if not conduite then
		return 1, 1
	end
	return conduite.Turbo.Carburant, 1 - conduite.Turbo.Repos / conduite.Turbo.Reglage.Repos
end

local function conduire(dt: number)
	if conduite then
		conduite.Court = false
	end
	if racine and conduite and pilote then
		local carte = DecorController.carte()
		local ici, k = lieu, Taille.de(racine.Parent)
		if not ici or ici.Murs.Carte ~= carte or lieuTaille ~= k then
			-- Un géant n'est arrêté que par ce qu'il ne peut pas casser.
			ici = { Murs = if k > 1 then Murs.nouveau(carte, Conduite.corps(k), Demolition.fragiles(carte)) else Murs.nouveau(carte), Rayon = rayon }
			lieu, lieuTaille = ici, k
		end
		if (racine.Position - carte.Centre).Magnitude < 600 then
			local vers = direction()
			if vers.Magnitude > 0.1 then
				bouge = os.clock()
			elseif os.clock() - bouge > ARRET then
				doigt = false
			end
			Conduite.avancer(conduite, racine, vers, dt, ici :: Conduite.Lieu, next(sauts) ~= nil, tenue or doigt)
		end
	end
	VisionController.courir(if pilote then conduite ~= nil and conduite.Court else MarcheController.court())
end

local function interface()
	local gui = Habillage.ecran("Telecommande")
	boutonHangar = Habillage.bouton(gui, "Hangar", " ", UDim2.new(), UDim2.fromOffset(170, 38), Habillage.Couleurs.Sombre, "Hangar")
	Habillage.ajuster(boutonHangar.Texte, 18) -- le nom d'un bouton de manette est long
	Habillage.ranger(boutonHangar, "Hangar", true)
	boutonHangar.Objet.Selectable = false -- à la manette : une touche
	boutonHangar.Objet.Activated:Connect(MenuController.rentrer)
	gui.Parent = joueur:WaitForChild("PlayerGui")
end

function PilotageController.demarrer()
	interface()
	PreferencesController.lier("Hangar", function(etat)
		if etat == Enum.UserInputState.Begin then
			MenuController.rentrer()
		end
		return nil
	end)
	-- Dans chaque arène, on arrive aux commandes d'un robot neuf.
	joueur:GetAttributeChangedSignal("Carte"):Connect(function()
		table.clear(sauts)
		doigt = false
		appliquer()
	end)
	joueur:GetAttributeChangedSignal("APied"):Connect(appliquer)
	PreferencesController.surChangement(appliquer)
	PartieController.surVu(appliquer)
	-- Avant les commandes de Roblox, qui gardent le bouton A pour elles.
	local priorite = Enum.ContextActionPriority.High.Value + 1
	PreferencesController.lier("Sauter", function(etat)
		PilotageController.sauter("touche", etat == Enum.UserInputState.Begin)
		-- À pied aussi, même si le joueur a choisi une autre touche que celle de Roblox.
		local h = humanoide()
		if etat == Enum.UserInputState.Begin and h and not pilote and not SortieController.debattre() then
			h.Jump = true
		end
		return Enum.ContextActionResult.Pass
	end, priorite)
	PreferencesController.lier("Dash", function(etat)
		if etat == Enum.UserInputState.Begin then
			if pilote then
				PilotageController.dash()
			else
				MarcheController.dash()
			end
		end
		return Enum.ContextActionResult.Sink
	end, priorite)
	PreferencesController.lier("Sprint", function(etat)
		tenue = etat == Enum.UserInputState.Begin
		MarcheController.courir(tenue)
		return Enum.ContextActionResult.Sink -- Maj ne verrouille pas la souris
	end, priorite)
	UserInputService.WindowFocusReleased:Connect(function()
		tenue = false -- la touche a été relâchée ailleurs : Roblox ne le dit pas
		MarcheController.courir(false)
	end)

	task.spawn(function()
		local module = joueur:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: ModuleScript
		commandes = (require :: any)(module):GetControls()
	end)
	joueur.CharacterAdded:Connect(function(personnage)
		personnage:WaitForChild("Humanoid", 10)
		marcheAvant = nil
		task.wait() -- la caméra de Roblox choisit d'abord le personnage
		appliquer()
	end)
	task.spawn(function()
		rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
		local robots = workspace:WaitForChild("Robots")
		local function suivre(modele: Instance)
			if modele.Name == `Robot_{joueur.UserId}` then
				local r = modele:WaitForChild("Racine", 30) :: BasePart?
				if r then
					conduite = Conduite.nouvelle(r)
					-- Robot détruit : on regarde la scène de l'extérieur.
					modele:GetAttributeChangedSignal("Detruit"):Connect(appliquer)
					racine = r
					appliquer()
				end
			end
		end
		robots.ChildAdded:Connect(suivre)
		robots.ChildRemoved:Connect(function(modele)
			if racine and racine.Parent == modele then
				racine = nil
				appliquer()
			end
		end)
		for _, modele in robots:GetChildren() do
			suivre(modele)
		end
	end)
	RunService.PreSimulation:Connect(conduire)
end

return PilotageController
