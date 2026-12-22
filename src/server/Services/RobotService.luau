--!strict
-- Donne un robot à chaque joueur. Le joueur contrôle les mouvements de la racine (conduite fluide) ;
-- le serveur vérifie sa vitesse et sa position, et ramène le robot à la dernière bonne place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)

local RobotService = {}

local CONTROLE = 0.25 -- secondes entre deux vérifications
local MARGE_VITESSE = 1.6
local MARGE_STUDS = 3
local LIMITE = 75 -- distance au centre
local BAS, HAUT = -10, 25

type Suivi = { Racine: BasePart, Depart: CFrame, Bonne: CFrame, Quand: number, Place: number }
local suivis: { [Player]: Suivi } = {}
local departs: { CFrame } = {}
local dossier: Folder

local function placeLibre(): number
	for i in departs do
		local prise = false
		for _, suivi in suivis do
			prise = prise or suivi.Place == i
		end
		if not prise then
			return i
		end
	end
	return math.random(#departs)
end

local function creer(joueur: Player)
	if suivis[joueur] then
		return
	end
	local place = placeLibre()
	local depart = departs[place] * CFrame.new(0, Arachnide.Racine.Hauteur, 0)

	local modele = Instance.new("Model")
	modele.Name = `Robot_{joueur.UserId}`
	modele:SetAttribute("Robot", "Arachnide")
	modele:SetAttribute("Pilote", joueur.UserId)

	local racine = Instance.new("Part")
	racine.Name = "Racine"
	racine.Size = Arachnide.Racine.Taille
	racine.CFrame = depart
	racine.Transparency = 1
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

	modele.Parent = dossier
	racine:SetNetworkOwner(joueur)
	suivis[joueur] = { Racine = racine, Depart = depart, Bonne = depart, Quand = os.clock(), Place = place }
end

local function retirer(joueur: Player)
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
	local p = suivi.Racine.Position
	local trajet = (p - suivi.Bonne.Position) * Vector3.new(1, 0, 1)
	-- « not (a <= b) » refuse aussi les positions NaN.
	if not (p.Y >= BAS and p.Y <= HAUT and Vector3.new(p.X, 0, p.Z).Magnitude <= LIMITE) then
		ramener(suivi, suivi.Depart)
	elseif not (trajet.Magnitude <= Arachnide.Vitesse * MARGE_VITESSE * dt + MARGE_STUDS) then
		ramener(suivi, suivi.Bonne)
	else
		suivi.Bonne = suivi.Racine.CFrame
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
