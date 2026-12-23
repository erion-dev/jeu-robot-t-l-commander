-- Fait marcher le robot hors de Roblox et vérifie ses pattes.
--   lune run dev/tests/demarche.test.luau [sortie.json]   (json : poses pour tools/modeles/apercu.py)
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local load = require("./lib/load")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local Arachnide = load("src/shared/Robots/Arachnide.luau")
local Fiche = load("src/shared/Robots/ArachnideFiche.luau")
local Demarche = load("src/shared/Robots/Demarche.luau")
local Visee = load("src/shared/Robots/Visee.luau")
local Cinematique = load("src/shared/Robots/Cinematique.luau")

local function sol(p)
	-- Une rampe puis un plateau devant (z négatif), et des bosses.
	return math.clamp((-p.Z - 22) * 0.28, 0, 2.2)
end

-- 1. La cinématique place bien la pince sur le point visé.
for _, patte in Arachnide.Pattes do
	local corps = CFrame.new(3, 1, -2) * CFrame.Angles(0.05, 0.7, -0.04)
	local pied = corps * (Vector3.new(patte.Hanche.X, 0, patte.Hanche.Z)
		+ Vector3.new(math.sin(patte.Azimut), 0, -math.cos(patte.Azimut)) * 3.6)
	local pose = Cinematique.patte(corps, patte.Hanche, Fiche, pied, 0)
	local h, g = Fiche.HancheVersGenou, Fiche.GenouVersCheville
	local genou = pose.Cuisse * Vector3.new(h.X, h.Y, 0)
	local cheville = pose.Tibia * Vector3.new(g.X, g.Y, 0)
	assert((genou - pose.Tibia.Position).Magnitude < 1e-3, `{patte.Nom} : genou décroché`)
	assert((cheville - pose.Pince.Position).Magnitude < 1e-3, `{patte.Nom} : cheville décrochée`)
	assert((cheville - (pied + Vector3.new(0, Fiche.HauteurPince, 0))).Magnitude < 1e-3, `{patte.Nom} : pied raté`)
end

-- Canon : il atteint toutes les directions, du ciel jusque sous le robot.
do
	local v = Visee.new({ PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon }, Arachnide.Visee, 0)
	for lacet = 0, 6 do
		for _, site in { -1.5, -1, -0.5, 0, 0.7, 1.4 } do
			local r
			for _ = 1, 120 do r = v:avancer(CFrame.new(), lacet, site, 1 / 60) end
			local vise = Vector3.new(-math.sin(lacet) * math.cos(site), math.sin(site), -math.cos(lacet) * math.cos(site))
			assert(r.Canon.LookVector:Dot(vise) > 0.998, `canon bloqué : lacet {lacet}, site {site}`)
		end
	end
end

-- 2. Parcours, en marchant puis en courant : arrêt, ligne droite avec rampe, virage serré, marche en crabe, demi-tour sur place, arrêt.
local H = Arachnide.Racine.Hauteur
local erreurVisee = 0
for _, VITE in { Arachnide.Vitesse, Arachnide.Vitesse * Arachnide.Course } do
	local position, lacet, vitesse = Vector3.new(0, H, 0), 0, Vector3.zero
	local marche = Demarche.new(Arachnide, Fiche, CFrame.new(position), sol)
	local visee = Visee.new({ PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon }, Arachnide.Visee, 0)
	local DT = 1 / 60
	local function consigne(t)
		if t < 1 then return Vector3.zero, 0
		elseif t < 4 then return Vector3.new(0, 0, -VITE), 0
		elseif t < 6 then return CFrame.Angles(0, lacet, 0) * Vector3.new(0, 0, -VITE), 1.6
		elseif t < 7.5 then return CFrame.Angles(0, lacet, 0) * Vector3.new(VITE * 0.8, 0, 0), 0
		elseif t < 9 then return Vector3.zero, Arachnide.Rotation
		end
		return Vector3.zero, 0
	end

	local images, ratees, total, minAppui, pas, croise = {}, 0, 0, 8, 0, 0
	local rotation, ecartMax, rate = 0, 0, {}
	local fin
	local proches = {}
	for n = 1, 630 do
		local t = n * DT
		local v, w = consigne(t)
		local dv = v - vitesse
		local maxi = Arachnide.Acceleration * DT
		vitesse = if dv.Magnitude > maxi then vitesse + dv.Unit * maxi else v
		rotation += math.clamp(w - rotation, -12 * DT, 12 * DT)
		lacet += rotation * DT
		position += vitesse * DT
		position = Vector3.new(position.X, H + sol(position), position.Z)
		local s = marche:avancer(CFrame.new(position) * CFrame.Angles(0, lacet, 0), DT)
		pas += #s.Poses
		-- La tourelle vise un cap fixe puis balaie, pendant que le robot et sa tête tournent dessous.
		local cap, site = if t < 1 then 0 else math.sin((t - 1) * 0.9) * 1.3, 0.1 + 0.15 * math.sin(t)
		local v = visee:avancer(s.Tete, cap, site, DT)
		local tir = v.Canon.LookVector
		local vise = Vector3.new(-math.sin(cap) * math.cos(site), math.sin(site), -math.cos(cap) * math.cos(site))
		if t > 0.5 then
			erreurVisee = math.max(erreurVisee, math.deg(math.acos(math.min(1, tir:Dot(vise)))))
		end
		local appui, positions = 0, {}
		for i, pied in marche.pieds do
			total += 1
			if not s.Pattes[i].Atteint then
				ratees += 1
				rate[Arachnide.Pattes[i].Nom] = (rate[Arachnide.Pattes[i].Nom] or 0) + 1
			end
			if not pied.Avance then
				appui += 1
				assert(math.abs(pied.Position.Y - sol(pied.Position)) < 0.02, "pied posé hors du sol")
			end
			local ici = marche:place(i, marche.position, marche.lacet)
			ecartMax = math.max(ecartMax, (Vector3.new(ici.X, 0, ici.Z) - Vector3.new(pied.Position.X, 0, pied.Position.Z)).Magnitude)
			table.insert(positions, pied.Position)
		end
		for i = 1, 8 do for j = i + 1, 8 do
			local d = positions[i] - positions[j]
			if Vector3.new(d.X, 0, d.Z).Magnitude < 0.8 then croise += 1; proches[`{math.floor(t * 4) / 4} s {Arachnide.Pattes[i].Nom}/{Arachnide.Pattes[j].Nom}`] = true end
		end end
		if appui < 3 then print("  appuis", appui, t) end
		minAppui = math.min(minAppui, appui)
		fin = appui
		if n % 3 == 0 then
			local function c(cf) return { cf:GetComponents() } end
			local pattes = {}
			for i, p in s.Pattes do
				pattes[i] = { Cote = Arachnide.Pattes[i].Cote, Cuisse = c(p.Cuisse), Tibia = c(p.Tibia), Pince = c(p.Pince) }
			end
			table.insert(images, { Corps = c(s.Corps), Tete = c(s.Tete), Tourelle = c(v.Tourelle), Canon = c(v.Canon),
				Pattes = pattes, Racine = c(CFrame.new(position)) })
		end
	end
	print(`à {VITE} studs/s, pas : {pas} ; appuis minimum : {minAppui} ; pattes tendues au maximum : {math.round(1000 * ratees / total) / 10} % ; écart max du pied : {math.round(ecartMax * 100) / 100} ; pieds trop proches : {croise}`)
	for nom in proches do print("  proches", nom) end
	for nom, n in rate do print("  tendue", nom, n) end
	if process.args[1] and VITE == Arachnide.Vitesse then
		fs.writeFile(process.args[1], serde.encode("json", images))
	end
	assert(minAppui >= 3, "le robot n'a plus assez d'appuis")
	assert(ratees / total < 0.02, "pattes trop souvent tendues")
	assert(croise == 0, "deux pieds se marchent dessus")
	assert(fin == 8, "le robot ne se pose pas à l'arrêt")
end
-- Au garage, son plateau le fait tourner d'un bloc : aucune patte ne se lève.
do
	local fiche = load("src/shared/Robots/ArachnideFiche.luau")
	local m = Demarche.new(Arachnide, fiche, CFrame.new(3, 4.2, 5), function()
		return 0
	end)
	local s
	for _ = 1, 120 do
		s = m:avancer(CFrame.new(3, 4.2, 5), 1 / 60)
	end
	local avant = (CFrame.new(3, 0, 5):Inverse() * s.Pattes[2].Pince).Position
	for n = 1, 240 do
		local cadre = CFrame.new(3, 4.2, 5) * CFrame.Angles(0, n / 60 * 1.5, 0)
		m:tourner(cadre)
		s = m:avancer(cadre, 1 / 60)
		for _, pied in m.pieds do
			assert(pied.Avance == nil, "une patte se lève sur le plateau")
		end
	end
	local apres = (CFrame.new(3, 0, 5) * CFrame.Angles(0, 6, 0)):Inverse() * s.Pattes[2].Pince
	assert((apres.Position - avant).Magnitude < 0.15, `le robot ne tourne pas d'un bloc : {(apres.Position - avant).Magnitude}`)
end
print(`écart maximum du canon avec la visée : {math.round(erreurVisee * 10) / 10} degrés`)
assert(erreurVisee < 8, "le canon ne suit pas la visée")
print("démarche : OK")
