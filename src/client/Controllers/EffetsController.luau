--!strict
-- Effets du combat sur cet écran : projectiles, éclairs, étincelles, fumée, débris et sons.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sons = require(ReplicatedStorage.Shared.Assets).Sons
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)

local EffetsController = {}

local ORANGE = Color3.fromRGB(255, 140, 40)
local CLAIR = Color3.fromRGB(255, 226, 170)
local VOLUMES = { Tir = 0.7, Impact = 0.6, Arrache = 0.9, Explosion = 1 }

local dossier: Folder

type Projectile = { Part: BasePart, Position: Vector3, Direction: Vector3, Fin: number, Rayon: RaycastParams, Cle: string }
local projectiles: { [string]: Projectile } = {}

local function support(position: Vector3, duree: number): BasePart
	local p = Instance.new("Part")
	p.Name = "Effet"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(position)
	p.Parent = dossier
	Debris:AddItem(p, duree)
	return p
end

function EffetsController.son(nom: string, parent: Instance)
	local id = (Sons :: any)[nom]
	if id == 0 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = (VOLUMES :: any)[nom]
	s.PlaybackSpeed = 0.93 + math.random() * 0.14
	s.RollOffMinDistance = 18
	s.RollOffMaxDistance = 220
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 4)
end

local function eclair(parent: BasePart, portee: number, duree: number)
	local l = Instance.new("PointLight")
	l.Color = ORANGE
	l.Range = portee
	l.Brightness = 5
	l.Parent = parent
	Debris:AddItem(l, duree)
end

local function particules(texture: string, couleur: ColorSequence, taille: { number }, vie: NumberRange, vitesse: NumberRange, lumiere: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = `rbxasset://textures/particles/{texture}.dds`
	e.Color = couleur
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, taille[1]), NumberSequenceKeypoint.new(1, taille[2]) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = vie
	e.Speed = vitesse
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = lumiere
	e.Enabled = false
	return e
end

function EffetsController.etincelles(parent: Instance): ParticleEmitter
	local e = particules("sparkles_main", ColorSequence.new(CLAIR, ORANGE), { 0.45, 0.05 }, NumberRange.new(0.25, 0.7), NumberRange.new(12, 30), 1)
	e.Acceleration = Vector3.new(0, -60, 0)
	e.Drag = 1
	e.Parent = parent
	return e
end

function EffetsController.fumee(parent: Instance, taille: number): ParticleEmitter
	local e = particules("smoke_main", ColorSequence.new(Color3.fromRGB(70, 70, 74), Color3.fromRGB(30, 30, 32)), { taille * 0.4, taille }, NumberRange.new(0.8, 1.6), NumberRange.new(1, 4), 0)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Acceleration = Vector3.new(0, 7, 0)
	e.Parent = parent
	return e
end

function EffetsController.impact(position: Vector3, fort: boolean)
	local p = support(position, 2)
	eclair(p, if fort then 22 else 12, 0.09)
	EffetsController.etincelles(p):Emit(if fort then 45 else 16)
	EffetsController.fumee(p, 3):Emit(if fort then 8 else 3)
	EffetsController.son(if fort then "Arrache" else "Impact", p)
end

function EffetsController.explosion(position: Vector3)
	local p = support(position, 4)
	eclair(p, 45, 0.18)
	EffetsController.etincelles(p):Emit(110)
	local feu = particules("fire_main", ColorSequence.new(CLAIR, ORANGE), { 3, 9 }, NumberRange.new(0.25, 0.6), NumberRange.new(6, 18), 0.9)
	feu.Parent = p
	feu:Emit(28)
	EffetsController.fumee(p, 11):Emit(26)
	EffetsController.son("Explosion", p)
end

-- Départ d'un tir : éclair à la bouche et projectile lumineux. `ignorer` : robot du tireur.
function EffetsController.tir(cle: string, origine: Vector3, direction: Vector3, ignorer: Model)
	local bouche = support(origine, 2)
	eclair(bouche, 20, 0.07)
	EffetsController.etincelles(bouche):Emit(10)
	EffetsController.fumee(bouche, 2.4):Emit(4)
	EffetsController.son("Tir", bouche)

	local part = Instance.new("Part")
	part.Name = "Projectile"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = CLAIR
	part.Size = Vector3.new(0.45, 0.45, 3.2)
	part.CFrame = CFrame.lookAlong(origine, direction)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.25, 1), Vector3.new(0, -0.25, 1)
	a.Parent, b.Parent = part, part
	local trainee = Instance.new("Trail")
	trainee.Attachment0, trainee.Attachment1 = a, b
	trainee.Color = ColorSequence.new(ORANGE)
	trainee.LightEmission = 1
	trainee.FaceCamera = true
	trainee.Lifetime = 0.14
	trainee.Transparency = NumberSequence.new(0.2, 1)
	trainee.Parent = part
	eclair(part, 12, Combat.Duree)
	part.Parent = dossier

	local rayon = RaycastParams.new()
	rayon.FilterType = Enum.RaycastFilterType.Include
	local liste: { Instance } = { workspace:FindFirstChild("Arene") :: Instance }
	local robots = workspace:FindFirstChild("Robots")
	for _, m in if robots then robots:GetChildren() else {} do
		if m ~= ignorer then
			table.insert(liste, m)
		end
	end
	rayon.FilterDescendantsInstances = liste
	projectiles[cle] =
		{ Part = part, Position = origine, Direction = direction, Fin = os.clock() + Combat.Duree, Rayon = rayon, Cle = cle }
end

-- Le serveur a jugé ce tir : le projectile s'arrête s'il volait encore. Renvoie vrai si l'impact reste à montrer.
function EffetsController.finir(cle: string): boolean
	local p = projectiles[cle]
	if p then
		projectiles[cle] = nil
		p.Part:Destroy()
		return true
	end
	return false
end

function EffetsController.avancer(dt: number)
	local maintenant = os.clock()
	for cle, p in projectiles do
		local delta = p.Direction * Combat.Vitesse * dt
		local touche = workspace:Spherecast(p.Position, Combat.Rayon, delta, p.Rayon)
		if touche or maintenant > p.Fin then
			EffetsController.finir(cle)
			if touche then
				EffetsController.impact(touche.Position, false)
			end
		else
			p.Position += delta
			p.Part.CFrame = CFrame.lookAlong(p.Position, p.Direction)
		end
	end
end

-- Transforme des pièces affichées en un débris qui tombe et roule (elles restent soudées entre elles).
function EffetsController.detacher(pieces: { BasePart }, vitesse: Vector3, tourne: Vector3, duree: number)
	local base = pieces[1]
	if not base then
		return
	end
	for _, p in pieces do
		p.CollisionGroup = "Debris"
		p.LocalTransparencyModifier = 0
		p.CanCollide = p.Size.Magnitude > 1
		p.Parent = dossier
		if p ~= base then
			local s = Instance.new("WeldConstraint")
			s.Part0, s.Part1 = base, p
			s.Parent = p
		end
		Debris:AddItem(p, duree)
	end
	for _, p in pieces do
		p.Anchored = false
	end
	base.AssemblyLinearVelocity = vitesse
	base.AssemblyAngularVelocity = tourne
end

function EffetsController.demarrer()
	dossier = Instance.new("Folder")
	dossier.Name = "Effets"
	dossier.Parent = workspace
end

return EffetsController
