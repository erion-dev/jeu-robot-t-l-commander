--!strict
-- Effets du combat sur cet écran : lasers, éclairs, boucliers, ondes, cratères, feu, débris et sons. Chaque effet
-- a trois temps : un éclat très bref, une forme nette, puis un reste qui s'efface. Textures : tools/effets.py.
-- Tout reste petit et fin (choix de l'utilisateur) : les tailles sont réduites dans `eclat`, `feu`, `volutes`, `anneau`, `colonne`
-- et `arc`. Seuls les anneaux de `zone` gardent leur taille : ils montrent jusqu'où une attaque touche.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Appareil = require(script.Parent.Appareil)
local SonController = require(script.Parent.SonController)
local VisionController = require(script.Parent.VisionController)
local Assets = require(ReplicatedStorage.Shared.Assets)
local Textures = Assets.Effets
local Armes = require(ReplicatedStorage.Shared.Robots.Armes)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Membre = require(ReplicatedStorage.Shared.Robots.Membre)
local Modifs = require(ReplicatedStorage.Shared.Robots.Modifs)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)

local EffetsController = {}

local ORANGE = Color3.fromRGB(255, 140, 40)
local CLAIR = Color3.fromRGB(255, 226, 170)
local ROUGE = Color3.fromRGB(255, 60, 40)
local LASER = Color3.fromRGB(40, 190, 255)
local CHAUD = Color3.fromRGB(255, 196, 96) -- balles
local COEUR = Color3.fromRGB(225, 250, 255)

local HAUT = Vector3.new(0, 1, 0)
local LEGER = Appareil.leger() -- téléphone : moins d'objets
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local hasard = Random.new()

local dossier: Folder

type Laser = { Tete: BasePart, Depart: BasePart, Traits: { Beam } }
type Projectile = { Laser: Laser, Origine: Vector3, Position: Vector3, Direction: Vector3, Fin: number, Rayon: RaycastParams, Cle: string, Taille: number, Vitesse: number, Teinte: Color3, Balle: boolean, Long: number, Frole: boolean }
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

-- Trop loin, ou dans le dos : personne ne le verrait, on ne le dessine pas.
local function visible(position: Vector3, jusqua: number): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return true
	end
	local vers = position - camera.CFrame.Position
	local loin = vers.Magnitude
	return loin < 25 or (loin < (if LEGER then jusqua / 2 else jusqua) and vers:Dot(camera.CFrame.LookVector) > 0)
end

-- Une lampe coûte cher : quelques-unes à la fois. Les grosses explosions gardent toujours la leur.
local LAMPES = 8
local lampes = 0
local function eclair(parent: BasePart, portee: number, duree: number, couleur: Color3?)
	if portee < 40 and (lampes >= (if LEGER then 3 else LAMPES) or not visible(parent.Position, 240)) then
		return
	end
	local l = Instance.new("PointLight")
	lampes += 1
	l.Destroying:Once(function()
		lampes -= 1
	end)
	l.Color = couleur or ORANGE
	l.Range = portee * 0.75
	l.Brightness = 3
	l.Parent = parent
	Debris:AddItem(l, duree)
end

local VIF = Color3.fromRGB(255, 244, 220)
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
	Vif: number?, -- au-delà de 1, le cœur blanchit et la couleur rayonne autour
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
	e.Brightness = x.Vif or 1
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
	taille *= 0.52
	emetteur(parent, { Texture = "Halo", Couleur = couleur, Taille = { taille * 1.2, taille * 1.7 }, Transparence = { 0.45, 1 }, Vie = { duree * 1.6, duree * 1.6 }, Vif = 1.4 }):Emit(1)
	local e = emetteur(parent, { Texture = "Eclat", Couleur = ColorSequence.new(BLANC, couleur), Taille = { taille * 0.8, taille * 1.9, taille * 0.4 }, Transparence = { 0, 0, 1 }, Vie = { duree, duree }, Vif = 1.8 })
	e.Rotation = NumberRange.new(-12, 12)
	e.ZOffset = 0.5
	e:Emit(1)
	if taille >= 1.4 then
		-- Une gerbe de traits s'ouvre d'un coup, juste derrière.
		local g = emetteur(parent, { Texture = "Percee", Couleur = ColorSequence.new(BLANC, couleur), Taille = { taille * 0.7, math.min(taille * 2.1, 20), math.min(taille * 2.5, 24) }, Transparence = { 0, 0.15, 1 }, Vie = { duree * 1.25, duree * 1.25 }, Vif = 1.4 })
		g.Rotation = NumberRange.new(0, 360)
		g.ZOffset = 0.4
		g:Emit(1)
	end
	if taille >= 2.4 then
		-- Longue lueur horizontale, comme dans un objectif de cinéma.
		local l = emetteur(parent, { Texture = "Reflet", Couleur = ColorSequence.new(BLANC, couleur), Taille = { taille * 1.6, math.min(taille * 3, 18), taille * 1.6 }, Transparence = { 0.15, 0.4, 1 }, Vie = { duree * 1.7, duree * 1.7 } })
		l.ZOffset = 0.6
		l:Emit(1)
	end
end

-- Boules de feu animées.
local function feu(parent: Instance, nombre: number, taille: number, vie: number, vitesse: number)
	taille *= 0.6
	emetteur(parent, {
		Texture = "Feu",
		Anime = true,
		Couleur = BLANC,
		Taille = { taille * 1.15, taille * 1.35, taille * 1.5 },
		Transparence = { 0, 0, 0.1 },
		Vie = { vie * 0.9, vie * 1.4 },
		Vitesse = { vitesse * 0.4, vitesse },
		Lumiere = 0.6,
		Vif = 1.7,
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
		Taille = { 0.24, 0.15, 0.19, 0.08, 0 }, -- elles palpitent en refroidissant
		Transparence = { 0, 0, 0.3 },
		Vie = { 1, 2.4 },
		Vitesse = { 6, 20 },
		Freine = 2.2,
		Pesanteur = 5,
		Vif = 2.6,
	}):Emit(nombre)
end

-- Repère couché : sa droite suit `vers`. C'est par là que part la courbe d'un Beam.
local function coucher(position: Vector3, vers: Vector3): CFrame
	local cote = if math.abs(vers.Y) > 0.9 then Vector3.new(1, 0, 0) else HAUT
	return CFrame.fromMatrix(position, vers, vers:Cross(cote).Unit)
end

local ARCS = { "Arc", "Arc2", "Arc3" }
local function imageArc(): string
	return `rbxassetid://{(Textures :: any)[ARCS[hasard:NextInteger(1, 3)]]}`
end

-- Arc électrique entre deux points : un trait vif et, autour, un filament plus pâle qui prend un autre chemin. À mi-vie il change de tracé.
-- `bombe` : il ne va pas tout droit, il contourne de ce côté.
local BOUTS = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.1, 0), NumberSequenceKeypoint.new(0.88, 0), NumberSequenceKeypoint.new(1, 0.8) })
local PALES = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(0.85, 0.55), NumberSequenceKeypoint.new(1, 1) })
function EffetsController.arc(de: Vector3, a: Vector3, couleur: Color3?, duree: number?, large: number?, bombe: Vector3?)
	local vers = a - de
	local long = vers.Magnitude
	if long < 0.1 then
		return
	end
	local temps = duree or 0.14
	local p = support(de, temps + 0.1)
	local depart, fin = Instance.new("Attachment"), Instance.new("Attachment")
	if bombe then
		depart.CFrame = coucher(Vector3.zero, (vers / long + bombe).Unit)
		fin.CFrame = coucher(vers, (vers / long - bombe).Unit)
	else
		fin.Position = vers
	end
	depart.Parent, fin.Parent = p, p
	local w = large or math.clamp(long * 0.3, 0.5, 2.6)
	local traits: { Beam } = {}
	for n = 1, if LEGER or long < 2 then 1 else 2 do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = depart, fin
		b.Texture = imageArc()
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureSpeed = 0
		local l = if n == 1 then w else w * 1.7
		b.Width0, b.Width1 = l, l
		b.Color = ColorSequence.new((couleur or LASER):Lerp(BLANC, if n == 1 then 0.3 else 0.05))
		b.LightEmission, b.LightInfluence = 1, 0
		b.Brightness = if n == 1 then 2.6 else 1.6
		b.FaceCamera = true
		b.Segments = if bombe then 8 else 1
		if bombe then
			b.CurveSize0, b.CurveSize1 = long * 0.4, long * 0.4
		end
		b.Transparency = if n == 1 then BOUTS else PALES
		b.Parent = p
		table.insert(traits, b)
		TweenService:Create(b, TweenInfo.new(temps, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0, Width0 = l * 0.45, Width1 = l * 0.45 }):Play()
	end
	task.delay(temps * 0.45, function()
		for _, b in traits do
			b.Texture = imageArc()
		end
	end)
end

-- Arcs qui courent à la surface d'une boule invisible, autour d'un point, pendant un moment.
local function crepiter(centre: Vector3, rayon: number, duree: number, couleur: Color3)
	rayon *= 0.75
	task.spawn(function()
		local fin = os.clock() + duree
		while os.clock() < fin do
			local camera = workspace.CurrentCamera
			local regard = if camera then camera.CFrame.LookVector else HAUT
			for _ = 1, if LEGER then 1 else 2 do
				-- Vu de côté : un arc qui vient droit sur nous ne serait qu'une tache.
				local u = hasard:NextUnitVector()
				local cote = hasard:NextUnitVector()
				cote -= regard * cote:Dot(regard) * 0.8
				local v = (u + cote.Unit * 0.97).Unit
				if math.abs((v - u).Unit:Dot(regard)) < 0.75 then
					EffetsController.arc(centre + u * rayon * hasard:NextNumber(0.7, 1), centre + v * rayon * hasard:NextNumber(0.7, 1), couleur, 0.17, nil, (u + v).Unit * 0.6)
				end
			end
			task.wait(0.065)
		end
	end)
end

-- Chemin d'un éclair : chaque morceau est cassé en deux, `fois` fois, de moins en moins fort.
local function casser(de: Vector3, a: Vector3, fois: number, ecart: number): { Vector3 }
	local points = { de, a }
	local e = (a - de).Magnitude * ecart
	for _ = 1, fois do
		local plus = { points[1] }
		for i = 2, #points do
			local u, v = points[i - 1], points[i]
			local axe = (v - u).Unit
			local cote = hasard:NextUnitVector()
			cote -= axe * cote:Dot(axe)
			table.insert(plus, u:Lerp(v, hasard:NextNumber(0.38, 0.62)) + cote * e * hasard:NextNumber(0.6, 1.2))
			table.insert(plus, v)
		end
		points, e = plus, e * 0.56
	end
	return points
end

-- Un éclair, ses branches et leurs brindilles : des arcs mis bout à bout. Il frappe, faiblit, frappe encore une fois plus bas, puis s'efface
-- (`avancerFoudres`). `large` : celle du tronc.
type Foudre = { Traits: { { Beam: Beam, Large: number, Force: number } }, Debut: number, Duree: number, Change: boolean }
local foudres: { Foudre } = {}
local FRAPPE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.09, 1), NumberSequenceKeypoint.new(0.2, 0.42), NumberSequenceKeypoint.new(0.27, 0.8), NumberSequenceKeypoint.new(0.45, 0.3), NumberSequenceKeypoint.new(1, 0) })
local function foudre(de: Vector3, a: Vector3, couleur: Color3, large: number, duree: number, branches: number)
	local p = support(a, duree + 0.2)
	local f: Foudre = { Traits = {}, Debut = os.clock(), Duree = duree, Change = false }
	local function poser(points: { Vector3 }, w0: number, w1: number, force: number)
		local avant: Attachment? = nil
		for i, ici in points do
			local attache = Instance.new("Attachment")
			attache.Position = ici - a
			attache.Parent = p
			if avant then
				local k0, k1 = (i - 2) / (#points - 1), (i - 1) / (#points - 1)
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = avant, attache
				b.Texture = imageArc()
				b.TextureMode = Enum.TextureMode.Stretch
				b.TextureSpeed = 0
				b.Width0, b.Width1 = w0 + (w1 - w0) * k0, w0 + (w1 - w0) * k1
				b.Color = ColorSequence.new(couleur:Lerp(BLANC, 0.25))
				-- Le tronc sort des nuages ; les branches s'effacent vers leur bout.
				b.Transparency = if force < 1 then NumberSequence.new(k0 * 0.8, k1 * 0.8) else NumberSequence.new(math.max(1 - k0 * 3.4, 0), math.max(1 - k1 * 3.4, 0))
				b.LightEmission, b.LightInfluence = 1, 0
				b.Brightness = 3.4 * force
				b.FaceCamera = true
				b.Segments = 1
				b.Parent = p
				table.insert(f.Traits, { Beam = b, Large = b.Width0, Force = b.Brightness })
			end
			avant = attache
		end
	end
	local tronc = casser(de, a, if LEGER then 3 else 4, 0.11)
	poser(tronc, large, large * 0.8, 1)
	local long = (a - de).Magnitude
	for _ = 1, branches do
		local depart = tronc[hasard:NextInteger(3, #tronc - 3)]
		local cap = ((a - de).Unit + hasard:NextUnitVector() * 0.8).Unit
		local branche = casser(depart, depart + cap * long * hasard:NextNumber(0.16, 0.34), 2, 0.12)
		poser(branche, large * 0.62, large * 0.3, 0.7)
		if not LEGER then
			local bout = branche[hasard:NextInteger(2, 3)]
			poser(casser(bout, bout + (cap + hasard:NextUnitVector() * 0.7).Unit * long * hasard:NextNumber(0.07, 0.15), 1, 0.14), large * 0.4, large * 0.2, 0.45)
		end
	end
	-- L'air s'allume tout autour.
	local haut, bas = Instance.new("Attachment"), Instance.new("Attachment")
	haut.Position = de - a
	haut.Parent, bas.Parent = p, p
	local lueur = Instance.new("Beam")
	lueur.Attachment0, lueur.Attachment1 = haut, bas
	lueur.Texture = `rbxassetid://{Textures.Faisceau}`
	lueur.TextureMode = Enum.TextureMode.Stretch
	lueur.Width0, lueur.Width1 = large * 6, large * 3.5
	lueur.Color = ColorSequence.new(couleur)
	lueur.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.87), NumberSequenceKeypoint.new(1, 0.78) })
	lueur.LightEmission, lueur.LightInfluence = 1, 0
	lueur.FaceCamera = true
	lueur.Segments = 1
	lueur.ZOffset = -1
	lueur.Parent = p
	table.insert(f.Traits, { Beam = lueur, Large = lueur.Width0, Force = 1 })
	table.insert(foudres, f)
end

local function avancerFoudres()
	for i = #foudres, 1, -1 do
		local f = foudres[i]
		local k = (os.clock() - f.Debut) / f.Duree
		if k >= 1 then
			table.remove(foudres, i)
			for _, x in f.Traits do
				x.Beam.Enabled = false
			end
			continue
		end
		-- Entre deux points de la courbe.
		local cles, force = FRAPPE.Keypoints, 0
		for n = 2, #cles do
			if k <= cles[n].Time then
				local u, v = cles[n - 1], cles[n]
				force = u.Value + (v.Value - u.Value) * (k - u.Time) / (v.Time - u.Time)
				break
			end
		end
		local change = k > 0.2 and not f.Change
		f.Change = f.Change or change
		for _, x in f.Traits do
			x.Beam.Brightness = x.Force * force
			if change and x.Force ~= 1 then
				x.Beam.Texture = imageArc() -- la deuxième frappe suit le même chemin, pas le même tracé
			end
		end
	end
end

-- Colonne de lumière qui jaillit du sol puis s'affine.
local function colonne(position: Vector3, haut: number, large: number, couleur: Color3, duree: number)
	haut, large = haut * 0.8, large * 0.4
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
		b.Brightness = 1.8
		b.FaceCamera = true
		b.Segments = 8
		b.ZOffset = -n * 0.02
		b.Parent = p
		TweenService:Create(b, TweenInfo.new(duree, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
	end
end

-- Fines étincelles qui filent dans leur direction.
local TRAITS: Recette = {
	Texture = "Etincelle",
	Couleur = ColorSequence.new(VIF, ORANGE),
	Taille = { 1.5, 1.05, 0.2 },
	Transparence = { 0, 0, 0.3 },
	Vie = { 0.16, 0.5 },
	Vitesse = { 14, 48 },
	Freine = 3.2,
	Pesanteur = -55,
	Sens = Enum.ParticleOrientation.VelocityParallel,
	Vif = 2.6,
}
local function etincelles(parent: Instance, nombre: number, couleur: Color3?, angle: number?)
	local x = table.clone(TRAITS)
	x.Couleur = if couleur then ColorSequence.new(BLANC, couleur) else x.Couleur
	x.Angle = angle
	emetteur(parent, x):Emit(nombre)
end

-- Éclats de métal brûlant projetés vers `normale`, qui rebondissent et refroidissent.
local function eclats(position: Vector3, normale: Vector3, nombre: number)
	if not visible(position, 150) then
		return
	end
	for _ = 1, nombre do
		local p = support(position + normale * 0.6, 1.5)
		p.Shape = Enum.PartType.Wedge
		p.Transparency = 0
		p.Material = Enum.Material.Neon
		p.Color = VIF
		p.Size = Vector3.new(hasard:NextNumber(0.04, 0.09), hasard:NextNumber(0.08, 0.2), hasard:NextNumber(0.16, 0.46))
		p.CollisionGroup = "Debris"
		p.CanCollide = true
		p.CFrame *= CFrame.Angles(hasard:NextNumber(0, 6), hasard:NextNumber(0, 6), 0)
		p.Anchored = false
		p.AssemblyLinearVelocity = (normale * 1.2 + hasard:NextUnitVector() + HAUT * 0.7) * hasard:NextNumber(10, 22)
		p.AssemblyAngularVelocity = hasard:NextUnitVector() * 25
		TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = Color3.fromRGB(96, 22, 8) }):Play()
	end
end

-- Gerbe : des éclats brûlants montent en arc, chacun tire derrière lui un trait fin qui refroidit.
local function gerbe(position: Vector3, nombre: number, force: number, teinte: Color3?, fume: boolean?)
	if not visible(position, 300) then
		return
	end
	for n = 1, if LEGER then math.ceil(nombre / 3) else nombre do
		local p = support(position + HAUT, if fume then 2.8 else 1.9)
		p.Size = Vector3.one * 0.24
		p.CollisionGroup = "Debris"
		local haut, bas = Instance.new("Attachment"), Instance.new("Attachment")
		haut.Position, bas.Position = Vector3.new(0, 0.13, 0), Vector3.new(0, -0.13, 0)
		haut.Parent, bas.Parent = p, p
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = haut, bas
		t.Texture = `rbxassetid://{Textures.Faisceau}`
		t.TextureMode = Enum.TextureMode.Stretch
		t.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, VIF), ColorSequenceKeypoint.new(0.35, teinte or ORANGE), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 34, 12)),
		})
		t.Transparency = NumberSequence.new(0, 1)
		t.WidthScale = NumberSequence.new(1.6, 0)
		t.Lifetime = 0.42
		t.LightEmission, t.LightInfluence = 1, 0
		t.Brightness = 2.4
		t.FaceCamera = true
		t.Parent = p
		if fume and n % 2 == 0 and not LEGER then
			-- Un sur deux traîne derrière lui un mince filet de fumée.
			local e = emetteur(p, { Texture = "Fumee", Anime = true, Couleur = ColorSequence.new(Color3.fromRGB(196, 116, 70), Color3.fromRGB(74, 74, 80)), Taille = { 0.5, 1.3, 2 }, Transparence = { 0.25, 0.45, 0.8 }, Vie = { 0.6, 1 }, Vitesse = { 0, 0.8 }, Lumiere = 0, Pesanteur = 2, Tourne = 30, Debit = 34 })
			e.Enabled = true
			task.delay(0.8, function()
				e.Enabled = false
			end)
		end
		local vers = hasard:NextUnitVector() * Vector3.new(1, 0, 1)
		p.Anchored = false
		p.AssemblyLinearVelocity = (vers * hasard:NextNumber(0.35, 1) + HAUT * hasard:NextNumber(0.7, 1.35)) * 34 * force
		task.delay(hasard:NextNumber(0.7, 1.25), function()
			t.Enabled = false
		end)
	end
end

-- Dôme : le souffle d'une explosion, une bulle à peine visible qui gonfle et s'efface.
local function dome(position: Vector3, rayon: number, couleur: Color3, duree: number)
	local p = support(position, duree + 0.1)
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.ForceField
	p.Color = couleur
	p.Transparency = 0.35
	p.Size = Vector3.one * rayon * 0.3
	TweenService:Create(p, TweenInfo.new(duree, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * rayon * 2 }):Play()
	TweenService:Create(p, TweenInfo.new(duree, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
end

-- Petites étincelles d'un robot très abîmé.
function EffetsController.etincelles(parent: Instance): ParticleEmitter
	local x = table.clone(TRAITS)
	x.Taille = { 0.85, 0.6, 0.1 }
	x.Debit = 5
	return emetteur(parent, x)
end

-- Flamme d'un turbo : deux faisceaux continus, un cœur blanc dans une gaine bleue, sans particules.
export type Flamme = { Bus: Attachment, Pointe: Attachment, Traits: { Beam }, Force: number, Lampe: PointLight, Ruban: Trail, Taille: number }
function EffetsController.flamme(bus: Attachment, taille: number): Flamme
	local pointe = Instance.new("Attachment")
	pointe.Parent = bus.Parent
	local traits = {}
	for n, x in { { 0.34, COEUR, 0 }, { 0.85, LASER, 0.1 }, { 1.15, COEUR:Lerp(LASER, 0.35), 0 } } do
		if n == 3 and LEGER then
			break
		end
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = bus, pointe
		b.Texture = `rbxassetid://{if n == 1 then Textures.Faisceau elseif n == 2 then Textures.Jet else Textures.Tuyere}`
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureSpeed = if n == 2 then 5 else 0
		-- La troisième dessine les losanges de choc ; sa pointe est dans l'image.
		b.Width0, b.Width1 = (x[1] :: number) * taille, if n == 3 then (x[1] :: number) * taille else 0
		b.Brightness = if n == 2 then 1.3 else 2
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
	lampe.Range = 9 * taille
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
	return { Bus = bus, Pointe = pointe, Traits = traits, Force = 0, Lampe = lampe, Ruban = ruban, Taille = taille }
end

-- Allume ou éteint la flamme en douceur. La flamme part vers le haut de son attache.
function EffetsController.bruler(f: Flamme, allumee: boolean, elan: boolean, dt: number)
	f.Ruban.Enabled = elan
	f.Lampe.Brightness = 3 * f.Force
	;(f.Ruban.Attachment1 :: Attachment).WorldPosition = f.Bus.WorldPosition + HAUT * 0.5 * f.Taille
	f.Force += ((if allumee then 1 else 0) - f.Force) * (1 - math.exp(-14 * dt))
	local visible = f.Force > 0.04
	if visible then
		local cf = f.Bus.WorldCFrame
		local long = f.Taille * f.Force * ((if elan then 4.4 else 2.9) + 0.25 * math.sin(os.clock() * 55 + cf.X))
		f.Pointe.WorldPosition = cf.Position + cf.UpVector * long
	end
	for _, b in f.Traits do
		b.Enabled = visible
	end
end

-- `braise` : la fumée d'une explosion sort encore rougie par le feu.
local function volutes(sombre: Color3, taille: number, braise: boolean?): Recette
	taille *= 0.62
	return {
		Texture = "Fumee",
		Anime = true,
		Couleur = if braise then ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 80)), ColorSequenceKeypoint.new(0.14, sombre:Lerp(Color3.fromRGB(214, 96, 44), 0.5)), ColorSequenceKeypoint.new(0.36, sombre), ColorSequenceKeypoint.new(1, sombre) }) else sombre,
		Taille = { taille * 1.2, taille * 1.8, taille * 2.2 },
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
function EffetsController.bulles(dans: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = `rbxassetid://{Textures.Bulle}`
	e.Rate = if LEGER then 3 else 7
	e.Lifetime = NumberRange.new(1.6, 3.2)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(24, 24)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15, 0.1), NumberSequenceKeypoint.new(1, 0.42, 0.25) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission, e.LightInfluence = 0.5, 0.2
	e.Parent = dans
	return e
end

function EffetsController.fumee(parent: Instance, taille: number): ParticleEmitter
	local x = volutes(Color3.fromRGB(62, 64, 70), 2.6 * taille)
	x.Debit = 4
	x.Angle = 15
	x.Vie = { 1, 1.5 }
	return emetteur(parent, x)
end

-- Vapeur d'un canon en surchauffe : quelques jets clairs et fins.
function EffetsController.vapeur(parent: Instance): ParticleEmitter
	local x = volutes(Color3.fromRGB(214, 220, 230), 1.3)
	x.Debit = if LEGER then 6 else 12
	x.Angle = 25
	x.Vie = { 0.5, 0.8 }
	x.Vitesse = { 4, 7 }
	x.Transparence = { 0.35, 0.6, 1 }
	return emetteur(parent, x)
end

-- Poussière d'un pied qui se pose, de la couleur du sol de la carte ; dans la neige, elle gicle plus haut.
local SOLS: { [string]: Color3 } = {
	Neige = Color3.fromRGB(226, 236, 248), Terre = Color3.fromRGB(176, 146, 112), Eau = Color3.fromRGB(150, 164, 150), Moquette = Color3.fromRGB(186, 170, 112),
	Flaque = Color3.fromRGB(176, 192, 208), Poudre = Color3.fromRGB(168, 168, 174),
}
function EffetsController.poussiere(parent: Instance, taille: number, sol: string?): ParticleEmitter
	if (sol == "Neige" or sol == "Poudre") and not LEGER then
		taille *= 1.35
	end
	return emetteur(parent, { Texture = "Volute", Couleur = SOLS[sol or ""] or Color3.fromRGB(150, 152, 158), Taille = { 0.15 * taille, 0.8 * taille }, Transparence = { 0.6, 1 }, Vie = { 0.25 * taille, 0.4 * taille }, Vitesse = { taille, 2 * taille }, Angle = 60, Lumiere = 0, Tourne = 30 })
end

-- Anneau fin qui s'ouvre à plat contre `normale`. `zone` : sa taille est celle de l'attaque.
local function anneau(position: Vector3, normale: Vector3, taille: number, duree: number, couleur: Color3, texture: string?, zone: boolean?)
	taille *= if zone then 1 else 0.62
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
		Vif = 1.6,
	}):Emit(1)
end

-- Trace lumineuse d'un coup de pince ou de lame, face à la caméra.
function EffetsController.griffe(position: Vector3, couleur: Color3?, taille: number?)
	local p = support(position, 0.6)
	local k = taille or 1
	local e = emetteur(p, {
		Texture = "Croissant",
		Couleur = ColorSequence.new(BLANC, couleur or LASER),
		Taille = { 3.4 * k, 6.4 * k, 7 * k },
		Transparence = { 0.05, 0.15, 1 },
		Vie = { 0.2, 0.2 },
		Vif = 2,
	})
	e.Rotation = NumberRange.new(hasard:NextNumber(-60, 60))
	e.RotSpeed = NumberRange.new(260)
	e.ZOffset = 1
	e:Emit(1)
end

-- Support mobile et sa traînée ; l'animation le déplace avec l'objet. `lame` : longueur balayée depuis la pointe (vers +Z).
function EffetsController.ruban(parent: Instance, cf: CFrame, duree: number?, couleur: Color3?, lame: number?, taille: number?): BasePart
	local p = support(cf.Position, duree or 3)
	p.CFrame = cf
	p.Parent = parent
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position = if lame then Vector3.zero else Vector3.new(0, 0.28 * (taille or 1), 0)
	b.Position = if lame then Vector3.new(0, 0, lame) else Vector3.new(0, -0.28 * (taille or 1), 0)
	a.Parent, b.Parent = p, p
	local ruban = Instance.new("Trail")
	ruban.Attachment0, ruban.Attachment1 = a, b
	ruban.Texture = `rbxassetid://{Textures.Faisceau}`
	ruban.TextureMode = Enum.TextureMode.Stretch
	ruban.Color = ColorSequence.new(BLANC, couleur or LASER)
	ruban.Transparency = NumberSequence.new(if lame then 0.4 else 0, 1)
	ruban.WidthScale = NumberSequence.new(1, if lame then 0.55 else 0)
	ruban.Lifetime = if lame then 0.17 else 0.2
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
		emetteur(p, volutes(Color3.fromRGB(105, 107, 114), 3, true)):Emit(2)
	end
	secousse(position, if fort then 0.45 else 0.18)
	SonController.jouer(if fort then "Arrache" else "Impact", p)
end

-- Petit choc de métal : une patte qui tombe, rebondit ou qu'on ramasse.
function EffetsController.choc(position: Vector3)
	local p = support(position, 1)
	eclat(p, 1.8, ORANGE, 0.1)
	etincelles(p, 7)
	SonController.jouer("Ferraille", p)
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
	SonController.jouer("Arrache", p)
end

-- Une arme touche : chacune laisse sa marque.
function EffetsController.coupArme(genre: string, position: Vector3, lourd: boolean)
	local p = support(position, 1.8)
	if genre == "Epee" then
		EffetsController.griffe(position, LASER, if lourd then 1.7 else 1.25)
		EffetsController.griffe(position, COEUR, 0.8)
		etincelles(p, 20, LASER)
		crepiter(position, 3.5, 0.3, LASER)
	elseif genre == "Hache" then
		EffetsController.griffe(position, ROUGE, if lourd then 1.8 else 1.4)
		etincelles(p, 24, ROUGE)
		eclats(position, HAUT, if LEGER then 2 else 5)
	elseif genre == "Marteau" or genre == "Epave" then
		eclat(p, 9, ORANGE, 0.2)
		anneau(position, HAUT, 15, 0.3, VIF, "Souffle")
		eclats(position, HAUT, if LEGER then 2 else 6)
		secousse(position, 0.7)
	else
		EffetsController.griffe(position, ORANGE, 1.1)
	end
end

-- Un outil monté au bout d'une patte touche. `vers` : sens du coup.
function EffetsController.coupOutil(nom: string, position: Vector3, vers: Vector3, lourd: boolean)
	local p = support(position, 1.6)
	local couleur = Modifs.Outils[nom].Couleur or ORANGE
	if nom == "Marteau" then
		anneau(position, vers, if lourd then 13 else 9, 0.26, couleur, "Souffle")
		eclats(position, HAUT, if LEGER then 2 else 4)
		secousse(position, if lourd then 0.6 else 0.35)
		SonController.jouer("Ferraille", p, 0.6)
	elseif nom == "Scie" then
		EffetsController.griffe(position, couleur, 1.2)
		etincelles(p, if LEGER then 14 else 30, couleur, 28)
		SonController.jouer("Lame", p, 1.35, 0.7)
	elseif nom == "Foreuse" then
		etincelles(p, if LEGER then 12 else 24, couleur, 55)
		feu(p, 1, 1.8, 0.3, 4)
		SonController.jouer("Lame", p, 0.7, 0.7)
	elseif nom == "Poing" then
		anneau(position, vers, 8, 0.22, couleur, "Souffle")
		feu(p, 3, 2.6, 0.3, 9)
		SonController.jouer("Dash", p, 1.3, 0.6)
	elseif nom == "Fourche" then
		crepiter(position, if lourd then 4.5 else 3, if lourd then 0.6 else 0.3, couleur)
		etincelles(p, 12, couleur)
	end
end

-- Tourbillon de la hache : un disque de feu balaie tout autour du robot.
function EffetsController.tourbillon(position: Vector3)
	local p = support(position + HAUT * 0.6, 1.6)
	for n, x in { { 30, ROUGE, 0.42 }, { 23, ORANGE, 0.36 } } do
		local e = emetteur(p, {
			Texture = "Croissant",
			Couleur = ColorSequence.new(BLANC, x[2] :: Color3),
			Taille = { (x[1] :: number) * 0.8, x[1] :: number, x[1] :: number },
			Transparence = { 0.1, 0.1, 1 },
			Vie = { x[3] :: number, x[3] :: number },
			Vitesse = { 0.02, 0.02 },
			Angle = 0,
			Sens = Enum.ParticleOrientation.VelocityPerpendicular,
		})
		e.Rotation = NumberRange.new(n * 180)
		e.RotSpeed = NumberRange.new(-900)
		e:Emit(1)
	end
	eclair(p, 26, 0.3, ROUGE)
	anneau(position - HAUT * 3, HAUT, Armes.Tourbillon.Rayon * 2, 0.45, ORANGE, "Souffle", true)
	etincelles(p, 24, ROUGE)
	secousse(position, 0.4)
end

-- Lame de plasma : un croissant de lumière qui file au ras du sol. `Vitesse` et `Portee` viennent des règles.
type Lame = { Part: Part, Traits: { Beam }, Position: Vector3, Vers: Vector3, Reste: number, Trace: number }
local lames: { Lame } = {}
function EffetsController.plasma(position: Vector3, vers: Vector3)
	local p = support(position, 3)
	p.CFrame = CFrame.lookAlong(position, vers)
	local large = Armes.Plasma.Largeur
	local traits = {}
	for _, x in { { 1, BLANC, 0.4, 0 }, { 1.03, COEUR, 0.95, 0.1 }, { 1.08, LASER, 2.3, 0.4 } } do
		local bouts: { Attachment } = {}
		for _, cote in { -1, 1 } do
			local a = Instance.new("Attachment")
			-- L'axe X de l'attache guide la courbe : les deux moitiés se rejoignent devant.
			a.CFrame = CFrame.fromMatrix(Vector3.new(cote * large * (x[1] :: number), 0, 3), Vector3.new(0.25 * cote, 0, -1).Unit, HAUT)
			a.Parent = p
			table.insert(bouts, a)
		end
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = bouts[1], bouts[2]
		b.CurveSize0, b.CurveSize1 = 8, -8
		b.Texture = `rbxassetid://{Textures.Faisceau}`
		b.TextureMode = Enum.TextureMode.Stretch
		b.Width0, b.Width1 = x[3] :: number, x[3] :: number
		b.Color = ColorSequence.new(x[2] :: Color3)
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, x[4] :: number),
			NumberSequenceKeypoint.new(0.7, x[4] :: number),
			NumberSequenceKeypoint.new(1, 1),
		})
		b.LightEmission, b.LightInfluence = 1, 0
		b.FaceCamera = true
		b.Segments = 20
		b.Parent = p
		table.insert(traits, b)
	end
	eclair(p, 26, 3, LASER)
	eclat(p, 7, LASER, 0.18)
	anneau(position, vers, 13, 0.3, LASER, "Souffle")
	secousse(position, 0.45)
	SonController.jouer("Plasma", p)
	table.insert(lames, { Part = p, Traits = traits, Position = position, Vers = vers, Reste = Armes.Plasma.Portee, Trace = 0 })
end

local function avancerLames(dt: number)
	for i = #lames, 1, -1 do
		local l = lames[i]
		local pas = l.Vers * Armes.Plasma.Vitesse * dt
		local param = RaycastParams.new()
		param.FilterType = Enum.RaycastFilterType.Include
		param.FilterDescendantsInstances = { workspace:FindFirstChild("Arene") :: Instance }
		local mur = workspace:Raycast(l.Position, pas, param)
		l.Reste -= pas.Magnitude
		if mur or l.Reste <= 0 then
			table.remove(lames, i)
			if mur then
				EffetsController.impactLaser(mur.Position, mur.Normal, true)
			end
			for _, b in l.Traits do
				TweenService:Create(b, TweenInfo.new(0.16), { Width0 = 0, Width1 = 0 }):Play()
			end
			Debris:AddItem(l.Part, 0.2)
			continue
		end
		l.Position += pas
		l.Part.CFrame = CFrame.lookAlong(l.Position, l.Vers)
		-- Le sol fume et crépite sur son passage.
		if os.clock() > l.Trace then
			l.Trace = os.clock() + (if LEGER then 0.09 else 0.045)
			local sol = workspace:Raycast(l.Position, -HAUT * 9, param)
			if sol then
				local q = support(sol.Position + HAUT * 0.3, 0.9)
				etincelles(q, 4, LASER, 50)
				EffetsController.arc(sol.Position, l.Position + hasard:NextUnitVector() * 2, LASER, 0.12)
			end
		end
	end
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
	local lave = calque(Textures.Fissures, 0, 3)
	TweenService:Create(lave, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { ImageTransparency = 1, ImageColor3 = Color3.fromRGB(255, 70, 30) }):Play()
	local lueur = Instance.new("PointLight")
	lueur.Color = ORANGE
	lueur.Range = rayon * 1.6
	lueur.Brightness = 2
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
function EffetsController.atterrir(position: Vector3, normale: Vector3, chute: number, sol: BasePart, taille: number?)
	local k = taille or 1
	local force = math.clamp(chute / 12, 0, 1)
	local p = support(position, 1.6)
	p.CFrame = dresser(position + normale * 0.4, normale)
	local poussiere = volutes(sol.Color:Lerp(BLANC, 0.35), (2 + 2 * force) * k)
	poussiere.Vitesse = { (9 + 9 * force) * k, (12 + 12 * force) * k }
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
		cratere(position, normale, (3 + 2 * force) * k, sol)
		etincelles(p, 10 + math.floor(16 * force), nil, 60)
		eclair(p, 14 + 14 * force, 0.1)
		anneau(position, normale, (12 + 12 * force) * k, 0.4, VIF, "Souffle")
		braises(p, 8 + math.floor(10 * force), ORANGE)
		secousse(position, (0.35 + 0.5 * force) * (0.6 + 0.4 * k))
	end
	if k > 1 then
		SonController.jouer("PasGeant", p, 0.85, 1.6)
	end
	if chute >= Combat.ChuteMin then
		SonController.jouer("Ecrase", p, if k > 1 then 0.75 else nil)
	else
		SonController.jouer("Pas", p, 0.85, 2.2)
	end
end

-- Onde de choc d'un robot qui en écrase un autre : couronne de flammes et colonne de lumière. `taille` : celle du robot qui retombe.
function EffetsController.onde(position: Vector3, taille: number)
	local p = support(position + HAUT * 0.6, 2.4)
	local rayon = Combat.Onde.Rayon * (if taille > 1 then Taille.Geant.Onde else 1)
	eclair(p, 34, 0.14)
	eclat(p, 10, ORANGE, 0.2)
	anneau(position, HAUT, rayon * 2, 0.45, ORANGE, "Souffle", true)
	anneau(position + HAUT * 0.4, HAUT, rayon * 1.4, 0.6, VIF, nil, true)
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
	SonController.jouer("Ecrase", p)
end

-- Robot détruit : un court-circuit le coupe net. Il reste entier (voir MembreController), pas de grande explosion.
function EffetsController.extinction(position: Vector3, taille: number)
	local p = support(position, 3)
	eclair(p, 40 * taille, 0.18)
	eclat(p, 12 * taille, ORANGE, 0.22)
	dome(position, 9 * taille, ORANGE, 0.4)
	gerbe(position, 7 * math.ceil(taille), 1.1 * taille ^ 0.5, nil, true)
	anneau(position, HAUT, 24 * taille, 0.45, ORANGE, "Souffle")
	feu(p, 3, 8 * taille, 0.6, 9 * taille)
	etincelles(p, if LEGER then 24 else 48)
	braises(p, 16, ORANGE)
	crepiter(position, 6 * taille, 1.1, LASER)
	emetteur(p, volutes(Color3.fromRGB(70, 70, 78), 5 * taille, true)):Emit(4)
	secousse(position, 1.1)
	SonController.jouer("Explosion", p)
	-- Un géant saute de partout avant de s'effondrer.
	for n = 1, if taille > 1 then 5 else 0 do
		task.delay(n * 0.17, function()
			local ici = position + hasard:NextUnitVector() * hasard:NextNumber(4, 10)
			local q = support(ici, 2.4)
			eclair(q, 40, 0.14)
			eclat(q, 14, ORANGE, 0.18)
			feu(q, 2, 13, 0.5, 14)
			etincelles(q, if LEGER then 10 else 22)
			secousse(ici, 0.5)
			SonController.jouer("Explosion", q, 1.1 + 0.08 * n, 0.5)
		end)
	end
end

-- Une épave fume et crépite tant qu'elle est là.
function EffetsController.agoniser(corps: BasePart)
	local fumee = volutes(Color3.fromRGB(52, 52, 58), 3.4)
	fumee.Debit = if LEGER then 2 else 4
	fumee.Angle = 12
	fumee.Vie = { 1.4, 2.2 }
	local traits = table.clone(TRAITS)
	traits.Taille = { 0.5, 0.3, 0 }
	traits.Debit = 3
	local flammes = { Texture = "Feu", Anime = true, Couleur = BLANC, Taille = { 0.8, 1.4, 0.9 }, Transparence = { 0, 0.1, 0.4 }, Vie = { 0.5, 0.8 }, Vitesse = { 1, 3 }, Lumiere = 0.75, Debit = 5, Tourne = 20 } :: Recette
	for _, x in { fumee, traits, flammes } do
		emetteur(corps, x).Enabled = true
	end
end

-- Une carcasse de plusieurs tonnes s'écrase au sol.
function EffetsController.ecroulement(position: Vector3)
	local p = support(position, 1.8)
	eclat(p, 5, ORANGE, 0.14)
	anneau(position - HAUT, HAUT, 17, 0.4, VIF, "Souffle")
	etincelles(p, 22, nil, 75)
	local poussiere = volutes(Color3.fromRGB(150, 152, 158), 3.4)
	poussiere.Vitesse = { 6, 13 }
	emetteur(p, poussiere):Emit(if LEGER then 3 else 6)
	secousse(position, 0.55)
	SonController.jouer("Epave", p)
end

-- Un objet se brise.
function EffetsController.briser(position: Vector3)
	EffetsController.impact(position, true)
end

-- Une carcasse explose : ses vraies pièces sont projetées, rebondissent et s'effacent.
function EffetsController.eclater(position: Vector3, parts: { BasePart })
	local p = support(position, 3)
	eclair(p, 44, 0.16)
	eclat(p, 14, ORANGE, 0.2)
	feu(p, if LEGER then 4 else 7, 11, 0.7, 16)
	anneau(position, HAUT, Membre.Epave.Souffle.Rayon * 2, 0.42, ORANGE, "Souffle", true)
	anneau(position, HAUT, 18, 0.55, VIF)
	etincelles(p, if LEGER then 24 else 52)
	braises(p, 18, ORANGE)
	eclats(position, HAUT, if LEGER then 3 else 8)
	dome(position, Membre.Epave.Souffle.Rayon * 0.8, ORANGE, 0.4)
	gerbe(position, 8, 1.25, nil, true)
	local fumee = volutes(Color3.fromRGB(70, 70, 78), 6, true)
	fumee.Vie = { 1.2, 2.2 }
	emetteur(p, fumee):Emit(if LEGER then 3 else 6)
	secousse(position, 1.2)
	SonController.jouer("Explosion", p)
	-- Les plus grosses pièces seulement.
	table.sort(parts, function(a: BasePart, b: BasePart)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	local effacer = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.3)
	for n, part in parts do
		if n > (if LEGER then 7 else 16) or part.Transparency >= 1 then
			continue
		end
		for _, enfant in part:GetChildren() do
			if enfant:IsA("ParticleEmitter") then
				enfant:Destroy()
			end
		end
		part.Parent = dossier
		part.CollisionGroup = "Debris"
		part.CanCollide = true
		part.Anchored = false
		local vers = part.Position - position
		vers = if vers.Magnitude > 0.5 then vers.Unit else hasard:NextUnitVector()
		part.AssemblyLinearVelocity = (vers + hasard:NextUnitVector() * 0.5) * hasard:NextNumber(16, 32) + HAUT * hasard:NextNumber(12, 28)
		part.AssemblyAngularVelocity = hasard:NextUnitVector() * hasard:NextNumber(4, 14)
		TweenService:Create(part, effacer, { Transparency = 1 }):Play()
		Debris:AddItem(part, 2.1)
	end
end

-- Une épave trop vieille s'efface dans un nuage.
function EffetsController.dissiper(position: Vector3)
	local p = support(position, 2.4)
	emetteur(p, volutes(Color3.fromRGB(96, 98, 106), 6)):Emit(if LEGER then 4 else 8)
end

-- Le marteau s'abat : le sol se brise et l'onde court tout autour. `lourd` : le troisième coup, qui renverse.
function EffetsController.seisme(position: Vector3, lourd: boolean)
	local param = RaycastParams.new()
	param.FilterType = Enum.RaycastFilterType.Include
	param.FilterDescendantsInstances = { workspace:FindFirstChild("Arene") :: Instance }
	local sol = workspace:Raycast(position + HAUT * 2, -HAUT * 14, param)
	if not sol then
		return
	end
	local rayon = if lourd then Armes.Seisme.RayonLourd else Armes.Seisme.Rayon
	EffetsController.atterrir(sol.Position, sol.Normal, if lourd then 14 else Combat.ChuteMin, sol.Instance :: BasePart)
	anneau(sol.Position + HAUT * 0.3, HAUT, rayon * 2, 0.45, ORANGE, "Souffle", true)
	if not lourd then
		return
	end
	local p = support(sol.Position + HAUT, 2.4)
	eclat(p, 12, ORANGE, 0.22)
	anneau(sol.Position + HAUT * 0.5, HAUT, rayon * 1.5, 0.6, VIF, nil, true)
	colonne(sol.Position, 24, 8, ORANGE, 0.45)
	-- Des gerbes de feu jaillissent de plus en plus loin.
	local nombre = if LEGER then 6 else 9
	for vague = 1, 2 do
		task.delay(vague * 0.08, function()
			for i = 1, nombre do
				local a = i * 2 * math.pi / nombre + vague * 0.4
				local q = support(sol.Position + Vector3.new(math.cos(a), 0.2, math.sin(a)) * rayon * 0.42 * vague, 1.2)
				feu(q, 1, 4 + vague, 0.45, 7)
				etincelles(q, 4, nil, 30)
			end
		end)
	end
	secousse(sol.Position, 1.3)
end

-- Repère lumineux : colonne et cercle au sol sous une arme à ramasser (`colonne`), lueur qui clignote sur une grenade.
export type Balise = { Pied: Part, Rayon: Beam?, Lampe: PointLight, Cercle: ParticleEmitter?, Allumee: boolean? }
function EffetsController.balise(parent: Instance, couleur: Color3, debout: boolean): Balise
	local pied = support(Vector3.new(0, -100, 0), math.huge)
	pied.Parent = parent
	local lampe = Instance.new("PointLight")
	lampe.Color, lampe.Range, lampe.Brightness = couleur, 11, 2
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
	b.Width0, b.Width1 = 1.2, 0.5
	b.Color = ColorSequence.new(couleur)
	b.Transparency = NumberSequence.new(0.35, 1)
	b.LightEmission, b.LightInfluence = 1, 0
	b.FaceCamera = true
	b.Enabled = false
	b.Parent = pied
	local cercle = emetteur(pied, {
		Texture = "Cercle",
		Couleur = couleur,
		Taille = { 2, 5.5 },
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
	if allumee and not b.Allumee and presse > 0 then
		SonController.jouer("Bip", b.Pied, 1 + 0.35 * presse)
	end
	b.Allumee = allumee
	b.Lampe.Brightness = if allumee then 4 + 5 * presse else 1
	b.Lampe.Range = 10 + 8 * presse
	return allumee
end

-- Ce que dégage la partie lumineuse d'une arme : éclats de plasma pour l'épée, braises pour les autres.
function EffetsController.animer(lumiere: BasePart, genre: string, couleur: Color3)
	local plasma = genre == "Epee"
	local e = emetteur(lumiere, {
		Texture = if plasma then "Eclat" else "Halo",
		Couleur = ColorSequence.new(BLANC, couleur),
		Taille = if plasma then { 0, 0.34, 0 } else { 0.2, 0.13, 0 },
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
	SonController.jouer("Ecrase", p, 1.1, 0.7)
end

-- Les griffes de la grenade s'accrochent.
function EffetsController.coller(position: Vector3)
	local p = support(position, 1)
	eclat(p, 3, ROUGE, 0.16)
	etincelles(p, 14, ROUGE)
	crepiter(position, 2.2, 0.45, ROUGE)
	SonController.jouer("Ferraille", p, 1.5, 1.2)
end

-- La grenade : une explosion en vagues, avec un immense cratère.
function EffetsController.grenade(position: Vector3)
	local p = support(position + HAUT * 2, 6)
	eclair(p, 60, 0.45)
	eclat(p, 34, BLANC, 0.14)
	eclat(p, 24, ORANGE, 0.4)
	colonne(position, 110, 24, ORANGE, 1.1)
	dome(position + HAUT, Combat.Grenade.Rayon, CLAIR, 0.55)
	gerbe(position, 16, 1.9, nil, true)
	feu(p, if LEGER then 6 else 12, 24, 1.1, 30)
	for i, part in { 1, 0.72 } do
		task.delay((i - 1) * 0.09, anneau, position + HAUT * (0.5 + i), HAUT, Combat.Grenade.Rayon * 2 * part, 0.6, if i == 2 then VIF else ORANGE, "Souffle", true)
	end
	etincelles(p, if LEGER then 40 else 110)
	braises(p, if LEGER then 25 else 70, ORANGE)
	crepiter(position + HAUT * 4, 16, 1.1, LASER)
	secousse(position, 2.6)
	SonController.jouer("Grenade", p)
	-- Couronne de boules de feu qui s'écarte.
	local nombre = if LEGER then 7 else 14
	for i = 1, nombre do
		local a = i * 2 * math.pi / nombre + hasard:NextNumber(-0.2, 0.2)
		local loin = hasard:NextNumber(9, 20)
		task.delay(0.05 + loin * 0.014, function()
			local q = support(position + Vector3.new(math.cos(a) * loin, hasard:NextNumber(1, 5), math.sin(a) * loin), 2)
			feu(q, 1, hasard:NextNumber(9, 14), 0.8, 6)
			if i % 2 == 0 then
				eclat(q, 7, ORANGE, 0.14)
				etincelles(q, 14)
			end
		end)
	end
	task.delay(0.2, function()
		local fumee = volutes(Color3.fromRGB(66, 64, 70), 16, true)
		fumee.Vie = { 2.2, 3.6 }
		fumee.Vitesse = { 8, 22 }
		emetteur(p, fumee):Emit(if LEGER then 7 else 16)
	end)
	local param = RaycastParams.new()
	param.FilterType = Enum.RaycastFilterType.Include
	param.FilterDescendantsInstances = { workspace:FindFirstChild("Arene") :: Instance }
	local touche = workspace:Raycast(position + HAUT, -HAUT * 16, param)
	if touche then
		cratere(touche.Position, touche.Normal, 11, touche.Instance :: BasePart)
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
	SonController.jouer("Serie", p)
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

-- Une patte est remise : la hanche se soude.
function EffetsController.soudure(position: Vector3)
	local p = support(position, 1.8)
	eclair(p, 20, 0.16)
	eclat(p, 4.5, ORANGE, 0.18)
	anneau(position, HAUT, 9, 0.4, ORANGE, "Cercle")
	etincelles(p, 26)
	braises(p, 6, ORANGE)
	crepiter(position, 2.4, 0.4, LASER)
	SonController.jouer("Soudure", p)
end

-- Trait de lumière qui suit un trajet et s'efface depuis son début.
local function tracer(points: { Vector3 }, large: number, duree: number)
	for i = 2, #points do
		local reste = duree * (0.45 + 0.55 * i / #points)
		local un, deux = support(points[i - 1], reste + 0.1), support(points[i], reste + 0.1)
		local debut, fin = Instance.new("Attachment"), Instance.new("Attachment")
		debut.Parent, fin.Parent = un, deux
		for n, x in { { large * 0.3, BLANC }, { large, LASER } } do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = debut, fin
			b.Texture = `rbxassetid://{Textures.Faisceau}`
			b.TextureMode = Enum.TextureMode.Stretch
			local w = x[1] :: number
			b.Width0, b.Width1 = w * (0.3 + 0.7 * (i - 1) / #points), w * (0.3 + 0.7 * i / #points)
			b.Color = ColorSequence.new(x[2] :: Color3)
			b.Transparency = NumberSequence.new(if n == 1 then 0.05 else 0.35)
			b.LightEmission, b.LightInfluence = 1, 0
			b.FaceCamera = true
			b.Segments = 1
			b.ZOffset = -n * 0.02
			b.Parent = un
			TweenService:Create(b, TweenInfo.new(reste, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
		end
	end
end

-- Dash d'un joueur à pied : un trait de lumière du départ à l'arrivée, des silhouettes entre les deux, un anneau à chaque bout.
-- `parts` : le corps, encore à sa place de départ.
function EffetsController.eclairer(points: { Vector3 }, vers: Vector3, parts: { BasePart })
	local de, a = points[1], points[#points]
	local depart, arrivee = support(de, 1), support(a, 1)
	eclair(depart, 8, 0.1, LASER)
	eclair(arrivee, 10, 0.16, LASER)
	anneau(de, vers, 6, 0.32, LASER, "Souffle")
	anneau(a - vers, vers, 4, 0.4, COEUR)
	local lignes = {}
	for i, p in points do
		lignes[i] = p + HAUT * 0.27
	end
	if #points > 1 then
		tracer(lignes, 0.68, 0.34)
	end
	local n = if LEGER then 2 else 4
	for i = 0, n - 1 do
		local p = points[1 + math.floor((#points - 1) * i / n)]
		EffetsController.fantome(parts, p - de, 0.16 + 0.2 * i / n)
	end
	etincelles(arrivee, 5, LASER)
	SonController.jouer("Elan", arrivee)
end

-- Des traits d'air filent avec le robot, tout autour de lui.
local function filer(position: Vector3, vers: Vector3, taille: number, vitesse: number)
	local p = support(position, 0.8)
	p.CFrame = dresser(position, vers)
	p.Size = Vector3.new(6, 1, 6) * taille
	emetteur(p, {
		Texture = "Etincelle",
		Couleur = ColorSequence.new(BLANC, LASER),
		Taille = { 1.2 * taille, 3.4 * taille, 1.6 * taille },
		Transparence = { 0.7, 0.25, 1 },
		Vie = { 0.16, 0.34 },
		Vitesse = { vitesse * 0.5 * taille, vitesse * taille },
		Angle = 3,
		Freine = 3,
		Sens = Enum.ParticleOrientation.VelocityParallel,
		Vif = 1.6,
	}):Emit(if LEGER then 7 else 18)
end

-- Départ d'un élan : un cercle de souffle traversé par le robot.
function EffetsController.elan(position: Vector3, vers: Vector3, taille: number)
	local p = support(position, 1)
	eclair(p, 20, 0.12, LASER)
	anneau(position, vers, 15 * taille, 0.35, LASER, "Souffle")
	anneau(position + vers * 3 * taille, vers, 10 * taille, 0.45, COEUR)
	filer(position, vers, taille, 52)
	secousse(position, 0.2)
end

-- La télécommande appelle le robot : trois ondes partent de l'antenne.
function EffetsController.signal(position: Vector3, vers: Vector3)
	for i = 0, 2 do
		task.delay(i * 0.16, function()
			anneau(position + vers * (0.4 + i * 2.6), vers, 2.4 + i * 4.5, 0.75, if i == 1 then ORANGE else VIF)
		end)
	end
	SonController.jouer("Charge", support(position, 2), 1.5, 0.6)
end

-- Une couronne de poussière basse, qui s'écarte. `taille` : celle du géant.
local function couronne(position: Vector3, taille: number, nombre: number)
	local p = support(position + HAUT * 0.4, 1.8)
	local x = volutes(Color3.fromRGB(150, 150, 156), 1.5 * taille)
	x.Vitesse = { 4 * taille, 6 * taille }
	x.Angle, x.Freine, x.Pesanteur, x.Vie = 0, 4, 1, { 0.45, 0.8 }
	for i = 1, nombre do
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.Angles(0, i * 2 * math.pi / nombre, 0) * CFrame.new(0, 0, -0.6 * taille) * CFrame.Angles(-1.4, 0, 0)
		a.Parent = p
		emetteur(a, x):Emit(1)
	end
end

-- Le géant pose une patte.
function EffetsController.pasGeant(position: Vector3, taille: number, force: number)
	local p = support(position, 1)
	couronne(position, taille * 0.7, if LEGER then 4 else 6)
	secousse(position, 0.2 * force)
	SonController.jouer("PasGeant", p, 1, 0.5 + 0.5 * force)
end

-- Il abat sa patte au sol.
function EffetsController.assener(position: Vector3, taille: number)
	local p = support(position + HAUT * 0.5, 1.6)
	eclat(p, 4 * taille, ORANGE, 0.12)
	anneau(position + HAUT * 0.3, HAUT, 8 * taille, 0.35, VIF, "Souffle")
	etincelles(p, if LEGER then 10 else 20, nil, 70)
	couronne(position, taille, if LEGER then 6 else 9)
	secousse(position, 0.6)
	SonController.jouer("PasGeant", p, 0.9, 1.5)
end

-- Un élément du décor s'écroule : il fait `large` studs de rayon et `haut` de hauteur. Poussière surtout, au ras du sol.
function EffetsController.eboulement(position: Vector3, large: number, haut: number, couleur: Color3, vers: Vector3, force: number)
	local k = math.clamp((large + haut * 0.5) / 12, 0.5, 2.4)
	local p = support(position + HAUT * 0.5, 2.6)
	for i = 1, math.floor((if LEGER then 3 else 6) * math.clamp(k, 0.7, 1.6)) do
		local a = hasard:NextNumber(0, 2 * math.pi)
		local q = Instance.new("Attachment")
		q.Position = Vector3.new(math.cos(a), 0, math.sin(a)) * large * hasard:NextNumber(0.2, 0.8) + HAUT * hasard:NextNumber(0, math.min(haut, 14)) * (i % 2)
		q.Parent = p
		local x = volutes(couleur, 2.2 + 1.6 * k)
		x.Vitesse, x.Freine, x.Pesanteur, x.Vie = { 3, 9 }, 3, 0.8, { 0.9, 1.7 }
		emetteur(q, x):Emit(if LEGER then 1 else 2)
	end
	if force > 0 and k > 0.7 then
		local coup = support(position + HAUT * math.min(haut * 0.4, 6) - vers * large * 0.6, 0.8)
		etincelles(coup, if LEGER then 6 else 14, nil, 80)
	end
	secousse(position, 0.32 * k)
	SonController.jouer("Eboule", p, math.clamp(1.25 - 0.2 * k, 0.8, 1.2), math.clamp(0.35 + 0.4 * k, 0.4, 1.1))
end

-- Le feu du géant : ses yeux et sa gueule éclairent devant lui, ses cheminées fument. En rage, tout s'attise.
export type Brasier = { Lampes: { PointLight }, Neons: { BasePart }, Couleur: Color3, Fumees: { ParticleEmitter }, Braises: { ParticleEmitter }, Rage: number }
local CHEMINEES = { Vector3.new(4.1, 8.4, 1.8), Vector3.new(4.35, 9.5, 2.85), Vector3.new(4.25, 10.4, 3.95) } -- studs, corps d'un robot ordinaire
local VIF_ROUGE = Color3.fromRGB(255, 96, 40)
function EffetsController.brasier(pieces: { any }, taille: number): Brasier
	local b: Brasier = { Lampes = {}, Neons = {}, Couleur = ROUGE, Fumees = {}, Braises = {}, Rage = 0 }
	for _, piece in pieces do
		local part: BasePart, nom = piece.Part, piece.Part.Name
		if nom:match("^Boss.*_Lumiere$") then
			table.insert(b.Neons, part)
			b.Couleur = part.Color
			if nom == "BossGueule_Lumiere" or (nom == "BossCrane_Lumiere" and not LEGER) then
				local lampe = Instance.new("PointLight")
				lampe.Color = ROUGE
				lampe.Range = 11 * taille
				lampe.Brightness = 0
				lampe.Parent = part
				table.insert(b.Lampes, lampe)
			end
		elseif nom == "BossCouronne_Corps" then
			for i, place in CHEMINEES do
				for cote = -1, 1, 2 do
					if LEGER and i ~= 2 then
						continue
					end
					local a = Instance.new("Attachment")
					local ou = piece.Place:Inverse() * CFrame.new(place * Vector3.new(cote, 1, 1))
					a.CFrame = ou.Rotation + ou.Position * taille
					a.Parent = part
					local x = volutes(Color3.fromRGB(24, 23, 26), 0.8 * taille)
					x.Debit, x.Angle, x.Vie, x.Vitesse = 3, 7, { 0.9, 1.6 }, { 2.4 * taille, 4 * taille }
					x.Transparence = { 0.35, 0.55, 1 }
					table.insert(b.Fumees, emetteur(a, x))
					table.insert(b.Braises, emetteur(a, {
						Texture = "Halo", Couleur = ColorSequence.new(CLAIR, ROUGE), Taille = { 0.13 * taille, 0.09 * taille, 0 }, Transparence = { 0, 0, 0.3 },
						Vie = { 0.8, 1.7 }, Vitesse = { 3 * taille, 6 * taille }, Angle = 14, Freine = 1.2, Pesanteur = 3, Debit = if LEGER then 3 else 4,
					}))
				end
			end
		end
	end
	return b
end

-- À chaque image. Rend vrai quand il vient d'entrer en rage.
function EffetsController.attiser(b: Brasier, rage: boolean, dt: number): boolean
	local maintenant, avant = os.clock(), b.Rage
	b.Rage = math.clamp(b.Rage + (if rage then dt / 0.6 else -dt / 0.6), 0, 1)
	-- Un feu qui respire ; en rage, il bat vite. Jamais plus de deux battements par seconde.
	local souffle = 0.5 + 0.5 * math.sin(maintenant * (2.2 + 8 * b.Rage))
	for _, lampe in b.Lampes do
		lampe.Brightness = 1.6 + 0.5 * souffle + b.Rage * (1.2 + 1.6 * souffle)
	end
	for _, part in b.Neons do
		part.Color = b.Couleur:Lerp(VIF_ROUGE, b.Rage * souffle)
	end
	for _, e in b.Fumees do
		e.Enabled = true
		e.Rate = (if LEGER then 2 else 3) + 5 * b.Rage
	end
	for _, e in b.Braises do
		e.Enabled = b.Rage > 0
	end
	return rage and avant == 0
end

-- Le géant rugit : un souffle part de sa gueule, tout tremble. `fort` : il entre en rage.
function EffetsController.rugir(gueule: CFrame, taille: number, fort: boolean)
	local p = support(gueule.Position, 4)
	for i = 0, if fort then 2 else 1 do
		task.delay(i * 0.14, function()
			anneau(gueule.Position + gueule.LookVector * (2 + 2.5 * i) * taille, gueule.LookVector, (7 + 3 * i) * taille, 0.45, if fort then ROUGE else ORANGE, "Souffle")
		end)
	end
	if fort then
		braises(p, if LEGER then 10 else 22, ROUGE)
	end
	secousse(gueule.Position, if fort then 0.8 else 0.6)
	SonController.jouer("Rugit", p, if fort then 1.08 else 0.95, if fort then 1.25 else 1)
end

-- Il vient de grandir d'un coup, jusqu'à `taille`.
function EffetsController.grandir(position: Vector3, taille: number)
	local p = support(position + HAUT * 4 * taille, 1.6)
	eclair(p, 24 * taille, 0.16, LASER)
	anneau(position + HAUT * 0.3, HAUT, 14 * taille, 0.45, ORANGE, "Souffle")
	couronne(position, taille, if LEGER then 6 else 10)
	etincelles(p, if LEGER then 10 else 24, ORANGE)
	crepiter(p.Position, 5 * taille, 0.35, LASER)
	secousse(position, 0.7)
	SonController.jouer("PasGeant", p, 1.25 - 0.15 * taille, 1.6)
	SonController.jouer("Geste", p, 0.6, 1.4)
end

-- Double saut : les turbos soufflent un anneau d'air sous le robot.
function EffetsController.doubleSaut(position: Vector3, taille: number)
	local p = support(position, 1)
	eclair(p, 18, 0.12, LASER)
	anneau(position, HAUT, 14 * taille, 0.35, LASER, "Souffle")
	anneau(position - HAUT * 1.5 * taille, HAUT, 9 * taille, 0.45, COEUR)
	filer(position, -HAUT, taille * 0.8, 40)
	SonController.jouer("Dash", p)
end

-- Silhouettes bleues laissées par un corps qui dashe, déplacées de `ecart`.
function EffetsController.fantome(parts: { BasePart }, ecart: Vector3?, duree: number?)
	local temps = duree or 0.32
	for _, source in parts do
		local p = source:Clone()
		p:ClearAllChildren()
		p.Anchored = true
		p.Material = Enum.Material.Neon
		p.Color = LASER
		p.CastShadow = false
		p.LocalTransparencyModifier = 0
		p.Transparency = 0.75
		p.CFrame += ecart or Vector3.zero
		p.Parent = dossier
		TweenService:Create(p, TweenInfo.new(temps), { Transparency = 1 }):Play()
		Debris:AddItem(p, temps + 0.03)
	end
end

-- Marque brûlante laissée par un laser sur le décor.
local brulures: { Instance } = {}
-- `froide` : sans son point de métal rouge.
local function brulure(position: Vector3, normale: Vector3, taille: number, froide: boolean?)
	local p = support(position, 6)
	p.Size = Vector3.new(taille, 0.05, taille)
	p.CFrame = dresser(position + normale * 0.05, normale) * CFrame.Angles(0, hasard:NextNumber(0, 6.28), 0)
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Top
	d.Texture = `rbxassetid://{Textures.Brulure}`
	d.Parent = p
	if not froide then
		emetteur(p, { Texture = "Halo", Couleur = ColorSequence.new(VIF, Color3.fromRGB(255, 70, 20)), Taille = { taille * 0.9, taille * 0.5 }, Transparence = { 0.1, 1 }, Vie = { 0.9, 0.9 }, Vitesse = { 0.02, 0.02 }, Angle = 0, Sens = Enum.ParticleOrientation.VelocityPerpendicular }):Emit(1)
	end
	TweenService:Create(d, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 3.5), { Transparency = 1 }):Play()
	table.insert(brulures, p)
	if #brulures > (if LEGER then 16 else 40) then
		(table.remove(brulures, 1) :: Instance):Destroy()
	end
end

-- `decor` : le laser a touché l'arène, pas un robot.
function EffetsController.impactLaser(position: Vector3, normale: Vector3?, decor: boolean?, teinte: Color3?)
	local LASER = teinte or LASER
	local p = support(position, 1.4)
	if decor and not visible(position, 280) then
		SonController.jouer("LaserTouche", p, 1.1, 0.6)
		return
	end
	if normale and normale.Magnitude > 0.5 then
		p.CFrame = dresser(position + normale.Unit * 0.1, normale.Unit)
		anneau(position, normale.Unit, 6.5, 0.28, LASER, "Souffle")
		if decor then
			brulure(position, normale.Unit, 1.7)
		end
	end
	eclair(p, 16, 0.08, LASER)
	eclat(p, 4, LASER, 0.13)
	etincelles(p, 11, LASER, 65)
	EffetsController.arc(position, position + (if normale then normale * 2 else HAUT) + hasard:NextUnitVector() * 2.5, LASER, 0.14)
	secousse(position, 0.1)
	SonController.jouer("LaserTouche", p, 1.1, 0.6)
end

-- Une balle touche le décor (`decor`) ou un robot : étincelles, poussière, un trou ; de temps en temps, elle ricoche.
local impactsBalle = 0
function EffetsController.impactBalle(position: Vector3, normale: Vector3?, decor: boolean, teinte: Color3?, gros: number?)
	local n = if normale and normale.Magnitude > 0.1 then normale.Unit else HAUT
	local k = gros or 1
	local p = support(position, 1.4)
	p.CFrame = dresser(position + n * 0.12, n)
	-- Une décharge de plombs arrive d'un coup : un seul gros effet, les autres plus simples.
	local maintenant = os.clock()
	local premier = maintenant - impactsBalle > 0.03
	impactsBalle = if premier then maintenant else impactsBalle
	if decor and not visible(position, 220) then
		if premier then
			SonController.jouer("BalleTouche", p, 1.15 - 0.15 * k)
		end
		return
	end
	etincelles(p, if LEGER or not premier then 3 else 8, teinte or CHAUD, 58)
	if premier then
		eclat(p, 2.2 * k, teinte or CHAUD, 0.08)
		eclair(p, 10 * k, 0.05, teinte or CHAUD)
	end
	if decor then
		if premier then
			local poudre = volutes(Color3.fromRGB(150, 146, 140), 0.9 * k)
			poudre.Vitesse, poudre.Angle = { 4, 9 }, 22
			emetteur(p, poudre):Emit(if LEGER then 1 else 3)
		end
		brulure(position, n, 0.5 * k, not premier)
	elseif premier then
		anneau(position + n * 0.3, n, 5 * k, 0.2, VIF, "Souffle")
		eclats(position, n, if LEGER then 1 else 2)
		feu(p, 1, 1.6 * k, 0.2, 4)
	end
	if k > 1.2 then
		anneau(position + n * 0.3, n, 9, 0.28, teinte or CHAUD, "Souffle")
		eclats(position, n, if LEGER then 2 else 5)
		secousse(position, 0.3)
	end
	if premier then
		SonController.jouer(if decor and hasard:NextNumber() < 0.35 then "Ricochet" else "BalleTouche", p, 1.15 - 0.15 * k)
	end
end

-- Un laser touche un robot : le métal éclate et fond. `normale` : vers l'extérieur.
function EffetsController.impactRobot(position: Vector3, normale: Vector3, arrachee: boolean, teinte: Color3?)
	local LASER = teinte or LASER
	local n = if normale.Magnitude > 0.1 then normale.Unit else HAUT
	local p = support(position, 1.8)
	p.CFrame = dresser(position + n * 0.3, n)
	eclair(p, 26, 0.1, LASER)
	eclat(p, 7, LASER, 0.15)
	anneau(position + n * 0.3, n, 11, 0.26, COEUR, "Souffle")
	anneau(position + n * 0.5, n, 7, 0.38, ORANGE)
	etincelles(p, if LEGER then 8 else 16, LASER, 70)
	etincelles(p, if LEGER then 8 else 16, nil, 55) -- métal en fusion
	feu(p, 1, 3.4, 0.32, 4)
	eclats(position, n, if LEGER then 1 else 3)
	emetteur(p, volutes(Color3.fromRGB(88, 90, 98), 1.7)):Emit(1)
	for _ = 1, 2 do
		EffetsController.arc(position, position + n + hasard:NextUnitVector() * 4, LASER, 0.16)
	end
	secousse(position, if arrachee then 0.6 else 0.26)
	SonController.jouer("LaserTouche", p)
end

-- Le rayon continu ronge un robot : la même chose, en petit, à répéter.
function EffetsController.ronger(position: Vector3, normale: Vector3, teinte: Color3?)
	local LASER = teinte or LASER
	local n = if normale.Magnitude > 0.1 then normale.Unit else HAUT
	local p = support(position, 1)
	p.CFrame = dresser(position + n * 0.3, n)
	eclair(p, 18, 0.09, LASER)
	eclat(p, 3.6, LASER, 0.1)
	anneau(position + n * 0.3, n, 5, 0.24, ORANGE)
	etincelles(p, 7, nil, 60)
	feu(p, 1, 2.4, 0.3, 4)
	if not LEGER and hasard:NextNumber() < 0.4 then
		eclats(position, n, 1)
	end
	secousse(position, 0.16)
	SonController.jouer("LaserTouche", p, 1.25, 0.35)
end

-- Point brûlant sur une carrosserie : blanc, orange, puis noir. Renvoie les secondes qu'il met à s'effacer.
function EffetsController.refroidir(part: BasePart): number
	part.Color = VIF
	TweenService:Create(part, TweenInfo.new(0.35), { Color = ORANGE }):Play()
	task.delay(0.35, function()
		TweenService:Create(part, TweenInfo.new(1.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = Color3.fromRGB(70, 14, 6), Size = part.Size * 0.55, Transparency = 1 }):Play()
	end)
	if not LEGER then
		local lampe = Instance.new("PointLight")
		lampe.Color, lampe.Range, lampe.Brightness = ORANGE, 7, 3
		lampe.Parent = part
		TweenService:Create(lampe, TweenInfo.new(1.4), { Brightness = 0 }):Play()
	end
	return 2.3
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
	SonController.jouer("Parade", p)
end

-- Couleur du bouclier selon ce qu'il lui reste : bleu, puis orange, puis rouge.
function EffetsController.couleurBouclier(part: number): Color3
	return if part > 0.5 then ORANGE:Lerp(LASER, math.clamp((part - 0.5) / 0.25, 0, 1)) else ROUGE:Lerp(ORANGE, math.clamp((part - 0.15) / 0.3, 0, 1))
end

-- Le bouclier vole en éclats, là où il était tenu.
function EffetsController.briserEcran(cf: CFrame, taille: number)
	local p = support(cf.Position, 2)
	eclair(p, 26, 0.16, ROUGE)
	eclat(p, 7, ROUGE, 0.16)
	anneau(cf.Position, cf.LookVector, 15 * taille, 0.4, ORANGE, "Bouclier")
	anneau(cf.Position, cf.LookVector, 20 * taille, 0.3, COEUR)
	etincelles(p, if LEGER then 12 else 24, ORANGE)
	crepiter(cf.Position, 4, 0.3, ORANGE)
	for _ = 1, if LEGER then 9 else 18 do
		-- Fins éclats d'énergie, projetés autour puis éteints.
		local angle, rayon = hasard:NextNumber(0, 2 * math.pi), hasard:NextNumber(0.8, 4.2) * taille
		local dehors = cf:VectorToWorldSpace(Vector3.new(math.cos(angle), math.sin(angle), 0))
		local e = support(cf.Position + dehors * rayon, 1.1)
		e.Shape = Enum.PartType.Wedge
		e.Material = Enum.Material.Neon
		e.Color = COEUR
		e.Transparency = 0.15
		e.Size = Vector3.new(0.06, hasard:NextNumber(0.3, 0.9), hasard:NextNumber(0.25, 0.7)) * taille
		e.CFrame = cf.Rotation * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(hasard:NextNumber(0, 6), 0, 0) + e.Position
		e.Anchored = false
		e.AssemblyLinearVelocity = dehors * hasard:NextNumber(8, 20) + cf.LookVector * hasard:NextNumber(-10, 6) + HAUT * hasard:NextNumber(4, 14)
		e.AssemblyAngularVelocity = hasard:NextUnitVector() * 14
		TweenService:Create(e, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1, Color = ROUGE, Size = e.Size * 0.3 }):Play()
	end
	secousse(cf.Position, 0.9)
	SonController.jouer("Brise", p)
end

-- La vitre du pilote. `n` éclats de verre partent de `position` vers `vers` et retombent.
local function verre(position: Vector3, vers: Vector3, n: number, large: number, force: number)
	for _ = 1, n do
		local e = support(position + hasard:NextUnitVector() * large * hasard:NextNumber(0.3, 1), 1.8)
		e.Shape = Enum.PartType.Wedge
		e.Material = Enum.Material.SmoothPlastic
		e.Color = Color3.fromRGB(196, 224, 238)
		e.Reflectance = 0.25
		e.Transparency = 0.35
		local gros = hasard:NextNumber(0.4, 1)
		e.Size = Vector3.new(0.05, gros * hasard:NextNumber(0.2, 0.7), gros * hasard:NextNumber(0.2, 0.7))
		e.CFrame *= CFrame.Angles(hasard:NextNumber(0, 6), hasard:NextNumber(0, 6), 0)
		e.CollisionGroup = "Debris"
		e.CanCollide = true
		e.Anchored = false
		e.AssemblyLinearVelocity = (vers + hasard:NextUnitVector() * 0.8 + HAUT * 0.5) * hasard:NextNumber(0.5, 1) * force
		e.AssemblyAngularVelocity = hasard:NextUnitVector() * 18
		TweenService:Create(e, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.2), { Transparency = 1 }):Play()
	end
end

-- Elle est touchée et se fend.
function EffetsController.feler(position: Vector3, vers: Vector3)
	verre(position, vers, if LEGER then 2 else 5, 0.4, 14)
	SonController.jouer("Fele", support(position, 2))
end

-- Elle vole en éclats autour de lui. `corps` : le corps du robot.
function EffetsController.briserVitre(corps: CFrame, taille: number)
	local centre = corps * (Vector3.new(0, 8.4, 4) * taille)
	local p = support(centre, 3)
	eclair(p, 16, 0.12, COEUR)
	eclat(p, 5, COEUR, 0.14)
	etincelles(p, if LEGER then 8 else 16, Color3.fromRGB(190, 225, 245))
	verre(centre, -corps.LookVector * 0.4, if LEGER then 14 else 34, 2.4 * taille, 20)
	secousse(centre, 0.5)
	SonController.jouer("Verre", p)
end

-- Robot sonné : de petits arcs courent sur sa carrosserie. À appeler plusieurs fois par seconde.
function EffetsController.sonne(corps: CFrame, taille: number)
	local function bord(): Vector3
		local v = hasard:NextUnitVector()
		return corps * (Vector3.new(v.X * 2.9, 4.6 + v.Y * 2.6, v.Z * 2.9) * taille)
	end
	local a = bord()
	EffetsController.arc(a, a:Lerp(bord(), 0.55), COEUR, 0.14, 0.5 * taille)
	if hasard:NextNumber() < 0.25 then
		etincelles(support(a, 0.6), 3, LASER)
	end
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
		gui.Brightness = 1.6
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

-- `force` : 0 éteint, 1 levé. `vie` : ce qui lui reste (0 à 1) ; presque brisé, il vacille.
function EffetsController.tenirEcran(e: Ecran, cf: CFrame, force: number, vie: number, taille: number)
	local vu = force > 0.02
	if vu ~= e.Vu then
		e.Vu = vu
		for _, gui in e.Guis do
			gui.Enabled = vu
		end
	end
	if vu then
		local t = os.clock()
		local large = 9.5 * (0.35 + 0.65 * force) * taille
		e.Part.Size = Vector3.new(large, large, 0.05)
		e.Part.CFrame = cf
		local couleur = EffetsController.couleurBouclier(vie)
		local vacille = if vie < 0.35 and math.noise(t * 14, 3) > 0.12 then 0.45 else 1
		for _, i in e.Images do
			i.ImageColor3 = couleur
			i.ImageTransparency = 1 - force * vacille * (0.62 + 0.08 * math.sin(t * 9))
		end
	end
end

-- Un cœur blanc et une seule gaine bleue, aux bords doux.
type Couche = { Largeur: number, Couleur: Color3, Transparence: number, Texture: string, Vitesse: number?, Longueur: number?, Vif: number? }
local COUCHES: { Couche } = {
	{ Largeur = 0.2, Couleur = COEUR, Transparence = 0, Texture = "Faisceau", Vif = 3 },
	{ Largeur = 0.78, Couleur = LASER, Transparence = 0.15, Texture = "Faisceau", Vif = 1.7 },
}
-- Un tir de rafale, en plus : un filet d'électricité autour (pas sur téléphone).
local COUCHES_TIR: { Couche } = {
	COUCHES[1],
	COUCHES[2],
	{ Largeur = 1.05, Couleur = LASER, Transparence = 0.3, Texture = "Arc", Vitesse = 7, Longueur = 9 },
}
-- En plus pour le rayon continu : énergie qui défile et deux arcs qui s'enroulent.
local COUCHES_CONTINU: { Couche } = {
	COUCHES[1],
	COUCHES[2],
	{ Largeur = 1.15, Couleur = LASER, Transparence = 0.25, Texture = "Jet", Vitesse = 6, Longueur = 16 },
	{ Largeur = 1.4, Couleur = COEUR, Transparence = 0.15, Texture = "Arc", Vitesse = 4, Longueur = 18 },
	{ Largeur = 1.6, Couleur = LASER, Transparence = 0.1, Texture = "Arc2", Vitesse = 2.7, Longueur = 25 },
}
local LONGUEUR_TRAIT = 11 -- un tir de rafale est un trait court, pas une corde tendue depuis le canon

-- `continu` : pleine force dès la bouche ; sinon, le trait s'efface vers l'arrière.
-- `gros` et `teinte` : selon le canon.
-- `noye` : sous l'eau, il laisse des bulles derrière lui.
local function laser(origine: Vector3, duree: number, continu: boolean, gros: number, teinte: Color3, balle: boolean?, noye: boolean?): Laser
	local depart = support(origine, duree)
	local tete = support(origine, duree)
	if not balle or gros > 1 then
		eclair(tete, 12, duree, teinte) -- huit plombs n'ont pas besoin de huit lampes
	end
	emetteur(tete, {
		Texture = "Halo",
		Couleur = teinte,
		Taille = if balle then { 0.7 * gros, 0.7 * gros } else { 1.2 * gros, 1.2 * gros },
		Transparence = { 0.2, 0.2 },
		Vie = { duree, duree },
	}).LockedToPart = true
	if not LEGER and not continu and (noye or not balle) then
		emetteur(tete, if noye
			then { Texture = "Bulle", Couleur = BLANC, Taille = { 0.12, 0.34 }, Transparence = { 0.25, 0.4, 1 }, Vie = { 0.5, 1 }, Vitesse = { 0.5, 2 }, Pesanteur = 7, Lumiere = 0.5, Debit = 60 }
			else { Texture = "Halo", Couleur = ColorSequence.new(COEUR, teinte), Taille = { 0.34 * gros, 0.2 * gros, 0 }, Transparence = { 0.1, 0.2, 0.6 }, Vie = { 0.16, 0.34 }, Vitesse = { 0.5, 3.5 }, Debit = 90 }).Enabled = true
	end
	local a, bout = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, bout.Parent = depart, tete
	local traits = {}
	local couches: { Couche } = if continu then COUCHES_CONTINU elseif balle or LEGER then COUCHES else COUCHES_TIR
	for n, couche in couches do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a, bout
		b.Texture = `rbxassetid://{(Textures :: any)[couche.Texture]}`
		b.TextureMode = if couche.Vitesse then Enum.TextureMode.Static else Enum.TextureMode.Stretch
		b.TextureLength = couche.Longueur or 1
		b.TextureSpeed = couche.Vitesse or 0
		local large = couche.Largeur * gros * (if balle then 0.55 else 1)
		b.Width0, b.Width1 = large * (if continu then 1 elseif balle then 0.1 else 0.3), large
		b.Color = ColorSequence.new(if couche.Couleur == LASER then teinte else couche.Couleur)
		b.Transparency = if continu then NumberSequence.new(couche.Transparence) else NumberSequence.new(1, couche.Transparence)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = couche.Vif or 1.4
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
		if enfant:IsA("ParticleEmitter") and enfant.Enabled then
			enfant.Enabled = false -- ce qu'il a semé finit de s'éteindre
		elseif enfant:IsA("PointLight") or enfant:IsA("ParticleEmitter") then
			enfant:Destroy()
		end
	end
	local info = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, b in l.Traits do
		TweenService:Create(b, info, { Width0 = 0, Width1 = 0 }):Play()
	end
	Debris:AddItem(l.Tete, 0.8)
	Debris:AddItem(l.Depart, 0.2)
end

-- Lumière qui grossit à la bouche du canon : un éclat plat, sans boule solide.
export type Lueur = { Gui: BillboardGui, Images: { ImageLabel } }
function EffetsController.lueur(parent: BasePart, teinte: Color3?): Lueur
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 0
	gui.Brightness = 3
	gui.Enabled = false
	gui.Adornee = parent
	local images = {}
	for n, x in { { "Halo", teinte or LASER }, { "Eclat", COEUR } } do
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
		l.Gui.Size = UDim2.fromScale(1.3 * force, 1.3 * force)
		l.Images[2].Rotation = (os.clock() * 200) % 360
	end
end

-- Énergie aspirée vers la bouche pendant la chauffe. `foyer` : boule invisible autour de la bouche.
function EffetsController.aspirer(foyer: BasePart, taille: number, teinte: Color3?): ParticleEmitter
	local e = emetteur(foyer, { Texture = "Trait", Couleur = ColorSequence.new(teinte or LASER, BLANC), Taille = { 0.22 * taille, 0.6 * taille, 0.1 * taille }, Transparence = { 1, 0, 0 }, Vie = { 0.2, 0.28 }, Vitesse = { 8 * taille, 9 * taille }, Sens = Enum.ParticleOrientation.VelocityParallel, Debit = 90 })
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	e.LockedToPart = true
	return e
end

-- Cercles qui se referment sur la bouche au début de la chauffe.
function EffetsController.focaliser(foyer: BasePart, duree: number, k: number, teinte: Color3?)
	for n, taille in { 4 * k, 2.5 * k } do
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.Angles(-math.pi / 2, 0, 0) -- le haut de l'attache suit le canon
		a.Parent = foyer
		local e = emetteur(a, { Texture = "Cercle", Couleur = if n == 1 then teinte or LASER else COEUR, Taille = { taille, taille * 0.2 }, Transparence = { 1, 0, 0 }, Vie = { duree, duree }, Vitesse = { 0.02, 0.02 }, Angle = 0, Sens = Enum.ParticleOrientation.VelocityPerpendicular })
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

-- Grosseur et couleur des tirs de ce robot, et sa taille.
local function calibre(modele: Model): (number, Color3, number, Modifs.Canon)
	local e = Modifs.lire(modele:GetAttribute("Equipement"))
	local canon = Modifs.canon(e)
	local k = Taille.de(modele)
	return canon.Gros * k, Modifs.laser(e), k, canon
end
function EffetsController.teinte(modele: Model): Color3
	return Modifs.laser(Modifs.lire(modele:GetAttribute("Equipement")))
end

-- Traînée d'une balle : un trait court, chaud, teinté par la couleur des tirs si le joueur en a choisi une.
local function chaleur(modele: Model): Color3
	local couleur, origine = Modifs.couleur(Modifs.lire(modele:GetAttribute("Equipement")), "Laser")
	return if origine then CHAUD else couleur
end

-- La douille saute sur le côté, rebondit et s'efface.
local LAITON = Color3.fromRGB(214, 160, 70)
local function douille(origine: Vector3, vers: Vector3, taille: number)
	local cote = vers:Cross(HAUT)
	cote = if cote.Magnitude > 1e-3 then cote.Unit else Vector3.xAxis
	local p = support(origine - vers * 2.4 * taille + cote * 0.5, 1.6)
	p.Shape = Enum.PartType.Cylinder
	p.Transparency = 0
	p.Material, p.Color = Enum.Material.Metal, LAITON
	p.Size = Vector3.new(0.62, 0.2, 0.2) * taille
	p.CollisionGroup = "Debris"
	p.CanCollide = true
	p.CFrame = CFrame.lookAlong(p.Position, vers) * CFrame.Angles(0, math.pi / 2, 0)
	p.Anchored = false
	p.AssemblyLinearVelocity = cote * hasard:NextNumber(9, 15) + HAUT * hasard:NextNumber(12, 18) - vers * 3
	p.AssemblyAngularVelocity = hasard:NextUnitVector() * 30
	if taille > 1 or hasard:NextNumber() < 0.3 then
		SonController.jouer("Douille", p)
	end
end

-- Le coup part : flamme en étoile, étincelles dans l'axe, bouffée de fumée, douille.
local function detoner(origine: Vector3, vers: Vector3, canon: Modifs.Canon, nom: string, teinte: Color3, k: number)
	local bouche = support(origine, 1.4)
	bouche.CFrame = dresser(origine, vers)
	local fort = if nom == "Precision" then 1.7 elseif nom == "Pompe" then 1.45 else 0.85
	eclair(bouche, 12 + 8 * fort, 0.05, teinte)
	eclat(bouche, 3 * fort * k, teinte, 0.07)
	emetteur(bouche, { Texture = "Trait", Couleur = ColorSequence.new(VIF, teinte), Taille = { 1.5 * fort * k, 0.4 * k }, Transparence = { 0, 1 }, Vie = { 0.05, 0.09 }, Vitesse = { 26 * fort, 44 * fort }, Angle = if nom == "Pompe" then 24 else 13, Sens = Enum.ParticleOrientation.VelocityParallel }):Emit(if LEGER then 3 else 6)
	feu(bouche, 1, 1.5 * fort * k, 0.16, 7)
	local fumee = volutes(Color3.fromRGB(150, 152, 158), 1.1 * fort * k)
	fumee.Vitesse, fumee.Angle = { 5, 11 }, 16
	emetteur(bouche, fumee):Emit(if fort > 1 and not LEGER then 3 else 1)
	if fort > 1 then
		anneau(origine, vers, 4.6 * fort * k, 0.2, teinte, "Souffle")
		secousse(origine, 0.14 * fort)
	end
	if not LEGER or fort > 1 then
		douille(origine, vers, fort)
	end
	SonController.jouer(if nom == "Pompe" then "Pompe" elseif nom == "Precision" then "Precision" else "Autocanon", bouche)
end

local function lancer(cle: string, origine: Vector3, direction: Vector3, ignorer: Model, gros: number, teinte: Color3, k: number, canon: Modifs.Canon)
	projectiles[cle] = {
		Laser = laser(origine, Combat.Duree + 1, false, gros, teinte, canon.Balles, ((Liste.Cartes :: any)[ignorer:GetAttribute("Carte") or ""] or {}).Eau),
		Origine = origine,
		Position = origine,
		Direction = direction,
		Fin = os.clock() + Combat.Duree,
		Rayon = obstacles(ignorer),
		Cle = cle,
		Taille = k,
		Vitesse = canon.Vitesse or Combat.Vitesse,
		Teinte = teinte,
		Balle = canon.Balles == true,
		Long = if canon.Balles then 6 + 6 * gros else LONGUEUR_TRAIT,
		Frole = false,
	}
end

-- Départ d'un tir de rafale : éclat à la bouche et trait laser, ou flamme et balles. `tireur` : son robot, qu'il ne touche pas.
-- `source` : ce tir a rebondi sur la carapace de `tireur` ; il garde l'allure du robot qui l'a tiré.
function EffetsController.tir(tireur: Model, numero: number, origine: Vector3, direction: Vector3, source: Model?)
	local gros, teinte, k, canon = calibre(source or tireur)
	if canon.Balles then
		teinte = chaleur(source or tireur)
	end
	if source then
		eclat(support(origine, 0.6), 3.4, teinte, 0.1)
		etincelles(support(origine, 0.8), 6, teinte, 60)
		SonController.jouer("Ricochet", support(origine, 1.5))
		lancer(`{tireur.Name}/{numero}`, origine, direction, tireur, gros, teinte, k, canon)
		return
	elseif canon.Balles then
		detoner(origine, direction, canon, Modifs.lire(tireur:GetAttribute("Equipement")).Canon, teinte, k)
		for n, vers in Modifs.plombs(canon, numero, direction) do
			lancer(`{tireur.Name}/{Modifs.plomb(canon, numero, n)}`, origine, vers, tireur, gros, teinte, k, canon)
		end
		return
	end
	local bouche = support(origine, 1)
	eclair(bouche, 14, 0.06, teinte)
	eclat(bouche, 3 * gros, teinte, 0.09)
	anneau(origine, direction, 3.6 * gros, 0.2, teinte, "Souffle")
	if gros > 1.5 then
		feu(bouche, 2, 2.4, 0.3, 5)
	end
	if not LEGER then
		-- L'air ionisé retombe en une petite bouffée, de la couleur du tir.
		local souffle = volutes(teinte:Lerp(Color3.fromRGB(120, 124, 132), 0.65), 0.9 * gros * k)
		souffle.Vitesse, souffle.Angle, souffle.Vie, souffle.Transparence = { 4, 9 }, 14, { 0.35, 0.6 }, { 0.35, 0.6, 1 }
		bouche.CFrame = dresser(origine, direction)
		emetteur(bouche, souffle):Emit(1)
	end
	SonController.jouer("Rafale", bouche, math.max(1.25 - 0.25 * gros, 0.6), if gros < 1 then 0.7 else nil)
	lancer(`{tireur.Name}/{numero}`, origine, direction, tireur, gros, teinte, k, canon)
end

-- Rayon continu d'un robot. Rappeler régulièrement : il s'éteint seul si on arrête.
type Rayon = { Laser: Laser, But: Vector3, Point: Vector3, Fin: number, Gerbe: ParticleEmitter, Obstacles: RaycastParams, Marque: number, Taille: number, Pouls: ParticleEmitter, Tour: number }
local rayons: { [Model]: Rayon } = {}
local COURSE = 150 -- studs par seconde des anneaux du rayon
local couleurRayon: { [Model]: Color3 } = setmetatable({}, { __mode = "k" }) :: any
function EffetsController.rayon(modele: Model, origine: Vector3, but: Vector3)
	local x = rayons[modele]
	if not x then
		local _, teinte, k = calibre(modele)
		local trait = laser(origine, 5, true, k, teinte)
		local etincelle = table.clone(TRAITS)
		etincelle.Couleur = ColorSequence.new(BLANC, teinte)
		couleurRayon[modele] = teinte
		etincelle.Debit = if LEGER then 25 else 60
		local gerbe = emetteur(trait.Tete, etincelle)
		gerbe.Enabled = true
		eclair(trait.Depart, 14, 5, teinte)
		-- Des anneaux courent le long du rayon.
		local bout = Instance.new("Attachment")
		bout.Parent = trait.Depart
		local pouls = emetteur(bout, { Texture = "Anneau", Couleur = teinte, Taille = { 0.7 * k, 2.1 * k, 1.2 * k }, Transparence = { 0.35, 0.1, 0.8 }, Vie = { 0.4, 0.4 }, Vitesse = { COURSE, COURSE }, Angle = 0, Sens = Enum.ParticleOrientation.VelocityPerpendicular })
		SonController.jouer("Rayon", trait.Depart)
		x = { Laser = trait, But = but, Point = but, Fin = 0, Gerbe = gerbe, Obstacles = obstacles(modele), Marque = 0, Taille = k, Pouls = pouls, Tour = 0 }
		rayons[modele] = x
	end
	x.But = but
	x.Fin = os.clock() + 0.25
end

-- Ce que touche notre rayon, tout de suite sur notre écran.
function EffetsController.viser(modele: Model, origine: Vector3, direction: Vector3): Vector3
	local x = rayons[modele]
	local delta = direction * Combat.PorteeContinu
	local touche = workspace:Spherecast(origine, 0.3 * Taille.de(modele), delta, if x then x.Obstacles else obstacles(modele))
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
			x.Tour += 1
			if x.Tour % 2 == 0 and vers.Magnitude > 8 then
				(x.Pouls.Parent :: Attachment).WorldCFrame = dresser(cf.Position, vers.Unit)
				x.Pouls.Lifetime = NumberRange.new(math.clamp(vers.Magnitude / COURSE, 0.05, 1))
				x.Pouls:Emit(1)
			end
			local touche = if vers.Magnitude > 1 then workspace:Raycast(cf.Position, vers + vers.Unit * 1.5, x.Obstacles) else nil
			if touche then
				if touche.Instance:FindFirstAncestor("Arene") then
					brulure(touche.Position, touche.Normal, 1.2 * x.Taille)
				end
				feu(support(touche.Position, 0.8), 1, 2.6, 0.3, 3)
				EffetsController.arc(touche.Position, touche.Position + touche.Normal * 1.5 + hasard:NextUnitVector() * 3, couleurRayon[modele] or LASER, 0.09)
				secousse(touche.Position, 0.1)
			end
		end
		local vibre = (1.25 + 0.08 * math.sin(maintenant * 45)) * x.Taille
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
-- Les recettes de base, pour les effets des cartes (EffetsCarte) et des autres robots.
EffetsController.Outils = {
	support = support,
	eclair = eclair,
	emetteur = emetteur,
	dresser = dresser,
	secousse = secousse,
	eclat = eclat,
	feu = feu,
	braises = braises,
	crepiter = crepiter,
	foudre = foudre,
	colonne = colonne,
	etincelles = etincelles,
	eclats = eclats,
	gerbe = gerbe,
	dome = dome,
	volutes = volutes,
	anneau = anneau,
	cratere = cratere,
	brulure = brulure,
}

-- `moi` : notre robot ; un tir ennemi qui le frôle s'entend passer.
local FROLE = 11
function EffetsController.avancer(dt: number, bouche: (Model) -> CFrame?, moi: Model?)
	avancerRayons(dt, bouche)
	avancerLames(dt)
	avancerFoudres()
	local maintenant = os.clock()
	local corps = if moi then moi.PrimaryPart else nil
	local miens = if moi then `{moi.Name}/` else ""
	for cle, p in projectiles do
		local delta = p.Direction * p.Vitesse * dt
		local touche = workspace:Spherecast(p.Position, Combat.Rayon * p.Taille, delta, p.Rayon)
		if touche or maintenant > p.Fin then
			EffetsController.finir(cle, if touche then touche.Position else nil)
			if touche then
				if touche.Instance:FindFirstAncestor("Arene") then
					if p.Balle then
						EffetsController.impactBalle(touche.Position, touche.Normal, true, p.Teinte)
					else
						EffetsController.impactLaser(touche.Position, touche.Normal, true, p.Teinte)
					end
				else
					eclat(support(touche.Position, 0.5), if p.Balle then 1.8 else 3, p.Teinte, 0.1) -- un robot : le reste vient avec le verdict du serveur
				end
			end
		else
			p.Position += delta
			p.Laser.Tete.Position = p.Position
			if corps and not p.Frole and cle:sub(1, #miens) ~= miens then
				local vers = corps.Position - p.Position
				if vers.Magnitude < FROLE + p.Vitesse * dt and vers:Dot(p.Direction) <= 0 then
					p.Frole = true
					SonController.jouer(if p.Balle then "FroleBalle" else "FroleLaser", support(p.Position, 1))
				end
			end
			local parcouru = (p.Position - p.Origine).Magnitude
			p.Laser.Depart.Position = p.Position - p.Direction * math.min(parcouru, p.Long * p.Taille)
		end
	end
end

-- Petit clic quand un de nos coups porte, pareil partout sur l'écran.
function EffetsController.tic(aigu: boolean)
	SonController.jouer("Marque", dossier, if aigu then 1.35 else 1)
end

-- Nous venons de détruire un robot.
function EffetsController.abattre()
	SonController.jouer("Abat", dossier)
end

function EffetsController.demarrer()
	dossier = Instance.new("Folder")
	dossier.Name = "Effets"
	dossier.Parent = workspace
end

return EffetsController
