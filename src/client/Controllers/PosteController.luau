--!strict
-- Où est chaque pilote de notre arène : assis dans son robot, les mains sur les manches (Pilote.asseoir) ; tenu par la pince d'un autre,
-- le corps qui pend (Pilote.pendre) ; ou lancé, qui bat des bras. À pied, Roblox l'anime comme d'habitude. Le serveur ne connaît que sa
-- place dans le public ou dans l'arène : tout ceci est calculé sur chaque écran, d'après les attributs de PiloteService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Attaches = require(ReplicatedStorage.Shared.Film.Attaches)
local Posture = require(ReplicatedStorage.Shared.Film.Posture)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Pilote = require(ReplicatedStorage.Shared.Robots.Pilote)
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local Telecommande = require(script.Parent.Telecommande)
local ViseeController = require(script.Parent.ViseeController)

local PosteController = {}

local REGARD = 0.5 -- secondes entre deux recherches de nouveaux pilotes
local LOIN = 110 -- studs : au-delà, son corps est recalculé une image sur quatre
local VOL = 2.5 -- secondes au plus à battre des bras après avoir été lancé

type Joint = { Joint: any, Nom: string, Porteur: string, Dans: CFrame, Ici: CFrame }
type Etat = "Assis" | "Tenu" | "Lance"
type Corps = {
	Personnage: Model,
	Racine: BasePart,
	Humanoide: Humanoid,
	Gabarit: Posture.Gabarit,
	Tronc: string,
	Joints: { Joint },
	Base: Joint, -- entre la racine et le bas du torse
	Etat: Etat?,
	Poses: { [string]: CFrame }, -- vues du robot, ou du monde : seules les places de l'une à l'autre comptent
	Public: CFrame, -- où le serveur l'a mis pendant qu'il pilote
	Pose: Vector3?, -- où nous l'avons mis à la dernière image
	Noms: Enum.HumanoidDisplayDistanceType?,
	Rang: number,
	Lacet: number,
	Site: number,
	Vitesse: Vector3, -- de la pince qui le tient
	Avant: Vector3?,
}

local corps: { [Player]: Corps } = {}
local prepare: { [Player]: boolean } = {}
local lances: { [Player]: number } = {}
local image = 0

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
	local tronc = if gabarit.R6 then "Torso" else "LowerTorso"
	local base = joint(personnage, tronc, "HumanoidRootPart")
	local joints: { Joint } = {}
	for nom, lien in gabarit.Liens do
		local x = joint(personnage, nom, lien.Parent)
		if not x then
			return
		end
		table.insert(joints, x)
	end
	if not base or j.Character ~= personnage or corps[j] then
		return
	end
	corps[j] = {
		Personnage = personnage,
		Racine = racine,
		Humanoide = h,
		Gabarit = gabarit,
		Tronc = tronc,
		Joints = joints,
		Base = base,
		Etat = nil,
		Poses = {},
		Public = racine.CFrame,
		Pose = nil,
		Noms = nil,
		Rang = j.UserId % 4,
		Lacet = 0,
		Site = 0,
		Vitesse = Vector3.zero,
		Avant = nil,
	}
end

-- Son nom ne flotte pas au-dessus de son robot, qui a déjà le sien.
local function changer(c: Corps, etat: Etat?)
	if c.Etat == etat then
		return
	end
	if c.Etat == "Assis" then
		c.Humanoide.DisplayDistanceType = c.Noms or Enum.HumanoidDisplayDistanceType.Viewer
		c.Noms = nil
		if etat == nil and c.Racine.Anchored and c.Racine.Parent then
			c.Racine.CFrame = c.Public -- il regarde de nouveau, dans le public
		end
	elseif etat == "Assis" then
		c.Noms = c.Humanoide.DisplayDistanceType
		c.Humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		c.Pose = nil
	end
	c.Etat = etat
	c.Vitesse, c.Avant = Vector3.zero, nil
end

local function chercher()
	local ici = if DecorController.arene() then DecorController.carte().Nom else nil
	for _, j in Players:GetPlayers() do
		local personnage = j.Character
		local present = ici ~= nil and j:GetAttribute("Carte") == ici and personnage ~= nil and personnage:IsDescendantOf(workspace)
		local c = corps[j]
		if c and (not present or c.Personnage ~= personnage or not c.Racine.Parent) then
			changer(c, nil)
			corps[j] = nil
			c = nil
		end
		if present and personnage and not c and not prepare[j] and j:HasAppearanceLoaded() then
			prepare[j] = true
			task.spawn(function()
				local ok, erreur = pcall(installer, j, personnage)
				if not ok then
					warn(`[PosteController] {erreur}`)
				end
				prepare[j] = nil
			end)
		end
	end
end

-- Place de sa racine pour que le bas de son torse soit là.
local function mettre(c: Corps, tronc: CFrame)
	c.Racine.CFrame = tronc * c.Base.Ici * c.Base.Dans:Inverse()
	c.Pose = c.Racine.Position
end

local function asseoir(c: Corps, modele: Model, robot: CFrame, gauche: Vector2, droite: Vector2, dt: number, temps: number)
	local racine = modele.PrimaryPart
	local lacet, site: number? = nil, nil
	if racine then
		lacet, site = ViseeController.regard(racine)
	end
	local vers = robot:VectorToObjectSpace(Combat.direction(
		lacet or (modele:GetAttribute("ViseeLacet") or 0) :: number,
		site or (modele:GetAttribute("ViseeSite") or 0) :: number
	))
	local calme = 1 - math.exp(-9 * dt)
	local tour = (math.atan2(-vers.X, -vers.Z) - c.Lacet + math.pi) % (2 * math.pi) - math.pi
	c.Lacet = (c.Lacet + tour * calme + math.pi) % (2 * math.pi) - math.pi
	c.Site += (math.asin(math.clamp(vers.Y, -1, 1)) - c.Site) * calme
	c.Poses = Pilote.asseoir(c.Gabarit, CFrame.identity, {
		MancheG = gauche,
		MancheD = droite,
		Lacet = c.Lacet,
		Site = c.Site,
		Penche = 0.05 + 0.09 * gauche.Y + 0.015 * math.sin(temps * 1.7),
		Roule = -0.09 * gauche.X - 0.06 * droite.X,
		Salut = AnimationController.salut(modele),
		Temps = temps,
	})
end

-- Le corps pend sous la prise, tourné vers le robot, et traîne derrière chaque mouvement.
local function tenir(c: Corps, prise: CFrame, robot: Vector3, dt: number, temps: number)
	local ici = prise.Position
	if c.Avant and dt > 0 then
		c.Vitesse = c.Vitesse:Lerp((ici - c.Avant) / dt, 1 - math.exp(-9 * dt))
	end
	c.Avant = ici
	local haut = (Vector3.yAxis - c.Vitesse * 0.022).Unit
	local vers = (robot - ici) * Vector3.new(1, 0, 1)
	vers = if vers.Magnitude > 0.1 then vers.Unit else Vector3.zAxis
	local tronc = CFrame.lookAlong(ici - haut * 0.55, vers - haut * vers:Dot(haut), haut)
	c.Poses = Posture.articuler(c.Gabarit, tronc, Pilote.pendre(c.Gabarit.R6, tronc:VectorToObjectSpace(c.Vitesse), temps + c.Rang, 0.55))
	mettre(c, tronc)
end

-- Après les robots de cette image.
local function placer(dt: number)
	image += 1
	local robots = workspace:FindFirstChild("Robots")
	local camera = workspace.CurrentCamera
	local temps = os.clock()
	for j, c in corps do
		if not c.Racine.Parent then
			continue
		end
		local captif = j:GetAttribute("Captif") :: string?
		local porteur = if captif and robots then robots:FindFirstChild(captif) :: Model? else nil
		local prise = if porteur then AnimationController.prise(porteur) else nil
		if porteur and prise then
			changer(c, "Tenu")
			local base = porteur.PrimaryPart
			tenir(c, prise, if base then base.Position else prise.Position, dt, temps)
			continue
		end
		local modele = if robots and not captif and not j:GetAttribute("APied") then robots:FindFirstChild(`Robot_{j.UserId}`) :: Model? else nil
		if modele then
			local robot, gauche, droite = AnimationController.poste(modele)
			if robot then
				changer(c, "Assis")
				-- Le serveur l'a changé de place dans le public : on s'en souvient pour l'y remettre.
				if not c.Pose or (c.Racine.Position - c.Pose).Magnitude > 0.1 then
					c.Public = c.Racine.CFrame
				end
				local loin = camera ~= nil and (camera.CFrame.Position - robot.Position).Magnitude > LOIN
				if not loin or (image + c.Rang) % 4 == 0 or not c.Pose then
					asseoir(c, modele, robot, gauche, droite, if loin then dt * 4 else dt, temps)
				end
				mettre(c, robot * c.Poses[c.Tronc])
				continue
			end
		end
		local lance = lances[j]
		local mort = j:GetAttribute("Mort") == true
		if mort or (lance and not captif and temps - lance < VOL and (temps - lance < 0.4 or c.Racine.AssemblyLinearVelocity.Magnitude > 14)) then
			changer(c, "Lance")
			local tronc = c.Racine.CFrame * c.Base.Dans * c.Base.Ici:Inverse()
			c.Poses = Posture.articuler(c.Gabarit, tronc, Pilote.pendre(c.Gabarit.R6, tronc:VectorToObjectSpace(c.Racine.AssemblyLinearVelocity), temps + c.Rang, if mort then 0 else 1)) -- mort, tout pend
			continue
		end
		lances[j] = nil
		changer(c, nil)
	end
end

-- Après l'animation de Roblox et avant que les morceaux du corps bougent : on remplace sa pose.
local function poser()
	for _, c in corps do
		if c.Etat and c.Racine.Parent and next(c.Poses) then
			for _, x in c.Joints do
				x.Joint.Transform = (c.Poses[x.Porteur] * x.Dans):Inverse() * c.Poses[x.Nom] * x.Ici
			end
			c.Base.Joint.Transform = CFrame.identity
		end
	end
end

-- Il vient d'être lancé, ou éjecté : il bat des bras jusqu'au sol.
function PosteController.lancer(j: Player)
	lances[j] = os.clock()
end

function PosteController.demarrer()
	Players.PlayerRemoving:Connect(function(j)
		corps[j], lances[j] = nil, nil
	end)
	RunService.PreSimulation:Connect(poser)
	RunService:BindToRenderStep("Pilotes", Enum.RenderPriority.Camera.Value + 2, placer)
	task.spawn(function()
		while true do
			chercher()
			task.wait(REGARD)
		end
	end)
end

return PosteController
