--[[
	L'entrée du robot dans une arène : à chaque départ de chaque arène, la caméra a la place de tourner, ne saute jamais au milieu d'un plan,
	reste hors des murs et du robot, et finit exactement sur la vue de jeu ; le robot tombe à sa place.
	  lune run dev/tests/entree.test.luau [entree.json] [carte] [départ] [images par seconde]
	entree.json : les images d'une entrée, pour tools/modeles/apercu_carte.py --film.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local load = require("./lib/load")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local Entree = load("src/shared/Film/Entree.luau")
local Regard = load("src/shared/Reglages/Regard.luau")
local Demarche = load("src/shared/Robots/Demarche.luau")
local Visee = load("src/shared/Robots/Visee.luau")
local Arachnide = load("src/shared/Robots/Arachnide.luau")
local Fiche = load("src/shared/Robots/ArachnideFiche.luau")
local Liste = load("src/shared/Cartes/Liste.luau")
local Murs = load("src/shared/Cartes/Murs.luau")

local GRAIN = { Rayon = 0.6, Bas = 0, Haut = 0.6, Bord = 0 } -- la caméra
local SITE = math.rad(-12)
local function lampes(s: any): any
	local liste = {}
	for n, l in Entree.lampes(s) do
		local function v(x: any) return { x.X, x.Y, x.Z } end
		liste[n] = { Place = v(l.Place), Vers = v(l.Vers), Angle = l.Angle, Couleur = { l.Couleur.R, l.Couleur.G, l.Couleur.B }, Portee = l.Portee, Force = l.Force }
	end
	return liste
end
local ips = tonumber(process.args[4]) or 12

for _, nom in Liste.Ordre do
	local c = Liste.Cartes[nom]
	local murs = Murs.nouveau(c)
	local function sonde(de: any, vers: any): number
		local long = vers.Magnitude
		local pas = math.ceil(long / 0.4)
		for n = 0, pas do
			local d = long * n / pas
			local p = de + vers.Unit * d
			if p.Y < 0.4 or (c.Plafond and p.Y > c.Plafond - 0.5) or not murs:libre(p - Vector3.new(0, 0.3, 0), GRAIN) then
				return math.max(d - 0.4, 0)
			end
		end
		return long
	end
	local pire, renverses = 1, 0
	for i, place in c.Departs do
		local depart = place + Vector3.new(0, Arachnide.Racine.Hauteur, 0)
		-- La vue de jeu : derrière le robot, comme ViseeController.
		local _, lacet = depart:ToOrientation()
		local rotation = CFrame.fromOrientation(SITE, lacet, 0)
		local point = Regard.point(place.Position, rotation.LookVector, Regard.Pres)
		local recul = math.max(math.min(sonde(point, rotation.LookVector * -Regard.Pres), Regard.Pres), 5)
		local fin = rotation + point - rotation.LookVector * recul
		local s = Entree.preparer(depart, fin, recul, 70, c.Plafond, c.Eau or c.Lune, sonde)
		for _, x in s.Serre do
			pire = math.min(pire, x)
		end
		renverses += if s.Cote > 0 then 1 else 0
		assert(s.Haut > 10 and (not c.Plafond or s.Haut + 9 <= c.Plafond), `{nom} : il tombe de {s.Haut}`)

		local images = {}
		local marche = Demarche.new(Arachnide, Fiche, depart, function() return place.Position.Y end)
		local visee = Visee.new({
			PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon,
		}, Arachnide.Visee, lacet)
		local dt = 1 / 60
		local avant: any, t, n = nil, 0, 0
		while t < s.Duree do
			local x = Entree.image(s, t)
			local r = x.Robot
			local de = x.Camera.Position
			assert(x.Champ > 40 and x.Champ < 96 and math.abs(x.Camera.LookVector.Magnitude - 1) < 1e-3)
			assert(de.Y > place.Position.Y + 1.2 and (not c.Plafond or de.Y < c.Plafond - 1), `{nom}, départ {i}, {t} s : caméra à {de.Y}`)
			assert(((de - depart.Position) * Vector3.new(1, 0, 1)).Magnitude > 6.4 or t > s.Duree - 1.2, `{nom}, départ {i}, {t} s : caméra dans le robot`)
			assert(r.Cadre.Position.Y >= depart.Position.Y - 1e-3)
			if avant then
				assert((r.Cadre.Position - avant.Robot.Cadre.Position).Magnitude < 1.2, `{t} s : le robot saute`)
				if avant.Plan == x.Plan then
					local pas, tourne = (de - avant.Camera.Position).Magnitude, math.acos(math.clamp(x.Camera.LookVector:Dot(avant.Camera.LookVector), -1, 1))
					assert(pas < 0.95, `{nom}, départ {i}, {t} s : la caméra saute de {pas}`)
					assert(tourne < 0.09, `{nom}, départ {i}, {t} s : la caméra tourne de {math.deg(tourne)}° en une image`)
				end
			end
			-- Rien entre le robot, à sa place, et la caméra (sur la fin, elle ne regarde plus son cœur).
			local coeur = depart.Position + Vector3.new(0, 1, 0)
			if t < s.Duree - 0.7 then
				assert(sonde(coeur, de - coeur) > (de - coeur).Magnitude - 1.1, `{nom}, départ {i}, {t} s : un mur devant la caméra`)
			end
			assert(murs:libre(de - Vector3.new(0, 0.3, 0), GRAIN) or t > s.Duree - 0.1, `{nom}, départ {i}, {t} s : caméra dans un mur {de}`)
			-- Le robot est bien dans l'image, sauf tout en haut de sa chute.
			local vu = x.Camera:PointToObjectSpace(r.Cadre.Position + Vector3.new(0, 1.5, 0))
			assert(vu.Z < 0, `{t} s : robot derrière la caméra`)
			local haut = math.deg(math.atan2(math.abs(vu.Y), -vu.Z)) / (x.Champ / 2)
			assert(haut < 0.8, `{nom}, {t} s : robot hors de l'image ({haut})`)
			avant = x
			if process.args[1] and nom == process.args[2] and i == (tonumber(process.args[3]) or 1) then
				local bras = {}
				for k, g in r.Bras do
					bras[k] = { Cible = r.Cadre * g.Place, Part = g.Part, Bascule = g.Bascule }
				end
				local q = marche:avancer(r.Cadre, dt, { Absentes = {}, Penche = r.Penche, Baisse = r.Baisse, Bras = bras, Vol = r.Vol, Nerf = 12 })
				local cou = Arachnide.PivotTete
				q.Tete *= CFrame.new(cou) * r.Tete * CFrame.new(-cou)
				local v = visee:avancer(q.Tete, lacet + r.Lacet, r.Site, dt)
				if n % math.max(1, math.round(60 / ips)) == 0 then
					local function m(cf: any) return { cf:GetComponents() } end
					local pattes = {}
					for k, y in q.Pattes do
						pattes[k] = { Cote = Arachnide.Pattes[k].Cote, Cuisse = m(y.Cuisse), Tibia = m(y.Tibia), Pince = m(y.Pince), Ouvre = if r.Bras[k] then r.Ouverture * r.Bras[k].Part else 0 }
					end
					-- Le personnage et sa télécommande ne sont pas dans cette scène : loin sous le sol.
					local loin = m(CFrame.new(0, -400, 0))
					local pilote = {}
					for _, y in { "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperArm", "RightLowerArm", "RightHand", "RightUpperLeg", "RightLowerLeg", "RightFoot" } do
						pilote[y] = loin
					end
					table.insert(images, {
						T = t, Plan = x.Plan, Camera = m(x.Camera), Champ = x.Champ, Net = x.Net, Flou = x.Flou, Rangees = { 1, 1, 1, 1, 1 }, Lampes = { x.Lumiere, x.Lumiere }, Suit = { 0, -400, 0 }, Jour = 1, Bandes = x.Bandes,
						Robot = { Corps = m(q.Corps), Tete = m(q.Tete), Tourelle = m(v.Tourelle), Canon = m(v.Canon), Pattes = pattes, Lumiere = r.Lumiere, Voyants = r.Canon, Charge = r.Charge, Vol = r.Vol },
						Pilote = pilote, Tete = false, Tele = { Cadre = loin, Antenne = 0, Bouton = 0, Ecran = 0, MancheG = { 0, 0 }, MancheD = { 0, 0 } },
						Projecteurs = if #images == 0 then lampes(s) else nil,
					})
				end
			end
			t += dt
			n += 1
		end
		-- La dernière image est la vue de jeu : aucune secousse quand le joueur reprend la main.
		local x = Entree.image(s, s.Duree)
		assert((x.Camera.Position - fin.Position).Magnitude < 0.01 and x.Camera.LookVector:Dot(fin.LookVector) > 0.99999 and math.abs(x.Champ - 70) < 0.01, `{nom}, départ {i} : elle finit ailleurs`)
		assert((x.Robot.Cadre.Position - depart.Position).Magnitude < 1e-3 and x.Robot.Baisse == 0 and math.abs(x.Robot.Site) < 0.01 and math.abs(x.Robot.Lacet) < 1e-3 and next(x.Robot.Bras) == nil and x.Bandes == 0)
		if #images > 0 then
			fs.writeFile(process.args[1], serde.encode("json", images))
			print(`{#images} images`)
		end
	end
	if #c.Departs > 0 then
		print(`{nom} : {#c.Departs} entrées ({renverses} de l'autre côté), caméra au plus serré à {math.round(pire * 100)} % de sa distance`)
	end
end
local dernier = 0
for _, e in Entree.Evenements do
	assert(e.A >= dernier and e.A < 3.8, `événement {e.Nom} mal rangé`)
	dernier = e.A
end
print("entree : OK")
