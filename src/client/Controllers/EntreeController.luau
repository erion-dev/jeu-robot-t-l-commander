--!strict
-- L'entrée du robot : chaque fois qu'on arrive dans une arène, notre robot tombe du ciel, s'écrase, se réveille, et la caméra finit
-- dans son dos, là où l'on joue. Le scénario est dans shared/Film/Entree. Seul notre écran la montre : le vrai robot, lui, est déjà à sa
-- place, immobile et protégé (RobotService, attribut `Entree`) jusqu'à ce que nous disions que c'est fini. PASSER, Espace, Entrée ou B
-- l'abrègent ; sans « Cinématiques » dans les réglages, on joue tout de suite.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Entree = require(Shared.Film.Entree)
local Regard = require(Shared.Reglages.Regard)
local Arachnide = require(Shared.Robots.Arachnide)
local Taille = require(Shared.Robots.Taille)
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local Plateau = require(script.Parent.Plateau)
local PreferencesController = require(script.Parent.PreferencesController)
local RobotPieces = require(script.Parent.RobotPieces)
local SonController = require(script.Parent.SonController)
local ViseeController = require(script.Parent.ViseeController)

local EntreeController = {}

local P = Habillage.Polices
local SITE = math.rad(-12) -- la vue de jeu où elle finit : un peu vers le bas
local MONTAGE = 4 -- secondes au plus, écran noir, le temps que le robot arrive
local PASSE = 0.25 -- secondes de fondu quand on passe
local SILENCE = 1 -- secondes pour que les bruits de la scène s'éteignent
local OUVRE = 0.35 -- secondes pour sortir du noir
local NOUVELLE = 0.3 -- secondes : dans une arène déjà construite, le voyage finit parfois avant que le serveur n'annonce la scène

local SONS = { "FilmReveil", "FilmMoteur", "FilmTitre" }
local BRUITS = 0.5 -- secondes d'écran noir de plus, au plus, pour les attendre

local joueur = Players.LocalPlayer
local prets = false -- ces sons sont chargés

type Titre = { Groupe: CanvasGroup, Grandeur: UIScale, Trait: Frame }

-- Le nom du joueur, et dessous celui de l'arène. Tout s'efface d'un bloc.
local function titrer(gui: ScreenGui, arene: string): Titre
	local groupe = Instance.new("CanvasGroup")
	groupe.Name = "Titre"
	groupe.AnchorPoint = Vector2.new(0.5, 0.5)
	groupe.Position = UDim2.fromScale(0.5, 0.74)
	groupe.Size = UDim2.new(0.9, 0, 0, 150)
	groupe.BackgroundTransparency = 1
	groupe.GroupTransparency = 1
	groupe.Visible = false
	groupe.ZIndex = 3
	groupe.Parent = gui
	local nom = Habillage.centrer(Habillage.texte(groupe, joueur.DisplayName, 70, P.Choc, UDim2.fromScale(0.5, 0.34), UDim2.new(0.86, 0, 0, 72)))
	nom.AnchorPoint = Vector2.new(0.5, 0.5)
	Habillage.ajuster(nom, 70)
	Habillage.cerner(nom, 3)
	local grandeur = Instance.new("UIScale")
	grandeur.Parent = nom
	local trait = Habillage.filet(groupe, UDim2.fromScale(0.5, 0.64), UDim2.new(), true)
	trait.AnchorPoint = Vector2.new(0.5, 0.5)
	local lieu = Habillage.centrer(Habillage.texte(groupe, arene, 28, P.Titre, UDim2.fromScale(0.5, 0.82), UDim2.new(0.86, 0, 0, 32), Habillage.Couleurs.Accent))
	lieu.AnchorPoint = Vector2.new(0.5, 0.5)
	Habillage.ajuster(lieu, 28)
	Habillage.cerner(lieu, 2)
	return { Groupe = groupe, Grandeur = grandeur, Trait = trait }
end

-- `t` : secondes depuis l'impact.
local function animerTitre(titre: Titre, t: number)
	local u = t - Entree.Titre
	local entre = 1 - (1 - math.clamp(u / 0.4, 0, 1)) ^ 3
	local vu = math.clamp(u / 0.15, 0, 1) * math.clamp((Entree.TitreFin - t) / 0.3, 0, 1)
	titre.Groupe.Visible = vu > 0
	titre.Groupe.GroupTransparency = 1 - vu
	titre.Grandeur.Scale = 1.3 - 0.32 * entre + 0.012 * math.max(u, 0)
	titre.Trait.Size = UDim2.new(0, 420 * entre, 0, 3)
end

local function monRobot(): (Model?, BasePart?)
	local dossier = workspace:FindFirstChild("Robots")
	local modele = if dossier then dossier:FindFirstChild(`Robot_{joueur.UserId}`) :: Model? else nil
	return modele, if modele then modele:FindFirstChild("Racine") :: BasePart? else nil
end

local function filmer(modele: Model, racine: BasePart, ecran: Plateau.Ecran, apres: Plateau.Apres, veutPasser: () -> boolean, rendre: () -> ())
	local carte = DecorController.carte()
	local camera = workspace.CurrentCamera :: Camera
	Plateau.isoler(ecran.Gui, apres)
	DecorController.lever() -- notre noir à nous le remplace
	apres(function()
		ViseeController.liberer(false)
	end)
	ViseeController.liberer(true) -- la souris peut cliquer sur PASSER
	UserInputService.MouseIconEnabled = true

	-- Où l'on finit : la vue de jeu, dans le dos du robot, au recul que le joueur avait.
	local champ = PreferencesController.valeurs().Champ
	local recul = math.clamp((camera.CFrame.Position - camera.Focus.Position).Magnitude, Regard.Pres, Regard.Loin)
	local _, cap = racine.CFrame:ToOrientation()
	local depart = CFrame.fromOrientation(0, cap, 0) + racine.Position
	local fin, point = ViseeController.vue(racine.Position - Vector3.new(0, Arachnide.Racine.Hauteur, 0), CFrame.fromOrientation(SITE, cap, 0), recul)
	local s = Entree.preparer(depart, fin, (fin.Position - point).Magnitude, champ, carte.Plafond, carte.Eau or carte.Lune, ViseeController.place)
	local image = Entree.image(s, 0)

	local dossier = Instance.new("Folder")
	dossier.Name = "Entree"
	-- L'image du robot suit cette pièce. Le vrai reste à sa place.
	local corps = RobotPieces.forme(dossier, Enum.PartType.Block, Vector3.one, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	corps.Transparency = 1
	corps.CFrame = image.Robot.Cadre
	local lampes: { { Lumiere: Light, Force: number } } = {}
	for _, l in Entree.lampes(s) do
		local _, lumiere = Plateau.projecteur(dossier, l, true)
		table.insert(lampes, { Lumiere = lumiere, Force = l.Force })
	end
	dossier.Parent = workspace
	local net = Instance.new("DepthOfFieldEffect")
	net.Name = "EntreeNet"
	net.NearIntensity = 0
	net.Parent = Lighting
	apres(function()
		dossier:Destroy()
		net:Destroy()
	end)

	local function poser()
		local r = image.Robot
		corps.CFrame = r.Cadre
		AnimationController.film(modele, {
			Vitesse = r.Vitesse, Penche = r.Penche, Baisse = r.Baisse, Tete = r.Tete, Bras = r.Bras, Ouverture = r.Ouverture,
			Lumiere = r.Lumiere, Canon = r.Canon, Charge = r.Charge, Lacet = cap + r.Lacet, Site = r.Site,
		})
	end
	poser()
	AnimationController.detacher(modele, corps)
	apres(function()
		AnimationController.detacher(modele, nil)
		AnimationController.film(modele, nil)
	end)
	apres(function()
		camera.CFrame = fin
		camera.Focus = CFrame.new(point)
		camera.FieldOfView = champ
		camera.CameraType = Enum.CameraType.Custom
		ViseeController.caler()
	end)

	local passe = false
	ContextActionService:BindActionAtPriority("EntreePasser", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			passe = true
		end
		return Enum.ContextActionResult.Sink
	end, false, 4000, Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.ButtonB)
	apres(function()
		ContextActionService:UnbindAction("EntreePasser")
	end)

	local titre = titrer(ecran.Gui, carte.Titre)
	local function son(nom: string, force: number?, hauteur: number?)
		SonController.jouer(nom, ecran.Gui, hauteur, force)
	end
	local actions: { [string]: () -> () } = {
		-- Le bruit, la poussière et le cratère viennent d'AnimationController : il voit le robot toucher le sol.
		Impact = function()
			Plateau.trembler(1.5)
		end,
		Reveil = function()
			son("FilmReveil")
		end,
		Leve = function()
			son("FilmMoteur", 0.7)
			Plateau.trembler(0.15)
		end,
		Titre = function()
			son("FilmTitre", 0.6)
			Plateau.trembler(0.25)
		end,
		Charge = function()
			son("Charge", 0.8, 0.9)
		end,
		Pince = function()
			son("Geste", 1.1, 1.1)
		end,
		Libre = rendre,
	}

	local t, fondu, evenement = 0, 0, 1
	Plateau.tourner("Entree", function(dt)
		t = math.min(t + math.min(dt, 0.1), s.Duree)
		image = Entree.image(s, t)
		poser()
		for _, l in lampes do
			l.Lumiere.Brightness = l.Force * image.Lumiere
			l.Lumiere.Enabled = image.Lumiere > 0.02
		end
		net.FocusDistance, net.InFocusRadius = image.Net, image.Net * 0.5
		net.FarIntensity = image.Flou
		net.Enabled = image.Flou > 0.02
		passe = passe or veutPasser()
		if passe then
			fondu += dt / PASSE
			rendre()
		end
		Plateau.montrer(ecran, image.Bandes, math.clamp(math.max(1 - t / OUVRE, fondu), 0, 1))
		animerTitre(titre, t - s.Chute)
		while not passe and evenement <= #Entree.Evenements and t - s.Chute >= Entree.Evenements[evenement].A do
			local faire = actions[Entree.Evenements[evenement].Nom]
			evenement += 1
			faire()
		end
	end, function()
		return image.Camera, image.Champ, image.Net
	end, function()
		return t >= s.Duree or fondu >= 1 or modele.Parent == nil or modele:GetAttribute("Detruit") == true or DecorController.carte() ~= carte
	end, apres)
end

-- Notre robot, une fois monté à l'écran ; nil : il n'arrive pas, ou le joueur ne veut pas de scène.
local function attendre(): (Model?, BasePart?)
	local carte = DecorController.carte()
	local debut = os.clock()
	while os.clock() - debut < MONTAGE and DecorController.carte() == carte do
		local modele, racine = monRobot()
		if modele and Taille.de(modele) > 1 then
			return nil, nil -- le géant a la sienne : il grandit devant tout le monde (AnimationController)
		end
		if modele and racine and AnimationController.monte(modele) and (prets or os.clock() - debut > BRUITS) then
			return modele, racine
		end
		task.wait()
	end
	return nil, nil
end

-- Appelé quand le décor est là, rideau encore fermé. Rend vrai si la scène a eu lieu : le rideau est déjà ouvert.
local function jouer(): boolean
	local debut = os.clock()
	while not joueur:GetAttribute("Entree") and os.clock() - debut < NOUVELLE do
		task.wait()
	end
	if not joueur:GetAttribute("Entree") then
		return false -- on arrive pour regarder : pas de robot
	end
	local rendu = false
	local function rendre()
		if not rendu then
			rendu = true
			local evenement = ReplicatedStorage:FindFirstChild("Entree") :: RemoteEvent?
			if evenement then
				evenement:FireServer()
			end
		end
	end
	local modele: Model?, racine: BasePart? = nil, nil
	if PreferencesController.valeurs().Film then
		modele, racine = attendre()
	end
	if not modele or not racine then
		rendre() -- pas de scène : on joue tout de suite
		return false
	end
	local passe = false
	local ecran = Plateau.ecran("Entree", function()
		passe = true
	end)
	ecran.Noir.BackgroundTransparency = 0
	ecran.Gui.Parent = joueur:WaitForChild("PlayerGui")
	Plateau.jouer("Entree", function(apres)
		apres(rendre)
		filmer(modele :: Model, racine :: BasePart, ecran, apres, function()
			return passe
		end, rendre)
	end)
	ecran.Passer.Objet.Visible = false
	local titre = ecran.Gui:FindFirstChild("Titre") :: CanvasGroup?
	if titre then
		titre.Visible = false
	end
	-- Finie d'elle-même, il n'y a rien à cacher ; passée, le noir s'en va. Les bruits, eux, finissent doucement.
	task.spawn(function()
		local noir = 1 - ecran.Noir.BackgroundTransparency
		local fin = os.clock()
		while os.clock() - fin < SILENCE do
			Plateau.montrer(ecran, 0, noir * math.max(1 - (os.clock() - fin) / PASSE, 0))
			for _, x in ecran.Gui:GetChildren() do
				if x:IsA("Sound") then
					x.Volume *= 0.95
				end
			end
			task.wait()
		end
		ecran.Gui:Destroy()
	end)
	return true
end

function EntreeController.demarrer()
	DecorController.surEntree(jouer)
	-- Dès maintenant, pour ne pas les attendre écran noir en arrivant.
	task.spawn(function()
		SonController.charger(SONS)
		prets = true
	end)
end

return EntreeController
