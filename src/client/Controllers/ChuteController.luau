--!strict
-- Un joueur à pied qui tombe : éjecté de son robot, lancé par une pince, tombé de trop haut ou tué. Son corps devient une vraie poupée de
-- chiffon : une copie du personnage dont chaque articulation est une rotule (Poupee), simulée sur cet écran, pendant que le vrai personnage est
-- caché. Vivant, il se relève là où la poupée s'arrête ; mort, elle reste par terre un moment, même quand le joueur est déjà
-- reparti dans un robot neuf. Le serveur ne connaît que la place du vrai personnage : l'écran de ce joueur lui fait suivre sa poupée.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Poupee = require(ReplicatedStorage.Shared.Film.Poupee)
local Appareil = require(script.Parent.Appareil)
local DecorController = require(script.Parent.DecorController)
local Double = require(script.Parent.Double)
local EffetsController = require(script.Parent.EffetsController)
local PosteController = require(script.Parent.PosteController)
local Sang = require(script.Parent.Sang)
local SonController = require(script.Parent.SonController)
local Telecommande = require(script.Parent.Telecommande)

local ChuteController = {}

local LEGER = Appareil.leger() -- téléphone : moins de corps à la fois
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local AU_MOINS, AU_PLUS, EN_VOL = 0.9, 3, 5 -- secondes avant de se relever ; la dernière : même s'il tombe encore
local CALME, REPOS = 5, 0.3 -- il se relève quand il va moins vite que ça depuis ce temps
local TROP_VITE = -80 -- studs par seconde : seize studs de chute
local RESTE = 8 -- secondes qu'un corps reste par terre
local CORPS = 7 -- corps à la fois ; 3 si l'appareil peine
local SAUT = 7 -- studs : la poupée part du corps qu'on voyait, sauf s'il est plus loin que ça de la place donnée par le serveur
local GROUPE, FANTOME = "Poupees", "Fantomes" -- groupes de collision, créés par CombatService

type Chute = {
	Joueur: Player,
	Personnage: Model,
	Racine: BasePart,
	Humanoide: Humanoid,
	Haut: number, -- de ses pieds au milieu de sa racine, debout
	Modele: Model,
	Morceaux: { [string]: BasePart },
	Tronc: BasePart,
	Caches: { any }, -- pièces et images du vrai personnage
	Groupes: { [BasePart]: string },
	Liee: boolean, -- le vrai personnage est caché et suit
	Depuis: number,
	Bouge: number, -- dernière fois qu'elle allait vite
	Vite: number, -- vitesse à l'image d'avant
	Sol: boolean, -- elle a déjà touché le sol
	Mort: number?, -- quand il est mort
	Pousse: number,
}

local joueur = Players.LocalPlayer
local chutes: { Chute } = {}
local dossier: Folder
local places: { [Instance]: Vector3 } = {} -- où étaient les robots à l'image d'avant
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function celle(j: Player): Chute?
	for _, c in chutes do
		if c.Joueur == j and c.Liee then
			return c
		end
	end
	return nil
end

local function voiler(c: Chute, part: number)
	for _, x in c.Caches do
		x.LocalTransparencyModifier = part
	end
end

-- Le vrai personnage n'est plus tenu par sa poupée.
local function delier(c: Chute)
	if not c.Liee then
		return
	end
	c.Liee = false
	voiler(c, 0)
	for part, groupe in c.Groupes do
		part.CollisionGroup = groupe
	end
	if c.Joueur == joueur and c.Humanoide.Parent then
		c.Humanoide.PlatformStand = false
	end
end

local function oter(c: Chute)
	delier(c)
	local i = table.find(chutes, c)
	if i then
		table.remove(chutes, i)
	end
	c.Modele:Destroy()
end

-- Un vieux corps s'efface.
local function dissoudre(c: Chute)
	delier(c)
	local i = table.find(chutes, c)
	if i then
		table.remove(chutes, i)
	end
	local fin = TweenInfo.new(0.9)
	for _, d in c.Modele:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			TweenService:Create(d :: Instance, fin, { Transparency = 1 }):Play()
		end
	end
	task.delay(1, function()
		c.Modele:Destroy()
	end)
end

local function pousser(c: Chute, vitesse: Vector3)
	local centre = c.Tronc.Position
	for _, p in c.Morceaux do
		p.AssemblyLinearVelocity = Poupee.elan(vitesse, p.Position - centre) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 5
	end
	c.Bouge = os.clock()
end

-- Fabrique la poupée, là où l'on voit son corps en ce moment.
local function creer(j: Player, place: Vector3?): Chute?
	local personnage = j.Character
	local racine = if personnage then personnage:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local h = if personnage then personnage:FindFirstChildOfClass("Humanoid") else nil
	local gabarit = if personnage then Telecommande.mesurer(personnage) else nil
	if not (personnage and racine and h and gabarit) then
		return nil
	end
	local modele = Double.faire(personnage)
	modele.Name = "Chute"
	local vraie = modele:FindFirstChild("HumanoidRootPart")
	if vraie then
		vraie:Destroy()
	end
	local tronc = modele:FindFirstChild(if gabarit.R6 then "Torso" else "LowerTorso") :: BasePart?
	if not tronc then
		modele:Destroy()
		return nil
	end
	local ecart = if place and (place - tronc.Position).Magnitude > SAUT then place - tronc.Position else Vector3.zero
	local morceaux: { [string]: BasePart } = {}
	for _, p in modele:GetChildren() do
		if p:IsA("BasePart") then
			morceaux[p.Name] = p
			p.CFrame += ecart
			p.CollisionGroup = GROUPE
			p.CanCollide = true
			p.CustomPhysicalProperties = PhysicalProperties.new(1.4, 0.6, 0.08)
		end
	end
	for _, r in Poupee.rotules(gabarit) do
		local porteur, porte = morceaux[r.Porteur], morceaux[r.Nom]
		if porteur and porte then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.CFrame, b.CFrame = r.Dans, r.Ici
			a.Parent, b.Parent = porteur, porte
			local rotule = Instance.new("BallSocketConstraint")
			rotule.Attachment0, rotule.Attachment1 = a, b
			rotule.LimitsEnabled = true
			rotule.UpperAngle = r.Cone
			rotule.TwistLimitsEnabled = true
			rotule.TwistLowerAngle, rotule.TwistUpperAngle = -r.Torsion, r.Torsion
			rotule.Restitution = 0
			rotule.MaxFrictionTorque = 12 -- les membres traînent, sans trembler
			rotule.Parent = porte
		end
	end
	for _, a in personnage:GetChildren() do
		local x = Double.porter(personnage, a)
		local sur = if x then morceaux[x.Sur] else nil
		if x and sur then
			x.Part.CFrame = sur.CFrame * x.Place
			x.Part.Massless = true
			local soude = Instance.new("WeldConstraint")
			soude.Part0, soude.Part1 = sur, x.Part
			soude.Parent = x.Part
			x.Part.Anchored = false
			x.Objet.Parent = modele
		end
	end
	local caches: { any }, groupes: { [BasePart]: string } = {}, {}
	for _, d in personnage:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(caches, d)
			groupes[d] = d.CollisionGroup
			d.CollisionGroup = FANTOME -- il suit sa poupée : rien ne doit l'arrêter
		elseif d:IsA("Decal") then
			table.insert(caches, d)
		end
	end
	modele.Parent = dossier
	for _, p in morceaux do
		p.Anchored = false
	end
	local maintenant = os.clock()
	local c: Chute = {
		Joueur = j,
		Personnage = personnage,
		Racine = racine,
		Humanoide = h,
		Haut = if gabarit.R6 then 3 else h.HipHeight + racine.Size.Y / 2,
		Modele = modele,
		Morceaux = morceaux,
		Tronc = tronc,
		Caches = caches,
		Groupes = groupes,
		Liee = true,
		Depuis = maintenant,
		Bouge = maintenant,
		Vite = 0,
		Sol = false,
		Mort = nil,
		Pousse = 0,
	}
	voiler(c, 1)
	if #chutes >= (if LEGER then 3 else CORPS) then
		for _, vieux in chutes do
			if not vieux.Liee then
				oter(vieux)
				break
			end
		end
	end
	table.insert(chutes, c)
	return c
end

-- Il tombe, parti à cette vitesse. `place` : où le serveur l'a mis. `mort` : il ne se relèvera pas. Faux : pas de corps à faire tomber.
function ChuteController.tomber(j: Player, place: Vector3?, vitesse: Vector3, mort: boolean): boolean
	local c = celle(j)
	if c and c.Personnage ~= j.Character then
		oter(c)
		c = nil
	end
	c = c or creer(j, place)
	if not c then
		return false
	end
	c.Depuis, c.Sol = os.clock(), false
	pousser(c, vitesse)
	if mort and not c.Mort then
		c.Mort = os.clock()
		Sang.gicler(c.Tronc.Position + Vector3.new(0, 0.8, 0), vitesse, 1)
		Sang.saigner(c.Tronc)
	end
	return true
end

-- Une pince vient de l'attraper, ou il remonte dans un robot : plus de poupée. Un mort garde la sienne, par terre.
function ChuteController.arreter(j: Player)
	local c = celle(j)
	if c and c.Mort then
		delier(c)
	elseif c then
		oter(c)
	end
end

function ChuteController.tombe(j: Player): boolean
	return celle(j) ~= nil
end

local function sousLui(c: Chute, long: number): RaycastResult?
	return workspace:Raycast(c.Tronc.Position + Vector3.new(0, 0.6, 0), Vector3.new(0, -long - 0.6, 0), rayon)
end

-- Sur l'écran de ce joueur, son vrai corps se tient debout au-dessus de sa poupée : la caméra et le serveur le trouvent au bon endroit.
local function suivre(c: Chute)
	local racine, tronc = c.Racine, c.Tronc
	c.Humanoide.PlatformStand = true
	if racine.Anchored then
		return -- le serveur ne nous l'a pas encore rendu
	end
	local sol = sousLui(c, c.Haut)
	local ici = tronc.Position
	local y = if sol then math.max(ici.Y, sol.Position.Y + c.Haut) else ici.Y
	local calme = math.clamp(racine.Position.Y + (y - racine.Position.Y) * 0.35, ici.Y, y) -- monte en douceur quand elle touche le sol
	local vers = tronc.CFrame.LookVector * Vector3.new(1, 0, 1)
	local face = if vers.Magnitude > 0.3 then vers.Unit else racine.CFrame.LookVector * Vector3.new(1, 0, 1)
	racine.CFrame = CFrame.lookAlong(Vector3.new(ici.X, calme, ici.Z), if face.Magnitude > 0.01 then face else Vector3.zAxis)
	racine.AssemblyLinearVelocity = tronc.AssemblyLinearVelocity
	racine.AssemblyAngularVelocity = Vector3.zero
end

-- Chez les autres : la nôtre part comme la sienne, et dérive doucement vers l'endroit où il est vraiment.
local function rapprocher(c: Chute, dt: number)
	local ecart = (c.Racine.Position - c.Tronc.Position) * Vector3.new(1, 0, 1)
	if c.Sol and ecart.Magnitude > 1.5 then
		for _, p in c.Morceaux do
			p.AssemblyLinearVelocity += ecart * math.min(dt * 7, 1)
		end
	end
end

-- Il se relève : le vrai personnage part de la pose de la poupée.
local function relever(c: Chute)
	local poses: { [string]: CFrame } = {}
	for nom, p in c.Morceaux do
		poses[nom] = p.CFrame
	end
	if c.Joueur == joueur and not c.Racine.Anchored then
		c.Racine.AssemblyLinearVelocity = Vector3.zero
	end
	PosteController.relever(c.Joueur, poses)
	oter(c)
end

-- Encore à pied sur notre carte, et libre ?
local function tient(c: Chute, carte: string): boolean
	local j = c.Joueur
	return j.Parent ~= nil
		and j.Character == c.Personnage
		and c.Racine.Parent ~= nil
		and j:GetAttribute("Carte") == carte
		and not j:GetAttribute("Captif")
		and (carte == Liste.Accueil or j:GetAttribute("APied") == true)
end

-- Les robots qui marchent dans les corps les bousculent.
local function bousculer()
	local robots = workspace:FindFirstChild("Robots")
	local maintenant = os.clock()
	local vues: { [Instance]: Vector3 } = {}
	for _, m in if robots and #chutes > 0 then robots:GetChildren() else {} do
		local base = if m:IsA("Model") then m.PrimaryPart else nil
		if base then
			vues[m] = base.Position
		end
	end
	for _, c in chutes do
		for m, ici in vues do
			local avance = ici - (places[m] or ici)
			local ecart = c.Tronc.Position - ici
			if maintenant - c.Pousse > 0.2 and avance.Magnitude > 0.08 and (ecart * Vector3.new(1, 0, 1)).Magnitude < 4.6 and ecart.Y > -6 and ecart.Y < 3 then
				c.Pousse = maintenant
				local dehors = ecart * Vector3.new(1, 0, 1)
				pousser(c, avance.Unit * 14 + (if dehors.Magnitude > 0.1 then dehors.Unit else Vector3.zero) * 7 + Vector3.new(0, 9, 0))
			end
		end
	end
	places = vues
end

local function avancer(dt: number)
	local maintenant = os.clock()
	local carte = DecorController.carte()
	for _, c in table.clone(chutes) do
		if not c.Tronc.Parent or c.Tronc.Position.Y < carte.Centre.Y - 25 then
			oter(c) -- tombée hors de la carte
			continue
		end
		local vite = c.Tronc.AssemblyLinearVelocity.Magnitude
		if vite > CALME then
			c.Bouge = maintenant
		end
		local sol = if c.Sol then nil else sousLui(c, 1.6)
		if sol and maintenant - c.Depuis > 0.15 then
			c.Sol = true
			if c.Vite > 18 then
				SonController.jouer("Tombe", c.Tronc, 1, math.clamp(c.Vite / 60, 0.5, 1))
				if c.Mort then
					Sang.gicler(sol.Position + sol.Normal * 0.3, sol.Normal * 14, 0.5)
				else
					EffetsController.doubleSaut(sol.Position, 1)
				end
			end
		end
		c.Vite = vite
		if c.Mort then
			if c.Liee and not tient(c, carte.Nom) then
				delier(c)
			end
			if maintenant - c.Mort > RESTE then
				dissoudre(c)
				continue
			end
		elseif not tient(c, carte.Nom) then
			oter(c)
			continue
		end
		if c.Liee then
			local moi = c.Joueur == joueur
			if moi then
				suivre(c)
			elseif not c.Mort then
				rapprocher(c, dt)
			end
			local depuis = maintenant - c.Depuis
			if not c.Mort and depuis > AU_MOINS then
				local marche = not moi and c.Sol and depuis > 1.2 and (c.Racine.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 10
				if marche or maintenant - c.Bouge > REPOS or depuis > EN_VOL or (depuis > AU_PLUS and c.Sol) then
					relever(c)
				end
			end
		end
	end
	bousculer()
	-- Tombé de trop haut, tout seul.
	for _, j in Players:GetPlayers() do
		local racine = if j.Character then j.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if racine and not racine.Anchored and racine.AssemblyLinearVelocity.Y < TROP_VITE and not celle(j) and j:GetAttribute("Carte") == carte.Nom and not j:GetAttribute("Captif") then
			ChuteController.tomber(j, nil, racine.AssemblyLinearVelocity, false)
		end
	end
end

function ChuteController.demarrer()
	dossier = Instance.new("Folder")
	dossier.Name = "Chutes"
	dossier.Parent = workspace
	rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	RunService.Heartbeat:Connect(avancer)
	-- Après la caméra de Roblox, qui rend le personnage visible à chaque image.
	RunService:BindToRenderStep("Chutes", Enum.RenderPriority.Camera.Value + 4, function()
		for _, c in chutes do
			if c.Liee then
				voiler(c, 1)
			end
		end
	end)
end

return ChuteController
