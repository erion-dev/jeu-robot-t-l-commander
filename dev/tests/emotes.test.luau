--[[
	Émotes des robots, jouées par le vrai calcul de marche : les pinces vont où on leur demande, rien n'entre dans le sol, rien ne saute
	d'une image à l'autre, et tout revient au repos.
	  lune run dev/tests/emotes.test.luau [poses.json]     poses.json : quatre images de chaque émote, pour tools/modeles/apercu.py
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local load = require("./lib/load")
local Avatar = require("./lib/avatar")
local Vector2, Vector3, CFrame = roblox.Vector2, roblox.Vector3, roblox.CFrame
local Arachnide, Fiche = load("src/shared/Robots/Arachnide.luau"), load("src/shared/Robots/ArachnideFiche.luau")
local Demarche, Visee = load("src/shared/Robots/Demarche.luau"), load("src/shared/Robots/Visee.luau")
local Emotes, Pilote = load("src/shared/Robots/Emotes.luau"), load("src/shared/Robots/Pilote.luau")
local Posture = load("src/shared/Film/Posture.luau")

local HAUT = Vector3.new(0, 1, 0)
local racine = CFrame.new(0, Arachnide.Racine.Hauteur, 0)
local tous = {}
for i in Arachnide.Pattes do
	tous[i] = false
end
local function comp(c: any): any
	return { c:GetComponents() }
end
local corps = Posture.gabarit(Avatar.liens(Vector3.new(1, 1, 1)), 0.15)

local images = {}
assert(#Emotes.Robots == 8 and #Emotes.Joueurs == 8, "la roue a huit places")
assert(not Emotes.robot("Rien") and not Emotes.robot(3) and not Emotes.robot(nil) and not Emotes.pose("Salut", 0 / 0) and not Emotes.pose("Salut", -1))
for _, e in Emotes.Robots do
	local marche = Demarche.new(Arachnide, Fiche, racine, function()
		return 0
	end)
	local duree = e.Duree or 6
	local n = math.ceil(duree * 60)
	local pire, bas, saut, avant = 0, 9, 0, nil
	local vues = { math.floor(n * 0.15), math.floor(n * 0.35), math.floor(n * 0.58), math.floor(n * 0.8) }
	for i = 0, n - 1 do
		local t = i / 60
		local p = assert(Emotes.pose(e.Cle, t), e.Cle)
		local bras = {}
		for b, g in p.Bras do
			bras[b] = { Cible = racine * g.Place, Part = g.Part, Bascule = g.Bascule }
		end
		local s = marche:avancer(racine, 1 / 60, { Absentes = tous, Penche = p.Penche, Baisse = p.Baisse, Bras = bras })
		local tour = CFrame.new(racine.Position + HAUT * p.Bond) * CFrame.Angles(0, p.Pivote, 0) * CFrame.new(-racine.Position)
		s.Corps = tour * s.Corps
		s.Tete = tour * s.Tete * CFrame.new(Arachnide.PivotTete) * p.Tete * CFrame.new(-Arachnide.PivotTete)
		for b, q in s.Pattes do
			q.Cuisse, q.Tibia, q.Pince = tour * q.Cuisse, tour * q.Tibia, tour * q.Pince
			local bout = (q.Pince * Vector3.new(0, -1.2, 0)).Y
			bas = math.min(bas, bout)
			if p.Bras[b] and p.Bras[b].Part > 0.99 and i > 40 then
				pire = math.max(pire, (tour:Inverse() * q.Pince.Position - racine * p.Bras[b].Place).Magnitude)
			end
			if avant then
				saut = math.max(saut, (q.Pince.Position - avant[b]).Magnitude)
			end
		end
		assert(s.Corps.X == s.Corps.X, `{e.Cle} : pose cassée`)
		avant = {}
		for b, q in s.Pattes do
			avant[b] = q.Pince.Position
		end
		local vue = table.find(vues, i)
		if vue then
			local vise = Visee.new({ PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon }, Arachnide.Visee, 0):avancer(s.Tete, 0, 0, 1, true)
			local im: any = { Racine = comp(racine), Corps = comp(s.Corps), Tete = comp(s.Tete), Tourelle = comp(vise.Tourelle), Canon = comp(vise.Canon), Bras = comp(vise.Bras), Sortie = vise.Sortie, Pattes = {}, Pilote = {} }
			for b, q in s.Pattes do
				im.Pattes[b] = { Cote = Arachnide.Pattes[b].Cote, Cuisse = comp(q.Cuisse), Tibia = comp(q.Tibia), Pince = comp(q.Pince) }
			end
			for nom, place in Pilote.asseoir(corps, s.Corps, { MancheG = Vector2.zero, MancheD = Vector2.zero, Lacet = 0, Site = 0, Penche = 0.05, Roule = 0, Salut = p.Salut, Temps = t }) do
				im.Pilote[nom] = comp(place)
			end
			table.insert(images, im)
		end
	end
	print(`{e.Nom} : pinces à {math.round(pire * 100) / 100} stud au pire, au plus bas à {math.round(bas * 100) / 100}, {math.round(saut * 60)} studs/s au plus`)
	assert(pire < 1.7, `{e.Cle} : une pince n'arrive pas là où elle doit aller`)
	assert(bas > -0.45, `{e.Cle} : une pince entre dans le sol`)
	assert(saut < 1.6, `{e.Cle} : une patte saute de {saut} studs`)
	if e.Duree then
		assert(Emotes.pose(e.Cle, e.Duree) == nil and Emotes.pose(e.Cle, e.Duree - 0.001).Baisse < 0.02, `{e.Cle} : ne revient pas au repos`)
		local fin = Emotes.pose(e.Cle, e.Duree - 0.001)
		assert(fin.Bond < 0.02 and math.abs((fin.Pivote + math.pi) % (2 * math.pi) - math.pi) < 0.02, `{e.Cle} : finit de travers`)
	end
end
if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", images))
end
print("emotes : OK")
