--[[
	La cinématique d'ouverture : aucun saut du robot ni de la caméra au milieu d'un plan, la caméra reste dans le hangar et hors des
	blocs, le robot passe entre les pattes de la statue, les mains tiennent la télécommande, les pieds sont au sol.
	  lune run dev/tests/film.test.luau [film.json] [images par seconde]
	film.json : toutes les images, pour tools/modeles/apercu_carte.py --film.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local load = require("./lib/load")
local Vector2, Vector3, CFrame = roblox.Vector2, roblox.Vector3, roblox.CFrame
local Ouverture = load("src/shared/Film/Ouverture.luau")
local Posture = load("src/shared/Film/Posture.luau")
local Demarche = load("src/shared/Robots/Demarche.luau")
local Visee = load("src/shared/Robots/Visee.luau")
local Arachnide = load("src/shared/Robots/Arachnide.luau")
local Fiche = load("src/shared/Robots/ArachnideFiche.luau")
local Relief = load("src/shared/Cartes/Relief.luau")
local Hangar = load("src/shared/Cartes/Liste.luau").Cartes.Hangar

-- Personnage en blocs de Roblox.
local V = Vector3.new
local ATTACHES = {
	LowerTorso = { WaistRigAttachment = V(0, 0.2, 0), LeftHipRigAttachment = V(-0.5, -0.2, 0), RightHipRigAttachment = V(0.5, -0.2, 0) },
	UpperTorso = { WaistRigAttachment = V(0, -0.8, 0), NeckRigAttachment = V(0, 0.8, 0), LeftShoulderRigAttachment = V(-1, 0.563, 0), RightShoulderRigAttachment = V(1, 0.563, 0) },
	Head = { NeckRigAttachment = V(0, -0.6, 0) },
}
for cote, s in { Left = -1, Right = 1 } do
	ATTACHES[cote .. "UpperArm"] = { [cote .. "ShoulderRigAttachment"] = V(-0.5 * s, 0.394, 0), [cote .. "ElbowRigAttachment"] = V(0, -0.334, 0) }
	ATTACHES[cote .. "LowerArm"] = { [cote .. "ElbowRigAttachment"] = V(0, 0.259, 0), [cote .. "WristRigAttachment"] = V(0, -0.501, 0) }
	ATTACHES[cote .. "Hand"] = { [cote .. "WristRigAttachment"] = V(0, 0.125, 0) }
	ATTACHES[cote .. "UpperLeg"] = { [cote .. "HipRigAttachment"] = V(0, 0.421, 0), [cote .. "KneeRigAttachment"] = V(0, -0.401, 0) }
	ATTACHES[cote .. "LowerLeg"] = { [cote .. "KneeRigAttachment"] = V(0, 0.379, 0), [cote .. "AnkleRigAttachment"] = V(0, -0.547, 0) }
	ATTACHES[cote .. "Foot"] = { [cote .. "AnkleRigAttachment"] = V(0, 0.102, 0) }
end
local liens = {}
for _, x in Posture.Chaine do
	liens[x[1]] = { Parent = x[2], Dans = ATTACHES[x[2]][x[3]], Ici = ATTACHES[x[1]][x[3]] }
end
local gabarit = Posture.gabarit(liens, 0.15)
assert(math.abs(Posture.echelle(gabarit) - 1) < 0.01, `taille {gabarit.Taille}`)

local relief = Relief.nouveau(Hangar)
local function sol(p: Vector3): number?
	return relief:sol(math.round(p.X / Relief.Pas), math.round(p.Z / Relief.Pas), if p.Z > 20.7 then 0 else 0.9)
end

local ips = tonumber(process.args[2]) or 30
local PAR = math.max(1, math.floor(60 / ips + 0.5))
local dt = 1 / 60
local depart = Ouverture.image(0, 0)
local marche = Demarche.new(Arachnide, Fiche, depart.Robot.Cadre, sol)
local visee = Visee.new({
	PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon,
}, Arachnide.Visee, math.pi)

local images = {}
local t, veille, n, pause, avant = 0, 0, 0, 1, nil
local plusHaut, mainMax, reel = 0, 0, 0
while t < Ouverture.Duree do
	local p = Ouverture.Pauses[pause]
	local rythme = 1
	if p and t >= p.A then
		rythme = p.Rythme
		veille += dt
		if veille > 0.9 then
			pause += 1
			veille = 0
		end
	end
	t += dt * rythme
	reel += dt
	n += 1
	local i = Ouverture.image(t, veille)
	local r = i.Robot
	local bras = {}
	for k, g in r.Bras do
		bras[k] = { Cible = r.Cadre * g.Place, Part = g.Part, Bascule = g.Bascule }
	end
	local s = marche:avancer(r.Cadre, dt, { Absentes = {}, Penche = r.Penche, Baisse = r.Baisse, Bras = bras, Vol = r.Vol, Nerf = 12 })
	local cou = Arachnide.PivotTete
	s.Tete *= CFrame.new(cou) * r.Tete * CFrame.new(-cou)
	local v = visee:avancer(s.Tete, math.pi, r.Site, dt)
	local corps = Posture.poser(gabarit, i.Pilote.Cadre, {
		Baisse = i.Pilote.Baisse, Penche = i.Pilote.Penche, Tour = i.Pilote.Tour, Site = i.Pilote.Site, Lacet = i.Pilote.Lacet,
		Ecart = i.Pilote.Ecart, MainG = i.Tele.MainG, MainD = i.Tele.MainD,
	})

	-- Vérifications.
	local c = i.Camera.Position
	assert(math.abs(c.X) < 50 and c.Z > -52 and c.Z < 56 and c.Y > 0.9 and c.Y < 38, `{t} s : caméra hors du hangar {c}`)
	assert(math.abs(i.Camera.LookVector.Magnitude - 1) < 1e-3 and i.Champ > 20 and i.Champ < 90)
	local racine = r.Cadre.Position
	if avant then
		local pas = (racine - avant.Racine).Magnitude
		assert(pas < 1.2, `{t} s : le robot saute de {pas} studs`)
		if avant.Plan == i.Plan then
			assert((c - avant.Camera).Magnitude < 0.75, `{t} s : la caméra saute au milieu du plan {i.Plan}`)
		end
	end
	avant = { Racine = racine, Camera = c, Plan = i.Plan }
	plusHaut = math.max(plusHaut, racine.Y)
	if not r.Vol then
		local h = sol(racine)
		assert(h and math.abs(racine.Y - 4.2 - h) < 1.5, `{t} s : le robot flotte ({racine.Y} pour un sol à {h})`)
	end
	-- Entre le sol et lui, rien ; la caméra n'est ni dans un bloc ni dans le robot.
	for _, b in relief:colonne(math.round(c.X / Relief.Pas), math.round(c.Z / Relief.Pas)) do
		assert(c.Y < b[1] - 0.2 or c.Y > b[2] + 0.2, `{t} s : caméra dans un bloc {c}`)
	end
	if i.Plan ~= 4 and i.Plan ~= 5 then
		assert((c - racine).Magnitude > 6.5, `{t} s : caméra dans le robot`)
	end
	for _, cote in { "Left", "Right" } do
		local pied = corps[cote .. "Foot"]
		assert(math.abs(pied.Position.Y - 0.15) < 0.03, `{t} s : pied à {pied.Position.Y}`)
		local but = if cote == "Left" then i.Tele.MainG else i.Tele.MainD
		mainMax = math.max(mainMax, (corps[cote .. "Hand"].Position - but).Magnitude)
	end
	for nom, l in liens do
		local ecart = (corps[nom] * l.Ici - corps[l.Parent] * l.Dans).Magnitude
		assert(ecart < 0.03 or nom:match("Foot$") and ecart < 0.25, `{t} s : {nom} détaché de {ecart}`)
	end

	if process.args[1] and n % PAR == 0 then
		local function m(cf) return { cf:GetComponents() } end
		local pattes, pieces = {}, {}
		for k, q in s.Pattes do
			pattes[k] = { Cote = Arachnide.Pattes[k].Cote, Cuisse = m(q.Cuisse), Tibia = m(q.Tibia), Pince = m(q.Pince), Ouvre = if r.Bras[k] then r.Ouverture * r.Bras[k].Part else 0 }
		end
		for nom, cf in corps do
			pieces[nom] = m(cf)
		end
		table.insert(images, {
			T = t, Plan = i.Plan, Camera = m(i.Camera), Champ = i.Champ, Net = i.Net, Flou = i.Flou, Rangees = i.Rangees, Lampes = i.Lampes, Suit = { i.Suit.X, i.Suit.Y, i.Suit.Z }, Jour = i.Jour, Musique = i.Musique, Noir = i.Noir, Bandes = i.Bandes,
			Robot = { Corps = m(s.Corps), Tete = m(s.Tete), Tourelle = m(v.Tourelle), Canon = m(v.Canon), Pattes = pattes, Lumiere = r.Lumiere, Voyants = r.Canon, Charge = r.Charge, Vol = r.Vol },
			Pilote = pieces, Tete = i.Pilote.Tete,
			Tele = { Cadre = m(i.Tele.Cadre), Antenne = i.Tele.Antenne, Bouton = i.Tele.Bouton, Ecran = i.Tele.Ecran,
				MancheG = { i.Tele.MancheG.X, i.Tele.MancheG.Y }, MancheD = { i.Tele.MancheD.X, i.Tele.MancheD.Y } },
		})
	end
end
assert(plusHaut > 14, "le robot ne saute pas assez haut")
assert(mainMax < 0.12, `les mains lâchent la télécommande ({mainMax})`)
local dernier = 0
for _, e in Ouverture.Evenements do
	assert(e.A >= dernier and e.A < Ouverture.Duree, `événement {e.Nom} mal rangé`)
	dernier = e.A
end
-- Petit, grand et mince, large : la télécommande reste dans les mains et rien ne se détache.
for nom, e in { Petit = V(0.75, 0.7, 0.75), Grand = V(0.85, 1.35, 0.85), Large = V(1.3, 1.1, 1.2) } do
	local autres = {}
	for piece, l in liens do
		autres[piece] = { Parent = l.Parent, Dans = l.Dans * e, Ici = l.Ici * e }
	end
	local g = Posture.gabarit(autres, 0.15 * e.Y)
	local k = Posture.echelle(g)
	for x = 0, Ouverture.Duree, 0.1 do
		local i = Ouverture.image(x, 0, k)
		local q = i.Pilote
		local corps = Posture.poser(g, q.Cadre, { Baisse = q.Baisse * k, Penche = q.Penche, Tour = q.Tour, Site = q.Site, Lacet = q.Lacet, Ecart = q.Ecart * k, MainG = i.Tele.MainG, MainD = i.Tele.MainD })
		for piece, l in autres do
			local ecart = (corps[piece] * l.Ici - corps[l.Parent] * l.Dans).Magnitude
			assert(ecart < 0.03 or piece:match("Foot$") and ecart < 0.35, `{nom}, {x} s : {piece} détaché de {ecart}`)
		end
		local loin = math.max((corps.LeftHand.Position - i.Tele.MainG).Magnitude, (corps.RightHand.Position - i.Tele.MainD).Magnitude)
		assert(loin < 0.45, `{nom}, {x} s : une main à {loin} de la télécommande`)
	end
end
-- Le public : les deux mains restent sur la télécommande, quels que soient le corps, les manches et la respiration du buste.
for nom, e in { Ordinaire = V(1, 1, 1), Petit = V(0.75, 0.7, 0.75), Grand = V(0.85, 1.35, 0.85), Large = V(1.3, 1.1, 1.2) } do
	local autres = {}
	for piece, l in liens do
		autres[piece] = { Parent = l.Parent, Dans = l.Dans * e, Ici = l.Ici * e }
	end
	local g = Posture.gabarit(autres, 0.15 * e.Y)
	local k = Posture.echelle(g)
	local pieds = CFrame.new(40, 12, -70) * CFrame.Angles(0, 2, 0)
	local debout = Posture.poser(g, pieds, { Baisse = 0, Penche = 0, Tour = 0, Site = 0, Lacet = 0, Ecart = 0 }).UpperTorso
	for i = 0, 200 do
		local a = i * 0.37
		local x = Ouverture.tenue(pieds, k, i * 0.1, Vector2.new(math.sin(a), math.cos(a)), Vector2.new(math.cos(a * 3), math.sin(a * 2)))
		local corps = Posture.tenir(g, debout * CFrame.new(0, math.sin(a) * 0.05, 0) * CFrame.Angles(math.sin(a) * 0.04, 0, 0), x.MainG, x.MainD, CFrame.Angles(0, math.sin(a), 0))
		for _, piece in { "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "Head" } do
			local l = autres[piece]
			assert((corps[piece] * l.Ici - corps[l.Parent] * l.Dans).Magnitude < 0.03, `public {nom} : {piece} détaché`)
		end
		local loin = math.max((corps.LeftHand.Position - x.MainG).Magnitude, (corps.RightHand.Position - x.MainD).Magnitude)
		assert(loin < 0.45, `public {nom} : une main à {loin} de la télécommande`)
	end
end
-- Le robot passe : sous la statue et jusqu'à son pilote, sans rien traverser.
for z = 6, 31.5, 0.5 do
	assert(relief:libre(0, math.round(z / Relief.Pas), if z > 20.7 then 0 else 0.9, 2, 1.2, 9), `le robot ne passe pas en z = {z}`)
end
if process.args[1] then
	local lampes = {}
	for k, l in Ouverture.Lampes do
		lampes[k] = { Place = { l.Place.X, l.Place.Y, l.Place.Z }, Vers = l.Vers and { l.Vers.X, l.Vers.Y, l.Vers.Z }, Angle = l.Angle,
			Couleur = { l.Couleur.R, l.Couleur.G, l.Couleur.B }, Portee = l.Portee, Force = l.Force }
	end
	images[1].Projecteurs = lampes
	fs.writeFile(process.args[1], serde.encode("json", images))
	print(`{#images} images`)
end
print(`film : OK ({math.round(reel * 10) / 10} s avec les pauses, main au pire à {math.round(mainMax * 1000) / 1000})`)
