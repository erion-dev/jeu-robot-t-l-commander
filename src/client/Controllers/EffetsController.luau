--!strict
-- Effets du combat sur cet écran : lasers, éclats, onde, cratères, fumée, débris et sons. Peu de particules,
-- mais nettes : textures dessinées par tools/effets.py.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Assets = require(ReplicatedStorage.Shared.Assets)
local Sons = Assets.Sons
local Textures = Assets.Effets
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)

local EffetsController = {}

local ORANGE = Color3.fromRGB(255, 140, 40)
local CLAIR = Color3.fromRGB(255, 226, 170)
local LASER = Color3.fromRGB(40, 190, 255)
local COEUR = Color3.fromRGB(225, 250, 255)
local VOLUMES = { Tir = 0.7, Impact = 0.6, Arrache = 0.9, Explosion = 1, Rafale = 0.4, Charge = 0.5, Rayon = 0.6, Dash = 0.6, Turbo = 0.5, Ecrase = 1 }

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

-- Éclat bref : une étoile nette et sa lueur.
local function eclat(parent: Instance, taille: number, couleur: Color3, duree: number)
	emetteur(parent, { Texture = "Halo", Couleur = couleur, Taille = { taille * 1.3, taille * 1.6 }, Transparence = { 0.35, 1 }, Vie = { duree * 1.5, duree * 1.5 } }):Emit(1)
	local e = emetteur(parent, { Texture = "Eclat", Couleur = BLANC, Taille = { taille * 0.6, taille * 1.5, taille * 0.3 }, Transparence = { 0, 0, 1 }, Vie = { duree, duree }, Tourne = 0 })
	e.ZOffset = 0.5
	e:Emit(1)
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
export type Flamme = { Bus: Attachment, Pointe: Attachment, Traits: { Beam }, Force: number }
function EffetsController.flamme(bus: Attachment): Flamme
	local pointe = Instance.new("Attachment")
	pointe.Parent = bus.Parent
	local traits = {}
	for n, x in { { 0.55, COEUR, 0 }, { 1.25, LASER, 0.25 } } do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = bus, pointe
		b.Texture = `rbxassetid://{Textures.Faisceau}`
		b.TextureMode = Enum.TextureMode.Stretch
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
	return { Bus = bus, Pointe = pointe, Traits = traits, Force = 0 }
end

-- Allume ou éteint la flamme en douceur. La flamme part vers le haut de son attache.
function EffetsController.bruler(f: Flamme, allumee: boolean, dt: number)
	f.Force += ((if allumee then 1 else 0) - f.Force) * (1 - math.exp(-14 * dt))
	local visible = f.Force > 0.04
	if visible then
		local cf = f.Bus.WorldCFrame
		local long = f.Force * (3 + 0.35 * math.sin(os.clock() * 55 + cf.X))
		f.Pointe.WorldPosition = cf.Position + cf.UpVector * long
	end
	for _, b in f.Traits do
		b.Enabled = visible
	end
end

local function volutes(sombre: Color3, taille: number): Recette
	return {
		Texture = "Volute",
		Couleur = sombre,
		Taille = { taille * 0.35, taille * 0.85, taille },
		Transparence = { 0.35, 0.55, 1 },
		Vie = { 0.7, 1.2 },
		Vitesse = { 2, 5 },
		Lumiere = 0,
		Freine = 2,
		Pesanteur = 5,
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
	return emetteur(parent, { Texture = "Volute", Couleur = Color3.fromRGB(150, 152, 158), Taille = { 0.2, 0.9 }, Transparence = { 0.6, 1 }, Vie = { 0.25, 0.4 }, Vitesse = { 1, 2 }, Angle = 60, Lumiere = 0, Tourne = 30 })
end

-- Anneau fin qui s'ouvre à plat contre `normale`.
local function anneau(position: Vector3, normale: Vector3, taille: number, duree: number, couleur: Color3)
	local p = support(position, duree + 0.3)
	p.CFrame = dresser(position + normale * 0.2, normale)
	emetteur(p, {
		Texture = "Anneau",
		Couleur = couleur,
		Taille = { taille * 0.15, taille * 0.72, taille * 0.92, taille },
		Transparence = { 0, 0.1, 0.5, 1 },
		Vie = { duree, duree },
		Vitesse = { 0.02, 0.02 },
		Angle = 0,
		Sens = Enum.ParticleOrientation.VelocityPerpendicular,
	}):Emit(1)
end

function EffetsController.impact(position: Vector3, fort: boolean)
	local p = support(position, 1.6)
	eclair(p, if fort then 20 else 11, 0.08)
	eclat(p, if fort then 4.5 else 2.6, ORANGE, if fort then 0.16 else 0.11)
	etincelles(p, if fort then 16 else 7)
	if fort then
		emetteur(p, volutes(Color3.fromRGB(95, 97, 104), 2.6)):Emit(3)
	end
	EffetsController.son(if fort then "Arrache" else "Impact", p)
end

function EffetsController.explosion(position: Vector3)
	local p = support(position, 3)
	eclair(p, 45, 0.18)
	eclat(p, 15, ORANGE, 0.22)
	etincelles(p, 34)
	anneau(position, Vector3.new(0, 1, 0), 30, 0.55, ORANGE)
	-- Boule de feu : blanche, orange, puis sombre, en un seul mouvement.
	emetteur(p, {
		Texture = "Volute",
		Couleur = ColorSequence.new({
			ColorSequenceKeypoint.new(0, VIF),
			ColorSequenceKeypoint.new(0.25, ORANGE),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(150, 45, 15)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(35, 30, 30)),
		}),
		Taille = { 2, 6.5, 8 },
		Transparence = { 0, 0.15, 1 },
		Vie = { 0.45, 0.8 },
		Vitesse = { 8, 18 },
		Lumiere = 0.6,
		Freine = 4,
		Tourne = 40,
	}):Emit(12)
	local fumee = volutes(Color3.fromRGB(52, 53, 58), 8)
	fumee.Vie = { 1.2, 1.9 }
	emetteur(p, fumee):Emit(6)
	EffetsController.son("Explosion", p)
end

local hasard = Random.new()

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
	local image = Instance.new("Decal")
	image.Texture = `rbxassetid://{Textures.Cratere}`
	image.Face = Enum.NormalId.Top
	image.Parent = disque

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
			TweenService:Create(image, rentrer, { Transparency = 1 }):Play()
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
	if chute >= 3.5 then
		cratere(position, normale, 3.6 + 2.6 * force, sol)
		etincelles(p, 6 + math.floor(8 * force), nil, 70)
	end
	EffetsController.son(if chute >= 3.5 then "Ecrase" else "Impact", p)
end

-- Onde de choc d'un robot qui en écrase un autre.
function EffetsController.onde(position: Vector3)
	local p = support(position + Vector3.new(0, 0.5, 0), 1.2)
	eclair(p, 26, 0.12)
	eclat(p, 6, ORANGE, 0.16)
	anneau(position, Vector3.new(0, 1, 0), Combat.Onde.Rayon * 2, 0.45, ORANGE)
	etincelles(p, 14, nil, 75)
	EffetsController.son("Ecrase", p)
end

-- Une patte vient d'être refaite.
function EffetsController.reparee(position: Vector3)
	local p = support(position, 1.6)
	eclair(p, 14, 0.15, VERT)
	eclat(p, 3.5, VERT, 0.18)
	EffetsController.soin(p):Emit(6)
end

function EffetsController.impactLaser(position: Vector3, normale: Vector3?)
	local p = support(position, 1)
	if normale and normale.Magnitude > 0.5 then
		p.CFrame = dresser(position + normale.Unit * 0.1, normale.Unit)
		anneau(position, normale.Unit, 4, 0.22, LASER)
	end
	eclair(p, 14, 0.08, LASER)
	eclat(p, 2.6, LASER, 0.12)
	etincelles(p, 6, LASER, 65)
	EffetsController.son("Impact", p)
end

-- Coup ou tir arrêté par la garde : un éclat bleu sur les pinces.
function EffetsController.parade(position: Vector3, vers: Vector3)
	local p = support(position, 1)
	eclair(p, 14, 0.1, LASER)
	eclat(p, 3, LASER, 0.12)
	if vers.Magnitude > 0.1 then
		anneau(position, vers.Unit, 6, 0.28, LASER)
	end
	etincelles(p, 6, LASER)
	EffetsController.son("Impact", p)
end

-- Un cœur blanc et une seule gaine bleue, aux bords doux.
local COUCHES = {
	{ Largeur = 0.42, Couleur = COEUR, Transparence = 0 },
	{ Largeur = 1.5, Couleur = LASER, Transparence = 0.2 },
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
	for n, couche in COUCHES do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a, bout
		b.Texture = `rbxassetid://{Textures.Faisceau}`
		b.TextureMode = Enum.TextureMode.Stretch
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
	eclat(bouche, 1.5, LASER, 0.08)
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
type Rayon = { Laser: Laser, But: Vector3, Point: Vector3, Fin: number, Gerbe: ParticleEmitter, Obstacles: RaycastParams }
local rayons: { [Model]: Rayon } = {}
function EffetsController.rayon(modele: Model, origine: Vector3, but: Vector3)
	local x = rayons[modele]
	if not x then
		local trait = laser(origine, 5, true)
		local etincelle = table.clone(TRAITS)
		etincelle.Couleur = ColorSequence.new(BLANC, LASER)
		etincelle.Debit = 26
		local gerbe = emetteur(trait.Tete, etincelle)
		gerbe.Enabled = true
		eclair(trait.Depart, 14, 5, LASER)
		EffetsController.son("Rayon", trait.Depart)
		x = { Laser = trait, But = but, Point = but, Fin = 0, Gerbe = gerbe, Obstacles = obstacles(modele) }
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
		local vibre = 1.25 + 0.08 * math.sin(maintenant * 45)
		for n, b in x.Laser.Traits do
			b.Width0, b.Width1 = COUCHES[n].Largeur * vibre, COUCHES[n].Largeur * vibre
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
				EffetsController.impactLaser(touche.Position, touche.Normal)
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
