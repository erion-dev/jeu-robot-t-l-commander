--!strict
-- Effets du combat sur cet écran : projectiles, éclairs, étincelles, fumée, débris et sons.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sons = require(ReplicatedStorage.Shared.Assets).Sons
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)

local EffetsController = {}

local ORANGE = Color3.fromRGB(255, 140, 40)
local CLAIR = Color3.fromRGB(255, 226, 170)
local LASER = Color3.fromRGB(40, 190, 255)
local COEUR = Color3.fromRGB(225, 250, 255)
local VOLUMES = { Tir = 0.7, Impact = 0.6, Arrache = 0.9, Explosion = 1 }

local dossier: Folder

type Laser = { Tete: BasePart, Bout: Attachment, Traits: { Beam } }
type Projectile = { Laser: Laser, Position: Vector3, Direction: Vector3, Fin: number, Rayon: RaycastParams, Cle: string }
local projectiles: { [string]: Projectile } = {}

local function support(position: Vector3, duree: number): Part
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

local function eclair(parent: BasePart, portee: number, duree: number, couleur: Color3?)
	local l = Instance.new("PointLight")
	l.Color = couleur or ORANGE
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

-- Étincelles vertes d'un robot qui se répare.
function EffetsController.soin(parent: Instance): ParticleEmitter
	local vert = Color3.fromRGB(90, 255, 150)
	local e = particules("sparkles_main", ColorSequence.new(Color3.new(1, 1, 1), vert), { 0.5, 0.1 }, NumberRange.new(0.6, 1.1), NumberRange.new(3, 7), 1)
	e.Acceleration = Vector3.new(0, 6, 0)
	e.Rate = 26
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

-- Boule de lumière qui grandit et s'efface.
local function halo(position: Vector3, de: number, a: number, duree: number, couleur: Color3)
	local p = support(position, duree + 0.1)
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = couleur
	p.Transparency = 0.15
	p.Size = Vector3.one * de
	TweenService:Create(p, TweenInfo.new(duree, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * a,
		Transparency = 1,
	}):Play()
end

-- Anneau plat qui s'ouvre face à `normale`.
local function anneau(position: Vector3, normale: Vector3, taille: number, duree: number)
	local p = support(position + normale * 0.15, duree + 0.1)
	p.CFrame = CFrame.lookAlong(p.Position, normale)
	p.Size = Vector3.new(taille, taille, 0.05)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 3
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(256, 256)
	gui.Parent = p
	local rond = Instance.new("Frame")
	rond.AnchorPoint = Vector2.new(0.5, 0.5)
	rond.Position = UDim2.fromScale(0.5, 0.5)
	rond.Size = UDim2.fromScale(0.1, 0.1)
	rond.BackgroundTransparency = 1
	rond.Parent = gui
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(1, 0)
	coin.Parent = rond
	local trait = Instance.new("UIStroke")
	trait.Color = LASER
	trait.Thickness = 14
	trait.Parent = rond
	local info = TweenInfo.new(duree, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	TweenService:Create(rond, info, { Size = UDim2.fromScale(0.88, 0.88) }):Play()
	TweenService:Create(trait, info, { Thickness = 1, Transparency = 1 }):Play()
end

-- Une patte vient d'être refaite.
function EffetsController.reparee(position: Vector3)
	local p = support(position, 1.5)
	eclair(p, 14, 0.15, Color3.fromRGB(90, 255, 150))
	local e = EffetsController.soin(p)
	e.Rate = 0
	e:Emit(30)
end

local function etincellesLaser(parent: BasePart, nombre: number)
	local e = particules("sparkles_main", ColorSequence.new(COEUR, LASER), { 0.35, 0 }, NumberRange.new(0.15, 0.45), NumberRange.new(10, 34), 1)
	e.Drag = 4
	e.Parent = parent
	e:Emit(nombre)
end

function EffetsController.impactLaser(position: Vector3, normale: Vector3?)
	local p = support(position, 1)
	eclair(p, 18, 0.12, LASER)
	halo(position, 0.8, 4.5, 0.28, LASER)
	halo(position, 0.5, 1.8, 0.18, COEUR)
	if normale and normale.Magnitude > 0.5 then
		anneau(position, normale.Unit, 9, 0.4)
	end
	etincellesLaser(p, 26)
	EffetsController.son("Impact", p)
end

-- Coup ou tir arrêté par la garde : un éclat bleu sur les pinces.
function EffetsController.parade(position: Vector3, vers: Vector3)
	local p = support(position, 1)
	eclair(p, 14, 0.1, LASER)
	if vers.Magnitude > 0.1 then
		anneau(position, vers.Unit, 6, 0.3)
	end
	etincellesLaser(p, 14)
	EffetsController.son("Impact", p)
end

-- Rayon continu de la bouche à la pointe : un cœur blanc, net, dans trois lueurs de plus en plus douces.
local COUCHES = {
	{ Largeur = 0.22, Couleur = COEUR, Transparence = 0 },
	{ Largeur = 0.5, Couleur = LASER, Transparence = 0.35 },
	{ Largeur = 1, Couleur = LASER, Transparence = 0.72 },
	{ Largeur = 1.9, Couleur = LASER, Transparence = 0.9 },
}

local function laser(origine: Vector3): Laser
	local depart = support(origine, Combat.Duree + 1)
	local tete = support(origine, Combat.Duree + 1)
	tete.Shape = Enum.PartType.Ball
	tete.Material = Enum.Material.Neon
	tete.Color = COEUR
	tete.Transparency = 0
	tete.Size = Vector3.one * 0.6
	eclair(tete, 14, Combat.Duree, LASER)
	local a, bout = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, bout.Parent = depart, tete
	local traits = {}
	for n, couche in COUCHES do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a, bout
		b.Width0, b.Width1 = couche.Largeur * 0.5, couche.Largeur
		b.Color = ColorSequence.new(couche.Couleur)
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 1 - (1 - couche.Transparence) * 0.55),
			NumberSequenceKeypoint.new(1, couche.Transparence),
		})
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 4
		b.ZOffset = -n * 0.02
		b.Parent = tete
		table.insert(traits, b)
	end
	return { Tete = tete, Bout = bout, Traits = traits }
end

-- Le rayon s'affine et disparaît, sans laisser de fumée.
local function eteindre(l: Laser, position: Vector3?)
	if position then
		l.Tete.Position = position
	end
	l.Tete.Transparency = 1
	for _, enfant in l.Tete:GetChildren() do
		if enfant:IsA("PointLight") then
			enfant:Destroy()
		end
	end
	local info = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, b in l.Traits do
		TweenService:Create(b, info, { Width0 = 0, Width1 = 0 }):Play()
	end
	Debris:AddItem(l.Tete, 0.4)
end

-- Départ d'un tir : éclat à la bouche et rayon laser. `ignorer` : robot du tireur.
function EffetsController.tir(cle: string, origine: Vector3, direction: Vector3, ignorer: Model)
	local bouche = support(origine, 2)
	eclair(bouche, 16, 0.09, LASER)
	halo(origine, 0.4, 1.5, 0.16, COEUR)
	anneau(origine, -direction, 3, 0.25) -- tourné vers le tireur
	EffetsController.son("Tir", bouche)
	local rayonLaser = laser(origine)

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
		{ Laser = rayonLaser, Position = origine, Direction = direction, Fin = os.clock() + Combat.Duree, Rayon = rayon, Cle = cle }
end

-- Le serveur a jugé ce tir : le projectile s'arrête s'il volait encore. Renvoie vrai si l'impact reste à montrer.
function EffetsController.finir(cle: string, position: Vector3?): boolean
	local p = projectiles[cle]
	if p then
		projectiles[cle] = nil
		eteindre(p.Laser, position)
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
			EffetsController.finir(cle, if touche then touche.Position else nil)
			if touche then
				EffetsController.impactLaser(touche.Position, touche.Normal)
			end
		else
			p.Position += delta
			p.Laser.Tete.Position = p.Position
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
