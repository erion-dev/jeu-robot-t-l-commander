--!strict
-- Le public : dans une arène, chaque joueur se tient au bord avec sa télécommande dans les mains. Les bras se plient pour la tenir,
-- les manches suivent son robot et il le regarde. Tout est calculé sur chaque écran, seulement pour l'arène où l'on est.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Attaches = require(ReplicatedStorage.Shared.Film.Attaches)
local Ouverture = require(ReplicatedStorage.Shared.Film.Ouverture)
local Posture = require(ReplicatedStorage.Shared.Film.Posture)
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local DecorController = require(script.Parent.DecorController)
local Telecommande = require(script.Parent.Telecommande)

local TribuneController = {}

local REGARD = 0.5 -- secondes entre deux recherches de nouveaux spectateurs
local COU = Vector2.new(math.rad(70), math.rad(45)) -- jusqu'où la tête tourne

type Joint = { Joint: any, Nom: string, Porteur: string, Dans: CFrame, Ici: CFrame }
type Spectateur = {
	Personnage: Model,
	Racine: BasePart,
	Buste: BasePart,
	Gabarit: Posture.Gabarit,
	Taille: number,
	Pieds: number, -- du centre de la racine jusqu'au sol
	Joints: { Joint },
	Tele: Telecommande.Tele,
	Tenue: Ouverture.Tele,
	MancheG: Vector2,
	MancheD: Vector2,
	Lacet: number,
	Site: number,
}

local spectateurs: { [Player]: Spectateur } = {}
local prepare: { [Player]: boolean } = {}
local dossier: Folder

-- Articulation qui porte cette pièce : les personnages récents ont des AnimationConstraint, les anciens des Motor6D.
local function joint(personnage: Model, nom: string, porteur: string): Joint?
	for _, d in personnage:GetDescendants() do
		if d:IsA("Motor6D") then
			local a, b = d.Part0, d.Part1
			if a and b and b.Name == nom and a.Name == porteur then
				return { Joint = d, Nom = nom, Porteur = porteur, Dans = d.C0, Ici = d.C1 }
			end
		elseif d:IsA("AnimationConstraint") then
			local a, b = d.Attachment0, d.Attachment1
			local x, y = Attaches.piece(a), Attaches.piece(b)
			if a and b and x and y and y.Name == nom and x.Name == porteur then
				return { Joint = d, Nom = nom, Porteur = porteur, Dans = Attaches.dans(a), Ici = Attaches.dans(b) }
			end
		end
	end
	return nil
end

local function installer(j: Player, personnage: Model)
	local gabarit = Telecommande.mesurer(personnage)
	local racine = personnage:FindFirstChild("HumanoidRootPart") :: BasePart?
	local h = personnage:FindFirstChildOfClass("Humanoid")
	if not (gabarit and racine and h) then
		return
	end
	local buste = personnage:FindFirstChild(if gabarit.R6 then "Torso" else "UpperTorso") :: BasePart?
	if not buste then
		return
	end
	local joints: { Joint } = {}
	for nom, lien in gabarit.Liens do
		if nom == "Head" or nom:find("Arm") or nom:find("Hand") then
			local x = joint(personnage, nom, lien.Parent)
			if not x then
				return
			end
			table.insert(joints, x)
		end
	end
	local k = Posture.echelle(gabarit)
	local tele = Telecommande.prendre(k)
	if not tele then
		return
	end
	if j.Character ~= personnage or spectateurs[j] then
		tele.Modele:Destroy()
		return
	end
	tele.Lampe.Enabled = j == Players.LocalPlayer -- une seule vraie lumière
	tele.Modele.Parent = dossier
	spectateurs[j] = {
		Personnage = personnage,
		Racine = racine,
		Buste = buste,
		Gabarit = gabarit,
		Taille = k,
		Pieds = if gabarit.R6 then 3 else h.HipHeight + racine.Size.Y / 2,
		Joints = joints,
		Tele = tele,
		Tenue = Ouverture.tenue(racine.CFrame, k, 0, Vector2.zero, Vector2.zero),
		MancheG = Vector2.zero,
		MancheD = Vector2.zero,
		Lacet = 0,
		Site = 0,
	}
end

local function retirer(j: Player)
	local s = spectateurs[j]
	if s then
		s.Tele.Modele:Destroy()
		spectateurs[j] = nil
	end
end

local function chercher()
	local ici = if DecorController.arene() then DecorController.carte().Nom else nil
	for _, j in Players:GetPlayers() do
		local personnage = j.Character
		local present = ici ~= nil and j:GetAttribute("Carte") == ici and personnage ~= nil and personnage:IsDescendantOf(workspace)
		local s = spectateurs[j]
		if s and (not present or s.Personnage ~= personnage or not s.Racine.Parent or not s.Buste.Parent) then
			retirer(j)
			s = nil
		end
		if present and personnage and not s and not prepare[j] and j:HasAppearanceLoaded() then
			prepare[j] = true
			task.spawn(function()
				local ok, erreur = pcall(installer, j, personnage)
				if not ok then
					warn(`[TribuneController] {erreur}`)
				end
				prepare[j] = nil
			end)
		end
	end
end

-- Après l'animation de Roblox et avant que les morceaux du corps bougent : on remplace la pose des bras et de la tête.
local function poser(dt: number)
	local robots = workspace:FindFirstChild("Robots")
	local temps = os.clock()
	for j, s in spectateurs do
		if not (s.Racine.Parent and s.Buste.Parent) then
			continue
		end
		local pieds = s.Racine.CFrame * CFrame.new(0, -s.Pieds, 0)
		local modele = robots and robots:FindFirstChild(`Robot_{j.UserId}`)
		local robot = if modele and modele:IsA("Model") then modele.PrimaryPart else nil
		local gauche, droite = Vector2.zero, Vector2.new(math.sin(temps * 2.3 + j.UserId % 7) * 0.12, 0)
		local lacet, site = 0, -0.12
		if robot then
			-- Manche gauche : où va le robot, vu du joueur. Droite : il tourne, il saute.
			local v = pieds:VectorToObjectSpace(robot.AssemblyLinearVelocity) / Arachnide.Vitesse
			gauche = Vector2.new(math.clamp(v.X, -1, 1), math.clamp(-v.Z, -1, 1))
			droite = Vector2.new(math.clamp(-robot.AssemblyAngularVelocity.Y * 0.6, -1, 1), math.clamp(v.Y, -1, 1))
			local vers = s.Buste.CFrame:PointToObjectSpace(robot.Position) - Vector3.new(0, 1.4 * s.Taille, 0)
			lacet = math.clamp(math.atan2(-vers.X, -vers.Z), -COU.X, COU.X)
			site = math.clamp(math.atan2(vers.Y, Vector2.new(vers.X, vers.Z).Magnitude), -COU.Y, COU.Y)
		end
		local vite = 1 - math.exp(-14 * dt)
		s.MancheG = s.MancheG:Lerp(gauche, vite)
		s.MancheD = s.MancheD:Lerp(droite, vite)
		local calme = 1 - math.exp(-5 * dt)
		s.Lacet += (lacet - s.Lacet) * calme
		s.Site += (site - s.Site) * calme
		s.Tenue = Ouverture.tenue(pieds, s.Taille, temps + j.UserId % 10, s.MancheG, s.MancheD)
		local regard = CFrame.Angles(0, s.Lacet, 0) * CFrame.Angles(s.Site, 0, 0)
		local poses = Posture.tenir(s.Gabarit, s.Buste.CFrame, s.Tenue.MainG, s.Tenue.MainD, regard)
		for _, x in s.Joints do
			x.Joint.Transform = (poses[x.Porteur] * x.Dans):Inverse() * poses[x.Nom] * x.Ici
		end
	end
end

local function montrer()
	local parts: { BasePart }, places: { CFrame } = {}, {}
	for _, s in spectateurs do
		Telecommande.tenir(s.Tele, s.Tenue, s.Taille, parts, places)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function TribuneController.demarrer()
	dossier = Instance.new("Folder")
	dossier.Name = "Telecommandes"
	dossier.Parent = workspace
	Players.PlayerRemoving:Connect(retirer)
	RunService.PreSimulation:Connect(poser)
	RunService.RenderStepped:Connect(montrer)
	task.spawn(function()
		while true do
			chercher()
			task.wait(REGARD)
		end
	end)
end

return TribuneController
