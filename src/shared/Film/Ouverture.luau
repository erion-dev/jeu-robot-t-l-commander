--!strict
-- Scénario de la cinématique d'ouverture : pour chaque instant, où sont la caméra, le robot, le personnage et la télécommande, ce qui
-- est allumé, et les effets à lancer. Se passe dans le hangar (Cartes/Hangar), centre à l'origine. Calcul pur, testé hors de Roblox et
-- montré par tools/modeles/apercu_film.py.
--
--   0 s   le hangar dans le noir, le joueur de dos, le robot éteint sous la statue ; accueil : une touche pour commencer
--   4 s   la télécommande vue par ses yeux ; il ALLUME (pause)
--   7 s   la lumière gagne le hangar, le robot s'éveille et se lève
--  14,6 s il pousse les manches : AVANCER (pause)
--  16 s   le robot charge entre les pattes de la statue ; il SAUTE (ralenti)
--  20 s   il retombe devant son pilote ; titre

local Fiche = require(script.Parent.TelecommandeFiche)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles

local Ouverture = {}

Ouverture.Duree = 26.4
-- Le temps s'arrête (ou ralentit : `Rythme`) jusqu'à ce que le joueur appuie sur n'importe quelle touche, ou `Attente` secondes.
-- La première est l'écran d'accueil : le hangar endormi, tant qu'il n'a pas appuyé. Pas de texte ; sautée quand il revoit le film.
Ouverture.Pauses = {
	{ A = 2.4, Rythme = 0, Attente = 90 },
	{ A = 5.35, Texte = "ALLUMER", Rythme = 0, Attente = 5 },
	{ A = 15.2, Texte = "AVANCER", Rythme = 0, Attente = 4 },
	{ A = 18.02, Texte = "SAUTER", Rythme = 0.07, Attente = 3.2 },
} :: { { A: number, Texte: string?, Rythme: number, Attente: number } }
-- Où tout se passe.
local PILOTE = 43 -- le personnage, sur l'axe du hangar
local DORT, APPEL, CHUTE = 6, 18, 31.5 -- le robot : endormi, là où il saute, là où il retombe
local PLATEAU = 0.9 -- hauteur de la plateforme de la statue
local RACINE = 4.2 -- hauteur de la racine du robot
local SAUT, SOMMET, PIQUE, IMPACT = 18.25, 19.25, 19.6, 20.1
Ouverture.Impact = IMPACT
Ouverture.Titre = 22.2
Ouverture.Rangees = 5 -- rangées de lampes, de l'entrée vers le fond
local ALLUMAGE = { 7.25, 7.65, 8.05, 8.45, 8.8 }

-- Projecteurs de tournage, en plus des lampes du hangar. `niveau` (plus bas) dit combien chacun éclaire.
Ouverture.Lampes = {
	{ Nom = "Douche", Place = V(-3, 24, 49), Vers = V(0, 0, 42.4), Angle = 34, Couleur = Color3.fromRGB(205, 222, 255), Portee = 44, Force = 9 },
	{ Nom = "Contre", Place = V(0, 5.5, -6), Couleur = Color3.fromRGB(255, 128, 40), Portee = 34, Force = 6 },
	{ Nom = "Braise", Place = V(-9.5, 2.2, 14.5), Couleur = Color3.fromRGB(255, 118, 34), Portee = 20, Force = 2 },
	{ Nom = "Froid", Place = V(12, 9, 19), Couleur = Color3.fromRGB(150, 185, 255), Portee = 32, Force = 3 },
	{ Nom = "Face", Place = V(7, 13, 55.5), Vers = V(-1, 3.5, 34), Angle = 58, Couleur = Color3.fromRGB(255, 232, 208), Portee = 50, Force = 4 },
	{ Nom = "Dos", Place = V(-13, 9, 21), Vers = V(-2, 4, 39), Angle = 70, Couleur = Color3.fromRGB(255, 122, 30), Portee = 44, Force = 5 },
	{ Nom = "Poursuite", Place = V(0, 0, 0), Couleur = Color3.fromRGB(255, 236, 214), Portee = 26, Force = 3.4 }, -- suit le robot : `Suit`
} :: { { Nom: string, Place: Vector3, Vers: Vector3?, Angle: number?, Couleur: Color3, Portee: number, Force: number } }

export type Geste = { Place: Vector3, Part: number, Bascule: number }
export type Robot = {
	Cadre: CFrame, -- racine
	Vol: boolean,
	Baisse: number,
	Penche: Vector3,
	Tete: CFrame,
	Bras: { [number]: Geste }, -- pinces, places vues de la racine
	Ouverture: number, -- mâchoires des pinces levées, radians
	Lumiere: number, -- 0 éteint, 1 allumé
	Canon: number, -- part des résistances allumées
	Charge: number, -- lueur à la bouche
	Site: number, -- hauteur visée
}
export type Pilote = { Cadre: CFrame, Baisse: number, Penche: number, Tour: number, Site: number, Lacet: number, Ecart: number, Tete: boolean }
-- La télécommande grandit avec le personnage : `k` dans `Ouverture.image`.
export type Tele = { Cadre: CFrame, Antenne: number, Bouton: number, MancheG: Vector2, MancheD: Vector2, Ecran: number, MainG: Vector3, MainD: Vector3 }
export type Image = {
	Camera: CFrame,
	Champ: number, -- hauteur de vue, degrés
	Net: number, -- distance nette
	Flou: number,
	Robot: Robot,
	Pilote: Pilote,
	Tele: Tele,
	Rangees: { number },
	Lampes: { number }, -- niveau de chaque projecteur
	Suit: Vector3, -- place du projecteur Poursuite
	Jour: number, -- lumière générale
	Musique: number, -- force de la musique de tension
	Noir: number,
	Bandes: number,
	Plan: number,
}

local function part(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function doux(t: number, a: number, b: number): number
	local x = part(t, a, b)
	return x * x * (3 - 2 * x)
end
-- Part vite, finit doucement.
local function vif(t: number, a: number, b: number): number
	return 1 - (1 - part(t, a, b)) ^ 3
end
-- Dépasse un peu, puis revient.
local function ressort(t: number, a: number, b: number): number
	local x = part(t, a, b) - 1
	return 1 + x * x * (2.7 * x + 1.7)
end
-- Monte puis redescend.
local function bosse(t: number, a: number, b: number): number
	return math.sin(math.pi * part(t, a, b))
end
local function mele(a: number, b: number, x: number): number
	return a + (b - a) * x
end

local function viser(de: Vector3, vers: Vector3, roulis: number?): CFrame
	local f = (vers - de).Unit
	local r = f:Cross(V(0, 1, 0)).Unit
	return CFrame.fromMatrix(de, r, r:Cross(f), -f) * A(0, 0, roulis or 0)
end

-- Où est la racine du robot.
function Ouverture.trajet(t: number): Vector3
	local z, y = DORT, PLATEAU
	if t > 15.3 then
		-- Il marche, puis fonce, puis freine.
		local u = math.min(t, 16.85) - 15.3
		z += if u < 0.5 then 5 * u * u else 1.25 + 5 * (u - 0.5)
		z = mele(z, APPEL, vif(t, 16.85, 17.45))
	end
	if t > SAUT then
		z = mele(APPEL, CHUTE, part(t, SAUT, IMPACT) ^ 0.9)
		if t < SOMMET then
			y = PLATEAU + 12.5 * (1 - (1 - part(t, SAUT, SOMMET)) ^ 2)
		elseif t < PIQUE then
			y = PLATEAU + 12.5 - 0.6 * part(t, SOMMET, PIQUE) ^ 2
		else
			y = (PLATEAU + 11.9) * (1 - part(t, PIQUE, IMPACT) ^ 2)
		end
	end
	return V(0, y + RACINE, z)
end

local function robot(t: number): Robot
	local vol = t > SAUT + 0.06 and t < IMPACT
	local leve = doux(t, 12.5, 13.5)
	local lumiere = if t < 9.75 then 0 elseif t < 9.85 or (t > 9.95 and t < 10.02) then 0.8 elseif t < 10.02 then 0.15 else 1
	local bras: { [number]: Geste } = {}
	local ouverture = 0
	-- Pinces : 1 devant à droite, 2 devant à gauche. Gros plan de l'éveil, menace debout, puis la pose du titre.
	local seule = doux(t, 10.35, 10.6) * (1 - doux(t, 11.5, 12))
	if seule > 0 then
		bras[1] = { Place = V(3.2, -1.7 + 0.9 * doux(t, 10.35, 11), -7), Part = seule, Bascule = 0.75 }
		ouverture = 0.95 * vif(t, 10.62, 10.8) - 0.85 * bosse(t, 10.92, 11.12)
	end
	local menace = doux(t, 13.3, 13.75) * (1 - doux(t, 14.35, 14.7))
	local fier = ressort(t, 21, 21.7) * part(t, 21, 21.05)
	local les = math.max(menace, fier)
	if les > 0 then
		local claque = math.max(bosse(t, 13.95, 14.12), bosse(t, 14.14, 14.3), bosse(t, 22.15, 22.32), bosse(t, 22.36, 22.52))
		for i, sens in { 1, -1 } do
			local respire = math.sin(t * 2.1 + i) * 0.14
			bras[i] = {
				Place = if fier > 0 then V(sens * 6.2, 4.6 + respire, -3.6) else V(sens * 4.4, 4 + respire, -4.6),
				Part = les,
				Bascule = 0.5,
			}
		end
		ouverture = 0.95 - 0.85 * claque
	end
	local ramasse = doux(t, 17.35, 17.95) * (1 - part(t, SAUT, SAUT + 0.12))
	local ecrase = part(t, IMPACT, IMPACT + 0.05) * (1 - doux(t, IMPACT + 0.12, IMPACT + 0.75))
	local cabre = doux(t, 13.1, 13.7) * (1 - doux(t, 14.4, 14.8)) + 0.8 * fier
	local court = doux(t, 15.3, 15.7) * (1 - doux(t, 17.1, 17.5))
	return {
		Cadre = C(Ouverture.trajet(t)) * A(0, math.pi, 0),
		Vol = vol,
		Baisse = mele(2.1, 0, ressort(t, 12.5, 13.5)) + 1.8 * ramasse + 2 * ecrase - 0.35 * fier,
		Penche = V(0, 0, 0.16 * cabre - 0.13 * court - 0.12 * ramasse + 0.24 * bosse(t, SAUT, PIQUE) - 0.2 * bosse(t, PIQUE, IMPACT + 0.2)),
		Tete = A(mele(-0.42, 0, doux(t, 11.25, 11.9)) + 0.05 * bosse(t, 13.2, 14.2), 0.3 * bosse(t, 11.9, 12.7), 0),
		Bras = bras,
		Ouverture = ouverture,
		Lumiere = lumiere,
		Canon = part(t, 9.8, 10.35),
		Charge = math.max(0.75 * doux(t, 11.4, 12) * (1 - doux(t, 12.3, 12.8)), 0.5 * doux(t, 21.3, 22.2)),
		Site = mele(mele(-0.62, 0.04, doux(t, 11.2, 11.8)), 0.22, leve),
	}
end

-- `k` : taille du personnage (1 : ordinaire). `veille` : temps passé à attendre le joueur, pour que rien ne se fige.
local function pilote(t: number, k: number, veille: number): Pilote
	local fin = t >= 20.85
	local souffle = math.sin((t + veille) * 1.9)
	local recule = bosse(t, IMPACT, IMPACT + 0.7)
	return {
		Cadre = if fin then C(-3.7, 0, PILOTE + 0.6) * A(0, math.pi + 0.32, 0) else C(0, 0, PILOTE),
		Baisse = 0.03 + 0.02 * souffle + 0.22 * recule + 0.05 * doux(t, 15.2, 15.5),
		Penche = 0.02 * souffle + 0.3 * recule - 0.06 * doux(t, 4, 5),
		Tour = if fin then -0.12 else 0,
		Site = if fin then 0.05 else mele(mele(0.05, -0.5, doux(t, 4, 4.6)), 0.14, doux(t, 6.3, 7)) + 0.2 * recule,
		Lacet = if fin then 0.1 else 0,
		Ecart = if fin then 0.3 else 0.16,
		Tete = not ((t >= 4 and t < 6.95) or (t >= 14.6 and t < 15.95)), -- cachée quand on voit par ses yeux
	}
end

local MANETTE_G, MANETTE_D = V(-1.12, 0.02, 0.62), V(1.12, 0.02, 0.62) -- paumes sur les poignées

local function tele(t: number, p: Pilote, k: number, veille: number): Tele
	local leve = doux(t, 4, 4.7)
	local fin = t >= 20.85
	local y = mele(mele(2.5, 3.05, leve), 3.2, doux(t, 14, 14.6))
	local z = mele(mele(-1.25, -1.6, leve), -1.85, doux(t, 14, 14.6))
	local tangue = math.sin((t + veille) * 1.3) * 0.02
	local cadre = p.Cadre * C(0, (y + tangue) * k - p.Baisse, z * k) * A(math.rad(mele(28, 38, leve)) - p.Penche * 0.5, 0, tangue)
	if fin then
		cadre = p.Cadre * C(0, (2.75 + tangue) * k, -1.45 * k) * A(math.rad(20), 0, tangue)
	end
	-- La main droite quitte sa poignée pour le gros bouton, puis revient.
	local presse = Ouverture.Pauses[2].A
	local va = doux(t, 4.85, 5.25) * (1 - doux(t, 5.75, 6.1))
	local enfonce = bosse(t, presse, presse + 0.32)
	local bouton = Fiche.Bouton + V(0.12, 0.34 - 0.13 * enfonce, 0.2)
	local avance = vif(t, 15.2, 15.42) * (1 - doux(t, 17.3, 17.6))
	local saute = vif(t, 18.02, 18.2) * (1 - doux(t, 19.6, 20))
	local arc = V(0, 0.35 * math.sin(math.pi * va), 0)
	return {
		Cadre = cadre,
		Antenne = ressort(t, 5.6, 6.05) * part(t, 5.6, 5.62),
		Bouton = enfonce,
		MancheG = Vector2.new(0, avance),
		MancheD = Vector2.new(0, math.max(saute, avance * 0.6)),
		Ecran = part(t, 5.55, 6.5),
		MainG = cadre * ((MANETTE_G + V(0, 0, -0.1 * avance)) * k),
		MainD = cadre * ((MANETTE_D:Lerp(bouton, va) + arc + V(0, 0, -0.1 * math.max(avance, saute))) * k),
	}
end

-- La télécommande dans les mains d'un personnage du public. `pieds` : au sol, tourné vers où il regarde ; `g`, `d` : manches poussés.
function Ouverture.tenue(pieds: CFrame, k: number, temps: number, g: Vector2, d: Vector2): Tele
	local tangue = math.sin(temps * 1.3) * 0.02
	local cadre = pieds * C(0, (2.75 + tangue) * k, -1.42 * k) * A(math.rad(22), 0, tangue)
	return {
		Cadre = cadre, Antenne = 1, Bouton = 0, MancheG = g, MancheD = d, Ecran = 1,
		MainG = cadre * ((MANETTE_G + V(0.03 * g.X, 0, -0.1 * g.Y)) * k),
		MainD = cadre * ((MANETTE_D + V(0.03 * d.X, 0, -0.1 * d.Y)) * k),
	}
end

-- Plans : début, puis ce qu'on voit. Le premier plan commencé en dernier gagne.
local PLANS = { 0, 4, 6.95, 9.55, 10.38, 11.25, 12.2, 14.6, 15.95, SAUT - 0.02, 20.85 }

-- Vitesse du robot, comme si le temps ne ralentissait jamais : c'est elle qui allume les turbos.
function Ouverture.vitesse(t: number): Vector3
	return (Ouverture.trajet(t) - Ouverture.trajet(t - 1 / 60)) * 60
end

local function camera(t: number, plan: number, r: Robot, p: Pilote, x: Tele, k: number, veille: number): (CFrame, number, number, number)
	local flotte = V(math.sin((t + veille) * 0.9), math.sin((t + veille) * 1.27 + 1), 0) * 0.03
	local corps = r.Cadre.Position
	if plan == 1 then
		local d = V(5.6, 1.5, 56):Lerp(V(4.2, 1.9, 52), doux(t, 0, 4.4))
		return viser(d + flotte, V(0.6, 6, 6):Lerp(V(0.4, 6.4, 6), doux(t, 0, 4))), mele(47, 43, part(t, 0, 4)), 11, 0.25
	elseif plan == 2 or plan == 8 then
		-- Par les yeux du pilote.
		local oeil = p.Cadre * V(0, 4.85 * k, -0.62 * k)
		local vers = x.Cadre * V(0, 0, 0.08)
		local loin = V(0, 5, DORT)
		local leve = if plan == 2 then 0.9 * doux(t, 6.15, 6.85) else 0.64
		local bas = (vers - oeil).Unit
		local dir = bas:Lerp((loin - oeil).Unit, leve).Unit
		local serre = if plan == 2 then mele(58, 50, doux(t, 4, 5.3)) + 8 * doux(t, 6.1, 6.9) else mele(74, 68, doux(t, 14.6, 15.2))
		return viser(oeil + flotte * 0.5, oeil + dir * 10 + flotte), serre, (vers - oeil).Magnitude, if plan == 2 then 0.7 * (1 - leve) else 0.12
	elseif plan == 3 then
		local d = V(-8.6, 7.6, 54.5):Lerp(V(-7, 6.4, 51.5), doux(t, 6.9, 9.9))
		return viser(d, V(-0.5, 7.5, 6):Lerp(V(-1, 10.5, 0), doux(t, 6.9, 9.6))), 62, 45, 0
	elseif plan == 4 then
		local d = V(3.7, 6.2, 12.2):Lerp(V(3.1, 6.5, 12.9), part(t, 9.5, 10.5))
		return viser(d, V(0, 6.1, 8)), 38, 5, 0.5
	elseif plan == 5 then
		local d = V(1.3, 3.1, 15.9):Lerp(V(0.6, 3.4, 15.5), part(t, 10.3, 11.3))
		return viser(d, V(-3.3, 3.7, 13.9)), 43, 4.8, 0.5
	elseif plan == 6 then
		local d = V(0.7, 3.7, 19.4):Lerp(V(0.35, 4.3, 17.6), doux(t, 11.2, 12.4))
		return viser(d, V(0, 6.1, 8)), 44, 10, 0.4
	elseif plan == 7 then
		local d = V(5.6, 1.7, 22.4):Lerp(V(4.4, 1.5, 21.4), doux(t, 12.2, 14.8))
		return viser(d, V(-0.3, mele(4.6, 7.4, doux(t, 12.4, 13.7)), 6), 0.03), mele(50, 58, doux(t, 12.4, 14)), 16, 0.1
	elseif plan == 9 then
		-- Devant le robot qui charge.
		local devant = math.min(corps.Z + 13.5, 31)
		return viser(V(-3.4 + flotte.X, 1.75, devant), V(0, mele(5.8, 4.8, doux(t, 17.3, 18)), corps.Z)), mele(62, 74, doux(t, 16.2, 17)) - 12 * doux(t, 17.4, 18.1), 13, 0
	elseif plan == 10 then
		-- Derrière le pilote : le robot saute vers lui.
		local suit = V(0, mele(6, corps.Y, 0.72), mele(corps.Z, 24, 0.3))
		return viser(V(4.4, 2, 51.6), suit + V(-0.7, 0.4, 0), -0.03), mele(52, 58, doux(t, SAUT, SOMMET)), 22, 0.05
	end
	-- Le pilote, son robot, la statue : tous les trois face à nous.
	local d = V(2.6, 1.2, 55):Lerp(V(1.7, 1.4, 53.4), vif(t, 20.8, 25))
	return viser(d, V(-0.7, 6.2, 31):Lerp(V(-0.6, 6.7, 31), doux(t, 21, 25))), mele(56, 50, vif(t, 20.8, 24)), 13, 0
end

function Ouverture.image(t: number, veille: number, taille: number?): Image
	local k = taille or 1
	local plan = 1
	for i, debut in PLANS do
		if t >= debut then
			plan = i
		end
	end
	local r = robot(t)
	local p = pilote(t, k, veille)
	local x = tele(t, p, k, veille)
	local cadre, champ, net, flou = camera(t, plan, r, p, x, k, veille)
	local rangees, jour = {}, 0
	for i, a in ALLUMAGE do
		-- Le tube clignote avant de tenir.
		local u = t - a
		rangees[i] = if u < 0 then 0 elseif u < 0.07 then 1 elseif u < 0.16 then 0.15 else 1
		jour += rangees[i] / #ALLUMAGE
	end
	local fin = doux(t, 20.8, 20.9)
	local lampes = {
		doux(t, 0.4, 2) * (1 - 0.55 * doux(t, 8.8, 9.4)) * (1 - 0.7 * fin),
		doux(t, 0.2, 2.4) * (1 - 0.3 * fin),
		(0.5 + 0.5 * doux(t, 9.5, 10)) * (1 - doux(t, 16, 18)),
		doux(t, 0.6, 3) * (0.5 + 0.5 * jour),
		math.max(fin, 0.4 * doux(t, 17.9, 18.3)),
		0.6 * doux(t, 17.4, 18) + 0.4 * fin,
		math.max(0.6 * doux(t, 10.3, 10.6), 0.9 * doux(t, 12.3, 13.2)) * (1 - 0.25 * fin),
	}
	return {
		Camera = cadre,
		Champ = champ,
		Net = net,
		Flou = flou,
		Robot = r,
		Pilote = p,
		Tele = x,
		Rangees = rangees,
		Lampes = lampes,
		Suit = r.Cadre.Position + V(4.5, 5.5, 9.5),
		Jour = jour,
		Musique = if t >= IMPACT then 0 else 0.4 * doux(t, 12.45, 13.4) + 0.2 * doux(t, 15.2, 15.5) + 0.4 * doux(t, 16.6, 17.8),
		Noir = math.max(1 - doux(t, 0.15, 1.6), doux(t, 25.8, 26.3)),
		Bandes = doux(t, 0, 0.6) * (1 - doux(t, 25.9, 26.4)),
		Plan = plan,
	}
end

-- Ce qui se déclenche une fois, dans l'ordre. FilmController sait jouer chaque nom.
Ouverture.Evenements = {
	{ A = 0, Nom = "Nuit" },
	{ A = 5.42, Nom = "Clic" },
	{ A = 5.62, Nom = "Antenne" },
	{ A = 6.35, Nom = "Signal" },
	{ A = 7.25, Nom = "Lampes", N = 1 },
	{ A = 7.65, Nom = "Lampes", N = 2 },
	{ A = 8.05, Nom = "Lampes", N = 3 },
	{ A = 8.45, Nom = "Lampes", N = 4 },
	{ A = 8.8, Nom = "Lampes", N = 5 },
	{ A = 9.75, Nom = "Reveil" },
	{ A = 10.62, Nom = "Pince" },
	{ A = 11, Nom = "Pince" },
	{ A = 11.4, Nom = "Oeil" },
	{ A = 12.5, Nom = "Leve" },
	{ A = 13.35, Nom = "Pied" },
	{ A = 14.02, Nom = "Pince" },
	{ A = 14.2, Nom = "Pince" },
	{ A = 15.22, Nom = "Manche" },
	{ A = 15.7, Nom = "Pas" },
	{ A = 16, Nom = "Pas" },
	{ A = 16.27, Nom = "Pas" },
	{ A = 16.5, Nom = "Pas" },
	{ A = 16.7, Nom = "Pas" },
	{ A = 16.85, Nom = "Elan" },
	{ A = 18.04, Nom = "Manche" },
	{ A = SAUT, Nom = "Saut" },
	{ A = IMPACT, Nom = "Impact" },
	{ A = 21.02, Nom = "Leve" },
	{ A = 22.2, Nom = "Titre" },
	{ A = 22.22, Nom = "Pince" },
	{ A = 22.42, Nom = "Pince" },
} :: { { A: number, Nom: string, N: number? } }

return Ouverture
