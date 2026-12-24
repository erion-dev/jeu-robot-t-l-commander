--[[
	Le pilote dans son robot : assis sur le siège, les deux mains sur les manches, sans rien qui se détache, quel que soit son corps ;
	puis attrapé par une pince.
	  lune run dev/tests/pilote.test.luau [poses.json]     poses.json : ajoute le pilote aux poses de demarche.test pour apercu.py
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local load = require("./lib/load")
local Vector2, Vector3, CFrame = roblox.Vector2, roblox.Vector3, roblox.CFrame
local Posture = load("src/shared/Film/Posture.luau")
local Pilote = load("src/shared/Robots/Pilote.luau")
local Avatar = require("./lib/avatar")

local V = Vector3.new
local CORPS = { Ordinaire = V(1, 1, 1), Petit = V(0.75, 0.7, 0.75), Grand = V(0.85, 1.35, 0.85), Large = V(1.3, 1.1, 1.2) }

for nom, e in CORPS do
	local liens = Avatar.liens(e)
	local g = Posture.gabarit(liens, 0.15 * e.Y)
	local corps = CFrame.new(40, 12, -70) * CFrame.Angles(0.1, 2, -0.08)
	local pire = 0
	for i = 0, 400 do
		local a = i * 0.37
		local x = {
			MancheG = Vector2.new(math.sin(a), math.cos(a * 1.7)),
			MancheD = Vector2.new(math.cos(a * 3), math.sin(a * 2)),
			Lacet = math.sin(a) * 3,
			Site = math.cos(a),
			Penche = 0.12 * math.sin(a * 2.3),
			Roule = 0.1 * math.sin(a * 1.1),
			Salut = 0,
		}
		local poses = Pilote.asseoir(g, corps, x)
		for piece, l in liens do
			assert(poses[piece], piece)
			local ecart = (poses[piece] * l.Ici - poses[l.Parent] * l.Dans).Magnitude
			assert(ecart < 0.03, `{nom} : {piece} détaché de {ecart}`)
		end
		for _, cote in { -1, 1 } do
			local main = poses[if cote < 0 then "LeftHand" else "RightHand"].Position
			local pousse = if cote < 0 then x.MancheG else x.MancheD
			local but = corps * (CFrame.new(Pilote.Manche.X * cote, Pilote.Manche.Y, Pilote.Manche.Z) * Pilote.manche(pousse) * Pilote.Poignee)
			pire = math.max(pire, (main - but).Magnitude)
			-- Le pied n'entre pas dans le repose-pieds (dessus à 4,9).
			local pied = corps:PointToObjectSpace(poses[if cote < 0 then "LeftFoot" else "RightFoot"].Position)
			assert(pied.Y - 0.15 * e.Y > 4.83, `{nom} : pied à {pied.Y}`)
			local genou = corps:PointToObjectSpace(poses[if cote < 0 then "LeftLowerLeg" else "RightLowerLeg"] * liens.LeftLowerLeg.Ici)
			assert(genou.Y > 5.9 and genou.Z < 4.5, `{nom} : genou en {genou}`)
		end
		-- Un corps ordinaire tient sous la vitre (tools/modeles/modifs.py).
		if nom ~= "Large" then
			for piece, place in poses do
				local p = corps:PointToObjectSpace(place.Position)
				assert(math.abs(p.X) < 2.6 and p.Y < 10.6 and p.Z > 2.1 and p.Z < 5.6, `{nom} : {piece} traverse la vitre, en {p}`)
			end
		end
		local bassin = corps:PointToObjectSpace(poses.LowerTorso.Position)
		assert(math.abs(bassin.X) < 0.05 and bassin.Y > 6 and bassin.Z < 4.6, `{nom} : bassin en {bassin}`)
	end
	print(`{nom} : mains à {math.round(pire * 100) / 100} stud des manches au pire`)
	assert(pire < 0.3, "les mains lâchent les manches")
end
-- Dans une pince : la prise suit tout le regard, sans jamais entrer dans le sol ni dans le robot ; le corps pend d'un seul morceau.
for lacet = 0, 6, 0.5 do
	for site = -1.5, 1.4, 0.1 do
		for _, arme in { false, true } do
			local p = Pilote.tenu(lacet, site, arme)
			assert(p.Y > -1.21 and p.Y < 10, `prise à {p.Y}`)
			assert((p * V(1, 0, 1)).Magnitude > 1.5 and p.Magnitude < 11, `prise en {p}`)
			assert(arme or p:Dot(V(-math.sin(lacet), 0, -math.cos(lacet))) > 1.4, "prise dans le dos")
		end
	end
end
-- La pince va vraiment là, dans toutes les directions ; son captif reste au-dessus du sol. Avec `prise` : en fait des images.
do
	local Arachnide, Fiche = load("src/shared/Robots/Arachnide.luau"), load("src/shared/Robots/ArachnideFiche.luau")
	local Demarche, Visee = load("src/shared/Robots/Demarche.luau"), load("src/shared/Robots/Visee.luau")
	local Combat, Equilibre = load("src/shared/Robots/Combat.luau"), load("src/shared/Robots/Equilibre.luau")
	local g = Posture.gabarit(Avatar.liens(V(1, 1, 1)), 0.15)
	local racine = CFrame.new(0, Arachnide.Racine.Hauteur, 0)
	local tous, images = {}, {}
	for i in Arachnide.Pattes do
		tous[i] = false
	end
	local function comp(c: any): any
		return { c:GetComponents() }
	end
	local pire, bas = 0, 9
	for _, site in { -0.75, 0, 0.6, 1.2 } do
		for lacet = 0, 6, 0.5 do
			for _, arme in { false, true } do
				local bras = Combat.bras(Equilibre.Pieds, tous, lacet, false)
				local but = racine.Position + Pilote.tenu(lacet, site, arme)
				local s = Demarche.new(Arachnide, Fiche, racine, function()
					return 0
				end):avancer(racine, 1 / 60, { Absentes = tous, Penche = Vector3.zero, Baisse = 0, Bras = { [bras] = { Cible = but, Part = 1, Bascule = 1.8, Roule = true } } })
				local prise = s.Pattes[bras].Pince * V(0, -1.25, 0)
				pire = math.max(pire, (prise - but).Magnitude)
				local vers = (racine.Position - prise) * V(1, 0, 1)
				local tronc = CFrame.lookAlong(prise - V(0, 0.55, 0), vers.Unit)
				local poses = Posture.articuler(g, tronc, Pilote.pendre(false, Vector3.zero, lacet, 0.55))
				for nom, place in poses do
					bas = math.min(bas, place.Y)
				end
				if process.args[2] == "prise" and (lacet == 0 or lacet == 1) then
					local vise = Visee.new({ PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon }, Arachnide.Visee, lacet):avancer(s.Tete, lacet, site, 1, true)
					local im: any = { Racine = comp(racine), Sortie = vise.Sortie, Pattes = {}, Pilote = {} }
					for _, nom in { "Corps", "Tete" } do
						im[nom] = comp(s[nom])
					end
					for _, nom in { "Tourelle", "Canon", "Bras" } do
						im[nom] = comp(vise[nom])
					end
					for i, q in s.Pattes do
						im.Pattes[i] = { Cote = Arachnide.Pattes[i].Cote, Cuisse = comp(q.Cuisse), Tibia = comp(q.Tibia), Pince = comp(q.Pince) }
					end
					for nom, place in poses do
						im.Pilote[nom] = comp(place)
					end
					table.insert(images, im)
				end
			end
		end
	end
	print(`captif : pince à {math.round(pire * 100) / 100} stud de sa place au pire, pieds à {math.round(bas * 100) / 100} du sol`)
	assert(pire < 1.9, "la pince n'arrive pas là où elle doit tenir quelqu'un")
	if process.args[2] == "prise" then
		fs.writeFile(process.args[1], serde.encode("json", images))
		print(`{#images} images`)
		return
	end
end
assert(Pilote.tenu(0, 1, false).Y - Pilote.tenu(0, -0.6, false).Y > 6, "il ne monte et ne descend pas assez")
assert(Pilote.saisissable(V(0, -2, -6), 0) and not Pilote.saisissable(V(0, -2, 6), 0) and not Pilote.saisissable(V(5, -2, -6), 0) and not Pilote.saisissable(V(0 / 0, 0, 0), 0))
do
	local liens = Avatar.liens(V(1, 1, 1))
	local g = Posture.gabarit(liens, 0.15)
	for i = 0, 300 do
		local a = i * 0.31
		local v = V(math.sin(a) * 60, math.cos(a * 1.3) * 60, math.sin(a * 0.7) * 60)
		for _, r6 in { false, true } do
			local modele = if r6 then Posture.R6 else g
			local poses = Posture.articuler(modele, CFrame.new(3, 9, 1), Pilote.pendre(r6, v, a, i % 3 / 2))
			for nom, l in modele.Liens do
				local ecart = (poses[nom] * l.Ici - poses[l.Parent] * l.Dans).Magnitude
				assert(ecart < 0.01 and poses[nom].X == poses[nom].X, `{nom} détaché de {ecart}`)
			end
		end
	end
	-- Il traîne derrière le mouvement.
	local avance = Posture.articuler(g, CFrame.identity, Pilote.pendre(false, V(0, 0, -30), 0, 0))
	assert(avance.LeftFoot.Position.Z > 0.5, "ses jambes ne traînent pas derrière")
	local tombe = Posture.articuler(g, CFrame.identity, Pilote.pendre(false, V(0, -40, 0), 0, 0))
	assert(tombe.LeftHand.Position.Y > avance.LeftHand.Position.Y + 1 and tombe.LeftHand.Position.X < -1.2, "ses bras ne se lèvent pas en tombant")
end

-- Vieux personnage à six pièces.
do
	local poses = Pilote.asseoir(Posture.R6, CFrame.identity, { MancheG = Vector2.zero, MancheD = Vector2.zero, Lacet = 0, Site = 0, Penche = 0, Roule = 0, Salut = 0 })
	for _, piece in { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		assert(poses[piece], piece)
	end
	assert(poses["Left Leg"].Position.Z < poses.Torso.Position.Z - 0.4, "ses jambes ne vont pas vers l'avant")
end

if process.args[1] then
	local images = serde.decode("json", fs.readFile(process.args[1]))
	local g = Posture.gabarit(Avatar.liens(V(1, 1, 1)), 0.15)
	local function lire(v: any)
		return CFrame.new(table.unpack(v))
	end
	for i, im in images do
		local a = i * 0.05
		local poses = if process.args[2] == "R6" then Posture.R6 else g
		poses = Pilote.asseoir(poses, lire(im.Corps), { MancheG = Vector2.new(0, 0.8), MancheD = Vector2.new(math.sin(a), 0), Lacet = math.sin(a) * 0.6, Site = 0, Penche = 0.08, Roule = 0, Salut = tonumber(process.args[3] or "") or 0 })
		im.Pilote = {}
		for nom, place in poses do
			im.Pilote[nom] = { place:GetComponents() }
		end
	end
	fs.writeFile(process.args[1], serde.encode("json", images))
end
print("pilote : OK")
