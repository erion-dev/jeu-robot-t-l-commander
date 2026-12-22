--!strict
-- Donne un robot à chaque joueur. Le joueur contrôle les mouvements de la racine (conduite fluide) ;
-- le serveur vérifie sa vitesse et sa position, et ramène le robot à la dernière bonne place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Turbo = require(ReplicatedStorage.Shared.Robots.Turbo)
local CombatService = require(script.Parent.CombatService)

local RobotService = {}

local CONTROLE = 0.25 -- secondes entre deux vérifications
local MARGE_VITESSE = 1.6
local MARGE_STUDS = 3
local MARGE_COUP = 6 -- en plus, juste après avoir été repoussé
local MARGE_DASH = 11 -- en plus, juste après un élan
local VOL_MAX = Turbo.Vol + 3.5 -- secondes en l'air : au-delà, il triche
local LIMITE = 75 -- distance au centre
local BAS, HAUT = -10, 25

type Suivi = { Racine: BasePart, Depart: CFrame, Bonne: CFrame, Quand: number, Allure: number, Dash: number, Sol: number, BonneSol: CFrame }
local suivis: { [Player]: Suivi } = {}
local departs: { CFrame } = {}
local dossier: Folder

-- Place de départ la plus éloignée des autres robots.
local function meilleurePlace(): number
	local choix, record = 1, -1
	for i, depart in departs do
		local proche = math.huge
		for _, modele in dossier:GetChildren() do
			local r = (modele :: Model).PrimaryPart
			if r then
				proche = math.min(proche, (r.Position - depart.Position).Magnitude)
			end
		end
		if proche > record then
			choix, record = i, proche
		end
	end
	return choix
end

-- Zone invisible où un tir peut toucher ; suit la racine sans la freiner.
local function zone(racine: BasePart, nom: string, taille: Vector3, place: CFrame)
	local p = Instance.new("Part")
	p.Name = nom
	p.Size = taille
	p.CFrame = racine.CFrame * place
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	local soudure = Instance.new("WeldConstraint")
	soudure.Part0, soudure.Part1 = racine, p
	soudure.Parent = p
	p.Parent = racine.Parent
end

-- Construit la partie serveur d'un robot (joueur ou IA), sans la placer dans le monde.
function RobotService.fabriquer(nom: string, titre: string, pilote: number, depart: CFrame): (Model, BasePart)
	local ancien = dossier:FindFirstChild(nom)
	if ancien then
		ancien:Destroy()
	end
	local modele = Instance.new("Model")
	modele.Name = nom
	modele:SetAttribute("Robot", "Arachnide")
	modele:SetAttribute("Pilote", pilote)
	modele:SetAttribute("Titre", titre)

	local racine = Instance.new("Part")
	racine.Name = "Racine"
	racine.Size = Arachnide.Racine.Taille
	racine.CFrame = depart
	racine.Transparency = 1
	racine.CollisionGroup = "Robots"
	racine.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
	racine.Parent = modele
	modele.PrimaryPart = racine

	local attache = Instance.new("Attachment")
	attache.Name = "Centre"
	attache.Parent = racine

	local moteur = Instance.new("LinearVelocity")
	moteur.Name = "Moteur"
	moteur.Attachment0 = attache
	moteur.RelativeTo = Enum.ActuatorRelativeTo.World
	moteur.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	moteur.MaxAxesForce = Vector3.new(1, 1, 1) * racine:GetMass() * 700
	moteur.VectorVelocity = Vector3.zero
	moteur.Parent = racine

	local cap = Instance.new("AlignOrientation")
	cap.Name = "Cap"
	cap.Mode = Enum.OrientationAlignmentMode.OneAttachment
	cap.Attachment0 = attache
	cap.CFrame = depart.Rotation
	cap.MaxTorque = 1e7
	cap.Responsiveness = 60
	cap.Parent = racine

	local bas = -Arachnide.Racine.Hauteur
	zone(racine, "ZoneTete", Vector3.new(5.4, 4, 5.4), CFrame.new(0, 7.6 + bas, 0))
	for i, patte in Arachnide.Pattes do
		local sens = CFrame.new(patte.Hanche.X, 0, patte.Hanche.Z) * CFrame.Angles(0, -patte.Azimut, 0)
		zone(racine, `ZonePatte{i}`, Vector3.new(1.8, 4.6, 4.2), CFrame.new(0, bas + 2.4, 0) * sens * CFrame.new(0, 0, -2.3))
	end
	return modele, racine
end

function RobotService.placer(modele: Model)
	modele.Parent = dossier
end

function RobotService.depart(): CFrame
	return departs[meilleurePlace()] * CFrame.new(0, Arachnide.Racine.Hauteur, 0)
end

local retirer: (Player) -> ()

local function creer(joueur: Player)
	if suivis[joueur] or not joueur:IsDescendantOf(Players) then
		return
	end
	local depart = RobotService.depart()
	local modele, racine = RobotService.fabriquer(`Robot_{joueur.UserId}`, joueur.DisplayName, joueur.UserId, depart)
	CombatService.inscrire(modele, joueur, function()
		retirer(joueur)
		creer(joueur)
	end)
	RobotService.placer(modele)
	racine:SetNetworkOwner(joueur)
	suivis[joueur] = { Racine = racine, Depart = depart, Bonne = depart, Quand = os.clock(), Allure = 1, Dash = 0, Sol = os.clock(), BonneSol = depart }
end

function retirer(joueur: Player)
	local suivi = suivis[joueur]
	suivis[joueur] = nil
	if suivi and suivi.Racine.Parent then
		suivi.Racine.Parent:Destroy()
	end
end

local function ramener(suivi: Suivi, cf: CFrame)
	suivi.Racine.AssemblyLinearVelocity = Vector3.zero
	suivi.Racine.AssemblyAngularVelocity = Vector3.zero
	suivi.Racine.CFrame = cf
	suivi.Bonne = cf
end

local function verifier(joueur: Player, suivi: Suivi)
	local maintenant = os.clock()
	local dt = maintenant - suivi.Quand
	suivi.Quand = maintenant
	if not suivi.Racine:IsDescendantOf(workspace) then
		-- Tombé dans le vide : on en refait un.
		suivis[joueur] = nil
		creer(joueur)
		return
	end
	local modele = suivi.Racine.Parent :: Model
	if modele:GetAttribute("Detruit") then
		return
	end
	-- Un robot blessé doit aller moins vite ; la limite baisse en une seconde, le temps qu'il freine.
	suivi.Allure = math.max(CombatService.allure(modele), suivi.Allure - dt)
	local hauteur = CombatService.hauteur(modele)
	if hauteur > 1 then
		suivi.Allure = math.max(suivi.Allure, 0.85) -- en l'air, les pattes perdues ne freinent plus
	end
	if hauteur < 4 then
		suivi.Sol = maintenant
	end
	local marge = MARGE_STUDS
		+ (if CombatService.pousse(modele) then MARGE_COUP else 0)
		+ (if maintenant - suivi.Dash < 0.8 then MARGE_DASH else 0)
	local p = suivi.Racine.Position
	local trajet = (p - suivi.Bonne.Position) * Vector3.new(1, 0, 1)
	-- « not (a <= b) » refuse aussi les positions NaN.
	if not (p.Y >= BAS and p.Y <= HAUT and Vector3.new(p.X, 0, p.Z).Magnitude <= LIMITE) then
		ramener(suivi, suivi.Depart)
	elseif not (trajet.Magnitude <= Arachnide.Vitesse * suivi.Allure * MARGE_VITESSE * dt + marge) then
		ramener(suivi, suivi.Bonne)
	elseif maintenant - suivi.Sol > VOL_MAX then
		suivi.Sol = maintenant
		ramener(suivi, suivi.BonneSol)
	else
		suivi.Bonne = suivi.Racine.CFrame
		if hauteur < 1 then
			suivi.BonneSol = suivi.Bonne
		end
	end
end

function RobotService.robotDe(joueur: Player): Model?
	local suivi = suivis[joueur]
	return if suivi then suivi.Racine.Parent :: Model? else nil
end

function RobotService.demarrer(places: { CFrame })
	departs = places
	dossier = Instance.new("Folder")
	dossier.Name = "Robots"
	dossier.Parent = workspace

	-- Élan annoncé par le joueur : seulement si le précédent est assez vieux.
	local elan = Instance.new("RemoteEvent")
	elan.Name = "Dash"
	elan.OnServerEvent:Connect(function(joueur: Player, vers: any)
		local suivi = suivis[joueur]
		if suivi and os.clock() - suivi.Dash >= Turbo.ReposDash - 0.2 then
			suivi.Dash = os.clock()
			local plat = if typeof(vers) == "Vector3" then vers * Vector3.new(1, 0, 1) else Vector3.zero
			if plat.Magnitude > 0.1 and plat.Magnitude < 1e3 and suivi.Racine.Parent then
				CombatService.elancer(suivi.Racine.Parent :: Model, plat.Unit)
			end
		end
	end)
	elan.Parent = ReplicatedStorage

	Players.PlayerAdded:Connect(creer)
	Players.PlayerRemoving:Connect(retirer)
	for _, joueur in Players:GetPlayers() do
		creer(joueur)
	end
	task.spawn(function()
		while true do
			task.wait(CONTROLE)
			for joueur, suivi in table.clone(suivis) do
				verifier(joueur, suivi)
			end
		end
	end)
end

return RobotService
