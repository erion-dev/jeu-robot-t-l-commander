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
for _, x in { { "Duel", "Arene", 5 }, { "Duel", "Arene", -1 }, { "Duel", "Arene", 0 / 0 }, { "Duel", "Arene", "0" }, { "Libre", "Arene", 0 }, { "Duel", "Hangar", 0 }, { {}, {}, {} }, {} } :: { any } do
	assert(Vote.valider(x[1], x[2], x[3]) == nil, "un faux vote passe")
end
local function v(mode: string, carte: string, robots: number): any
	return assert(Vote.valider(mode, carte, robots))
end
local function premier()
	return 1
end
local r = Vote.depouiller({ v("Duel", "Arene", 0), v("Duel", "Casse", 2), v("Royale", "Casse", 0) }, premier)
assert(r.Mode == "Duel" and r.Carte == "Casse" and r.Robots == 0, Vote.ecrire(r))
-- À égalité, chacun a sa chance, et rien qui n'ait pas été choisi.
local vus = {}
for _ = 1, 200 do
	local x = Vote.depouiller({ v("Duel", "Arene", 0), v("Survie", "Abysses", 3) }, function(n)
		return math.random(n)
	end)
	vus[x.Mode], vus[x.Carte], vus[x.Robots] = true, true, true
end
local n = 0
for _ in vus do
	n += 1
end
assert(n == 6 and vus.Duel and vus.Survie and vus.Arene and vus.Abysses and vus[0] and vus[3], `{n} choix différents`)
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
serveur.avancer(40)
assert(lu("Etat") == "Vote" and lu("Fin") == nil and robots() == 0, "le vote part tout seul")

-- Le premier vote lance le compte à rebours ; on peut changer d'avis ; les demandes absurdes ne comptent pas.
for _, x in { { "Voter" }, { "Voter", "Duel", "Hangar", 0 }, { "Voter", {}, "Arene", 9 }, { "Rejoindre" }, { "Libre", "Hangar" }, { "Libre", {} }, { 3 }, {} } :: { any } do
	serveur.envoyer(un, "Vote", table.unpack(x))
	serveur.avancer(0.3)
end
sain("demandes absurdes")
assert(lu("Votants") == 0 and lu("Fin") == nil and Cartes.carteDe(un).Nom == "Hangar")
serveur.envoyer(un, "Vote", "Voter", "Survie", "Casse", 4)
serveur.avancer(0.3)
assert(lu("Votants") == 1 and lu("Mode_Survie") == 1 and math.abs(reste() - Vote.Duree) < 1 and un:GetAttribute("Vote") == "Survie/Casse/4", "vote perdu")
serveur.envoyer(un, "Vote", "Voter", "Equipes", "Arene", 0)
serveur.envoyer(deux, "Vote", "Voter", "Equipes", "Arene", 0)
serveur.avancer(0.3)
assert(lu("Votants") == 2 and lu("Mode_Survie") == nil and lu("Mode_Equipes") == 2 and lu("Robots_0") == 2, "changer d'avis compte deux fois")
assert(reste() > Vote.Presse + 5, "le vote se ferme sans le troisième")
-- Voter en boucle ne repousse pas la fin.
local fin = lu("Fin")
for _ = 1, 5 do
	serveur.envoyer(un, "Vote", "Voter", "Equipes", "Arene", 0)
	serveur.avancer(0.5)
end
assert(math.abs(lu("Fin") - fin) < 0.1, "la fin du vote bouge")
serveur.avancer(Vote.Duree)
sain("fin du vote")
assert(lu("Etat") == "Partie" and lu("Mode") == "Equipes" and lu("Carte") == "Arene" and lu("Robots") == 0 and lu("Votants") == 0, "la partie devait être annoncée")
assert(un:GetAttribute("Vote") == nil and fiche:GetAttribute("Mode") == "Equipes" and fiche:GetAttribute("Etat") == "Attente")
assert(Cartes.carteDe(un).Nom == "Hangar" and robots() == 0, "personne ne devait être déplacé")
-- On ne vote plus pendant la partie ; on la rejoint quand on veut.
serveur.envoyer(trois, "Vote", "Voter", "Duel", "Casse", 0)
serveur.envoyer(un, "Vote", "Rejoindre")
serveur.envoyer(deux, "Vote", "Rejoindre")
serveur.avancer(0.5)
assert(lu("Votants") == 0 and Cartes.carteDe(un).Nom == "Arene" and Cartes.carteDe(deux).Nom == "Arene" and Cartes.carteDe(trois).Nom == "Hangar")
serveur.avancer(Modes.Attente + 6)
sain("partie")
assert(fiche:GetAttribute("Etat") == "Jeu" and robots() == 2 and fiche:GetAttribute("Total") == 2, `{fiche:GetAttribute("Etat")}, {robots()} robots sans en avoir demandé`)
serveur.avancer(20)
serveur.envoyer(trois, "Vote", "Rejoindre")
serveur.avancer(1)
sain("en retard")
assert(robots() == 3 and fiche:GetAttribute(`Camp_{trois.UserId}`), "arrivé en retard, il ne joue pas")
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
-- Ils partent tous les deux : la partie s'arrête, on vote de nouveau quand quelqu'un le veut.
Cartes.aller(deux, "Hangar")
Cartes.aller(un, "Hangar")
serveur.avancer(1)
sain("abandon")
assert(lu("Etat") == "Vote" and lu("Fin") == nil and lu("Mode") == nil and fiche:GetAttribute("Mode") == nil, "le vote ne revient pas")

-- Tout le monde a voté : ça va vite. Puis une partie qui finit relance le vote toute seule, résultat à l'écran.
serveur.sortir(deux)
serveur.sortir(trois)
serveur.envoyer(un, "Vote", "Voter", "Duel", "Arene", 1)
serveur.avancer(0.3)
assert(reste() < Vote.Presse + 0.1, `seul, il attend {reste()} s`)
serveur.avancer(Vote.Presse + 0.5)
assert(lu("Etat") == "Partie")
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
assert(fiche:GetAttribute("Etat") == "Fin" and lu("Etat") == "Vote" and lu("Fin") and reste() > Vote.Suite - 4, "le vote suivant n'est pas lancé")
-- Il vote tout de suite : la partie suivante remplace le résultat, dans la même arène, et il y est déjà.
serveur.envoyer(un, "Vote", "Voter", "Chacun", "Arene", 2)
serveur.avancer(Vote.Presse + 1)
sain("partie suivante")
assert(lu("Etat") == "Partie" and fiche:GetAttribute("Mode") == "Chacun", `{lu("Etat")} {fiche:GetAttribute("Mode")}`)
serveur.avancer(9)
assert(fiche:GetAttribute("Etat") == "Jeu" and robots() == 6, `{fiche:GetAttribute("Etat")}, {robots()} robots`)
serveur.envoyer(un, "Partie", "Arreter")
serveur.avancer(1)
assert(lu("Etat") == "Vote" and lu("Fin") == nil and robots() == 1, "arrêtée, elle ne relance pas le vote")
-- Le seul votant s'en va : le vote s'éteint sans rien lancer.
serveur.entrer("Zoé")
serveur.envoyer(un, "Vote", "Voter", "Royale", "Arene", 0)
serveur.avancer(1)
serveur.sortir(un)
serveur.avancer(Vote.Duree + 1)
sain("votant parti")
assert(lu("Etat") == "Vote" and lu("Votants") == 0 and lu("Fin") == nil and fiche:GetAttribute("Mode") == nil, "une partie sans votant")
print("vote : OK")
process.exit(0)
