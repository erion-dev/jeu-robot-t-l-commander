--[[
	Filme les vrais effets du jeu sur un faux écran : le temps passe, les mouvements s'interpolent, et chaque image note tout ce qui se
	voit (faisceaux, traînées, particules émises, pièces, dessins au sol, lampes). tools/apercu_effets.py en fait des images.
	  lune run dev/effets_film.luau sortie.json [nom d'effet...]      sans nom : la liste
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local ecran = require("./tests/lib/ecran")
local V, C = roblox.Vector3.new, roblox.CFrame.new
local HAUT = V(0, 1, 0)
local rien = function() end
local CO = "src/client/Controllers/"
local IMAGE = 1 / 60
math.randomseed(tonumber(process.env.GRAINE) or 7)

-- ---- Le temps
ecran.horloge = 100
type Tache = { Quand: number, Faire: () -> () }
local file: { Tache } = {}
local function plusTard(delai: number, faire: () -> ())
	table.insert(file, { Quand = ecran.horloge + delai, Faire = faire })
end
local function lancer(faire: any, ...)
	local fil = if type(faire) == "thread" then faire else coroutine.create(faire)
	local ok, erreur = coroutine.resume(fil, ...)
	assert(ok, erreur)
	return fil
end
ecran.taches = {
	delay = function(delai: number, faire: any, ...)
		local args = { ... }
		plusTard(delai, function()
			lancer(faire, table.unpack(args))
		end)
	end,
	spawn = lancer,
	defer = lancer,
	cancel = rien,
	wait = function(delai: number?)
		local fil = coroutine.running()
		plusTard(math.max(delai or 0, IMAGE), function()
			lancer(fil)
		end)
		return coroutine.yield()
	end,
}

-- ---- Les mouvements
local COURBES: { [string]: (number) -> number } = { -- en entrée
	Linear = function(x) return x end,
	Sine = function(x) return 1 - math.cos(x * math.pi / 2) end,
	Quad = function(x) return x ^ 2 end,
	Cubic = function(x) return x ^ 3 end,
	Quart = function(x) return x ^ 4 end,
	Quint = function(x) return x ^ 5 end,
	Exponential = function(x) return if x <= 0 then 0 else 2 ^ (10 * x - 10) end,
	Circular = function(x) return 1 - math.sqrt(1 - x * x) end,
	Back = function(x) return 2.70158 * x ^ 3 - 1.70158 * x ^ 2 end,
}
local function doser(style: string, sens: string, x: number): number
	local f = COURBES[style] or COURBES.Quad
	if sens == "In" then
		return f(x)
	elseif sens == "Out" then
		return 1 - f(1 - x)
	end
	return if x < 0.5 then f(x * 2) / 2 else 1 - f(2 - x * 2) / 2
end
local function meler(a: any, b: any, k: number): any
	return if type(a) == "number" then a + (b - a) * k else a:Lerp(b, k)
end
local mouvements: { any } = {}
ecran.services.TweenService = {
	Create = function(_, objet: any, x: any, buts: any)
		local m: any = { Objet = objet, Info = x, Buts = buts }
		function m.Play()
			m.Debut, m.De = ecran.horloge + x.Attente, {}
			for cle in buts do
				m.De[cle] = objet[cle]
			end
			table.insert(mouvements, m)
		end
		function m.Cancel()
			m.Debut = nil
		end
		m.Completed = { Once = rien, Connect = rien }
		return m
	end,
	GetValue = function(_, x: number, style: any, sens: any)
		return doser(style.Name, sens.Name, x)
	end,
}

ecran.services.UserInputService = { TouchEnabled = false, MouseEnabled = true, KeyboardEnabled = true }
ecran.services.RunService = { RenderStepped = { Connect = rien } }
ecran.services.Debris = { AddItem = function(_, o, delai: number)
	plusTard(delai, function()
		o:Destroy()
	end)
end }

-- ---- Le monde : un sol, un mur au fond
local arene = ecran.creer("Folder", { Name = "Arene" })
local sol = ecran.creer("Part", { Name = "Sol", Color = roblox.Color3.fromRGB(120, 120, 124), Material = roblox.Enum.Material.Concrete })
sol.Parent = arene
local monde = ecran.creer("Folder", {
	Name = "Workspace", Gravity = 120, Terrain = ecran.creer("Folder"),
	CurrentCamera = { CFrame = C(0, 12, 40), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1280, 720) },
	Raycast = function(_, de: any, vers: any)
		return if vers.Y < -0.01 and de.Y + vers.Y <= 0 then { Position = V(de.X, 0, de.Z), Normal = HAUT, Distance = de.Y, Instance = sol } else nil
	end,
	Spherecast = function(_, de: any, _, vers: any)
		return if de.X + vers.X > 30 then { Position = V(30, de.Y, de.Z), Normal = V(-1, 0, 0), Distance = 0, Instance = sol } else nil
	end,
})
ecran.services.Workspace = monde
arene.Parent = monde
local robots = ecran.creer("Folder", { Name = "Robots" })
robots.Parent = monde
ecran.modules[CO .. "VisionController.luau"] = { secouer = rien }
ecran.modules[CO .. "SonController.luau"] = { jouer = rien, boucle = function() return {} end, doser = rien }

local E = ecran.charger(CO .. "EffetsController.luau")
local O = E.Outils
local Carte = ecran.charger(CO .. "EffetsCarte.luau")
local Assets = ecran.charger("src/shared/Assets.luau")
local Modifs = ecran.charger("src/shared/Robots/Modifs.luau")
E.demarrer()
local images: { [string]: string } = {}
for nom, id in Assets.Effets do
	images[`rbxassetid://{id}`] = nom
end

-- ---- Les scènes : { yeux de la caméra, ce qu'elle regarde, instants, ce qui se passe }
local P, VERS = V(0, 5, 0), V(0, 0, 1)
local BLEU, VERT = roblox.Color3.fromRGB(40, 190, 255), roblox.Color3.fromRGB(60, 255, 90)
local BREF, MOYEN, LONG = { 0.02, 0.05, 0.1, 0.16, 0.25, 0.4 }, { 0.03, 0.08, 0.16, 0.3, 0.5, 0.8 }, { 0.04, 0.12, 0.25, 0.5, 0.9, 1.5 }
local vivants: { (number) -> () } = {}
local function robot(nom: string, canon: string, place: any): any
	local m = ecran.creer("Model", { Name = nom })
	local racine = ecran.creer("Part")
	racine.Name, racine.CFrame, racine.Transparency = "Racine", C(place), 1
	racine.Parent = m
	m.PrimaryPart = racine
	local e = table.clone(Modifs.Defaut)
	e.Canon = canon
	m:SetAttribute("Equipement", Modifs.ecrire(e))
	m.Parent = robots
	return m
end
local function suivre()
	table.insert(vivants, function(dt)
		E.avancer(dt, function(m)
			return m.PrimaryPart.CFrame
		end, nil)
	end)
end
local function piece(place: any): any
	local p = ecran.creer("Part")
	p.Size, p.CFrame, p.Color = V(2.2, 1.6, 2.2), C(place), roblox.Color3.fromRGB(96, 100, 108)
	return p
end
local SCENES: { [string]: { any } } = {
	impact = { V(5, 7, 13), P, BREF, function() E.impact(P, true) end },
	choc = { V(6, 8, 18), P, BREF, function() E.choc(P) end },
	arrachage = { V(5, 7, 16), P, MOYEN, function() E.arrachage(P) end },
	epee = { V(5, 7, 15), P, BREF, function() E.coupArme("Epee", P, true) end },
	marteau = { V(6, 8, 18), P, MOYEN, function() E.coupArme("Marteau", P, true) end },
	atterrir = { V(10, 12, 30), V(0, 2, 0), MOYEN, function() E.atterrir(V(0, 0, 0), HAUT, 40, sol) end },
	onde = { V(14, 16, 44), V(0, 2, 0), MOYEN, function() E.onde(V(0, 1, 0), 1) end },
	extinction = { V(10, 12, 34), P, LONG, function() E.extinction(P, 1) end },
	eclater = { V(12, 13, 40), P, LONG, function()
		local parts = {}
		for i = 1, 14 do
			parts[i] = piece(P + V(math.cos(i) * 3, i % 4 - 1, math.sin(i) * 3))
		end
		E.eclater(P, parts)
	end },
	grenade = { V(20, 22, 70), V(0, 8, 0), LONG, function() E.grenade(P) end },
	apparition = { V(8, 10, 26), P, MOYEN, function() E.apparition(P, BLEU) end },
	laser = { V(16, 9, 30), V(14, 5, 0), { 0.02, 0.05, 0.09, 0.13, 0.2, 0.32 }, function()
		suivre()
		E.tir(robot("Lui", "Standard", V(-8, 5, 0)), 1, V(-8, 5, 0), V(1, 0, 0))
	end },
	balle = { V(16, 9, 30), V(14, 5, 0), { 0.02, 0.05, 0.09, 0.13, 0.2, 0.32 }, function()
		suivre()
		E.tir(robot("Lui", "Autocanon", V(-8, 5, 0)), 1, V(-8, 5, 0), V(1, 0, 0))
	end },
	rayon = { V(16, 9, 30), V(14, 5, 0), { 0.05, 0.1, 0.2, 0.3, 0.45, 0.6 }, function()
		suivre()
		local lui = robot("Lui", "Standard", V(-8, 5, 0))
		for i = 0, 8 do
			plusTard(i * 0.05, function()
				E.rayon(lui, V(-8, 5, 0), V(30, 5, 0))
			end)
		end
	end },
	impactLaser = { V(5, 7, 12), P, BREF, function() E.impactLaser(P, VERS, true, BLEU) end },
	impactRobot = { V(5, 7, 14), P, BREF, function() E.impactRobot(P, VERS, true, BLEU) end },
	impactBalle = { V(5, 7, 12), P, BREF, function() E.impactBalle(P, VERS, true, nil, 1.6) end },
	parade = { V(6, 8, 18), P, BREF, function() E.parade(P, VERS) end },
	briserEcran = { V(6, 8, 20), P, MOYEN, function() E.briserEcran(C(P), 1) end },
	sonne = { V(6, 8, 20), P, MOYEN, function() E.sonne(C(P), 1) end },
	bouclier = { V(9, 9, 22), P, { 0.05, 0.15, 0.3, 0.45, 0.6, 0.9 }, function()
		local e = E.ecran(robots)
		table.insert(vivants, function(dt)
			E.tenirEcran(e, C(P), 1, if ecran.horloge < 100.4 then 1 else 0.35, 1)
		end)
	end },
	turbo = { V(5, 6, 13), P, { 0.05, 0.12, 0.2, 0.3, 0.45, 0.6 }, function()
		local porte = piece(P + V(0, 1.2, 0))
		porte.Transparency, porte.Anchored = 1, true
		porte.Parent = robots
		local bus = ecran.creer("Attachment")
		bus.CFrame = C(0, 0, 0) * roblox.CFrame.Angles(math.pi, 0, 0)
		bus.Parent = porte
		local f = E.flamme(bus, 1.6)
		table.insert(vivants, function(dt)
			E.bruler(f, true, ecran.horloge > 100.35, dt)
		end)
	end },
	arc = { V(5, 7, 16), P, { 0.01, 0.03, 0.05, 0.07, 0.09, 0.11 }, function() E.arc(P + V(-7, 0, 0), P + V(7, 1, 0), BLEU, 0.14) end },
	crepiter = { V(5, 7, 16), P, BREF, function() O.crepiter(P, 6, 0.5, BLEU) end },
	fumee = { V(6, 8, 22), V(0, 7, 0), LONG, function()
		local p = O.support(V(0, 2, 0), 4)
		O.emetteur(p, O.volutes(roblox.Color3.fromRGB(70, 72, 78), 6)):Emit(9)
	end },
	feu = { V(6, 8, 18), P, MOYEN, function() O.feu(O.support(P, 3), 5, 8, 0.7, 7) end },
	baril = { V(12, 13, 42), P, LONG, function() Carte.baril(V(0, 2, 0), 14) end },
	passage = { V(6, 8, 24), P, MOYEN, function() Carte.passage(C(0, 0, 0), BLEU) end },
	viser = { V(14, 16, 40), V(0, 2, 0), { 0.1, 0.3, 0.5, 0.8, 1, 1.15 }, function() Carte.viser(V(0, 0, 0), 14, 1.2) end },
	foudre = { V(30, 14, 110), V(0, 48, 0), { 0.02, 0.06, 0.1, 0.16, 0.24, 0.36 }, function()
		suivre()
		Carte.foudre(V(0, 0, 0), 14)
	end },
	lointain = { V(14, 12, 60), V(0, 60, -200), { 0.03, 0.08, 0.14, 0.2, 0.32, 0.5 }, function()
		suivre()
		Carte.lointain(V(0, 0, 0), 0.6)
	end },
	foudrePres = { V(14, 9, 36), V(0, 10, 0), { 0.02, 0.06, 0.12, 0.25, 0.5, 0.9 }, function()
		suivre()
		Carte.foudre(V(0, 0, 0), 14)
	end },
	doubleSaut = { V(6, 8, 20), V(0, 3, 0), BREF, function() E.doubleSaut(P, 1) end },
	elan = { V(8, 8, 20), P, BREF, function() E.elan(P, V(1, 0, 0), 1) end },
	plasma = { V(5, 7, 16), P, BREF, function() E.plasma(P, VERS) end },
	tourbillon = { V(8, 11, 24), P, BREF, function() E.tourbillon(P) end },
	arrivee = { V(8, 10, 28), P, MOYEN, function() E.arrivee(P, BLEU) end },
	seisme = { V(12, 14, 40), V(0, 2, 0), MOYEN, function() E.seisme(V(0, 0, 0), true) end },
}

-- ---- L'enregistrement
local function v3(p: any): { number }
	return { p.X, p.Y, p.Z }
end
local function cadre(cf: any): { any }
	return { v3(cf.Position), v3(cf.RightVector), v3(cf.UpVector), v3(-cf.LookVector) }
end
local function couleur(x: any): { number }
	return { x.R, x.G, x.B }
end
local function suiteN(x: any): { any }
	local l = {}
	for _, k in x.Keypoints do
		table.insert(l, { k.Time, k.Value })
	end
	return l
end
local function suiteC(x: any): { any }
	local l = {}
	for _, k in x.Keypoints do
		table.insert(l, { k.Time, k.Value.R, k.Value.G, k.Value.B })
	end
	return l
end
local function lire(o: any, cle: string, defaut: any): any
	local ok, x = pcall(function()
		return o[cle]
	end)
	return if ok and x ~= nil then x else defaut
end

local function dansLeMonde(o: any): boolean
	return o:IsDescendantOf(monde)
end
local function filmer(nom: string): any
	local x = SCENES[nom]
	file, mouvements, vivants = {}, {}, {}
	ecran.horloge = 100
	monde.CurrentCamera.CFrame = ecran.CFrame.lookAt(x[1], x[2])
	local bouffees, vues, chutes = {}, {}, {}
	local numeros: { [any]: number }, compte = {}, 0
	local restes: { [any]: number } = {}
	ecran.emettre = function(e, n)
		local p = e.Parent
		if not p or n <= 0 then
			return
		end
		local cf = if p:IsA("Attachment") then p.WorldCFrame else p.CFrame
		table.insert(bouffees, {
			T = ecran.horloge - 100, N = n, Cadre = cadre(cf), Place = if p:IsA("BasePart") then v3(p.Size) else { 0, 0, 0 }, Image = images[e.Texture] or "Halo",
			Couleur = suiteC(e.Color), Taille = suiteN(e.Size), Voile = suiteN(e.Transparency), Vie = { e.Lifetime.Min, e.Lifetime.Max }, Vitesse = { e.Speed.Min, e.Speed.Max },
			Angle = e.SpreadAngle.X, Cote = e.EmissionDirection.Name, Lumiere = e.LightEmission, Influence = e.LightInfluence, Freine = e.Drag, Chute = v3(e.Acceleration), Sens = e.Orientation.Name,
			Tour = { e.Rotation.Min, e.Rotation.Max, e.RotSpeed.Min, e.RotSpeed.Max }, Anime = e.FlipbookLayout.Name == "Grid8x8", Avant = e.ZOffset, Ecrase = suiteN(lire(e, "Squash", roblox.NumberSequence.new(0))),
			Eclat = lire(e, "Brightness", 1), Lie = lire(e, "LockedToPart", false),
		})
	end
	x[4]()
	local fin = x[3][#x[3]]
	local suivante = 1
	while ecran.horloge - 100 < fin + IMAGE do
		ecran.horloge += IMAGE
		for _, m in mouvements do
			if m.Debut and ecran.horloge >= m.Debut then
				local k = math.min((ecran.horloge - m.Debut) / math.max(m.Info.Temps, 1e-3), 1)
				local d = doser(m.Info.Style, m.Info.Sens, k)
				for cle, but in m.Buts do
					if dansLeMonde(m.Objet) then
						m.Objet[cle] = meler(m.De[cle], but, d)
					end
				end
				if k >= 1 then
					m.Debut = nil
				end
			end
		end
		local prets, reste = file, {}
		file = {}
		for _, t in prets do
			if t.Quand <= ecran.horloge then
				t.Faire()
			else
				table.insert(reste, t)
			end
		end
		for _, t in reste do
			table.insert(file, t)
		end
		for _, faire in vivants do
			faire(IMAGE)
		end
		-- Ce qui vole retombe et rebondit un peu.
		for _, p in ecran.tous(monde, "BasePart") do
			if not lire(p, "Anchored", true) then
				local v = chutes[p] or lire(p, "AssemblyLinearVelocity", V(0, 0, 0))
				v -= HAUT * monde.Gravity * IMAGE
				local place = p.CFrame.Position + v * IMAGE
				if place.Y < 0.2 and v.Y < 0 then
					place, v = V(place.X, 0.2, place.Z), V(v.X * 0.6, -v.Y * 0.35, v.Z * 0.6)
				end
				chutes[p] = v
				p.CFrame = p.CFrame.Rotation + place
			end
		end
		for _, e in ecran.tous(monde, "ParticleEmitter") do
			if e.Enabled and e.Rate > 0 then
				local n = (restes[e] or 0) + e.Rate * IMAGE
				restes[e] = n % 1
				if n >= 1 then
					ecran.emettre(e, n // 1)
				end
			end
		end
		-- Les traînées gardent leur chemin : on note leurs bouts à chaque image.
		local t = ecran.horloge - 100
		local image: any = { T = t, Faisceaux = {}, Trainees = {}, Pieces = {}, Dessins = {}, Lampes = {} }
		for _, b in ecran.tous(monde, "Trail") do
			if not numeros[b] then
				compte += 1
				numeros[b] = compte
			end
			if b.Attachment0 and b.Attachment1 and dansLeMonde(b.Attachment0) and dansLeMonde(b.Attachment1) then
				table.insert(image.Trainees, { Id = numeros[b], A = v3(b.Attachment0.WorldPosition), B = v3(b.Attachment1.WorldPosition), Oui = b.Enabled, Vie = b.Lifetime, Image = images[b.Texture] or "", Couleur = suiteC(b.Color), Voile = suiteN(b.Transparency), Large = suiteN(b.WidthScale), Face = b.FaceCamera, Lumiere = b.LightEmission, Eclat = lire(b, "Brightness", 1) })
			end
		end
		if suivante <= #x[3] and t >= x[3][suivante] - 1e-6 then
			suivante += 1
			image.Vue = true
			for _, b in ecran.tous(monde, "Beam") do
				if b.Enabled and b.Attachment0 and b.Attachment1 and dansLeMonde(b.Attachment0) and dansLeMonde(b.Attachment1) then
					local a, z = b.Attachment0.WorldCFrame, b.Attachment1.WorldCFrame
					table.insert(image.Faisceaux, { A = v3(a.Position), B = v3(z.Position), Da = v3(a.RightVector * lire(b, "CurveSize0", 0)), Db = v3(z.RightVector * lire(b, "CurveSize1", 0)), La = b.Width0, Lb = b.Width1, Image = images[b.Texture] or "", Couleur = suiteC(b.Color), Voile = suiteN(b.Transparency), Lumiere = b.LightEmission, Eclat = lire(b, "Brightness", 1), Avant = b.ZOffset, Mode = b.TextureMode.Name, Long = b.TextureLength, Vitesse = b.TextureSpeed, Morceaux = b.Segments, Face = b.FaceCamera, Cote = v3(a.UpVector) })
				end
			end
			for _, p in ecran.tous(monde, "BasePart") do
				if p ~= sol and p.Transparency < 0.98 then
					table.insert(image.Pieces, { Cadre = cadre(p.CFrame), Taille = v3(p.Size), Couleur = couleur(p.Color), Voile = p.Transparency, Matiere = p.Material.Name, Forme = lire(p, "Shape", roblox.Enum.PartType.Block).Name })
				end
				for _, d in p:GetChildren() do
					if d:IsA("Decal") then
						table.insert(image.Dessins, { Cadre = cadre(p.CFrame), Taille = v3(p.Size), Image = images[d.Texture] or "Halo", Couleur = couleur(d.Color3), Voile = d.Transparency, Face = d.Face.Name, Tour = 0, Lumiere = 0 })
					elseif d:IsA("SurfaceGui") then
						for _, i in d:GetChildren() do
							if i:IsA("ImageLabel") then
								table.insert(image.Dessins, { Cadre = cadre(p.CFrame), Taille = v3(p.Size * i.Size.X.Scale), Image = images[i.Image] or "Halo", Couleur = couleur(i.ImageColor3), Voile = i.ImageTransparency, Face = d.Face.Name, Tour = i.Rotation, Lumiere = 1 - d.LightInfluence })
							end
						end
					end
				end
			end
			for _, l in ecran.tous(monde, "PointLight") do
				local porte = l.Parent
				table.insert(image.Lampes, { Place = v3(if porte:IsA("Attachment") then porte.WorldPosition else porte.CFrame.Position), Couleur = couleur(l.Color), Portee = l.Range, Force = l.Brightness })
			end
		end
		table.insert(vues, image)
	end
	ecran.emettre = nil
	for _, o in ecran.tous(monde) do
		if o ~= monde and o ~= sol and o ~= arene and o ~= robots and (o.Parent == robots or o.Name == "Effet") then
			o:Destroy()
		end
	end
	return { Nom = nom, Yeux = v3(x[1]), Vers = v3(x[2]), Images = vues, Bouffees = bouffees }
end

local noms = { select(2, table.unpack(process.args)) }
if #noms == 0 then
	for nom in SCENES do
		table.insert(noms, nom)
	end
	table.sort(noms)
	print(table.concat(noms, " "))
else
	local films = {}
	for _, nom in noms do
		assert(SCENES[nom], `pas de scène {nom}`)
		table.insert(films, filmer(nom))
	end
	fs.writeFile(process.args[1], serde.encode("json", films))
end
