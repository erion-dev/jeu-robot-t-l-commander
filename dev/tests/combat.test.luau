-- Règles du combat : équilibre selon les pattes, cadence, tirs refusés, déplacements de l'IA, marche avec des pattes en moins.
local roblox = require("@lune/roblox")
local load = require("./lib/load")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local P = "src/shared/Robots/"
local Arachnide, Fiche = load(P .. "Arachnide.luau"), load(P .. "ArachnideFiche.luau")
local Combat, Equilibre = load(P .. "Combat.luau"), load(P .. "Equilibre.luau")
local Modifs = load(P .. "Modifs.luau")
local Cerveau, Demarche = load(P .. "Cerveau.luau"), load(P .. "Demarche.luau")

-- 1. Équilibre : intact = parfait ; perdre une patte n'améliore jamais rien ; il penche vers le trou.
local intact = Equilibre.etat("99999999")
assert(intact.Stabilite == 1 and intact.Allure == 1 and intact.Penche.Magnitude < 0.01, "robot intact")
local tombent = {}
for masque = 0, 255 do
	local t = {}
	for i = 1, 8 do t[i] = if bit32.btest(masque, bit32.lshift(1, i - 1)) then "0" else "9" end
	local e = Equilibre.etat(table.concat(t))
	assert(e.Stabilite == e.Stabilite and (e.Allure > 0) == (e.Restantes > 0) and e.Allure <= 1 and e.Penche.Magnitude <= 0.341, "état " .. table.concat(t))
	for i = 1, 8 do
		if t[i] == "9" then
			t[i] = "0"
			local moins = Equilibre.etat(table.concat(t))
			t[i] = "9"
			assert(moins.Stabilite <= e.Stabilite + 1e-6 and moins.Allure < e.Allure, "perdre une patte aide : " .. table.concat(t))
		end
	end
	tombent[8 - e.Restantes] = tombent[8 - e.Restantes] or { 0, 0 }
	tombent[8 - e.Restantes][1] += 1
	if not e.Debout then tombent[8 - e.Restantes][2] += 1 end
end
for i = 1, 8 do
	local e = Equilibre.etat(string.rep("9", i - 1) .. "0" .. string.rep("9", 8 - i))
	assert(e.Penche:Dot(Equilibre.pied(i)) > 0, "penche du mauvais côté")
	assert(e.Debout, "une seule patte en moins ne doit pas le coucher")
	if i == 1 or i == 5 then print(`une patte en moins ({Arachnide.Pattes[i].Nom}) : stabilité {math.round(e.Stabilite * 100)} %, allure {math.round(e.Allure * 100)} %`) end
end
for n = 0, 8 do print(`{n} pattes en moins : à terre dans {tombent[n][2]} cas sur {tombent[n][1]}`) end

-- 2. Jauge : intacte, elle ne descend pas ; bancal et à fond, elle se vide, et remonte à l'arrêt.
assert(Equilibre.jauge(50, 1, 1.5, 1) > 50)
assert(Equilibre.jauge(50, 0.1, 1, 1) < 50)
assert(Equilibre.jauge(50, 0.1, 0, 1) > 50)

-- 3. Cadence et tirs refusés.
for nom, canon in Modifs.Canons do
	local tirs, prochain = 0, 0
	for i = 0, 6000 do
		local n = Combat.recharger(i / 100, prochain, canon.Recharge)
		if n then prochain = n; tirs += 1 end
	end
	assert(tirs <= 60 / canon.Recharge + 2, `trop de tirs : {tirs}`)
end
local r = Vector3.new(10, 4, 5)
assert(Combat.valider(r, "x", Vector3.new(0, 0, 1)) == nil)
assert(Combat.valider(r, r, Vector3.new(0 / 0, 0, 1)) == nil)
assert(Combat.valider(r, r, Vector3.zero) == nil)
local o, d = Combat.valider(r, Vector3.new(900, 0, 0), Vector3.new(0, 0, 9))
assert((o - r).Magnitude < 10 and math.abs(d.Magnitude - 1) < 1e-4, "départ du tir non corrigé")
assert(Combat.texte({ 40, 1, 0, 20, 40, 40, 40, 40 }) == "91059999", Combat.texte({ 40, 1, 0, 20, 40, 40, 40, 40 }))

-- 3 bis. La pince choisie est du bon côté, existe encore, et alterne.
local tous = Equilibre.etat("99999999").Absentes
for k = 0, 15 do
	local a = k * math.pi / 8
	local un, deux = Combat.bras(Equilibre.Pieds, tous, a, false), Combat.bras(Equilibre.Pieds, tous, a, true)
	assert(un ~= deux and Equilibre.pied(un).Unit:Dot(Combat.direction(a, 0)) > 0.8, "mauvaise pince")
end
assert(Combat.bras(Equilibre.Pieds, Equilibre.etat("00000009").Absentes, 0, true) == 8)
assert(Combat.bras(Equilibre.Pieds, Equilibre.etat("00000000").Absentes, 0, false) == nil)
-- Un outil frappe d'où il est placé, mais ne saisit jamais ; sans pince, on ne saisit rien.
do
	local outils = Modifs.outils(Modifs.lire("Marteau,Scie"))
	assert(outils == "MSPPPPPP" and Modifs.outil(outils, 1) == "Marteau" and Modifs.outil(outils, 2) == "Scie" and Modifs.outil(outils, 3) == nil)
	for k = 0, 15 do
		local a = k * math.pi / 8
		for _, alterne in { false, true } do
			local prise = Combat.bras(Equilibre.Pieds, tous, a, alterne, outils, true)
			assert(prise > 2, "un outil qui saisit")
			local coup = Combat.bras(Equilibre.Pieds, tous, a, alterne, outils)
			assert(Equilibre.pied(coup).Unit:Dot(Combat.direction(a, 0)) > 0.3, "un outil frappe dans son dos")
		end
	end
	local un, deux = Combat.bras(Equilibre.Pieds, tous, 0, false, outils), Combat.bras(Equilibre.Pieds, tous, 0, true, outils)
	assert(un <= 2 and deux <= 2 and un ~= deux, "devant, les deux outils alternent")
	assert(Combat.bras(Equilibre.Pieds, Equilibre.etat("99000000").Absentes, 0, false, outils, true) == nil)
	assert(Modifs.changer(outils, 5, "Poing") == "MSPPGPPP" and Modifs.changer(outils, 1, nil) == "PSPPPPPP")
end
-- Équipement : tout ce qui n'existe pas revient au choix d'origine ; écrire puis lire ne perd rien.
do
	local function alea() return math.random() end
	assert(Modifs.ecrire(Modifs.lire(nil)) == Modifs.ecrire(Modifs.Defaut) and Modifs.ecrire(Modifs.lire("x,,Laser,1;2")) == Modifs.ecrire(Modifs.Defaut))
	assert(Modifs.ecrire(Modifs.lire(("Marteau,"):rep(90))) == Modifs.ecrire(Modifs.Defaut), "texte trop long")
	local vus = {}
	for i = 1, 400 do
		local texte = Modifs.ecrire(Modifs.hasard(i % 5 / 4, alea))
		assert(Modifs.ecrire(Modifs.lire(texte)) == texte, texte)
		for _, mot in texte:split(",") do vus[mot] = true end
	end
	for _, x in Modifs.Emplacements do
		for _, nom in x.Choix do assert(vus[nom], `{nom} jamais tiré`) end
	end
	-- Chaque pièce a un défaut, et aucune n'arrache une patte ou ne tue en un coup.
	for nom, o in Modifs.Outils do
		local dps = o.Force / o.Recharge
		assert(dps >= 0.6 and dps < 1.35 and o.Patte / o.Recharge < 1.65, `{nom} trop fort ou trop faible : {dps}`)
		assert(Combat.Coup.Patte * o.Patte * 1.35 < Combat.ViePatte and Combat.Coup.Tete * o.Force * Combat.Lourd * 1.35 * Combat.TeteExposee < Combat.Tete, `{nom} en un coup`)
	end
	for nom, c in Modifs.Canons do
		local salve = c.Coups * c.Force
		print(`canon {nom} : salve {math.round(salve / (Modifs.Canons.Standard.Coups) * 100)} %, par seconde {math.round(salve / c.Recharge / (Modifs.Canons.Standard.Coups / Modifs.Canons.Standard.Recharge) * 100)} %`)
	end
end
assert(Equilibre.plusProche(CFrame.new(20, 4.2, 0), tous, Vector3.new(0, 4.2, 0)) ~= nil)
assert((2 + Combat.Lourd) * Combat.Coup.Patte >= Combat.ViePatte, "une série doit arracher une patte")
-- Zones visées : ce que l'IA choisit est bien ce qu'elle touche ; regarder plus haut vise plus haut.
for distance = 6, 12 do
	for _, zone in { "Tete", "Corps", "Patte" } do
		assert(Combat.zone(Combat.site(zone, distance), distance) == zone, `{zone} à {distance} studs`)
	end
	assert(Combat.zone(0, distance) == "Tete" and Combat.zone(-1.2, distance) == "Patte")
end
-- Le même point regardé donne la même zone, de l'œil du robot ou de derrière.
for zone, hauteur in { Tete = 7.6, Corps = 5, Patte = 1.5 } do
	local cible = Vector3.new(0, 4.2, -10)
	for _, depart in { Vector3.new(0, 7.4, 1.6), Vector3.new(0, 16, 20) } do
		local regard = (Vector3.new(0, hauteur, -10) - depart).Unit
		assert(Combat.zone(Combat.siteRegarde(depart, regard, 0, cible, 10), 10) == zone, `regard vers {zone}`)
	end
end
-- Bouclier : une demi-douzaine de coups le brise, il se recharge hors de la garde, et brisé il ne revient pas tout de suite.
do
	local x = Combat.Bouclier
	local b, t, coups = Combat.bouclier(), 0, 0
	repeat
		coups += 1
		t += 0.8
		Combat.rechargerBouclier(b, true, t, 0.8)
	until Combat.userBouclier(b, Combat.Coup.Corps * (if coups % 3 == 0 then Combat.Lourd else 1), t)
	assert(coups >= 4 and coups <= 7, `bouclier brisé en {coups} coups`)
	assert(b.Vie == 0 and b.Casse and not Combat.userBouclier(b, 50, t), "un bouclier brisé ne se brise pas deux fois")
	local brise, retour, plein = t, nil, nil
	while not plein do
		t += 0.1
		Combat.rechargerBouclier(b, false, t, 0.1)
		if t - brise < x.Etourdi - 0.05 then assert(b.Vie == 0, "il se recharge pendant qu'il est sonné") end
		if not b.Casse and not retour then retour = t - brise end
		if b.Vie >= x.Vie then plein = t - brise end
	end
	assert(retour > x.Etourdi + 1 and retour < 8 and plein < 13, `retour {retour}, plein {plein}`)
	b.Vie, b.Coup = 50, t
	Combat.rechargerBouclier(b, false, t + x.Pause - 0.1, 0.1)
	assert(b.Vie == 50, "il se recharge en plein combat")
	Combat.rechargerBouclier(b, true, t + 9, 0.1)
	assert(b.Vie == 50, "il se recharge en garde")
	assert(Combat.userBouclier(Combat.bouclier(), 1e3, 0), "la grenade doit le briser")
	assert(not Combat.userBouclier(Combat.bouclier(), Modifs.Canons.Standard.Coups * Combat.Rafale.Degats.Patte, 0), "une seule salve ne doit pas le briser")
	print(`bouclier : brisé en {coups} coups ; relevable après {math.round(retour * 10) / 10} s, plein après {math.round(plein * 10) / 10} s`)
end
-- Pince tendue : elle attrape une patte devant, jamais derrière ni de trop loin, et choisit la patte visée.
do
	local entier = Equilibre.etat(nil).Absentes
	local moi = Vector3.new(0, 4.2, 0)
	for _, d in { 7, 10, 13, 15 } do
		assert(Equilibre.saisissable(CFrame.new(0, 4.2, -d), entier, moi, 0), `rien à saisir à {d} studs`)
		assert(not Equilibre.saisissable(CFrame.new(0, 4.2, d + 5), entier, moi, 0), "saisie dans le dos")
	end
	assert(not Equilibre.saisissable(CFrame.new(0, 4.2, -20), entier, moi, 0), "saisie de trop loin")
	local a = Equilibre.saisissable(CFrame.new(0, 4.2, -13), entier, moi, 0.25)
	local b = Equilibre.saisissable(CFrame.new(0, 4.2, -13), entier, moi, -0.25)
	assert(a and b and a ~= b, "la visée ne choisit pas la patte")
end
-- Niveaux de l'IA : chacun est plus dur que le précédent, et respecte les recharges communes.
do
	local niveaux = load(P .. "Difficultes.luau")
	for i, n in niveaux do
		assert(n.Tir * 0.8 > 0 and n.Coup > 0 and n.Allure <= 1 and n.Pause >= n.Charge, n.Nom)
		local a = niveaux[i - 1]
		assert(not a or (n.Tir < a.Tir and n.Coup < a.Coup and n.Prise < a.Prise and n.Garde > a.Garde and n.Erreur < a.Erreur and n.Force > a.Force), `{n.Nom} pas plus dur`)
	end
end
-- Turbos : saut simple, double saut, vol limité, plafond, plein refait, élan limité ; la hauteur suit la physique du jeu.
for turbos, reglage in Modifs.Turbos do
	local Turbo = load(P .. "Turbo.luau")
	local ORIGINE = turbos == "Standard"
	-- `encore` : appuie de nouveau dès que le robot redescend à cette vitesse.
	local function vol(tenu: boolean, encore: number?): (number, number, any)
		local t, h, temps, haut = Turbo.nouveau(reglage), 0, 0, 0
		assert(Turbo.sauter(t), "saut refusé")
		repeat
			local vy = Turbo.avancer(t, 1 / 60, tenu, h, 100)
			h = math.max(0, h + (vy or 0) / 60)
			haut = math.max(haut, h)
			if encore and t.Air and t.Carburant < (if tenu then 0.01 else 2) and t.VY <= encore then
				assert(Turbo.sauter(t) and not Turbo.sauter(t), "un seul double saut")
				encore = nil
			end
			temps += 1 / 60
			assert(temps < 20, "ne retombe jamais")
		until not t.Air
		return haut, temps, t
	end
	local h1, t1 = vol(false)
	local h2, t2, etat = vol(true)
	print(`{turbos} : saut {math.round(h1 * 10) / 10} studs, {math.round(t1 * 10) / 10} s ; en volant : {math.round(h2 * 10) / 10} studs, {math.round(t2 * 10) / 10} s`)
	assert(h1 > 4 and h1 < (if ORIGINE then 7 else 12) and t1 < 1.8 and h2 <= math.max(reglage.Plafond, h1) + 1.5 and h2 > 9 and t2 > reglage.Vol and t2 < reglage.Vol + 2)
	local h3, t3, apres = vol(false, 0)
	local h4, t4 = vol(true, -12)
	print(`double saut : {math.round(h3 * 10) / 10} studs ; après un vol complet : {math.round(h4 * 10) / 10} studs, {math.round(t4 * 10) / 10} s`)
	assert(h3 > Combat.ChuteMin + 1 and h3 < 24, "le double saut doit suffire pour écraser")
	assert(h4 < reglage.Plafond + (reglage.Saut ^ 2) / (2 * Turbo.Pesanteur) + 2 and h4 < 30 and t4 < reglage.Vol + 3, "le serveur prendrait ce vol pour de la triche")
	assert(not apres.Double and Turbo.sauter(apres) and Turbo.sauter(apres), "double saut pas rendu au sol")
	assert(etat.Carburant < 0.05, "carburant pas vidé")
	for _ = 1, 60 * reglage.Plein do Turbo.avancer(etat, 1 / 60, true, 0, 100) end
	assert(etat.Carburant > 0.99 and not etat.Air, "plein pas refait")
	local avant = Vector3.new(0, 0, -1)
	assert(Turbo.dash(etat, avant) and not Turbo.dash(etat, avant), "élan sans repos")
	-- Sous l'eau, et plus encore sur la Lune : plus haut, plus lent, mais il redescend toujours bien avant que le serveur le croie tricheur.
	for _, x in { { "Eau", "sous l'eau", Combat.ChuteEau, 8, 70 }, { "Lune", "sur la Lune", Combat.ChuteLune, 12, 100 } } do -- RobotService : VOL_MAX + VOL_EAU, VOL_LUNE
		local lieu, nomLieu, chute, plus, bout = x[1], x[2], x[3], x[4], x[5]
		local p, h, haut, t = Turbo.nouveau(reglage), 0, 0, 0
		p[lieu] = true
		Turbo.sauter(p)
		repeat
			if p.VY < 2 and not p.Double then
				Turbo.sauter(p)
			end
			t += 1 / 60
			h = math.max(0, h + (Turbo.avancer(p, 1 / 60, true, h, 100) or 0) / 60)
			haut = math.max(haut, h)
		until not p.Air
		print(`{nomLieu} : {math.round(haut * 10) / 10} studs de haut, {math.round(t * 10) / 10} s de vol`)
		assert(haut > 2 * h3 and haut < bout and t > reglage.Vol + 1 and t < reglage.Vol + plus, `vol {nomLieu}`)
		local seul = (reglage.Saut * Turbo[lieu].Saut) ^ 2 / (2 * Turbo.Pesanteur * Turbo[lieu].Pesanteur)
		assert(seul > 2.8 * h1, `un seul saut {nomLieu}`)
		assert((reglage.Saut < 30) == (Combat.ecrasement(seul * chute) == nil), `un saut ordinaire n'écrase pas, même {nomLieu}`)
	end
	-- Un plafond juste au-dessus : il monte jusque-là, pas plus haut, et retombe.
	do
		local p, h = Turbo.nouveau(reglage), 0
		Turbo.sauter(p)
		for _ = 1, 400 do
			h = math.max(0, h + (Turbo.avancer(p, 1 / 60, true, h, 5 - h) or 0) / 60)
			assert(h < 5.01, `à travers le plafond : {h}`)
		end
	end
	-- Posé sur un robot : il finit par en repartir.
	local t = Turbo.nouveau(reglage)
	Turbo.sauter(t)
	local reparti = false
	for _ = 1, 200 do
		local _, coince = Turbo.avancer(t, 1 / 60, false, 3.2, 100, 0.1)
		reparti = reparti or coince
	end
	assert(reparti, "reste coincé sur un robot")
	-- Écraser : plus haut fait plus mal, un petit pas ne fait rien, une chute ne tue pas d'un coup.
	assert((Combat.ecrasement(h1 + 1) == nil) == (turbos ~= "Verins") and Combat.ecrasement(h2) > Combat.ecrasement(Combat.ChuteMin), "écrasement")
	assert(Combat.ecrasement(99) * Combat.Direct.Tete * 1.35 * Combat.TeteExposee < Combat.Tete, "écrasement mortel d'un coup")
end
-- Laser : nombre de coups et durée exacts, même si l'écran rame ou si on en demande trop.
do
	for nom, canon in Modifs.Canons do
	for _, mode in { "Rafale", "Continu" } do
		local c = if mode == "Continu" then { Coups = Combat.Continu.Coups, Force = canon.Rayon } else canon
		for _, dt in { 1 / 240, 1 / 60, 1 / 15 } do
			local s, coups, fin = Combat.salve(mode, 10, canon), 0, 0
			for i = 0, 5 / dt do
				local maintenant = 10 + i * dt
				if Combat.coupSuivant(s, maintenant, 0) then
					assert(maintenant >= 10 + Combat.Chauffe, "tire avant la fin de la chauffe")
					coups += 1
					fin = maintenant
				end
			end
			assert(coups == c.Coups and fin <= s.Fin + 0.2, `{mode} : {coups} coups`)
		end
		for zone, d in Combat[mode].Degats do
			d *= c.Force
			if nom == "Standard" then print(`{mode} sur {zone} : {math.round(d * c.Coups * 10) / 10} si tout touche`) end
			assert(d * c.Coups * 1.35 * (if zone == "Vitre" then 1 else Combat.TeteExposee) < 100, `une salve tue : {nom} sur {zone}`)
		end
	end
	end
end
-- En vol : aucune jambe tendue ou cassée, puis tous les pieds se reposent au sol.
do
	local m = Demarche.new(Arachnide, Fiche, CFrame.new(0, 4.2, 0), function() return 0 end)
	local s
	for i = 1, 240 do
		local h = if i <= 120 then 9 * math.sin(math.pi * i / 120) else 0
		s = m:avancer(CFrame.new(0, 4.2 + h, -i * 0.15), 1 / 60, { Absentes = tous, Penche = Vector3.zero, Baisse = 0, Vol = i < 118 and i > 3 })
		assert(s.Corps.Position.Magnitude < 100, "corps cassé en vol")
		if i > 20 and i < 110 then
			assert(math.abs(s.Corps.Position.Y - h) < 1.5, `corps décalé en vol : {s.Corps.Position.Y} pour {h}`)
			for k, pied in m.pieds do
				assert(s.Pattes[k].Atteint, "patte tendue en vol")
				assert(pied.Position.Y > h - 1.5, "pied qui traîne")
			end
		end
	end
	for _ = 1, 60 do m:avancer(CFrame.new(0, 4.2, -36), 1 / 60, { Absentes = tous, Penche = Vector3.zero, Baisse = 0, Vol = false }) end
	for _, pied in m.pieds do assert(math.abs(pied.Position.Y) < 0.02 and not pied.Avance, "pied pas reposé") end
end
-- Les pattes ne se traversent pas : ni les deux bras en garde, ni celles de deux robots proches.
do
	local function seg(p1, q1, p2, q2)
		local best = 1e9
		for a = 0, 10 do local p = p1:Lerp(q1, a / 10)
			local d = q2 - p2; local t = math.clamp((p - p2):Dot(d) / d:Dot(d), 0, 1)
			best = math.min(best, (p2 + d * t - p).Magnitude) end
		return best
	end
	local function segments(p) return { { p.Cuisse.Position, p.Tibia.Position }, { p.Tibia.Position, p.Pince.Position }, { p.Pince.Position, p.Pince * Vector3.new(0, -1.1, 0) } } end
	local function mini(a, b) local m = 1e9 for i, x in segments(a) do for j, y in segments(b) do m = math.min(m, seg(x[1], x[2], y[1], y[2])) end end return m end
	local function marche(cf, repete, blessures)
		local m, s = Demarche.new(Arachnide, Fiche, cf, function() return 0 end), nil
		for _ = 1, repete do s = m:avancer(cf, 1 / 60, blessures) end
		return s
	end
	local pire = 9
	for k = 0, 11 do
		local lacet = k * math.pi / 6
		local av = Combat.direction(lacet, 0)
		local dr = Vector3.new(-av.Z, 0, av.X)
		local a, b = Combat.bras(Equilibre.Pieds, tous, lacet, false), Combat.bras(Equilibre.Pieds, tous, lacet, true)
		if Equilibre.pied(a):Dot(dr) < Equilibre.pied(b):Dot(dr) then a, b = b, a end
		for n = 0, 8 do
			local replie, leve = (n % 3) / 2, math.floor(n / 3) / 2
			-- Mêmes valeurs que `gestes` dans AnimationController.
			local devant, ecart, haut = 6 - 2 * replie, 2.4 - 0.2 * replie, 3 + 2.2 * replie
			devant, ecart, haut = devant + (3.4 - devant) * leve, ecart + (2.2 - ecart) * leve, haut + (6 - haut) * leve
			local c = Vector3.new(0, 4.2 + haut, 0) + av * devant
			local s = marche(CFrame.new(0, 4.2, 0), 20, { Absentes = tous, Penche = Vector3.zero, Baisse = 0, Bras = { [a] = { Cible = c + dr * ecart, Part = 1 }, [b] = { Cible = c - dr * ecart, Part = 1 } } })
			pire = math.min(pire, mini(s.Pattes[a], s.Pattes[b]))
			for i = 1, 8 do if i ~= a and i ~= b then pire = math.min(pire, mini(s.Pattes[a], s.Pattes[i]), mini(s.Pattes[b], s.Pattes[i])) end end
		end
	end
	print(`garde : plus petit écart entre pattes {math.round(pire * 100) / 100}`)
	assert(pire > 0.95, "les bras se traversent en garde")
	for _, distance in { 8.5, 9.5, 12 } do
		for k = 0, 3 do
			local ca, cb = CFrame.new(0, 4.2, 0), CFrame.new(0, 4.2, -distance) * CFrame.Angles(0, k * 0.8 + 0.2, 0)
			local sa = marche(ca, 100, { Absentes = tous, Penche = Vector3.zero, Baisse = 0, Voisins = { cb.Position } })
			local sb = marche(cb, 100, { Absentes = tous, Penche = Vector3.zero, Baisse = 0, Voisins = { ca.Position } })
			for i = 1, 8 do for j = 1, 8 do assert(mini(sa.Pattes[i], sb.Pattes[j]) > 0.6, `pattes mêlées à {distance} studs`) end end
		end
	end
end
-- Garde : de face oui, dans le dos non.
assert(Combat.pare(Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)))
assert(not Combat.pare(Vector3.new(0, 0, -1), Vector3.new(0, 0, -1)))
-- Garde haute : ce qui tombe du ciel en plus du devant ; garde de face : pas un écrasement.
assert(Combat.pare(Vector3.new(0, 0, -1), Vector3.new(0, -1, 0), true) and Combat.pare(Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), true))
assert(Combat.pare(Vector3.new(0, 0, -1), Vector3.new(0.95, -0.1, 0.3)) and not Combat.pare(Vector3.new(0, 0, -1), Vector3.new(0.9, 0, -0.4), true), "garde de côté")
assert(not Combat.pare(Vector3.new(0, 0, -1), Vector3.new(0, -1, 0)) and Combat.gardeHaute(0.8) and not Combat.gardeHaute(0.1))
-- Un coup tendu à 7,8 studs, à la hauteur affichée par AnimationController, est bien à portée de la patte.
do
	local m = Demarche.new(Arachnide, Fiche, CFrame.new(0, 4.2, 0), function() return 0 end)
	local cible = Vector3.new(0, 5.6, -7.8)
	local i = Combat.bras(Equilibre.Pieds, tous, 0, false)
	local s
	for _ = 1, 30 do s = m:avancer(CFrame.new(0, 4.2, 0), 1 / 60, { Absentes = tous, Penche = Vector3.new(0, 0, -0.2), Baisse = 0, Bras = { [i] = { Cible = cible, Part = 1 } } }) end
	print(`coup : pince à {math.round((s.Pattes[i].Pince.Position - cible).Magnitude * 100) / 100} stud de la cible`)
	assert((s.Pattes[i].Pince.Position - cible).Magnitude < 1.2, "coup trop court")
end

-- 4. IA : une minute contre une cible qui tourne, plusieurs tirages ; reste dans l'arène, bouge (les obstacles sont dans cartes.test).
local pires, dmin, sommeD, nD = 0, 1e9, 0, 0
for graine = 1, 12 do
	local rng = graine * 7919
	local function alea() rng = (rng * 16807) % 2147483647; return rng / 2147483647 end
	local moi = CFrame.Angles(0, graine, 0) * Vector3.new(0, 0, 44)
	local c, v, trajet = Cerveau.nouveau(0, alea), Vector3.zero, 0
	local arrache = false
	for i = 1, 3600 do
		local t = i / 60
		local cible = if graine % 3 == 0 then Vector3.new(0, 7, 0) else CFrame.Angles(0, t * 0.15 * (graine % 2 * 2 - 1), 0) * Vector3.new(0, 4, 40)
		local voulu = Cerveau.decider(c, moi, cible, t, alea)
		assert(voulu.Magnitude <= 1.001)
		v = v:Lerp(voulu * 11, 0.15)
		moi += v / 60
		trajet += v.Magnitude / 60
		pires = math.max(pires, moi.Magnitude)
		local dist = Vector3.new(cible.X - moi.X, 0, cible.Z - moi.Z).Magnitude
		dmin = math.min(dmin, dist); sommeD += dist; nD += 1
		if dist < 15 then arrache = true end
	end
	assert(trajet > 250, `IA trop immobile ({trajet} studs, tirage {graine})`)
	assert(graine % 3 == 0 or arrache, `l'IA ne vient jamais au contact (tirage {graine})`)
end
print(`IA : rayon max {math.round(pires)}, distance moyenne {math.round(sommeD / nD)}`)
assert(pires < 58, "l'IA sort de l'arène")

local images = {} -- poses pour tools/modeles/apercu.py (premier argument : fichier json)
-- 5. Marche blessée : aucun calcul cassé, corps au-dessus du sol, le côté blessé est plus bas.
for _, texte in { "90999999", "00999999", "90909999", "00009999", "99990000", "90000000", "00000000" } do
	local e = Equilibre.etat(texte)
	local z = 40
	local m = Demarche.new(Arachnide, Fiche, CFrame.new(0, 4.2, 40), function() return 0 end)
	for i = 1, 300 do
		z -= 11 * e.Allure / 60
		local s = m:avancer(CFrame.new(0, 4.2, z), 1 / 60, { Absentes = e.Absentes, Penche = e.Penche, Baisse = if e.Debout then 0 else 1.7 })
		assert(s.Corps.Position.Magnitude < 1e4 and math.abs(s.Corps.Position.Y) < 2.5, "corps cassé " .. texte)
	end
	local pose = m:avancer(CFrame.new(0, 4.2, z), 1 / 60, { Absentes = e.Absentes, Penche = e.Penche, Baisse = if e.Debout then 0 else 1.7 })
	local haut = pose.Corps.UpVector
	local function comp(cf) return { cf:GetComponents() } end
	local visee = load(P .. "Visee.luau").new({ PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon }, Arachnide.Visee, 0)
	local v
	for _ = 1, 60 do v = visee:avancer(pose.Tete, 0.5, 0.05, 1 / 60) end
	local pattes = {}
	for i, p in pose.Pattes do
		pattes[i] = { Cote = Arachnide.Pattes[i].Cote, Cuisse = comp(p.Cuisse), Tibia = comp(p.Tibia), Pince = comp(p.Pince), Absente = e.Absentes[i] }
	end
	table.insert(images, { Corps = comp(pose.Corps), Tete = comp(pose.Tete), Tourelle = comp(v.Tourelle), Canon = comp(v.Canon),
		Pattes = pattes, Racine = comp(CFrame.new(0, 4.2, z)) })
	if e.Penche.Magnitude > 0.05 then
		assert(Vector3.new(haut.X, 0, haut.Z):Dot(e.Penche) > 0, "penche du mauvais côté " .. texte)
	end
	print(`{texte} : penche de {math.round(math.deg(math.acos(math.min(1, haut.Y))))} degrés, allure {math.round(e.Allure * 100)} %, {if e.Debout then "debout" else "à terre"}`)
end

-- 6. Patte arrachée : la même longueur que sur le robot, poignée derrière ; lancer, rebond et visée de l'IA.
local Membre = load(P .. "Membre.luau")
local seg = Membre.segments(Fiche)
local function bout(cf, v) return cf * Vector3.new(v.X, v.Y, 0) end
assert((bout(seg.Cuisse, Fiche.HancheVersGenou) - seg.Tibia.Position).Magnitude < 1e-3, "genou déboîté")
assert((bout(seg.Tibia, Fiche.GenouVersCheville) - seg.Pince.Position).Magnitude < 1e-3, "cheville déboîtée")
assert(seg.Cuisse.Position.Z > 2 and seg.Pince.Position.Z < -1.5, "patte à l'envers")
local d0 = Vector3.new(0, 7, 0)
for _, but in { Vector3.new(0, 4, -20), Vector3.new(30, 4, 30), Vector3.new(0, 12, 44) } do
	local v = Membre.viser(d0, but)
	local t = (but - d0).Magnitude / Membre.Vitesse
	assert((Membre.vol(d0, v, t) - but).Magnitude < 0.01, "l'IA rate une cible immobile")
end
-- Le joueur vise tout droit une cible à 12, 25 et 40 studs : l'écart reste plus petit qu'un robot.
for _, loin in { 12, 25, 40 } do
	local p = Membre.vol(d0, Combat.direction(0, Membre.Lever) * Membre.Vitesse, loin / Membre.Vitesse)
	assert(math.abs(p.Y - d0.Y) < 2, `lancer trop court à {loin} studs : {p.Y - d0.Y}`)
end
-- Lâchée n'importe comment, elle finit toujours par s'arrêter au sol.
for _, v in { Vector3.new(0, -90, 0), Vector3.new(60, 20, 0), Vector3.new(0, 20, 15) } do
	local vitesse, rebonds = v, 0
	while vitesse do
		vitesse = Membre.rebond(Vector3.new(vitesse.X, -math.abs(vitesse.Y) - 5, vitesse.Z), Vector3.new(0, 1, 0))
		rebonds += 1
		assert(rebonds < 8, "elle rebondit sans fin")
	end
end
assert(Combat.Charge.Portee > 9.5, "on ne pourrait pas percuter : les robots s'arrêtent à 9,5 studs")

-- 7. Le canon du joueur suit la souris tout de suite.
do
	local v = load(P .. "Visee.luau").new({ PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle), InclinaisonTourelle = Fiche.InclinaisonTourelle, Tourillon = Fiche.Tourillon }, Arachnide.Visee, 0)
	for _, c in { { 3, -1.2 }, { 0.1, 0.4 }, { 5, -0.5 } } do
		local s = v:avancer(CFrame.new(0, 4, 0), c[1], c[2], 1 / 60, true)
		local ecart = math.deg(math.acos(math.min(1, s.Canon.LookVector:Dot(Combat.direction(c[1], c[2])))))
		assert(ecart < 2, `le canon traîne : {ecart} degrés`)
	end
end

-- 8. Armes : tout ce qui tombe du ciel existe, vaut mieux qu'une pince et tient dans la main ; grenade.
do
	local Armes = load(P .. "Armes.luau")
	local Fiche = load(P .. "ArmesFiche.luau")
	for _, nom in Armes.AuSol do
		local a = Armes.Liste[nom]
		local poignee, coup = false, Combat.Coup.Corps * Combat.Lourd * a.Force
		local bout = 0
		for _, p in Fiche.Pieces do
			if p.Segment == nom then
				local d = p.Centre - Vector3.new(0, 0, Membre.Poignee)
				poignee = poignee or (math.abs(d.X) <= p.Taille.X / 2 and math.abs(d.Y) <= p.Taille.Y / 2 and math.abs(d.Z) <= p.Taille.Z / 2)
				bout = math.min(bout, p.Centre.Z - p.Taille.Z / 2)
				assert(p.Triangles < 20000, p.Nom .. " : trop de triangles pour Roblox")
			end
		end
		assert(bout < a.Bout, nom .. " : le ruban part plus loin que la pointe")
		assert(poignee, nom .. " : la pince ne tient rien")
		assert(a.Portee > Combat.PorteeCoup and a.Force > Armes.Liste.Patte.Force and a.Coups > 0, nom)
		assert(coup < Combat.Corps * 0.6, nom .. " trop fort")
		print(`{nom} : {math.round(Combat.Coup.Corps * a.Force / a.Recharge)} dégâts par seconde au corps, pince : {math.round(Combat.Coup.Corps / Combat.RechargeCoup)}`)
	end
	local g = Combat.Grenade
	local avant = 1
	for d = 0, 40 do
		local p = Combat.explosion(d)
		assert(p <= avant and p >= 0, "plus loin fait plus mal")
		avant = p
	end
	assert(Combat.explosion(g.Plein) * g.Degats.Tete >= Combat.Tete and Combat.explosion(g.Rayon) == 0, "grenade trop faible")
	assert(g.Colle >= 1 and g.Colle < g.Meche, "une grenade collée laisse le temps de se garder")
	assert(g.Degats.Tete * g.Parade * Combat.TeteExposee < Combat.Tete, "la garde doit sauver")
	assert(Membre.vol(Vector3.new(0, 8, 0), Combat.direction(0, g.Lever) * g.Vitesse, 0.9).Y < 8, "grenade trop haute")
end

local sortie = require("@lune/process").args[1]
if sortie then require("@lune/fs").writeFile(sortie, require("@lune/serde").encode("json", images)) end
print("combat : OK")
