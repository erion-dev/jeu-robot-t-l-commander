--!strict
-- Règles des modes de jeu, communes au serveur (PartieService, qui décide) et aux écrans (PartieController, MenuController).
-- Les places que les joueurs laissent vides ne sont prises par des robots IA que si le vote l'a voulu (Shared/Vote). Calcul pur, testé hors de
-- Roblox (partie.test).

export type Mode = {
	Cle: string,
	Nom: string,
	Resume: string, -- deux ou trois mots, sur son bouton
	Texte: string, -- la règle, en une phrase
	Robots: number, -- robots au départ, quand des IA prennent les places vides
	Equipes: boolean, -- deux camps ; sinon chacun pour soi
	Retour: boolean, -- détruit, on revient
	But: number, -- pour gagner : manches, destructions, secondes ou vagues
	Duree: number?, -- secondes au plus
}

local Modes = {}

Modes.Liste = {
	{ Cle = "Libre", Nom = "Combat libre", Resume = "Sans vote ni règles", Texte = "Entraîne-toi, invoque un robot IA si tu veux, ou bats-toi contre ceux qui passent.", Robots = 0, Equipes = false, Retour = true, But = 0, Duree = nil },
	{ Cle = "Duel", Nom = "Duel", Resume = "1 contre 1", Texte = "Un contre un. Le premier à 2 manches gagne.", Robots = 2, Equipes = true, Retour = false, But = 2, Duree = 120 },
	{ Cle = "Equipes", Nom = "Équipes", Resume = "Bleus contre rouges", Texte = "La première équipe à 10 destructions gagne. Impossible de blesser ses alliés.", Robots = 6, Equipes = true, Retour = true, But = 10, Duree = 360 },
	{ Cle = "Royale", Nom = "Battle royale", Resume = "Une seule vie", Texte = "Une seule vie, et la zone se referme. Le dernier robot debout gagne.", Robots = 8, Equipes = false, Retour = false, But = 1, Duree = nil },
	{ Cle = "Roi", Nom = "Roi de la zone", Resume = "Tenir le cercle", Texte = "Tenez le cercle du milieu sans adversaire dedans : 60 secondes pour gagner.", Robots = 6, Equipes = true, Retour = true, But = 60, Duree = 360 },
	{ Cle = "Chacun", Nom = "Chacun pour soi", Resume = "Tous contre tous", Texte = "Tous contre tous. Le premier à 6 destructions gagne.", Robots = 6, Equipes = false, Retour = true, But = 6, Duree = 360 },
	{ Cle = "Boss", Nom = "Combat de boss", Resume = "Un géant contre 5", Texte = "Un joueur tiré au sort devient un robot géant qui casse le décor. Les autres doivent le détruire à temps.", Robots = 6, Equipes = true, Retour = true, But = 10, Duree = 300 },
	{ Cle = "Survie", Nom = "Survie", Resume = "Contre les robots", Texte = "Tous les joueurs contre des vagues de robots de plus en plus forts. Tenez 10 vagues.", Robots = 0, Equipes = true, Retour = false, But = 10, Duree = nil },
} :: { Mode }

Modes.ParCle = {} :: { [string]: Mode }
for _, mode in Modes.Liste do
	Modes.ParCle[mode.Cle] = mode
end

Modes.Compte = 3.5 -- secondes, robots immobiles, avant que ça commence
Modes.CompteBoss = 6 -- le temps de le voir grandir
Modes.Pause = 4 -- entre deux manches ou deux vagues
Modes.Fin = 12 -- le résultat reste à l'écran
Modes.Attente = 15 -- le temps que ceux qui veulent jouer arrivent ; tout le serveur est là, on n'attend pas
Modes.Patience = 45 -- secondes de plus à attendre un adversaire, sans robots IA
Modes.Desert = 12 -- plus d'adversaire en pleine partie : elle s'arrête après ce temps
Modes.Maximum = 12 -- robots dans une partie
Modes.Manches = 5 -- un duel ne dure jamais plus, même si personne ne touche personne

-- Noms des robots IA d'une partie.
Modes.Noms = { "Boulon", "Rouille", "Cisaille", "Piston", "Enclume", "Turbine", "Vérin", "Étincelle", "Chalumeau", "Ferraille", "Bielle", "Goupille" }

-- Nom de l'attribut d'un joueur dans la fiche d'une partie. Sans signe : dans Studio, les joueurs d'essai ont un id négatif.
function Modes.cle(quoi: string, id: number): string
	return `{quoi}_{math.abs(id)}`
end

-- Deux robots du même camp ? Camp 0 ou absent : seul contre tous.
function Modes.allies(a: number?, b: number?): boolean
	return a ~= nil and a ~= 0 and a == b
end

function Modes.camarades(a: Instance, b: Instance): boolean
	return Modes.allies(a:GetAttribute("Equipe") :: number?, b:GetAttribute("Equipe") :: number?)
end

-- Joueurs qui peuvent prendre part ; les autres regardent.
function Modes.joueurs(mode: Mode): number
	return if mode.Cle == "Duel" then 2 elseif mode.Cle == "Survie" or mode.Cle == "Boss" then 6 else Modes.Maximum
end

-- Y a-t-il quelqu'un contre qui jouer ? `niveau` : celui des robots IA, 0 sans. La survie en a toujours : ce sont ses vagues.
function Modes.possible(mode: Mode, joueurs: number, niveau: number): boolean
	return joueurs >= 1 and (niveau > 0 or mode.Cle == "Survie" or joueurs >= 2)
end

-- Reste-t-il des adversaires ? `camps` : celui de chaque robot de la partie.
function Modes.opposes(mode: Mode, camps: { number }): boolean
	if mode.Equipes then
		return mode.Cle == "Survie" or (table.find(camps, 1) ~= nil and table.find(camps, 2) ~= nil)
	end
	return #camps >= 2
end

-- Arrivé pendant la partie, joue-t-on tout de suite ? `commence` : le combat est lancé. On entre à tout moment quand on y a plusieurs vies ; le
-- battle royale n'en donne qu'une : une fois lancé, on n'entre plus.
function Modes.entre(mode: Mode, commence: boolean): boolean
	return mode.Retour or (mode.Cle == "Royale" and not commence)
end

-- Ce qui attend quelqu'un qui arrive maintenant : il joue, il jouera à la prochaine manche ou vague, ou il regarde (partie complète, ou battle
-- royale lancé). `joueurs` : ceux qui y sont déjà ; `niveau` : des robots IA, 0 sans.
export type Arrivee = "Joue" | "Bientot" | "Regarde"
function Modes.arrivee(mode: Mode, etat: string, joueurs: number, niveau: number): Arrivee
	if etat == "Attente" then
		return "Joue"
	elseif etat == "Fin" or joueurs >= Modes.joueurs(mode) then
		return "Regarde"
	elseif Modes.entre(mode, etat ~= "Compte") then
		return "Joue"
	end
	-- Un duel ne laisse entrer qu'à la place d'un robot IA.
	return if mode.Cle == "Survie" or (mode.Cle == "Duel" and niveau > 0) then "Bientot" else "Regarde"
end

-- Robots de la partie pour ce nombre de joueurs, IA comprises (la survie a ses vagues en plus).
function Modes.effectif(mode: Mode, joueurs: number, niveau: number): number
	if niveau == 0 then
		return joueurs
	end
	local n = math.max(mode.Robots, joueurs)
	return if mode.Equipes and mode.Cle ~= "Survie" then n + n % 2 else n
end

-- Camp de la place `i` : les joueurs d'abord, un de chaque côté tour à tour.
function Modes.camp(mode: Mode, i: number): number
	if not mode.Equipes then
		return 0
	end
	if mode.Cle == "Boss" then
		return if i == 1 then 2 else 1
	end
	return if mode.Cle == "Survie" then 1 else (i - 1) % 2 + 1
end

-- Écart voulu entre deux adversaires au départ, en studs : assez pour s'élancer, pas au point de se chercher.
Modes.Ecart = 190

-- Note d'une place à cette distance des adversaires : le plus loin possible jusqu'à `Ecart`, puis le moins loin.
function Modes.noter(distance: number): number
	return if distance <= Modes.Ecart then distance else Modes.Ecart - (distance - Modes.Ecart) * 0.5
end

-- Places de départ. `places` : toutes celles de la carte ; `camps` : le camp de chaque robot. Deux camps partent de deux bouts ;
-- chacun pour soi, ils sont le plus loin possible les uns des autres. Rend l'indice d'une place par robot.
function Modes.placer(places: { Vector3 }, camps: { number }): { number }
	local n = #places
	local choix: { number } = {}
	local pris: { [number]: boolean } = {}
	local a, b, record = 1, math.min(2, n), -math.huge
	for i = 1, n do
		for j = i + 1, n do
			local d = Modes.noter((places[i] - places[j]).Magnitude)
			if d > record + 1 then
				a, b, record = i, j, d
			end
		end
	end
	for r, camp in camps do
		local meilleur, note = (r - 1) % n + 1, -math.huge
		for i = 1, n do
			if not pris[i] then
				local valeur
				if camp == 1 then
					valeur = -(places[i] - places[a]).Magnitude
				elseif camp == 2 then
					valeur = -(places[i] - places[b]).Magnitude
				else
					valeur = if i == a then 1e4 else 1e3
					for _, j in choix do
						valeur = math.min(valeur, (places[i] - places[j]).Magnitude)
					end
				end
				if valeur > note then
					meilleur, note = i, valeur
				end
			end
		end
		pris[meilleur] = true
		choix[r] = meilleur
	end
	return choix
end

-- ---- Battle royale : la zone rétrécit par étapes vers un point tiré au sort. `Reste` : part du rayon de départ à la fin de l'étape.

Modes.Etapes = {
	{ Attente = 25, Duree = 16, Reste = 0.6, Degats = 4 },
	{ Attente = 18, Duree = 13, Reste = 0.34, Degats = 6 },
	{ Attente = 14, Duree = 11, Reste = 0.18, Degats = 9 },
	{ Attente = 12, Duree = 10, Reste = 0.08, Degats = 13 },
	{ Attente = 12, Duree = 10, Reste = 0, Degats = 20 },
}

-- `temps` : secondes depuis le début. Rend la part du rayon qui reste, les dégâts par seconde dehors, les secondes avant que la zone
-- bouge (0 : elle bouge), et la part où elle s'arrêtera.
function Modes.zone(temps: number): (number, number, number, number)
	local avant = 1
	local t = math.max(temps, 0)
	for _, x in Modes.Etapes do
		if t < x.Attente then
			return avant, x.Degats, x.Attente - t, x.Reste
		end
		t -= x.Attente
		if t < x.Duree then
			return avant + (x.Reste - avant) * t / x.Duree, x.Degats, 0, x.Reste
		end
		t -= x.Duree
		avant = x.Reste
	end
	return 0, Modes.Etapes[#Modes.Etapes].Degats, 0, 0
end

-- Cercle à cette part du rayon : il se referme sur `final` sans jamais sortir du cercle d'avant.
function Modes.cercle(centre: Vector3, rayon: number, final: Vector3, part: number): (Vector3, number)
	return final + (centre - final) * part, rayon * part
end

-- ---- Roi de la zone

Modes.RayonRoi = 14

-- Camp qui tient la zone d'après le nombre de robots de chaque camp dedans : 0 personne, 3 disputée.
function Modes.tient(un: number, deux: number): number
	return if un > 0 and deux > 0 then 3 elseif un > 0 then 1 elseif deux > 0 then 2 else 0
end

-- ---- Combat de boss : le géant est seul dans le camp 2. Détruit, il a perdu ; il gagne en détruisant assez de robots, ou en tenant jusqu'au bout.

-- Destructions qu'il lui faut contre ce nombre d'adversaires.
function Modes.butBoss(adversaires: number): number
	return math.max(adversaires, 1) * 2
end

-- Les dégâts qu'il reçoit sont divisés par ce nombre : il tient plus longtemps contre cinq robots que contre un.
function Modes.resistance(adversaires: number): number
	return 1.3 + 0.9 * math.max(adversaires, 1)
end

-- Place du géant parmi `n` joueurs. `hasard` : de 0 à 1. `dernier` : place de celui qui l'était la fois d'avant ; à trois ou plus, un autre
-- prend son tour.
function Modes.tirerBoss(n: number, hasard: number, dernier: number?): number
	if n < 3 or not dernier then
		return math.min(math.floor(hasard * n) + 1, n)
	end
	local i = math.min(math.floor(hasard * (n - 1)) + 1, n - 1)
	return if i >= dernier then i + 1 else i
end

-- ---- Survie

-- Niveaux des robots de cette vague (voir Difficultes). `niveau` : celui du menu ; `joueurs` : combien ils sont.
function Modes.vague(numero: number, niveau: number, joueurs: number): { number }
	local n = math.min(1 + numero // 2 + (joueurs - 1), 6)
	local liste = {}
	for i = 1, n do
		-- La force monte par moitiés de niveau : un robot sur deux d'abord, puis tous.
		local force = niveau - 1 + (numero - 1) / 3 + (if i % 2 == 0 then 0 else 0.5)
		liste[i] = math.clamp(math.floor(force), 1, 4)
	end
	return liste
end

-- ---- Qui a gagné ?

export type Bilan = {
	Temps: number, -- secondes de jeu, manche ou partie
	Scores: { number }, -- des deux camps
	Points: { number }, -- de chaque place
	Vivants: { boolean }, -- de chaque place
	Camps: { number }, -- de chaque place
	Vies: { number }, -- tête et corps qui restent à chaque place
	Morts: { number }, -- rang de la destruction de chaque place : le plus grand a tenu le plus longtemps
	Humains: { boolean },
	Pietons: { boolean }, -- détruit, mais son pilote est à pied : il peut encore remonter dans une épave
}

local function meilleur(valeurs: { number }, permis: ((number) -> boolean)?): number
	local choix, record, egal = 0, -math.huge, false
	for i, v in valeurs do
		if permis == nil or permis(i) then
			if v > record then
				choix, record, egal = i, v, false
			elseif v == record then
				egal = true
			end
		end
	end
	return if egal then 0 else choix
end

-- nil : on continue. Sinon le camp gagnant (modes par équipes), ou la place gagnante ; 0 : égalité.
-- Duel : la manche. Survie : 1 la vague est finie, 2 les joueurs ont perdu.
function Modes.juger(mode: Mode, x: Bilan): number?
	local vivants = { 0, 0 }
	local restants, dernier, humain = 0, 0, false
	for i, oui in x.Vivants do
		if oui then
			restants += 1
			dernier = i
			humain = humain or x.Humains[i]
			local camp = x.Camps[i]
			if camp ~= 0 then
				vivants[camp] += 1
			end
		end
	end
	local pieton = table.find(x.Pietons, true) ~= nil
	local tard = mode.Duree ~= nil and x.Temps >= mode.Duree
	if mode.Cle == "Survie" then
		return if vivants[2] == 0 then 1 elseif vivants[1] == 0 and not pieton then 2 else nil
	elseif mode.Cle == "Duel" then
		if vivants[1] == 0 or vivants[2] == 0 then
			return if vivants[1] > 0 then 1 elseif vivants[2] > 0 then 2 else 0
		end
		return if tard then meilleur(x.Vies) else nil
	elseif mode.Cle == "Boss" then
		local adversaires = 0
		for _, camp in x.Camps do
			adversaires += if camp == 1 then 1 else 0
		end
		return if vivants[2] == 0 then 1 elseif tard or x.Scores[2] >= Modes.butBoss(adversaires) then 2 else nil
	elseif mode.Cle == "Royale" then
		if pieton then
			return nil
		elseif restants == 0 then
			return meilleur(x.Morts) -- le dernier est mort dans la zone, ou tous ensemble
		elseif restants == 1 then
			return dernier
		end
		-- Plus aucun joueur : inutile d'attendre que les robots en finissent.
		return if humain then nil else meilleur(x.Vies, function(i)
			return x.Vivants[i]
		end)
	elseif mode.Equipes then
		if x.Scores[1] >= mode.But or x.Scores[2] >= mode.But or tard then
			return meilleur(x.Scores)
		end
		return nil
	end
	for _, points in x.Points do
		tard = tard or points >= mode.But
	end
	return if tard then meilleur(x.Points) else nil
end

return Modes
