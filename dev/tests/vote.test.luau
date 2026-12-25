--[[
	Le vote du serveur : les règles (dépouillement, demandes absurdes), puis un cycle entier avec les vrais services et trois joueurs : voter,
	changer d'avis, rejoindre ou non, revoter pendant le résultat.
	  lune run dev/tests/vote.test.luau
]]

local process = require("@lune/process")
local serveur = require("./lib/serveur")

serveur.garder("Arene", "Casse", "Abysses")
local Vote = serveur.charger("src/shared/Vote.luau")
local Modes = serveur.charger("src/shared/Modes.luau")

-- ---- Les règles
assert(Vote.Robots[1] == 0 and #Vote.Robots == 5 and #Vote.Modes == #Modes.Liste - 1 and #Vote.Cartes == 3 and not table.find(Vote.Modes, "Libre"))
local toutes = Vote.Cartes
for _, x in { { "Mode", "Mode", "Libre" }, { "Mode", "Carte", "Arene" }, { "Carte", "Mode", "Duel" }, { "Carte", "Carte", "Hangar" }, { "Mode", "Robots", 5 }, { "Mode", "Robots", 0 / 0 }, { "Mode", "Robots", "0" }, { "Mode", {}, {} }, { "Mode" }, { "Partie", "Mode", "Duel" } } :: { any } do
	assert(not Vote.permis(x[1], x[2], x[3], toutes), "un faux vote passe")
end
assert(Vote.permis("Mode", "Mode", "Duel", {}) and Vote.permis("Carte", "Carte", "Casse", { "Casse" }) and not Vote.permis("Carte", "Carte", "Arene", { "Casse" }) and Vote.permis("Carte", "Robots", 3, {}))
local function hasard(n: number): number
	return math.random(n)
end
local bulletins = { { Mode = "Duel", Robots = 0 }, { Mode = "Duel", Carte = "Casse", Robots = 2 }, { Carte = "Casse", Robots = 0 }, { Carte = "Arene", Robots = 0 } }
assert(Vote.gagnant(bulletins, "Mode", Vote.Modes, hasard) == "Duel" and Vote.gagnant(bulletins, "Carte", toutes, hasard) == "Casse" and Vote.gagnant(bulletins, "Robots", Vote.Robots, hasard) == 0)
assert(Vote.gagnant({}, "Mode", Vote.Modes, hasard) == nil)
-- À égalité, chacun a sa chance, et rien qui n'ait pas été choisi.
local vus = {}
for _ = 1, 200 do
	vus[Vote.gagnant({ { Mode = "Duel", Robots = 0 }, { Mode = "Survie", Robots = 0 } }, "Mode", Vote.Modes, hasard)] = true
end
assert(vus.Duel and vus.Survie)
vus.Duel, vus.Survie = nil, nil
assert(next(vus) == nil, "un mode que personne n'a choisi gagne")
-- Les arènes : six au plus, jamais deux fois la même, et on les voit toutes avant d'en revoir une.
do
	local douze = { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K" }
	Vote.Cartes = douze
	local paquet, passees = {}, {}
	for tour = 1, 60 do
		local choix = Vote.proposer(paquet, hasard)
		assert(#choix == Vote.Propose)
		for i, nom in choix do
			assert(table.find(choix, nom) == i, "deux fois la même arène")
			assert(tour - (passees[nom] or 0) <= 3, `{nom} : pas vue depuis {tour - (passees[nom] or 0)} cycles`)
			passees[nom] = tour
		end
	end
	Vote.Cartes = toutes
	assert(#Vote.proposer({}, hasard) == 3, "moins d'arènes que de places")
end
print("règles : OK")

-- ---- Un cycle
serveur.lancer()
serveur.avancer(1)
local Cartes = serveur.charger("src/server/Services/CarteService.luau")
local scrutin = serveur.commun:FindFirstChild("Scrutin")
local fiche = serveur.commun:FindFirstChild("Parties"):FindFirstChild("Arene")
local function lu(cle: string): any
	return scrutin:GetAttribute(cle)
end
local function sain(quand: string)
	assert(#serveur.erreurs == 0, `{quand} : {table.concat(serveur.erreurs, "\n")}`)
end
local function reste(): number
	return lu("Fin") - serveur.monde:GetServerTimeNow()
end
local function robots(): number
	return #serveur.robots()
end
local un, deux, trois = serveur.entrer("Ana"), serveur.entrer("Lou"), serveur.entrer("Max")
local function voter(joueur: any, quoi: any, choix: any)
	serveur.envoyer(joueur, "Vote", "Voter", quoi, choix)
	serveur.avancer(0.3)
end
local function proposees(): { string }
	return string.split(lu("Arenes") or "", ",")
end
-- Personne ne vote : le cycle tourne tout seul, sans rien lancer.
local debuts = {}
for _ = 1, 45 do
	serveur.avancer(1)
	debuts[math.round(lu("Fin"))] = true
	assert(lu("Etat") == "Mode" and reste() > -1 and reste() <= Vote.Duree.Mode + 0.5 and robots() == 0, `{lu("Etat")}, {reste()} s`)
end
local n = 0
for _ in debuts do
	n += 1
end
assert(n >= 3, `{n} cycles en 45 s`)

-- Les demandes absurdes ne comptent pas. On peut changer d'avis ; la fin ne bouge pas.
for _, x in { { "Voter" }, { "Voter", "Carte", "Arene" }, { "Voter", "Mode", "Libre" }, { "Voter", {}, "Arene" }, { "Voter", "Robots", 9 }, { "Rejoindre" }, { "Libre", "Hangar" }, { "Libre", {} }, { 3 }, {} } :: { any } do
	serveur.envoyer(un, "Vote", table.unpack(x))
	serveur.avancer(0.3)
end
sain("demandes absurdes")
assert(lu("Votants") == 0 and Cartes.carteDe(un).Nom == "Hangar")
while reste() < 12 do
	serveur.avancer(0.5)
end
local fin = lu("Fin")
voter(un, "Mode", "Survie")
assert(lu("Votants") == 1 and lu("Mode_Survie") == 1 and un:GetAttribute("VoteMode") == "Survie", "vote perdu")
voter(un, "Mode", "Equipes")
voter(deux, "Mode", "Equipes")
assert(lu("Votants") == 2 and lu("Mode_Survie") == nil and lu("Mode_Equipes") == 2 and lu("Robots_0") == 2, "changer d'avis compte deux fois")
assert(math.abs(lu("Fin") - fin) < 0.1, "la fin du vote bouge")
while lu("Etat") == "Mode" do
	serveur.avancer(0.2)
end
-- L'arène ensuite, parmi celles du cycle.
assert(lu("Etat") == "Carte" and lu("Mode") == "Equipes" and #proposees() == 3 and lu("Votants") == 0 and math.abs(reste() - Vote.Duree.Carte) < 1, `{lu("Etat")} {lu("Mode")} {lu("Arenes")}`)
voter(un, "Mode", "Duel")
assert(lu("Votants") == 0 and lu("Mode") == "Equipes", "on revote le mode après coup")
voter(un, "Carte", "Arene")
voter(trois, "Carte", "Casse") -- il n'avait pas voté pour le mode : il vote quand même
voter(deux, "Carte", "Arene")
assert(reste() <= Vote.Presse + 0.1, `tout le monde a voté, et on attend {reste()} s`)
serveur.avancer(Vote.Presse + 0.5)
sain("fin du vote")
assert(lu("Etat") == "Partie" and lu("Mode") == "Equipes" and lu("Carte") == "Arene" and lu("Robots") == 0 and lu("Votants") == 0 and lu("Fin") == nil, "la partie devait être annoncée")
assert(un:GetAttribute("VoteMode") == nil and un:GetAttribute("VoteCarte") == nil and fiche:GetAttribute("Mode") == "Equipes" and fiche:GetAttribute("Etat") == "Attente")
assert(Cartes.carteDe(un).Nom == "Hangar" and robots() == 0, "personne ne devait être déplacé")
-- On ne vote plus pendant la partie ; on la rejoint quand on veut.
serveur.envoyer(trois, "Vote", "Voter", "Mode", "Duel")
serveur.envoyer(un, "Vote", "Rejoindre")
serveur.envoyer(deux, "Vote", "Rejoindre")
serveur.avancer(0.5)
assert(lu("Votants") == 0 and Cartes.carteDe(un).Nom == "Arene" and Cartes.carteDe(deux).Nom == "Arene" and Cartes.carteDe(trois).Nom == "Hangar")
serveur.avancer(Modes.Attente + 6)
sain("partie")
assert(fiche:GetAttribute("Etat") == "Jeu" and robots() == 2 and fiche:GetAttribute("Total") == 2, `{fiche:GetAttribute("Etat")}, {robots()} robots sans en avoir demandé`)
serveur.avancer(20)
-- Quelqu'un qui vient d'entrer sur le serveur, sans avoir voté, joue aussitôt.
local quatre = serveur.entrer("Noé")
serveur.avancer(1)
serveur.envoyer(quatre, "Vote", "Rejoindre")
serveur.envoyer(trois, "Vote", "Rejoindre")
serveur.avancer(1)
sain("en retard")
assert(robots() == 4 and fiche:GetAttribute(`Camp_{trois.UserId}`) and fiche:GetAttribute(`Camp_{quatre.UserId}`), "arrivé en retard, il ne joue pas")
serveur.sortir(quatre)
-- Rejoindre encore, une fois dedans, ne refait pas le robot.
local mien = serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{trois.UserId}`)
serveur.envoyer(trois, "Vote", "Rejoindre")
serveur.envoyer(trois, "Vote", "Libre", "Arene")
serveur.avancer(1)
assert(serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{trois.UserId}`) == mien, "son robot est refait")
-- Quelqu'un ne veut pas jouer : il va se battre librement ailleurs.
serveur.envoyer(trois, "Vote", "Libre", "Casse")
serveur.avancer(1)
assert(Cartes.carteDe(trois).Nom == "Casse" and fiche:GetAttribute("Etat") == "Jeu")
-- Ils partent tous les deux : la partie s'arrête, le cycle repart.
Cartes.aller(deux, "Hangar")
Cartes.aller(un, "Hangar")
serveur.avancer(1)
sain("abandon")
assert(lu("Etat") == "Mode" and lu("Mode") == nil and lu("Carte") == nil and fiche:GetAttribute("Mode") == nil, "le vote ne revient pas")

-- Seul : ça va vite. Il veut des robots IA, et ce choix lui reste au cycle suivant.
serveur.sortir(deux)
serveur.sortir(trois)
local function lancer(joueur: any, mode: string)
	voter(joueur, "Mode", mode)
	assert(reste() < Vote.Presse + 0.1, `seul, il attend {reste()} s`)
	serveur.avancer(Vote.Presse + 0.3)
	assert(lu("Etat") == "Carte", lu("Etat"))
	voter(joueur, "Carte", "Arene")
	serveur.avancer(Vote.Presse + 0.3)
	assert(lu("Etat") == "Partie" and lu("Carte") == "Arene", lu("Etat"))
	sain(mode)
end
voter(un, "Robots", 1)
assert(un:GetAttribute("VoteRobots") == 1 and lu("Votants") == 0, "choisir des robots n'est pas voter")
lancer(un, "Duel")
assert(lu("Robots") == 1)
serveur.envoyer(un, "Vote", "Rejoindre")
serveur.avancer(12)
assert(fiche:GetAttribute("Etat") == "Jeu" and robots() == 2, `{fiche:GetAttribute("Etat")}, {robots()} robots`)
local Combat = serveur.charger("src/server/Services/CombatService.luau")
for _ = 1, 40 do
	if fiche:GetAttribute("Etat") == "Fin" then
		break
	end
	for _, m in serveur.robots() do
		if m.Name:find("^IA_") and not m:GetAttribute("Detruit") and fiche:GetAttribute("Etat") == "Jeu" then
			Combat.user(m, 1e4)
		end
	end
	serveur.avancer(1)
end
sain("duel gagné")
serveur.avancer(0.5)
assert(fiche:GetAttribute("Etat") == "Fin" and lu("Etat") == "Mode" and reste() > Vote.Duree.Mode - 4, "le vote suivant n'est pas lancé")
-- Il vote tout de suite : la partie suivante remplace le résultat, dans la même arène, et il y est déjà.
lancer(un, "Chacun")
assert(fiche:GetAttribute("Mode") == "Chacun" and lu("Robots") == 1, `{fiche:GetAttribute("Mode")}, robots {lu("Robots")}`)
serveur.avancer(9)
assert(fiche:GetAttribute("Etat") == "Jeu" and robots() == 6, `{fiche:GetAttribute("Etat")}, {robots()} robots`)
serveur.envoyer(un, "Partie", "Arreter")
serveur.avancer(1)
assert(lu("Etat") == "Mode" and robots() == 1, "arrêtée, elle ne rend pas la main au vote")

-- Le battle royale ne se rejoint pas une fois lancé : qui arrive regarde. Avant le départ, tout le monde entre.
lancer(un, "Royale")
serveur.envoyer(un, "Vote", "Rejoindre")
local cinq, six = serveur.entrer("Zoé"), serveur.entrer("Tom")
serveur.avancer(0.5)
serveur.envoyer(cinq, "Vote", "Rejoindre")
while fiche:GetAttribute("Etat") ~= "Jeu" do
	serveur.avancer(0.5)
end
assert(fiche:GetAttribute(`Camp_{cinq.UserId}`), "arrivée avant le départ, elle ne joue pas")
serveur.avancer(3)
serveur.envoyer(six, "Vote", "Rejoindre")
serveur.avancer(2)
sain("battle royale")
assert(Cartes.carteDe(six).Nom == "Arene" and not fiche:GetAttribute(`Camp_{six.UserId}`) and not serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{six.UserId}`), "on entre dans un battle royale lancé")
for _, j in { un, cinq, six } do
	Cartes.aller(j, "Hangar")
end
serveur.avancer(1)
-- Le seul votant s'en va : le vote continue sans rien lancer.
assert(lu("Etat") == "Mode")
voter(un, "Mode", "Royale")
serveur.sortir(un)
serveur.avancer(Vote.Duree.Mode + 1)
sain("votant parti")
assert(lu("Etat") == "Mode" and lu("Votants") == 0 and fiche:GetAttribute("Mode") == nil, "une partie sans votant")
-- Parti entre les deux étapes : pareil.
voter(cinq, "Mode", "Duel")
while lu("Etat") == "Mode" do
	serveur.avancer(0.5)
end
serveur.sortir(cinq)
serveur.avancer(Vote.Duree.Carte + 1)
sain("votant parti entre les étapes")
assert(lu("Etat") == "Mode" and fiche:GetAttribute("Mode") == nil, "une partie sans votant")
-- Qui arrive joue-t-il ? Ce que l'écran dit suit la règle du serveur.
for _, x in {
	{ "Royale", "Attente", 3, 0, "Joue" }, { "Royale", "Compte", 3, 0, "Joue" }, { "Royale", "Jeu", 3, 2, "Regarde" }, { "Duel", "Jeu", 1, 2, "Bientot" }, { "Duel", "Jeu", 2, 0, "Regarde" },
	{ "Survie", "Jeu", 2, 2, "Bientot" }, { "Survie", "Jeu", 6, 2, "Regarde" }, { "Boss", "Jeu", 5, 0, "Joue" }, { "Boss", "Jeu", 6, 0, "Regarde" }, { "Equipes", "Jeu", 5, 0, "Joue" }, { "Roi", "Jeu", 1, 0, "Joue" }, { "Chacun", "Fin", 1, 0, "Regarde" },
} :: { any } do
	local dit = Modes.arrivee(Modes.ParCle[x[1]], x[2], x[3], x[4])
	assert(dit == x[5], `{x[1]} {x[2]} : {dit}`)
end
print("vote : OK")
process.exit(0)
