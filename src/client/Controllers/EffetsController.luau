--!strict
-- Effets du combat sur cet écran : lasers, éclairs, boucliers, ondes, cratères, feu, débris et sons. Chaque effet
-- a trois temps : un éclat très bref, une forme nette, puis un reste qui s'efface. Textures : tools/effets.py.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VisionController = require(script.Parent.VisionController)
local Assets = require(ReplicatedStorage.Shared.Assets)
local Sons = Assets.Sons
local Textures = Assets.Effets
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)

local EffetsController = {}

local ORANGE = Color3.fromRGB(255, 140, 40)
local CLAIR = Color3.fromRGB(255, 226, 170)
local ROUGE = Color3.fromRGB(255, 60, 40)
local LASER = Color3.fromRGB(40, 190, 255)
local COEUR = Color3.fromRGB(225, 250, 255)
local VOLUMES = { Tir = 0.7, Impact = 0.6, Arrache = 0.9, Explosion = 1, Rafale = 0.4, Charge = 0.5, Rayon = 0.6, Dash = 0.6, Turbo = 0.5, Ecrase = 1, Serie = 0.8, Grenade = 1.4 }

local HAUT = Vector3.new(0, 1, 0)
local LEGER = UserInputService.TouchEnabled and not UserInputService.MouseEnabled -- téléphone : moins d'objets
local hasard = Random.new()

local dossier: Folder

type Laser = { Tete: BasePart, Depart: BasePart, Traits: { Beam } }
type Projectile = { Laser: Laser, Origine: Vector3, Position: Vector3, Direction: Vector3, Fin: number, Rayon: RaycastParams, Cle: string }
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
	if duree < math.huge then
		Debris:AddItem(p, duree)
	end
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

-- Son en boucle, muet au départ. Nil si le son n'existe pas encore.
function EffetsController.boucle(nom: string, parent: Instance): Sound?
	local id = (Sons :: any)[nom]
	if id == 0 then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = 0
	s.Looped = true
	s.RollOffMinDistance = 18
	s.RollOffMaxDistance = 180
	s.Parent = parent
	s:Play()
	return s
end

local function eclair(parent: BasePart, portee: number, duree: number, couleur: Color3?)
	local l = Instance.new("PointLight")
	l.Color = couleur or ORANGE
	l.Range = portee
	l.Brightness = 5
	l.Parent = parent
	Debris:AddItem(l, duree)
end

local VIF = Color3.fromRGB(255, 244, 220)
local VERT = Color3.fromRGB(90, 255, 150)
local BLANC = Color3.new(1, 1, 1)

-- Valeurs réparties également sur la vie d'une particule.
local function suite(valeurs: { number }): NumberSequence
	local cles = {}
	for i, v in valeurs do
		table.insert(cles, NumberSequenceKeypoint.new((i - 1) / (#valeurs - 1), v))
	end
	return NumberSequence.new(cles)
end

type Recette = {
	Texture: string,
	Couleur: ColorSequence | Color3,
	Taille: { number },
	Transparence: { number },
	Vie: { number }, -- la plus courte, la plus longue
	Vitesse: { number }?,
	Angle: number?, -- ouverture ; 180 : toutes les directions
	Lumiere: number?, -- 1 : lumineux, 0 : éclairé par le décor
	Freine: number?,
	Pesanteur: number?,
	Sens: Enum.ParticleOrientation?,
	Tourne: number?,
	Anime: boolean?, -- texture de 64 images jouées sur la vie de la particule
	Debit: number?, -- particules par seconde ; sans lui, une seule bouffée
}

local function emetteur(parent: Instance, x: Recette): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = `rbxassetid://{(Textures :: any)[x.Texture]}`
	local couleur: any = x.Couleur
	e.Color = if typeof(couleur) == "Color3" then ColorSequence.new(couleur) else couleur
	e.Size = suite(x.Taille)
	e.Transparency = suite(x.Transparence)
	e.Lifetime = NumberRange.new(x.Vie[1], x.Vie[2])
	local vitesse = x.Vitesse or { 0, 0 }
	e.Speed = NumberRange.new(vitesse[1], vitesse[2])
	local angle = x.Angle or 180
	e.SpreadAngle = Vector2.new(angle, angle)
	e.EmissionDirection = Enum.NormalId.Top
	local lumiere = x.Lumiere or 1
	e.LightEmission = lumiere
	e.LightInfluence = 1 - lumiere
	e.Drag = x.Freine or 0
	e.Acceleration = Vector3.new(0, x.Pesanteur or 0, 0)
	e.Orientation = x.Sens or Enum.ParticleOrientation.FacingCamera
	if x.Tourne then
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-x.Tourne, x.Tourne)
	end
	if x.Anime then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Rate = x.Debit or 0
	e.Parent = parent
	return e
end

-- Repère dont le haut suit `normale`.
local function dresser(position: Vector3, normale: Vector3): CFrame
	local cote = if math.abs(normale.Y) > 0.9 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local droite = cote:Cross(normale).Unit
	return CFrame.fromMatrix(position, droite, normale)
end

-- Secousse de la caméra, plus faible de loin.
local function secousse(position: Vector3, force: number)
	local camera = workspace.CurrentCamera
	if camera then
		local loin = (camera.CFrame.Position - position).Magnitude
		VisionController.secouer(force * math.clamp(1.15 - loin / 70, 0, 1))
	end
end

-- Éclat bref : une étoile nette et sa lueur.
local function eclat(parent: Instance, taille: number, couleur: Color3, duree: number)
	emetteur(parent, { Texture = "Halo", Couleur = couleur, Taille = { taille * 1.3, taille * 1.6 }, Transparence = { 0.35, 1 }, Vie = { duree * 1.5, duree * 1.5 } }):Emit(1)
	local e = emetteur(parent, { Texture = "Eclat", Couleur = BLANC, Taille = { taille * 0.6, taille * 1.5, taille * 0.3 }, Transparence = { 0, 0, 1 }, Vie = { duree, duree }, Tourne = 0 })
	e.ZOffset = 0.5
	e:Emit(1)
	if taille >= 4 then
		-- Longue lueur horizontale, comme dans un objectif de cinéma.
		local l = emetteur(parent, { Texture = "Reflet", Couleur = ColorSequence.new(BLANC, couleur), Taille = { taille * 2, math.min(taille * 4.5, 45), taille * 2.5 }, Transparence = { 0, 0.2, 1 }, Vie = { duree * 1.7, duree * 1.7 } })
		l.ZOffset = 0.6
		l:Emit(1)
	end
end

-- Boules de feu animées.
local function feu(parent: Instance, nombre: number, taille: number, vie: number, vitesse: number)
	emetteur(parent, {
		Texture = "Feu",
		Anime = true,
		Couleur = BLANC,
		Taille = { taille * 0.7, taille, taille * 1.15 },
		Transparence = { 0, 0, 0.15 },
		Vie = { vie * 0.8, vie * 1.2 },
		Vitesse = { vitesse * 0.4, vitesse },
		Lumiere = 0.75,
		Freine = 4,
		Pesanteur = 3,
		Tourne = 20,
	}):Emit(nombre)
end

-- Braises qui montent en flottant.
local function braises(parent: Instance, nombre: number, couleur: Color3)
	emetteur(parent, {
		Texture = "Halo",
		Couleur = ColorSequence.new(BLANC, couleur),
		Taille = { 0.5, 0.35, 0 },
		Transparence = { 0, 0, 0.3 },
		Vie = { 1, 2.4 },
		Vitesse = { 6, 20 },
		Freine = 2.2,
		Pesanteur = 5,
	}):Emit(nombre)
end

-- Arc électrique entre deux points.
function EffetsController.arc(de: Vector3, a: Vector3, couleur: Color3?, duree: number?, large: number?)
	local temps = duree or 0.12
	local un, deux = support(de, temps + 0.1), support(a, temps + 0.1)
	local bouts: { Attachment } = {}
	for _, p in { un, deux } do
		local attache = Instance.new("Attachment")
		attache.Parent = p
		table.insert(bouts, attache)
	end
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = bouts[1], bouts[2]
	b.Texture = `rbxassetid://{if hasard:NextNumber() < 0.5 then Textures.Arc else Textures.Arc2}`
	b.TextureMode = Enum.TextureMode.Stretch
	local w = large or math.clamp((a - de).Magnitude * 0.45, 0.8, 4)
	b.Width0, b.Width1 = w, w
	b.Color = ColorSequence.new((couleur or LASER):Lerp(BLANC, 0.35))
	b.LightEmission, b.LightInfluence = 1, 0
	b.FaceCamera = true
	b.Segments = 1
	b.Transparency = NumberSequence.new(0)
	b.Parent = un
	TweenService:Create(b, TweenInfo.new(temps, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
end

-- Arcs qui courent autour d'un point pendant un moment.
local function crepiter(centre: Vector3, rayon: number, duree: number, couleur: Color3)
	task.spawn(function()
		local fin = os.clock() + duree
		while os.clock() < fin do
			for _ = 1, if LEGER then 1 else 2 do
				local depart = centre + hasard:NextUnitVector() * rayon * hasard:NextNumber(0.2, 0.7)
				EffetsController.arc(depart, depart + hasard:NextUnitVector() * rayon * hasard:NextNumber(0.6, 1.2), couleur, 0.11)
			end
			task.wait(0.045)
		end
	end)
end

-- Colonne de lumière qui jaillit du sol puis s'affine.
local function colonne(position: Vector3, haut: number, large: number, couleur: Color3, duree: number)
	local p = support(position, duree + 0.1)
	local bas, sommet = Instance.new("Attachment"), Instance.new("Attachment")
	sommet.Position = HAUT * haut
	bas.Parent, sommet.Parent = p, p
	for n, x in { { large * 0.35, BLANC }, { large, couleur } } do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = bas, sommet
		b.Texture = `rbxassetid://{Textures.Faisceau}`
		b.TextureMode = Enum.TextureMode.Stretch
		b.Width0, b.Width1 = x[1] :: number, (x[1] :: number) * 0.7
		b.Color = ColorSequence.new(x[2] :: Color3)
		b.Transparency = NumberSequence.new(0.1, 1)
		b.LightEmission, b.LightInfluence = 1, 0
		b.FaceCamera = true
		b.Segments = 8
		b.ZOffset = -n * 0.02
		b.Parent = p
		TweenService:Create(b, TweenInfo.new(duree, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
	end
end

-- Fines étincelles qui filent dans leur direction.
local TRAITS: Recette = {
	Texture = "Trait",
	Couleur = ColorSequence.new(VIF, ORANGE),
	Taille = { 1.5, 0.9, 0 },
	Transparence = { 0, 0, 0.4 },
	Vie = { 0.18, 0.42 },
	Vitesse = { 16, 38 },
	Freine = 3.5,
	Pesanteur = -45,
	Sens = Enum.ParticleOrientation.VelocityParallel,
}
local function etincelles(parent: Instance, nombre: number, couleur: Color3?, angle: number?)
	local x = table.clone(TRAITS)
	x.Couleur = if couleur then ColorSequence.new(BLANC, couleur) else x.Couleur
	x.Angle = angle
	emetteur(parent, x):Emit(nombre)
end

-- Petites étincelles d'un robot très abîmé.
function EffetsController.etincelles(parent: Instance): ParticleEmitter
	local x = table.clone(TRAITS)
	x.Taille = { 0.8, 0.5, 0 }
	x.Debit = 5
	return emetteur(parent, x)
end

-- Petites croix vertes d'un robot qui se répare.
function EffetsController.soin(parent: Instance): ParticleEmitter
	local e = emetteur(parent, { Texture = "Soin", Couleur = VERT, Taille = { 0, 0.75, 0.6, 0 }, Transparence = { 0, 0, 0.2, 1 }, Vie = { 0.9, 1.3 }, Vitesse = { 4, 7 }, Freine = 2.5, Pesanteur = 6, Debit = 7 })
	return e
end

-- Flamme d'un turbo : deux faisceaux continus, un cœur blanc dans une gaine bleue, sans particules.
export type Flamme = { Bus: Attachment, Pointe: Attachment, Traits: { Beam }, Force: number, Lampe: PointLight, Ruban: Trail }
function EffetsController.flamme(bus: Attachment): Flamme
	local pointe = Instance.new("Attachment")
	pointe.Parent = bus.Parent
	local traits = {}
	for n, x in { { 0.6, COEUR, 0 }, { 1.5, LASER, 0.1 } } do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = bus, pointe
		b.Texture = `rbxassetid://{if n == 1 then Textures.Faisceau else Textures.Jet}`
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureSpeed = if n == 1 then 0 else 5
		b.Width0, b.Width1 = x[1] :: number, 0
		b.Color = ColorSequence.new(x[2] :: Color3)
		b.Transparency = NumberSequence.new(x[3] :: number, 1)
		b.LightEmission, b.LightInfluence = 1, 0
		b.FaceCamera = true
		b.Segments = 1
		b.ZOffset = -n * 0.02
		b.Enabled = false
		b.Parent = bus
		table.insert(traits, b)
	end
	local lampe = Instance.new("PointLight")
	lampe.Color = LASER
	lampe.Range = 13
	lampe.Brightness = 0
	lampe.Parent = bus
	-- Ruban de lumière laissé par un élan.
	local cote = Instance.new("Attachment")
	cote.Parent = bus.Parent
	local ruban = Instance.new("Trail")
	ruban.Attachment0, ruban.Attachment1 = bus, cote
	ruban.Texture = `rbxassetid://{Textures.Faisceau}`
	ruban.TextureMode = Enum.TextureMode.Stretch
	ruban.Color = ColorSequence.new(COEUR, LASER)
	ruban.Transparency = NumberSequence.new(0, 1)
	ruban.WidthScale = NumberSequence.new(1, 0.2)
	ruban.Lifetime = 0.38
	ruban.LightEmission, ruban.LightInfluence = 1, 0
	ruban.FaceCamera = true
	ruban.Enabled = false
	ruban.Parent = bus
	return { Bus = bus, Pointe = pointe, Traits = traits, Force = 0, Lampe = lampe, Ruban = ruban }
end

-- Allume ou éteint la flamme en douceur. La flamme part vers le haut de son attache.
function EffetsController.bruler(f: Flamme, allumee: boolean, elan: boolean, dt: number)
	f.Ruban.Enabled = elan
	f.Lampe.Brightness = 3 * f.Force
	;(f.Ruban.Attachment1 :: Attachment).WorldPosition = f.Bus.WorldPosition + HAUT * 1.1
	f.Force += ((if allumee then 1 else 0) - f.Force) * (1 - math.exp(-14 * dt))
	local visible = f.Force > 0.04
	if visible then
		local cf = f.Bus.WorldCFrame
		local long = f.Force * ((if elan then 5 else 3.4) + 0.35 * math.sin(os.clock() * 55 + cf.X))
		f.Pointe.WorldPosition = cf.Position + cf.UpVector * long
	end
	for _, b in f.Traits do
		b.Enabled = visible
	end
end

local function volutes(sombre: Color3, taille: number): Recette
	return {
		Texture = "Fumee",
		Anime = true,
		Couleur = sombre,
		Taille = { taille * 0.8, taille * 1.35, taille * 1.7 },
		Transparence = { 0.1, 0.2, 0.5 },
		Vie = { 0.8, 1.3 },
		Vitesse = { 2, 5 },
		Lumiere = 0,
		Freine = 2,
		Pesanteur = 4,
		Tourne = 25,
	}
end

-- Fumée d'un robot abîmé : quelques volutes, pas un nuage.
function EffetsController.fumee(parent: Instance): ParticleEmitter
	local x = volutes(Color3.fromRGB(62, 64, 70), 2.6)
	x.Debit = 4
	x.Angle = 15
	x.Vie = { 1, 1.5 }
	return emetteur(parent, x)
end

-- Poussière d'un pied qui se pose.
function EffetsController.poussiere(parent: Instance): ParticleEmitter
	return emetteur(parent, { Texture = "Volute", Couleur = Color3.fromRGB(150, 152, 158), Taille = { 0.2, 1.1 }, Transparence = { 0.6, 1 }, Vie = { 0.25, 0.4 }, Vitesse = { 1, 2 }, Angle = 60, Lumiere = 0, Tourne = 30 })
end

-- Anneau fin qui s'ouvre à plat contre `normale`.
local function anneau(position: Vector3, normale: Vector3, taille: number, duree: number, couleur: Color3, texture: string?)
	local p = support(position, duree + 0.3)
	p.CFrame = dresser(position + normale * 0.2, normale)
	emetteur(p, {
		Texture = texture or "Anneau",
		Couleur = couleur,
		Taille = { taille * 0.15, taille * 0.72, taille * 0.92, taille },
		Transparence = { 0, 0.1, 0.5, 1 },
		Vie = { duree, duree },
		Vitesse = { 0.02, 0.02 },
		Angle = 0,
		Sens = Enum.ParticleOrientation.VelocityPerpendicular,
	}):Emit(1)
end

-- Trace lumineuse d'un coup de pince, face à la caméra.
function EffetsController.griffe(position: Vector3)
	local p = support(position, 0.6)
	local e = emetteur(p, {
		Texture = "Croissant",
		Couleur = ColorSequence.new(BLANC, LASER),
		Taille = { 5, 9.5, 10.5 },
		Transparence = { 0, 0.05, 1 },
		Vie = { 0.2, 0.2 },
	})
	e.Rotation = NumberRange.new(hasard:NextNumber(-60, 60))
	e.RotSpeed = NumberRange.new(260)
	e.ZOffset = 1
	e:Emit(1)
end

-- Support mobile et son ruban ; l'animation le déplace avec la pince.
function EffetsController.ruban(parent: Instance, cf: CFrame, duree: number?, couleur: Color3?): BasePart
	local p = support(cf.Position, duree or 3)
	p.CFrame = cf
	p.Parent = parent
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.7, 0), Vector3.new(0, -0.7, 0)
	a.Parent, b.Parent = p, p
	local ruban = Instance.new("Trail")
	ruban.Attachment0, ruban.Attachment1 = a, b
	ruban.Texture = `rbxassetid://{Textures.Faisceau}`
	ruban.TextureMode = Enum.TextureMode.Stretch
	ruban.Color = ColorSequence.new(BLANC, couleur or LASER)
	ruban.Transparency = NumberSequence.new(0, 1)
	ruban.WidthScale = NumberSequence.new(1, 0)
	ruban.Lifetime = 0.2
	ruban.LightEmission, ruban.LightInfluence = 1, 0
	ruban.Parent = p
	return p
end

function EffetsController.impact(position: Vector3, fort: boolean)
	local p = support(position, 1.8)
	eclair(p, if fort then 24 else 13, 0.08)
	eclat(p, if fort then 5.5 else 3, ORANGE, if fort then 0.16 else 0.11)
	etincelles(p, if fort then 26 else 11)
	feu(p, if fort then 3 else 1, if fort then 5 else 2.6, 0.38, 5)
	if fort then
		crepiter(position, 3, 0.22, ORANGE)
		emetteur(p, volutes(Color3.fromRGB(105, 107, 114), 3)):Emit(2)
	end
	secousse(position, if fort then 0.45 else 0.18)
	EffetsController.son(if fort then "Arrache" else "Impact", p)
end

-- Petit choc de métal : une patte qui tombe, rebondit ou qu'on ramasse.
function EffetsController.choc(position: Vector3)
	local p = support(position, 1)
	eclat(p, 1.8, ORANGE, 0.1)
	etincelles(p, 7)
	EffetsController.son("Impact", p)
end

-- Patte arrachée : arcs sur le moignon, gerbe d'étincelles, souffle.
function EffetsController.arrachage(position: Vector3)
	local p = support(position, 2.4)
	eclair(p, 28, 0.1)
	eclat(p, 7.5, ORANGE, 0.2)
	anneau(position, HAUT, 13, 0.32, ORANGE, "Souffle")
	feu(p, 4, 6, 0.5, 9)
	etincelles(p, 34)
	braises(p, 12, ORANGE)
	crepiter(position, 4, 0.6, LASER)
	secousse(position, 0.65)
	EffetsController.son("Arrache", p)
end

-- Cratère : sol brisé, plaques soulevées tout autour. S'enfonce et disparaît au bout de quelques secondes.
local DUREE_CRATERE = 9
local crateres: { Instance } = {}
local function cratere(position: Vector3, normale: Vector3, rayon: number, sol: BasePart)
	local groupe = Instance.new("Model")
	groupe.Name = "Cratere"
	groupe.Parent = dossier
	Debris:AddItem(groupe, DUREE_CRATERE + 1.6)
	table.insert(crateres, groupe)
	if #crateres > 8 then
		(table.remove(crateres, 1) :: Instance):Destroy()
	end
	local base = dresser(position, normale)
	local disque = support(position, DUREE_CRATERE + 1.6)
	disque.Size = Vector3.new(rayon * 2, 0.05, rayon * 2)
	-- Un peu plus haut que le précédent : deux cratères superposés ne clignotent pas.
	disque.CFrame = base * CFrame.new(0, 0.12 + (#crateres % 4) * 0.015, 0) * CFrame.Angles(0, hasard:NextNumber(0, 6.28), 0)
	disque.Parent = groupe
	-- Le sol brisé est éclairé par le décor ; les fissures, elles, brillent puis refroidissent.
	local function calque(texture: number, eclairage: number, force: number): ImageLabel
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(1024, 1024)
		gui.LightInfluence = eclairage
		gui.Brightness = force
		gui.ZOffset = force
		gui.Parent = disque
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency = 1
		i.Size = UDim2.fromScale(1, 1)
		i.Image = `rbxassetid://{texture}`
		i.Parent = gui
		return i
	end
	local image = calque(Textures.Cratere, 1, 1)
	local lave = calque(Textures.Fissures, 0, 5)
	TweenService:Create(lave, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { ImageTransparency = 1, ImageColor3 = Color3.fromRGB(255, 70, 30) }):Play()
	local lueur = Instance.new("PointLight")
	lueur.Color = ORANGE
	lueur.Range = rayon * 2
	lueur.Brightness = 3
	lueur.Parent = disque
	TweenService:Create(lueur, TweenInfo.new(3), { Brightness = 0 }):Play()

	local sortir = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local rentrer = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local plaques: { [BasePart]: CFrame } = {}
	local nombre = math.floor(9 + rayon)
	for i = 1, nombre do
		local angle = (i + hasard:NextNumber(-0.25, 0.25)) * 2 * math.pi / nombre
		local large = rayon * hasard:NextNumber(0.26, 0.44)
		local taille = Vector3.new(large, rayon * hasard:NextNumber(0.1, 0.16), rayon * hasard:NextNumber(0.24, 0.36))
		local p = support(position, DUREE_CRATERE + 1.6)
		p.Transparency = 0
		p.CastShadow = true
		p.Size = taille
		p.Material = sol.Material
		p.Color = sol.Color:Lerp(Color3.new(0, 0, 0), hasard:NextNumber(0.05, 0.3))
		-- Tournée vers le centre, le bord extérieur relevé.
		local place = base
			* CFrame.Angles(0, angle, 0)
			* CFrame.new(0, 0, rayon * hasard:NextNumber(0.72, 0.84))
			* CFrame.Angles(-hasard:NextNumber(0.3, 0.65), hasard:NextNumber(-0.25, 0.25), hasard:NextNumber(-0.15, 0.15))
		local dessous = place - normale * rayon * 0.35
		p.CFrame = dessous
		p.Parent = groupe
		plaques[p] = dessous
		TweenService:Create(p, sortir, { CFrame = place }):Play()
	end
	task.delay(DUREE_CRATERE, function()
		local rang = table.find(crateres, groupe)
		if rang then
			table.remove(crateres, rang)
		end
		if groupe.Parent then
			for p, dessous in plaques do
				TweenService:Create(p, rentrer, { CFrame = dessous }):Play()
			end
			TweenService:Create(image, rentrer, { ImageTransparency = 1 }):Play()
		end
	end)
end

-- Un robot retombe de `chute` studs : couronne de poussière et, d'assez haut, cratère.
function EffetsController.atterrir(position: Vector3, normale: Vector3, chute: number, sol: BasePart)
	local force = math.clamp(chute / 12, 0, 1)
	local p = support(position, 1.6)
	p.CFrame = dresser(position + normale * 0.4, normale)
	local poussiere = volutes(sol.Color:Lerp(BLANC, 0.35), 2 + 2 * force)
	poussiere.Vitesse = { 9 + 9 * force, 12 + 12 * force }
	poussiere.Angle = 0
	poussiere.Freine = 4
	poussiere.Pesanteur = 1
	poussiere.Vie = { 0.45, 0.7 }
	for i = 1, 10 do -- une bouffée dans chaque direction : couronne régulière
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.Angles(0, i * math.pi / 5, 0) * CFrame.new(0, 0, -1.5) * CFrame.Angles(-1.4, 0, 0)
		a.Parent = p
		emetteur(a, poussiere):Emit(1)
	end
	if chute >= Combat.ChuteMin then
		cratere(position, normale, 3.6 + 2.6 * force, sol)
		etincelles(p, 10 + math.floor(16 * force), nil, 60)
		eclair(p, 14 + 14 * force, 0.1)
		anneau(position, normale, 12 + 12 * force, 0.4, VIF, "Souffle")
		braises(p, 8 + math.floor(10 * force), ORANGE)
		secousse(position, 0.35 + 0.5 * force)
	end
	EffetsController.son(if chute >= Combat.ChuteMin then "Ecrase" else "Impact", p)
end

-- Onde de choc d'un robot qui en écrase un autre : couronne de flammes et colonne de lumière.
function EffetsController.onde(position: Vector3)
	local p = support(position + HAUT * 0.6, 2.4)
	local rayon = Combat.Onde.Rayon
	eclair(p, 34, 0.14)
	eclat(p, 10, ORANGE, 0.2)
	anneau(position, HAUT, rayon * 2.2, 0.45, ORANGE, "Souffle")
	anneau(position + HAUT * 0.4, HAUT, rayon * 1.5, 0.6, VIF)
	colonne(position, 26, 7, ORANGE, 0.45)
	for i = 1, if LEGER then 6 else 10 do
		local a = i * 2 * math.pi / (if LEGER then 6 else 10)
		local vers = Vector3.new(math.cos(a), 0, math.sin(a))
		task.delay(0.05, function()
			feu(support(position + vers * rayon * 0.5 + HAUT, 1.2), 1, 5, 0.5, 6)
		end)
	end
	etincelles(p, 30, nil, 70)
	braises(p, 18, ORANGE)
	secousse(position, 1)
	EffetsController.son("Ecrase", p)
end

-- Explosion en trois temps : éclair blanc, boule de feu et souffle, puis explosions secondaires et fumée.
function EffetsController.explosion(position: Vector3)
	local p = support(position, 5)
	local pied = position - HAUT * 6
	eclair(p, 60, 0.25)
	eclat(p, 20, ORANGE, 0.28)
	colonne(pied, 60, 11, ORANGE, 0.7)
	feu(p, 6, 17, 0.95, 16)
	anneau(position, HAUT, 46, 0.6, ORANGE, "Souffle")
	anneau(position, HAUT, 30, 0.8, VIF)
	etincelles(p, if LEGER then 36 else 70)
	braises(p, if LEGER then 20 else 45, ORANGE)
	crepiter(position, 8, 0.8, LASER)
	secousse(position, 1.6)
	EffetsController.son("Explosion", p)
	for i = 1, if LEGER then 4 else 7 do
		task.delay(0.1 + i * 0.09, function()
			local q = support(position + hasard:NextUnitVector() * hasard:NextNumber(3, 8), 2)
			eclair(q, 20, 0.07)
			eclat(q, 4, ORANGE, 0.12)
			feu(q, 1, hasard:NextNumber(6, 10), 0.6, 4)
			etincelles(q, 8)
		end)
	end
	task.delay(0.16, function()
		local fumee = volutes(Color3.fromRGB(72, 72, 80), 10)
		fumee.Vie = { 1.8, 3 }
		fumee.Vitesse = { 5, 13 }
		emetteur(p, fumee):Emit(if LEGER then 6 else 10)
	end)
	local param = RaycastParams.new()
	param.FilterType = Enum.RaycastFilterType.Include
	param.FilterDescendantsInstances = { workspace:FindFirstChild("Arene") :: Instance }
	local touche = workspace:Raycast(position, -HAUT * 14, param)
	if touche then
		cratere(touche.Position, touche.Normal, 8, touche.Instance :: BasePart)
	end
end

-- Repère lumineux : colonne et cercle au sol sous une arme à ramasser (`colonne`), lueur qui clignote sur une grenade.
export type Balise = { Pied: Part, Rayon: Beam?, Lampe: PointLight, Cercle: ParticleEmitter? }
function EffetsController.balise(parent: Instance, couleur: Color3, debout: boolean): Balise
	local pied = support(Vector3.new(0, -100, 0), math.huge)
	pied.Parent = parent
	local lampe = Instance.new("PointLight")
	lampe.Color, lampe.Range, lampe.Brightness = couleur, 16, 2.5
	lampe.Parent = pied
	if not debout then
		return { Pied = pied, Rayon = nil, Lampe = lampe, Cercle = nil }
	end
	local bas, haut = Instance.new("Attachment"), Instance.new("Attachment")
	haut.Position = HAUT * 26
	bas.Parent, haut.Parent = pied, pied
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = bas, haut
	b.Texture = `rbxassetid://{Textures.Faisceau}`
	b.TextureMode = Enum.TextureMode.Stretch
	b.Width0, b.Width1 = 3.2, 1.6
	b.Color = ColorSequence.new(couleur)
	b.Transparency = NumberSequence.new(0.45, 1)
	b.LightEmission, b.LightInfluence = 1, 0
	b.FaceCamera = true
	b.Enabled = false
	b.Parent = pied
	local cercle = emetteur(pied, {
		Texture = "Cercle",
		Couleur = couleur,
		Taille = { 3, 9 },
		Transparence = { 0.2, 1 },
		Vie = { 1.4, 1.4 },
		Vitesse = { 0.02, 0.02 },
		Angle = 0,
		Sens = Enum.ParticleOrientation.VelocityPerpendicular,
	})
	cercle.Rate = 0.9
	cercle.Enabled = false
	return { Pied = pied, Rayon = b, Lampe = lampe, Cercle = cercle }
end

-- `sol` : posée ici ; nil : en vol ou dans une pince.
function EffetsController.baliser(b: Balise, position: Vector3, sol: Vector3?)
	b.Pied.CFrame = CFrame.new(sol or position)
	if b.Rayon and b.Cercle then
		b.Rayon.Enabled, b.Cercle.Enabled = sol ~= nil, sol ~= nil
	end
end

-- Lumière d'une grenade : `presse` va de 0 (en vol) à 1 (elle saute). Renvoie vrai quand elle est allumée.
function EffetsController.clignoter(b: Balise, presse: number): boolean
	local allumee = math.floor(os.clock() * (7 + 9 * presse)) % 2 == 0
	b.Lampe.Brightness = if allumee then 6 + 8 * presse else 1
	b.Lampe.Range = 14 + 12 * presse
	return allumee
end

-- Ce que dégage la partie lumineuse d'une arme : éclats de plasma pour l'épée, braises pour les autres.
function EffetsController.animer(lumiere: BasePart, genre: string, couleur: Color3)
	local plasma = genre == "Epee"
	local e = emetteur(lumiere, {
		Texture = if plasma then "Eclat" else "Halo",
		Couleur = ColorSequence.new(BLANC, couleur),
		Taille = if plasma then { 0, 0.55, 0 } else { 0.35, 0.22, 0 },
		Transparence = { 0.1, 0.3, 1 },
		Vie = { 0.35, 0.8 },
		Vitesse = { 0.3, 1.4 },
		Pesanteur = if plasma then 0 else 3,
		Tourne = 90,
		Debit = if LEGER then 5 else 14,
	})
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Enabled = true
end

-- Une arme rare se plante dans l'arène.
function EffetsController.arrivee(position: Vector3, couleur: Color3)
	local p = support(position + HAUT, 2)
	eclair(p, 40, 0.3, couleur)
	eclat(p, 9, couleur, 0.25)
	colonne(position, 80, 10, couleur, 1)
	anneau(position + HAUT * 0.4, HAUT, 32, 0.7, couleur, "Souffle")
	etincelles(p, 30, couleur)
	crepiter(position + HAUT * 2, 6, 0.7, couleur)
	secousse(position, 0.7)
	EffetsController.son("Ecrase", p)
end

-- Les griffes de la grenade s'accrochent.
function EffetsController.coller(position: Vector3)
	local p = support(position, 1)
	eclat(p, 3, ROUGE, 0.16)
	etincelles(p, 14, ROUGE)
	crepiter(position, 2.2, 0.45, ROUGE)
	EffetsController.son("Impact", p)
end

-- La grenade : une explosion de robot en bien plus grand, en vagues, avec un immense cratère.
function EffetsController.grenade(position: Vector3)
	local p = support(position + HAUT * 2, 6)
	eclair(p, 60, 0.45)
	eclat(p, 46, BLANC, 0.14)
	eclat(p, 34, ORANGE, 0.45)
	colonne(position, 110, 24, ORANGE, 1.1)
	feu(p, if LEGER then 6 else 10, 27, 1.2, 26)
	for i, taille in { 60, 84, 110 } do
		task.delay((i - 1) * 0.09, anneau, position + HAUT * (0.5 + i), HAUT, taille, 0.65, if i == 2 then VIF else ORANGE, "Souffle")
	end
	etincelles(p, if LEGER then 40 else 110)
	braises(p, if LEGER then 25 else 70, ORANGE)
	crepiter(position + HAUT * 4, 16, 1.1, LASER)
	secousse(position, 2.6)
	EffetsController.son("Grenade", p)
	-- Couronne de boules de feu qui s'écarte.
	local nombre = if LEGER then 7 else 14
	for i = 1, nombre do
		local a = i * 2 * math.pi / nombre + hasard:NextNumber(-0.2, 0.2)
		local loin = hasard:NextNumber(9, 20)
		task.delay(0.05 + loin * 0.014, function()
			local q = support(position + Vector3.new(math.cos(a) * loin, hasard:NextNumber(1, 5), math.sin(a) * loin), 2)
			eclat(q, 7, ORANGE, 0.14)
			feu(q, 1, hasard:NextNumber(9, 14), 0.8, 6)
			etincelles(q, 8)
		end)
	end
	task.delay(0.2, function()
		local fumee = volutes(Color3.fromRGB(66, 64, 70), 16)
		fumee.Vie = { 2.2, 3.6 }
		fumee.Vitesse = { 8, 22 }
		emetteur(p, fumee):Emit(if LEGER then 7 else 16)
	end)
	local param = RaycastParams.new()
	param.FilterType = Enum.RaycastFilterType.Include
	param.FilterDescendantsInstances = { workspace:FindFirstChild("Arene") :: Instance }
	local touche = workspace:Raycast(position + HAUT, -HAUT * 16, param)
	if touche then
		cratere(touche.Position, touche.Normal, 15, touche.Instance :: BasePart)
	end
end

-- Une série de destructions : lumière dorée autour du robot.
function EffetsController.serie(position: Vector3, gagne: boolean)
	local p = support(position, 2)
	local couleur = if gagne then ORANGE else VIF
	eclair(p, 26, 0.3, couleur)
	anneau(position, HAUT, if gagne then 30 else 18, 0.7, couleur, "Cercle")
	if gagne then
		colonne(position, 50, 9, ORANGE, 0.9)
		braises(p, 24, ORANGE)
	end
	EffetsController.son("Serie", p)
end

-- Un robot arrive : cercle au sol, colonne de lumière et arcs.
function EffetsController.apparition(position: Vector3, couleur: Color3)
	local p = support(position + HAUT, 2)
	eclair(p, 30, 0.35, couleur)
	colonne(position, 70, 10, couleur, 0.9)
	anneau(position, HAUT, 20, 1.1, couleur, "Cercle")
	anneau(position, HAUT, 26, 0.5, couleur, "Souffle")
	braises(p, 26, couleur)
	crepiter(position + HAUT * 5, 6, 0.7, couleur)
end

-- Une patte vient d'être refaite.
function EffetsController.reparee(position: Vector3)
	local p = support(position, 1.8)
	eclair(p, 16, 0.2, VERT)
	eclat(p, 4, VERT, 0.2)
	colonne(position - HAUT * 2, 18, 3.5, VERT, 0.6)
	anneau(position - HAUT * 1.8, HAUT, 9, 0.7, VERT, "Cercle")
	EffetsController.soin(p):Emit(9)
end

-- Anneau vert qui monte le long d'un robot pendant sa réparation.
function EffetsController.balayer(pied: Vector3)
	local p = support(pied + HAUT * 0.2, 1.6)
	emetteur(p, {
		Texture = "Cercle",
		Couleur = VERT,
		Taille = { 15, 13, 9 },
		Transparence = { 1, 0.25, 0.35, 1 },
		Vie = { 1.2, 1.2 },
		Vitesse = { 7.5, 7.5 },
		Angle = 0,
		Tourne = 60,
		Sens = Enum.ParticleOrientation.VelocityPerpendicular,
	}):Emit(1)
end

-- Départ d'un élan : un cercle de souffle traversé par le robot.
function EffetsController.elan(position: Vector3, vers: Vector3)
	local p = support(position, 1)
	eclair(p, 20, 0.12, LASER)
	anneau(position, vers, 15, 0.35, LASER, "Souffle")
	anneau(position + vers * 3, vers, 10, 0.45, COEUR)
	secousse(position, 0.2)
end

-- Double saut : les turbos soufflent un anneau d'air sous le robot.
function EffetsController.doubleSaut(position: Vector3)
	local p = support(position, 1)
	eclair(p, 18, 0.12, LASER)
	anneau(position, HAUT, 14, 0.35, LASER, "Souffle")
	anneau(position - HAUT * 1.5, HAUT, 9, 0.45, COEUR)
	EffetsController.son("Dash", p)
end

-- Silhouettes bleues laissées derrière un robot qui s'élance.
function EffetsController.fantome(parts: { BasePart })
	for _, source in parts do
		local p = source:Clone()
		p:ClearAllChildren()
		p.Anchored = true
		p.Material = Enum.Material.Neon
		p.Color = LASER
		p.CastShadow = false
		p.LocalTransparencyModifier = 0
		p.Transparency = 0.55
		p.Parent = dossier
		TweenService:Create(p, TweenInfo.new(0.32), { Transparency = 1 }):Play()
		Debris:AddItem(p, 0.35)
	end
end

-- Marque brûlante laissée par un laser sur le décor.
local brulures: { Instance } = {}
local function brulure(position: Vector3, normale: Vector3, taille: number)
	local p = support(position, 6)
	p.Size = Vector3.new(taille, 0.05, taille)
	p.CFrame = dresser(position + normale * 0.05, normale) * CFrame.Angles(0, hasard:NextNumber(0, 6.28), 0)
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Top
	d.Texture = `rbxassetid://{Textures.Brulure}`
	d.Parent = p
	emetteur(p, { Texture = "Halo", Couleur = ColorSequence.new(VIF, Color3.fromRGB(255, 70, 20)), Taille = { taille * 0.9, taille * 0.5 }, Transparence = { 0.1, 1 }, Vie = { 0.9, 0.9 }, Vitesse = { 0.02, 0.02 }, Angle = 0, Sens = Enum.ParticleOrientation.VelocityPerpendicular }):Emit(1)
	TweenService:Create(d, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 3.5), { Transparency = 1 }):Play()
	table.insert(brulures, p)
	if #brulures > 40 then
		(table.remove(brulures, 1) :: Instance):Destroy()
	end
end

-- `decor` : le laser a touché l'arène, pas un robot.
function EffetsController.impactLaser(position: Vector3, normale: Vector3?, decor: boolean?)
	local p = support(position, 1.4)
	if normale and normale.Magnitude > 0.5 then
		p.CFrame = dresser(position + normale.Unit * 0.1, normale.Unit)
		anneau(position, normale.Unit, 6.5, 0.28, LASER, "Souffle")
		if decor then
			brulure(position, normale.Unit, 2.6)
		end
	end
	eclair(p, 16, 0.08, LASER)
	eclat(p, 4, LASER, 0.13)
	etincelles(p, 11, LASER, 65)
	EffetsController.arc(position, position + (if normale then normale * 2 else HAUT) + hasard:NextUnitVector() * 2.5, LASER, 0.14)
	secousse(position, 0.1)
	EffetsController.son("Impact", p)
end

-- Coup ou tir arrêté par la garde : le bouclier s'allume là où il est touché.
function EffetsController.parade(position: Vector3, vers: Vector3)
	local p = support(position, 1.4)
	eclair(p, 20, 0.12, LASER)
	eclat(p, 4.5, LASER, 0.14)
	if vers.Magnitude > 0.1 then
		local n = vers.Unit
		anneau(position, n, 9, 0.4, LASER, "Bouclier")
		anneau(position + n * 0.2, n, 12, 0.3, COEUR)
	end
	etincelles(p, 14, LASER)
	crepiter(position, 3, 0.2, LASER)
	secousse(position, 0.25)
	EffetsController.son("Impact", p)
end

-- Écran d'énergie tenu devant un robot en garde.
export type Ecran = { Part: Part, Guis: { SurfaceGui }, Images: { ImageLabel }, Vu: boolean }
function EffetsController.ecran(parent: Instance): Ecran
	local p = support(Vector3.zero, math.huge)
	p.Parent = parent
	local guis, images = {}, {}
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(512, 512)
		gui.LightInfluence = 0
		gui.Brightness = 2.5
		gui.Enabled = false
		gui.Parent = p
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency = 1
		i.Size = UDim2.fromScale(1, 1)
		i.Image = `rbxassetid://{Textures.Bouclier}`
		i.ImageColor3 = LASER
		i.Parent = gui
		table.insert(guis, gui)
		table.insert(images, i)
	end
	return { Part = p, Guis = guis, Images = images, Vu = false }
end

-- `force` : 0 éteint, 1 levé.
function EffetsController.tenirEcran(e: Ecran, cf: CFrame, force: number)
	local vu = force > 0.02
	if vu ~= e.Vu then
		e.Vu = vu
		for _, gui in e.Guis do
			gui.Enabled = vu
		end
	end
	if vu then
		local t = os.clock()
		local taille = 9.5 * (0.35 + 0.65 * force)
		e.Part.Size = Vector3.new(taille, taille, 0.05)
		e.Part.CFrame = cf
		for _, i in e.Images do
			i.ImageTransparency = 1 - force * (0.8 + 0.12 * math.sin(t * 9))
		end
	end
end

-- Un cœur blanc et une seule gaine bleue, aux bords doux.
type Couche = { Largeur: number, Couleur: Color3, Transparence: number, Texture: string, Vitesse: number?, Longueur: number? }
local COUCHES: { Couche } = {
	{ Largeur = 0.42, Couleur = COEUR, Transparence = 0, Texture = "Faisceau" },
	{ Largeur = 1.6, Couleur = LASER, Transparence = 0.15, Texture = "Faisceau" },
}
-- En plus pour le rayon continu : énergie qui défile et deux arcs qui s'enroulent.
local COUCHES_CONTINU: { Couche } = {
	COUCHES[1],
	COUCHES[2],
	{ Largeur = 2.6, Couleur = LASER, Transparence = 0.2, Texture = "Jet", Vitesse = 6, Longueur = 16 },
	{ Largeur = 3.2, Couleur = COEUR, Transparence = 0.1, Texture = "Arc", Vitesse = 4, Longueur = 18 },
	{ Largeur = 3.2, Couleur = LASER, Transparence = 0, Texture = "Arc2", Vitesse = 2.7, Longueur = 25 },
}
local LONGUEUR_TRAIT = 13 -- un tir de rafale est un trait court, pas une corde tendue depuis le canon

-- `continu` : pleine force dès la bouche ; sinon, le trait s'efface vers l'arrière.
local function laser(origine: Vector3, duree: number, continu: boolean): Laser
	local depart = support(origine, duree)
	local tete = support(origine, duree)
	eclair(tete, 12, duree, LASER)
	emetteur(tete, {
		Texture = "Halo",
		Couleur = LASER,
		Taille = { 2.2, 2.2 },
		Transparence = { 0.2, 0.2 },
		Vie = { duree, duree },
	}).LockedToPart = true
	local a, bout = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, bout.Parent = depart, tete
	local traits = {}
	local couches: { Couche } = if continu then COUCHES_CONTINU else COUCHES
	for n, couche in couches do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a, bout
		b.Texture = `rbxassetid://{(Textures :: any)[couche.Texture]}`
		b.TextureMode = if couche.Vitesse then Enum.TextureMode.Static else Enum.TextureMode.Stretch
		b.TextureLength = couche.Longueur or 1
		b.TextureSpeed = couche.Vitesse or 0
		b.Width0, b.Width1 = couche.Largeur * (if continu then 1 else 0.3), couche.Largeur
		b.Color = ColorSequence.new(couche.Couleur)
		b.Transparency = if continu then NumberSequence.new(couche.Transparence) else NumberSequence.new(1, couche.Transparence)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = if continu then 1 else 6
		b.ZOffset = -n * 0.02
		b.Parent = tete
		table.insert(traits, b)
	end
	for _, enfant in tete:GetChildren() do
		if enfant:IsA("ParticleEmitter") then
			enfant:Emit(1)
		end
	end
	return { Tete = tete, Depart = depart, Traits = traits }
end

-- Le rayon s'affine et disparaît.
local function eteindre(l: Laser, position: Vector3?)
	if position then
		l.Tete.Position = position
	end
	for _, enfant in l.Tete:GetChildren() do
		if enfant:IsA("PointLight") or enfant:IsA("ParticleEmitter") then
			enfant:Destroy()
		end
	end
	local info = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, b in l.Traits do
		TweenService:Create(b, info, { Width0 = 0, Width1 = 0 }):Play()
	end
	Debris:AddItem(l.Tete, 0.2)
	Debris:AddItem(l.Depart, 0.2)
end

-- Lumière qui grossit à la bouche du canon : un éclat plat, sans boule solide.
export type Lueur = { Gui: BillboardGui, Images: { ImageLabel } }
function EffetsController.lueur(parent: BasePart): Lueur
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 0
	gui.Brightness = 3
	gui.Enabled = false
	gui.Adornee = parent
	local images = {}
	for n, x in { { "Halo", LASER }, { "Eclat", COEUR } } do
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency = 1
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.5, 0.5)
		i.Size = UDim2.fromScale(1, 1)
		i.ZIndex = n
		i.Image = `rbxassetid://{(Textures :: any)[x[1] :: string]}`
		i.ImageColor3 = x[2] :: Color3
		i.Parent = gui
		table.insert(images, i)
	end
	gui.Parent = parent
	return { Gui = gui, Images = images }
end

-- `force` : 0 éteinte, 1 prête à tirer.
function EffetsController.luire(l: Lueur, force: number)
	l.Gui.Enabled = force > 0.02
	if force > 0.02 then
		l.Gui.Size = UDim2.fromScale(2.2 * force, 2.2 * force)
		l.Images[2].Rotation = (os.clock() * 200) % 360
	end
end

-- Énergie aspirée vers la bouche pendant la chauffe. `foyer` : boule invisible autour de la bouche.
function EffetsController.aspirer(foyer: BasePart): ParticleEmitter
	local e = emetteur(foyer, { Texture = "Trait", Couleur = ColorSequence.new(LASER, BLANC), Taille = { 0.4, 1.1, 0.2 }, Transparence = { 1, 0, 0 }, Vie = { 0.2, 0.28 }, Vitesse = { 8, 9 }, Sens = Enum.ParticleOrientation.VelocityParallel, Debit = 90 })
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	e.LockedToPart = true
	return e
end

-- Cercles qui se referment sur la bouche au début de la chauffe.
function EffetsController.focaliser(foyer: BasePart, duree: number)
	for n, taille in { 7, 4.5 } do
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.Angles(-math.pi / 2, 0, 0) -- le haut de l'attache suit le canon
		a.Parent = foyer
		local e = emetteur(a, { Texture = "Cercle", Couleur = if n == 1 then LASER else COEUR, Taille = { taille, taille * 0.2 }, Transparence = { 1, 0, 0 }, Vie = { duree, duree }, Vitesse = { 0.02, 0.02 }, Angle = 0, Sens = Enum.ParticleOrientation.VelocityPerpendicular })
		e.RotSpeed = NumberRange.new(if n == 1 then 300 else -420)
		e.LockedToPart = true
		e:Emit(1)
		Debris:AddItem(a, duree + 0.1)
	end
end

-- Tout ce qu'un laser peut toucher : l'arène et les autres robots.
local function obstacles(ignorer: Model): RaycastParams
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
	return rayon
end

-- Départ d'un tir de rafale : éclat à la bouche et trait laser. `ignorer` : robot du tireur.
function EffetsController.tir(cle: string, origine: Vector3, direction: Vector3, ignorer: Model)
	local bouche = support(origine, 1)
	eclair(bouche, 14, 0.06, LASER)
	eclat(bouche, 3, LASER, 0.09)
	anneau(origine, direction, 3.6, 0.2, LASER, "Souffle")
	EffetsController.son("Rafale", bouche)
	projectiles[cle] = {
		Laser = laser(origine, Combat.Duree + 1, false),
		Origine = origine,
		Position = origine,
		Direction = direction,
		Fin = os.clock() + Combat.Duree,
		Rayon = obstacles(ignorer),
		Cle = cle,
	}
end

-- Rayon continu d'un robot. Rappeler régulièrement : il s'éteint seul si on arrête.
type Rayon = { Laser: Laser, But: Vector3, Point: Vector3, Fin: number, Gerbe: ParticleEmitter, Obstacles: RaycastParams, Marque: number }
local rayons: { [Model]: Rayon } = {}
function EffetsController.rayon(modele: Model, origine: Vector3, but: Vector3)
	local x = rayons[modele]
	if not x then
		local trait = laser(origine, 5, true)
		local etincelle = table.clone(TRAITS)
		etincelle.Couleur = ColorSequence.new(BLANC, LASER)
		etincelle.Debit = if LEGER then 25 else 60
		local gerbe = emetteur(trait.Tete, etincelle)
		gerbe.Enabled = true
		eclair(trait.Depart, 14, 5, LASER)
		EffetsController.son("Rayon", trait.Depart)
		x = { Laser = trait, But = but, Point = but, Fin = 0, Gerbe = gerbe, Obstacles = obstacles(modele), Marque = 0 }
		rayons[modele] = x
	end
	x.But = but
	x.Fin = os.clock() + 0.25
end

-- Ce que touche notre rayon, tout de suite sur notre écran.
function EffetsController.viser(modele: Model, origine: Vector3, direction: Vector3): Vector3
	local x = rayons[modele]
	local delta = direction * Combat.PorteeContinu
	local touche = workspace:Spherecast(origine, 0.3, delta, if x then x.Obstacles else obstacles(modele))
	return if touche then touche.Position else origine + delta
end

local function avancerRayons(dt: number, bouche: (Model) -> CFrame?)
	local maintenant = os.clock()
	for modele, x in rayons do
		local cf = bouche(modele)
		if maintenant > x.Fin or not cf then
			rayons[modele] = nil
			x.Gerbe.Enabled = false
			for _, enfant in x.Laser.Depart:GetChildren() do
				if enfant:IsA("PointLight") or enfant:IsA("Sound") then
					enfant:Destroy()
				end
			end
			eteindre(x.Laser, nil)
			continue
		end
		x.Point = x.Point:Lerp(x.But, 1 - math.exp(-30 * dt))
		x.Laser.Depart.Position = cf.Position
		x.Laser.Tete.Position = x.Point
		-- Le bout brûle : marque au sol, flammèches et arcs.
		if maintenant > x.Marque then
			x.Marque = maintenant + 0.07
			local vers = x.Point - cf.Position
			local touche = if vers.Magnitude > 1 then workspace:Raycast(cf.Position, vers + vers.Unit * 1.5, x.Obstacles) else nil
			if touche then
				if touche.Instance:FindFirstAncestor("Arene") then
					brulure(touche.Position, touche.Normal, 2)
				end
				feu(support(touche.Position, 0.8), 1, 2.6, 0.3, 3)
				EffetsController.arc(touche.Position, touche.Position + touche.Normal * 1.5 + hasard:NextUnitVector() * 3, LASER, 0.09)
				secousse(touche.Position, 0.1)
			end
		end
		local vibre = 1.25 + 0.08 * math.sin(maintenant * 45)
		for n, b in x.Laser.Traits do
			b.Width0, b.Width1 = COUCHES_CONTINU[n].Largeur * vibre, COUCHES_CONTINU[n].Largeur * vibre
		end
	end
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

-- `bouche` : bout du canon d'un robot.
function EffetsController.avancer(dt: number, bouche: (Model) -> CFrame?)
	avancerRayons(dt, bouche)
	local maintenant = os.clock()
	for cle, p in projectiles do
		local delta = p.Direction * Combat.Vitesse * dt
		local touche = workspace:Spherecast(p.Position, Combat.Rayon, delta, p.Rayon)
		if touche or maintenant > p.Fin then
			EffetsController.finir(cle, if touche then touche.Position else nil)
			if touche then
				EffetsController.impactLaser(touche.Position, touche.Normal, touche.Instance:FindFirstAncestor("Arene") ~= nil)
			end
		else
			p.Position += delta
			p.Laser.Tete.Position = p.Position
			local parcouru = (p.Position - p.Origine).Magnitude
			p.Laser.Depart.Position = p.Position - p.Direction * math.min(parcouru, LONGUEUR_TRAIT)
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
		p.CanCollide = p.Size.Magnitude > 1 and p.Transparency < 1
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
	-- Il fume et brûle en volant.
	local trainee = volutes(Color3.fromRGB(80, 80, 86), 1.8)
	trainee.Debit = 14
	local flammeche = { Texture = "Feu", Anime = true, Couleur = BLANC, Taille = { 1.6, 2.4 }, Transparence = { 0, 0.2 }, Vie = { 0.3, 0.5 }, Vitesse = { 0, 2 }, Lumiere = 0.75, Debit = 16, Tourne = 30 } :: Recette
	for _, x in { trainee, flammeche } do
		local e = emetteur(base, x)
		e.Enabled = true
		task.delay(1.3, function()
			e.Enabled = false
		end)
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
