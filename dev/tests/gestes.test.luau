-- Mouvements des armes, épaves et pattes remises. Premier argument : fichier de poses pour tools/modeles/apercu.py.
local roblox = require("@lune/roblox")
local load = require("./lib/load")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local P = "src/shared/Robots/"
local Arachnide, Fiche = load(P .. "Arachnide.luau"), load(P .. "ArachnideFiche.luau")
local Combat, Equilibre, Armes = load(P .. "Combat.luau"), load(P .. "Equilibre.luau"), load(P .. "Armes.luau")
local Demarche, Gestes, Membre, Epave = load(P .. "Demarche.luau"), load(P .. "Gestes.luau"), load(P .. "Membre.luau"), load(P .. "Epave.luau")
local Visee = load(P .. "Visee.luau")
local HAUT = Vector3.new(0, 1, 0)
local images = {}
local function comp(cf) return { cf:GetComponents() } end
local function photo(pose, vise, absentes, racine, arme, autre)
	local pattes = {}
	for i in Arachnide.Pattes do
		local q = pose.Pattes[i]
		pattes[i] = if absentes[i] then { Cote = Arachnide.Pattes[i].Cote, Absente = true }
			else { Cote = Arachnide.Pattes[i].Cote, Cuisse = comp(q.Cuisse), Tibia = comp(q.Tibia), Pince = comp(q.Pince) }
	end
	table.insert(images, { Corps = comp(pose.Corps), Tete = comp(pose.Tete), Tourelle = comp(vise.Tourelle), Canon = comp(vise.Canon), Bras = comp(vise.Bras), Sortie = vise.Sortie, Pattes = pattes, Racine = comp(racine), Arme = arme, Autre = autre })
end
-- Épave tenue : la même que sur les écrans, à la place de l'arme.
local function carcasse(place)
	local texte = "90999099"
	local pose, r = Epave.pose(texte), { Pattes = {} }
	for _, c in { "Corps", "Tete", "Tourelle", "Canon", "Bras" } do r[c] = comp(place * pose[c]) end
	for i, p in Arachnide.Pattes do
		local q = pose.Pattes[i]
		r.Pattes[i] = if q then { Cote = p.Cote, Cuisse = comp(place * q.Cuisse), Tibia = comp(place * q.Tibia), Pince = comp(place * q.Pince) } else { Cote = p.Cote, Absente = true }
	end
	return r
end
local function viseur() return Visee.new({ PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon }, Arachnide.Visee, 0) end

-- 1. Chaque arme : au repos, prête à être lancée, et ses trois coups. Même calcul que `porter` dans AnimationController.
local tous = Equilibre.etat("99999999").Absentes
local racine = CFrame.new(0, 4.2, 0)
local bras = Combat.bras(Equilibre.Pieds, tous, 0, false)
local cote = Vector3.new(if Equilibre.pied(bras).X < 0 then -1 else 1, 0, 0)
local avant = Vector3.new(0, 0, -1)
local function monde(x) return cote * x.X + HAUT * x.Y + avant * x.Z end
local function tenir(pince, dir, fil)
	assert((dir * fil:Dot(dir) - fil).Magnitude > 0.05, "tranchant dans l'axe de l'arme")
	return Membre.repere(pince, dir, fil) * CFrame.new(0, 0, -Membre.Poignee)
end
-- Les deux pinces d'un robot qui en porte un autre, comme `porterADeux`. `lacet` : son regard.
local function aDeux(place, lacet, absentes)
	local droite = Combat.direction(lacet, 0):Cross(HAUT)
	local un, deux = Combat.bras(Equilibre.Pieds, absentes, lacet, false), Combat.bras(Equilibre.Pieds, absentes, lacet, true)
	local gestes, prises = {}, {}
	local sens = if place.RightVector:Dot(droite) < 0 then -1 else 1
	for _, i in if un ~= deux then { un, deux } else { un } do
		local autre = if un == deux then nil elseif i == un then deux else un
		local c = if Equilibre.pied(i):Dot(droite) > (if autre then Equilibre.pied(autre):Dot(droite) else 0) then sens else -sens
		local prise = place * Vector3.new(c * Membre.Epave.Poignee, 0, 0)
		local hanche = racine * (Arachnide.Pattes[i].Hanche - Vector3.new(0, Arachnide.Racine.Hauteur, 0))
		gestes[i], prises[i] = { Cible = Membre.cheville(hanche, prise), Part = 1, Bascule = 1.8, Roule = true }, prise
	end
	return gestes, prises
end
local function ecartPrises(s, prises)
	local pire = 0
	for i, prise in prises do pire = math.max(pire, (s.Pattes[i].Pince * Vector3.new(0, -0.8, 0) - prise).Magnitude) end
	return pire
end
-- Dans toutes les directions du regard, au repos et prêt à lancer, les deux pinces touchent vraiment les turbos.
for _, tenue in { Gestes.repos("Epave"), Gestes.armer("Epave") } do
	local pire = 0
	for degres = 0, 345, 15 do
		local lacet = math.rad(degres)
		local devant = Combat.direction(lacet, 0)
		local function vers(x) return devant:Cross(HAUT) * x.X + HAUT * x.Y + devant * x.Z end
		local place = Membre.repere(racine.Position + vers(tenue.Main), vers(tenue.Dir.Unit), vers(tenue.Fil.Unit))
		local gestes, prises = aDeux(place, lacet, tous)
		local s = Demarche.new(Arachnide, Fiche, racine, function() return 0 end):avancer(racine, 1 / 60, { Absentes = tous, Penche = Vector3.zero, Baisse = 0, Bras = gestes })
		pire = math.max(pire, ecartPrises(s, prises))
	end
	print(`épave tenue : pinces à {math.round(pire * 100) / 100} stud des turbos au pire`)
	assert(pire < 0.6, "les pinces ne touchent pas l'épave")
end
local GENRES = { "Epee", "Marteau", "Hache", "Patte", "Epave" }
for _, genre in GENRES do
	local arme = Armes.Liste[genre]
	assert(arme.Contact < arme.Duree and arme.Duree < arme.Recharge, genre .. " : le mouvement dure plus que la recharge")
	local repos = Gestes.repos(genre)
	local epave = genre == "Epave"
	local cote = if epave then avant:Cross(HAUT) else cote
	local function monde(x) return cote * x.X + HAUT * x.Y + avant * x.Z end
	for rang = 0, 3 do
		local marche, vise = Demarche.new(Arachnide, Fiche, racine, function() return 0 end), viseur()
		local coup = if rang > 0 then Gestes.coup(genre, rang) else nil
		local touche = Gestes.contact(genre)
		local avantCoup, loin, bas = nil, 0, 9
		local images60 = math.ceil(arme.Duree * 60)
		for n = -20, if rang > 0 then images60 else 0 do
			local x = math.clamp(n / images60, 0, 1)
			local tenue = if rang == 0 then (if n > -10 then Gestes.armer(genre) else repos) else repos
			local main, dir, fil = monde(tenue.Main), monde(tenue.Dir.Unit), monde(tenue.Fil.Unit)
			local bond, tour, appui = 0, 0, 0
			if coup and n >= 0 then
				local pose, part = Gestes.pose(coup, x)
				assert(part >= 0 and part <= 1 and pose.Main == pose.Main and pose.Dir == pose.Dir, genre .. " : pose cassée")
				main, dir, fil = main:Lerp(monde(pose.Main), part), dir:Lerp(monde(pose.Dir), part), fil:Lerp(monde(pose.Fil), part)
				bond, tour, appui = Gestes.corps(coup, touche, x)
				if x >= 0.999 then assert(part < 0.01 and bond == 0 and appui == 0 and (tour == 0 or tour > 0.999), genre .. " : ne revient pas au repos") end
			end
			assert(dir.Magnitude > 0.1, genre .. " : l'arme se retourne d'un coup")
			dir = dir.Unit
			local place = if epave then Membre.repere(racine.Position + main, dir, fil) else nil
			local gestes, prises = { [bras] = { Cible = racine.Position + main, Part = 1, Bascule = 1.8, Roule = true } }, {}
			if epave then gestes, prises = aDeux(place, 0, tous) end
			local s = marche:avancer(racine, 1 / 60, { Absentes = tous, Penche = Vector3.zero, Baisse = appui, Bras = gestes })
			local pince = if epave then place.Position else s.Pattes[bras].Pince * Vector3.new(0, -0.8, 0)
			place = place or tenir(pince, dir, fil)
			if epave and n > -20 then assert(ecartPrises(s, prises) < 0.7, `épave, coup {rang}, image {n} : une pince lâche ({ecartPrises(s, prises)})`) end
			local t = CFrame.new(racine.Position + HAUT * bond) * CFrame.Angles(0, tour * 2 * math.pi, 0) * CFrame.new(-racine.Position)
			place = t * place
			local pointe = place * Vector3.new(0, 0, arme.Bout)
			if coup and n >= 0 then
				-- La main va où on lui demande et l'arme avance d'une image à l'autre sans sauter.
				if math.abs(x - touche) < 0.5 / images60 or (n > 0 and x > touche and not avantCoup) then
					avantCoup = avantCoup or pointe
					loin = (racine.Position - pointe).Magnitude
					assert((pince - racine.Position - main).Magnitude < 1.6, `{genre} {rang} : la pince n'y arrive pas ({(pince - racine.Position - main).Magnitude})`)
				end
				bas = math.min(bas, pointe.Y)
			end
			local prend = if rang == 0 then n == -10 or n == 0 else n == math.floor(images60 * coup.Cles[1].T) or n == math.floor(images60 * touche) or n == math.floor(images60 * math.min((touche + coup.Cles[#coup.Cles].T) / 2, 0.45))
			if prend then
				for _, k in { "Corps", "Tete" } do s[k] = (if k == "Tete" then CFrame.new(HAUT * bond) else t) * s[k] end
				for _, q in s.Pattes do q.Cuisse, q.Tibia, q.Pince = t * q.Cuisse, t * q.Tibia, t * q.Pince end
				photo(s, vise:avancer(s.Tete, 0, 0, 1, true), tous, racine, if genre ~= "Patte" and genre ~= "Epave" then { Nom = genre, Place = comp(place) } else nil, if genre == "Epave" then carcasse(place) else nil)
			end
		end
		if rang > 0 then
			print(`{genre} {rang} : pointe à {math.round(loin * 10) / 10} studs au contact, au plus bas à {math.round(bas * 10) / 10}`)
			assert(loin > 8, genre .. " : le coup ne va pas assez loin")
			assert(bas > -2.6, genre .. " : l'arme s'enfonce dans le sol")
		end
	end
end
local armesImages = #images

-- 2. Épave : posée au sol dans chaque position, en un seul morceau, quel que soit le nombre de pattes.
for _, pattes in { "99999999", "90909909", "00090000", "00000000" } do
	for k = 0, 3 do
		local couche = Epave.couche((k + 0.5) / 4)
		local h = Epave.hauteur(couche, pattes)
		assert(h > 0.5 and h < 7.5, `épave à {h} studs du sol`)
		local pose = Epave.pose(pattes)
		local place = CFrame.new(0, h, 0) * couche
		local n = 0
		for i, q in pose.Pattes do
			n += 1
			assert(q.Atteint, "patte de l'épave détendue")
			assert((q.Pince.Position - pose.Corps * Arachnide.Pattes[i].Hanche).Magnitude < 5.5, "patte qui traîne")
			for _, c in { "Cuisse", "Tibia", "Pince" } do q[c] = place * q[c] end
		end
		assert(n == #(pattes:gsub("0", "")), "nombre de pattes")
		for _, c in { "Corps", "Tete", "Tourelle", "Canon", "Bras" } do pose[c] = place * pose[c] end
		if pattes == "99999999" or pattes == "90909909" then photo(pose, pose, Equilibre.etat(pattes).Absentes, CFrame.new(0, 3, 0)) end
	end
end
print("épave : posée à", math.round(Epave.hauteur(Epave.couche(0), "99999999") * 10) / 10, "studs")
assert(Epave.Membres[1] >= 1 and Epave.Membres[2] <= 3, "une à trois pattes tombent")
-- Lancée, elle finit par s'arrêter.
for _, v in { Vector3.new(60, 20, 0), Vector3.new(0, -90, 0) } do
	local rebonds = 0
	while v do
		v = Membre.rebond(Vector3.new(v.X, -math.abs(v.Y) - 5, v.Z), HAUT, true)
		rebonds += 1
		assert(rebonds < 5, "l'épave rebondit sans fin")
	end
end

-- 3. Patte remise : toujours sur une place vide, là où elle aide le plus.
assert(Equilibre.placeVide(tous) == nil, "robot entier")
for masque = 1, 255 do
	local t = {}
	for i = 1, 8 do t[i] = if bit32.btest(masque, bit32.lshift(1, i - 1)) then "0" else "9" end
	local e = Equilibre.etat(table.concat(t))
	local i = Equilibre.placeVide(e.Absentes)
	assert(i and e.Absentes[i], "place déjà prise")
	t[i] = "9"
	local mieux = Equilibre.etat(table.concat(t))
	assert(mieux.Allure > e.Allure and mieux.Stabilite >= e.Stabilite - 1e-6, "la patte remise ne sert à rien")
end
assert(Combat.Remise.Vie > 0 and Combat.Remise.Vie <= Combat.ViePatte)

-- 4. Pouvoirs des armes : forts, mais jamais mortels d'un coup sur un robot neuf.
assert(Armes.Plasma.Corps < Combat.Corps * 0.3 and Armes.Plasma.Portee > 30)
assert(Armes.Seisme.Patte < Combat.ViePatte and Armes.Seisme.RayonLourd > Armes.Seisme.Rayon)
assert(Armes.Tourbillon.Rayon > Combat.PorteeCoup and Armes.Tourbillon.Corps + Combat.DegatsArrachee < Combat.Corps * 0.5)
assert(Combat.ViePatte * Combat.Parade < Combat.ViePatte, "la garde protège du tourbillon")

local sortie = require("@lune/process").args[1]
if sortie then require("@lune/fs").writeFile(sortie, require("@lune/serde").encode("json", images)) end
print(`gestes : OK ({armesImages} images d'armes, {#images} en tout)`)
