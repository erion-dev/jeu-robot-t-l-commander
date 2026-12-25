--!strict
-- Seul juge du combat : tirs, dégâts, pattes arrachées, équilibre, destruction et score.
-- Les écrans demandent (Tirer, Frapper, Arracher, Bloquer, Remettre) et montrent ; l'état d'un robot est dans ses attributs :
--   Tete, Corps, Equilibre (0 à 100), Pattes (un chiffre par patte), PattesPourcent (« 100,65,... »),
--   Chute, Prise (tenu ou tenant), Tient (sa pince tient une patte ennemie), Tend (pince tendue), Bloque, Protege, Detruit, Canon (Pret, Chauffe, Tir, Vide),
--   Bouclier (0 à 100), BouclierCasse (brisé, pas encore revenu), Etourdi (sonné par son bouclier brisé),
--   Chaleur (0 à 100, nil : froid), Surchauffe (ni coup ni laser tant qu'il n'a pas refroidi),
--   Eliminations (robots détruits sans l'être soi-même), Grenades (prêtes à lancer), Equipe (son camp dans une partie, voir Modes),
--   Capacite, CapaciteRepos, Entrave, Carapace (voir CapaciteService),
--   Outils (outil au bout de chaque patte, voir Modifs), Ralenti (touché par un canon cryo),
--   Vitre (0 à 100, ce qui reste de la vitre du pilote ; 0 : il est à découvert ; nil : ce robot n'a pas de poste),
--   Captif, CaptifArme (le joueur à pied que tient sa pince, voir PiloteService),
--   Taille (2,8 : le géant du combat de boss, voir Robots/Taille ; nil : 1), Resistance (ses dégâts sont divisés par ce nombre),
--   Gele (immobile avant le départ d'une partie, ou pendant la scène de son entrée).

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Armes = require(Robots.Armes)
local Capacites = require(Robots.Capacites)
local Combat = require(Robots.Combat)
local Epave = require(Robots.Epave)
local Equilibre = require(Robots.Equilibre)
local Membre = require(Robots.Membre)
local Modes = require(ReplicatedStorage.Shared.Modes)
local Conduite = require(Robots.Conduite)
local Modifs = require(Robots.Modifs)
local Pilote = require(Robots.Pilote)
local Taille = require(Robots.Taille)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local CapaciteService = require(script.Parent.CapaciteService)
local DemolitionService = require(script.Parent.DemolitionService)
local MembreService = require(script.Parent.MembreService)
local PiloteService = require(script.Parent.PiloteService)

local CombatService = {}

local PAS_EQUILIBRE = 0.1
local DUREE_CHUTE = 1.9
local COUPABLE = 6 -- secondes : détruit par la carte aussi vite après un coup, c'est l'autre qui a gagné

type Prise = { Cible: any, Patte: number, Fin: number }
type Robot = {
	Modele: Model,
	Racine: BasePart,
	Joueur: Player?,
	Taille: number, -- 1, ou plus pour le géant du combat de boss
	Charges: { [Model]: boolean }, -- robots déjà percutés pendant cet élan
	Equipe: number, -- 0 : seul contre tous
	Gele: number, -- immobile jusqu'à cet instant
	Compte: number, -- pareil, mais pour le départ d'une partie seulement
	Tete: number,
	Corps: number,
	Vitre: number?, -- nil : pas de pilote dedans
	Decouvert: number, -- vitre brisée : rien n'arrive au pilote avant cet instant
	VeutBloquer: boolean,
	Bloque: boolean,
	Bouclier: Combat.Bouclier,
	Etourdi: number, -- sonné jusqu'à cet instant
	Chaleur: Combat.Chaleur,
	VeutTendre: boolean,
	Tend: boolean,
	Arme: boolean, -- prêt à lancer la patte qu'il porte dès qu'il lâche
	Elan: number, -- percute un robot jusqu'à cet instant
	ElanVers: Vector3,
	Eliminations: number, -- à la suite
	Grenades: number,
	Equipement: Modifs.Equipement,
	Outils: string, -- une lettre par patte
	Carcasse: boolean, -- une épave dans laquelle un pilote est remonté
	Origines: { [number]: string }, -- équipement de chaque patte prise à un autre robot : elle garde ses couleurs et son blindage
	Ralenti: number, -- gelé par un canon cryo jusqu'à cet instant
	Paralyse: number, -- dernière fois qu'une fourche électrique l'a paralysé
	Pattes: { number },
	Etat: Equilibre.Etat,
	Jauge: number,
	Releve: number, -- moment où il se relève
	Protege: number,
	Tir: number,
	Arrache: number,
	Coup: number,
	Serie: number,
	DernierCoup: number,
	Recharge: number, -- temps de recharge de ce dernier coup
	Pousse: number, -- dernier coup reçu
	Par: Model?, -- et de qui : si la carte l'achève juste après (lave, train), c'est à lui que ça compte
	ParQuand: number,
	Recul: number, -- dernier tir de laser reçu
	Renverse: boolean, -- va tomber
	Prise: Prise?,
	Salve: Combat.Salve?,
	Sommet: number, -- point le plus haut depuis le décollage
	Hauteur: number, -- au-dessus du sol, 0 quand il marche
	Ecrase: number, -- dernier écrasement
	Rebond: boolean, -- a déjà écrasé pendant ce saut : doit retoucher le sol
	Force: number, -- dégâts multipliés (niveau du robot IA)
	Rage: boolean, -- le géant, blessé
	Pietine: number, -- dernière fois que le géant lui a marché dessus
	Avant: Vector3, -- où il était au dernier contrôle
	Pousser: ((Vector3, number?, Conduite.Traine?) -> ())?, -- robot IA : conduit par le serveur
	Agi: number, -- dernière action, ou dernier coup reçu : arrête une émote
	Refaire: () -> (),
}
type Lame = { Auteur: Robot, Position: Vector3, Vers: Vector3, Reste: number, Touches: { [Model]: boolean } }
-- `Renvoi` : ce tir a rebondi sur la carapace d'un crabe ; force qui lui reste.
type Projectile = { Tireur: Robot, Numero: number, Position: Vector3, Direction: Vector3, Fin: number, Renvoi: number?, Canon: Modifs.Canon, Parcouru: number }

local robots: { [Model]: Robot } = {}
local projectiles: { Projectile } = {}
local lames: { Lame } = {} -- croissants de plasma en vol
local rayonSol = RaycastParams.new()
rayonSol.FilterType = Enum.RaycastFilterType.Include
local evenements: { [string]: RemoteEvent } = {}

local frapper: (Robot, number, number) -> ()
local surDestruction: { (Model, Model?, string?) -> () } = {}
local impacts: { (string, Vector3, number, Model) -> () } = {} -- un tir, un coup ou un souffle vient de toucher la carte
local ramasseur: Robot? -- celui qui arrache en ce moment : la patte reste dans sa pince

-- Point de départ d'un objet, ramené avant le mur s'il y en a un.
local function horsMur(r: Robot, place: Vector3, gros: boolean?): Vector3
	local centre = r.Racine.Position + Vector3.new(0, 1, 0)
	local delta = place - centre
	local mur = workspace:Spherecast(centre, if gros then Membre.Epave.Rayon else Membre.Rayon, delta, rayonSol)
	return if mur then centre + delta.Unit * math.max(mur.Distance - 0.1, 0) else place
end

-- Il laisse tomber ce qu'il porte.
local function lacher(r: Robot)
	local m = MembreService.porte(r.Modele)
	r.Arme = false
	PiloteService.lacher(r.Modele)
	if m then
		MembreService.lancer(m, horsMur(r, r.Racine.Position + r.Racine.CFrame.LookVector * 4.5 + Vector3.new(0, 3, 0), m.Genre == "Epave"), r.Racine.CFrame.LookVector * 5 + Vector3.new(0, 8, 0), nil)
	end
end

-- Le pilote que ce robot a chassé du sien meurt au premier coup : un tir ou une lame qui passe près de lui, un souffle autour de lui.
local function ligne(r: Robot, de: Vector3, vers: Vector3, large: number?)
	PiloteService.faucher(r.Modele, function(place)
		return Pilote.ecart(place, de, vers) < (large or Pilote.Taille)
	end, vers - de)
end
local function souffler(r: Robot, centre: Vector3, rayon: number)
	PiloteService.faucher(r.Modele, function(place)
		local ecart = place - centre
		return (ecart * Vector3.new(1, 0, 1)).Magnitude < rayon and math.abs(ecart.Y) < 8 * r.Taille
	end)
end

-- Du pied de l'un au pied de l'autre : entre deux robots ordinaires, d'un centre à l'autre.
local function entre(a: Robot, b: Robot): Vector3
	return Taille.ecart(a.Racine.Position, a.Taille, b.Racine.Position, b.Taille, Arachnide.Racine.Hauteur)
end

-- Un géant encaisse mieux : ses dégâts sont divisés par ce nombre.
local function resistance(r: Robot): number
	return if r.Taille > 1 then math.max((r.Modele:GetAttribute("Resistance") or 1) :: number, 1) else 1
end

-- Il pousse les autres, et on ne le bouscule presque pas.
local function peser(r: Robot, poussee: Vector3): Vector3
	if CapaciteService.ferme(r.Modele) then
		return poussee * Capacites.Carapace.Bouscule
	end
	return if r.Taille > 1 then poussee * Taille.Geant.Poussee else poussee
end

-- Le décor que ce robot vient de frapper se casse, s'il est géant. `place` : du monde.
local function demolir(r: Robot, place: Vector3, rayon: number, bas: number, haut: number, sens: Vector3, force: number)
	if r.Taille > 1 then
		DemolitionService.choc(Liste.Cartes[r.Modele:GetAttribute("Carte") :: string], place, rayon, bas, haut, sens, force)
	end
end

-- `place` : du monde. Ce qui traîne sur la carte et réagit aux chocs (barils) l'apprend.
local function heurter(r: Robot, place: Vector3, rayon: number)
	for _, faire in impacts do
		faire(r.Modele:GetAttribute("Carte") :: string, place, rayon, r.Modele)
	end
end

local function vivant(r: Robot): boolean
	return r.Tete > 0 and r.Racine:IsDescendantOf(workspace)
end

-- `autre` est-il un adversaire de `r` ? Rien de ce que fait un robot ne blesse son propre camp.
local function ennemis(r: Robot, autre: Robot): boolean
	return autre ~= r and not Modes.allies(r.Equipe, autre.Equipe)
end

local function ecrire(r: Robot)
	r.Modele:SetAttribute("Tete", math.ceil(r.Tete))
	r.Modele:SetAttribute("Corps", math.ceil(r.Corps))
	local pourcent = {}
	for i, vie in r.Pattes do
		pourcent[i] = tostring(math.ceil(vie / Combat.ViePatte * 100))
	end
	r.Modele:SetAttribute("Vitre", if r.Vitre then math.ceil(r.Vitre / Combat.Vitre.Vie * 100) else nil)
	r.Modele:SetAttribute("PattesPourcent", table.concat(pourcent, ","))
	r.Modele:SetAttribute("Pattes", Combat.texte(r.Pattes))
	r.Modele:SetAttribute("Equilibre", math.round(r.Jauge))
end

-- La vitre arrête les tirs ; brisée, c'est le pilote lui-même qu'ils touchent.
local function vitrer(r: Robot)
	for nom, la in { ZoneVitre = r.Vitre ~= nil and r.Vitre > 0, ZonePilote = r.Vitre == 0 } :: { [string]: boolean } do
		local z = r.Modele:FindFirstChild(nom)
		if z and z:IsA("BasePart") then
			z.CanQuery = la
		end
	end
end

-- La patte `i` vient de cet équipement (nil : elle est à lui). Tous les écrans la montrent telle quelle.
local function greffer(r: Robot, i: number, origine: string?)
	local sienne = origine == nil or origine == Modifs.ecrire(r.Equipement)
	r.Origines[i] = if sienne then nil else origine
	r.Modele:SetAttribute(`Patte{i}`, r.Origines[i])
end

-- L'équipement d'où vient cette patte ; nil : le robot lui-même.
local function equipement(r: Robot, patte: number?): Modifs.Equipement
	local origine = if patte then r.Origines[patte] else nil
	return if origine then Modifs.lire(origine) else r.Equipement
end

-- La patte `i` quitte le robot et devient un objet : la même patte, avec son outil, son blindage et ses couleurs.
local function detacher(r: Robot, i: number, vitesse: number): MembreService.Objet
	local origine = r.Origines[i] or Modifs.ecrire(r.Equipement)
	greffer(r, i, nil)
	r.Pattes[i] = 0
	local z = r.Modele:FindFirstChild(`ZonePatte{i}`)
	if z and z:IsA("BasePart") then
		z.CanQuery = false
	end
	r.Etat = Equilibre.etat(Combat.texte(r.Pattes))
	local dehors = r.Racine.CFrame:VectorToWorldSpace(Equilibre.pied(i).Unit) :: Vector3
	return MembreService.creer("Patte", Arachnide.Pattes[i].Cote, horsMur(r, r.Racine.Position + (dehors * 4 + Vector3.new(0, 1, 0)) * r.Taille), dehors * vitesse + Vector3.new(0, 20, 0), {
		Taille = if r.Taille > 1 then r.Taille else nil,
		Outil = Modifs.bout(r.Outils, i),
		Equipement = origine,
	})
end

-- Le robot détruit reste d'un seul tenant : une à trois pattes en tombent, le reste devient un objet qu'on peut ramasser et lancer.
-- `entier` : il n'a perdu que son pilote.
local function laisserEpave(r: Robot, auteur: Robot?, entier: boolean): MembreService.Objet
	local restantes = {}
	for i, vie in r.Pattes do
		if vie > 0 then
			table.insert(restantes, i)
		end
	end
	for _ = 1, if entier then 0 else math.min(math.random(Epave.Membres[1], Epave.Membres[2]), #restantes) do
		detacher(r, table.remove(restantes, math.random(#restantes)) :: number, 12)
	end
	local vers = if auteur and auteur ~= r then (r.Racine.Position - auteur.Racine.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	local elan = if vers.Magnitude > 1 then vers.Unit * 9 else Vector3.zero
	local centre = r.Racine.Position + Vector3.new(0, (Epave.Centre - Arachnide.Racine.Hauteur) * r.Taille, 0)
	local details = { Taille = if r.Taille > 1 then r.Taille else nil, Pattes = Combat.texte(r.Pattes), Robot = r.Modele.Name, Outils = r.Outils, Equipement = r.Modele:GetAttribute("Equipement"), Poste = r.Modele:GetAttribute("Poste"), Vitre = r.Modele:GetAttribute("Vitre") }
	for i, origine in r.Origines do
		details[`Patte{i}`] = origine
	end
	return MembreService.creer("Epave", nil, centre, elan + Vector3.new(0, 11, 0), details)
end

-- `fin` : ce qui est arrivé à son pilote à découvert, « Tue » dans son siège ou « Sorti » par une pince ; nil : c'est le robot qui est cassé.
local function detruire(r: Robot, auteur: Robot?, fin: string?)
	r.Tete = 0
	CapaciteService.arreter(r)
	lacher(r)
	local epave = laisserEpave(r, auteur, fin ~= nil)
	if r.Carcasse then
		task.delay(0.35, MembreService.user, epave, 99) -- cette fois elle explose : on n'y remonte pas deux fois
	end
	r.Racine.Anchored = true
	r.Racine.CanCollide = false
	for _, p in r.Modele:GetChildren() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
	ecrire(r)
	r.Modele:SetAttribute("Detruit", true)
	-- Une carcasse ne vaut rien : sinon, on compterait deux fois le même robot.
	if auteur and auteur ~= r and auteur.Joueur and not r.Carcasse then
		local score = auteur.Joueur:FindFirstChild("leaderstats")
		local valeur = score and score:FindFirstChild("Destructions") :: IntValue?
		if valeur then
			valeur.Value += 1
		end
	end
	-- Série : elle ne compte que pour un robot encore debout. Elle repart de zéro avec le robot suivant.
	local gagne = false
	if auteur and auteur ~= r and vivant(auteur) and not r.Carcasse then
		auteur.Eliminations += 1
		if auteur.Joueur and auteur.Eliminations % Combat.Grenade.Serie == 0 then
			gagne = true
			auteur.Grenades = math.min(auteur.Grenades + 1, Combat.Grenade.Maximum)
			auteur.Modele:SetAttribute("Grenades", auteur.Grenades)
		end
		auteur.Modele:SetAttribute("Eliminations", auteur.Eliminations)
	end
	evenements.DetruitVu:FireAllClients(if auteur ~= r then auteur and auteur.Modele else nil, r.Modele, if auteur and not r.Carcasse then auteur.Eliminations else 0, gagne)
	for _, faire in surDestruction do
		faire(r.Modele, if auteur and auteur ~= r then auteur.Modele else nil, fin)
	end
	-- Le pilote d'un robot détruit est à pied : c'est PiloteService qui dit quand il en a un autre.
	if not r.Joueur then
		task.delay(Combat.Retour, function()
			if r.Modele.Parent then
				r.Refaire()
			end
		end)
	end
end

local function desequilibrer(r: Robot, force: number)
	if CapaciteService.ferme(r.Modele) then
		force *= Capacites.Carapace.Bouscule
	end
	r.Jauge = math.max(0, r.Jauge - Equilibre.choc(force, r.Etat.Stabilite) * (if r.Taille > 1 then Taille.Geant.Choc else 1))
end

-- (Une fonction : l'analyse de types se trompe sur un test direct de `r.Bloque`.)
-- Dans sa carapace, un crabe ne peut rien faire non plus.
local function enGarde(r: Robot): boolean
	return r.Bloque or CapaciteService.ferme(r.Modele)
end

-- Met à jour la garde : impossible en tombant, bouclier brisé, tenu par une pince ou sans patte. Une carcasse n'a pas de bouclier.
local function garder(r: Robot)
	local bloque: boolean = r.VeutBloquer
		and vivant(r)
		and os.clock() >= r.Releve
		and r.Etat.Restantes > 0
		and not r.Carcasse
		and not r.Bouclier.Casse
		and not r.Modele:GetAttribute("Prise")
		and not CapaciteService.ferme(r.Modele)
	r.Bloque = bloque
	r.Modele:SetAttribute("Bloque", if bloque then true else nil)
end

-- Où il regarde (radians, dans le monde).
local function regard(r: Robot): number
	local _, cap = r.Racine.CFrame:ToOrientation()
	return (r.Modele:GetAttribute("ViseeLacet") or cap) :: number
end

local function montrerBouclier(r: Robot)
	r.Modele:SetAttribute("Bouclier", math.ceil(r.Bouclier.Vie))
	r.Modele:SetAttribute("BouclierCasse", if r.Bouclier.Casse then true else nil)
end

local function montrerChaleur(r: Robot)
	r.Modele:SetAttribute("Chaleur", if r.Chaleur.Niveau > 0 then math.ceil(r.Chaleur.Niveau) else nil)
	r.Modele:SetAttribute("Surchauffe", if r.Chaleur.Trop then true else nil)
end

-- Il attaque : il chauffe.
local function echauffer(r: Robot, force: number)
	Combat.echauffer(r.Chaleur, force, os.clock())
	montrerChaleur(r)
end

-- Son bouclier vient de se briser, ou une fourche l'a paralysé : il reste sur place, sans défense, un court moment.
local function sonner(r: Robot, duree: number)
	r.Etourdi = math.max(r.Etourdi, os.clock() + duree)
	r.Releve = math.max(r.Releve, r.Etourdi)
	r.Elan = 0
	r.Salve = nil
	r.Arme = false
	r.Jauge = math.max(r.Jauge, Combat.Bouclier.Reste)
	r.Modele:SetAttribute("Etourdi", true)
	garder(r)
end

-- Ce coup, qui avance vers `attaque`, est-il arrêté par la garde ? `force` : ses dégâts entiers, qui usent le bouclier.
local function pare(r: Robot, attaque: Vector3, force: number): boolean
	if not r.Bloque then
		return os.clock() - r.Bouclier.Brise < 0.05 -- le coup qui le brise est encore arrêté en entier
	end
	local site = (r.Modele:GetAttribute("ViseeSite") or 0) :: number
	if not Combat.pare(Combat.direction(regard(r), 0), attaque, Combat.gardeHaute(site)) then
		return false
	end
	if Combat.userBouclier(r.Bouclier, force / resistance(r), os.clock()) then
		sonner(r, Combat.Bouclier.Etourdi)
	end
	montrerBouclier(r)
	return true
end

type Zone = "Tete" | "Corps" | "Patte" | "Vitre"

-- Partie du robot à laquelle appartient cette zone invisible (RobotService.fabriquer).
local function zoneDe(touchee: Instance): (Zone, number?)
	local patte = tonumber(touchee.Name:match("^ZonePatte(%d)$"))
	return if patte then "Patte" elseif touchee.Name == "ZoneTete" then "Tete" elseif touchee.Name == "ZoneVitre" or touchee.Name == "ZonePilote" then "Vitre" else "Corps", patte
end

-- Son bouclier a arrêté ce coup : ce qui passe ne tue pas le pilote à découvert, le robot l'encaisse.
local function abriter(r: Robot, zone: Zone, bloque: boolean): Zone
	return if zone == "Vitre" and bloque and r.Vitre == 0 then "Corps" else zone
end

-- Le coup, qui avance vers `sens`, arrive-t-il du côté du pilote ? De -1 (de face) à 1 (dans son dos) ; nil : pas de pilote ici.
local function deDos(r: Robot, sens: Vector3): number?
	local plat = sens * Vector3.new(1, 0, 1)
	return if r.Vitre and plat.Magnitude > 0.1 then plat.Unit:Dot((r.Racine.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit) else nil
end

-- Abîme une partie. Renvoie vrai si une patte est arrachée. Le robot est détruit quand sa tête est cassée, ou son pilote tué à découvert.
local function blesser(r: Robot, auteur: Robot, zone: Zone, degats: number, patte: number?): boolean
	local arrachee = false
	r.Agi = os.clock()
	if auteur ~= r then
		r.Par, r.ParQuand = auteur.Modele, r.Agi
	end
	-- Son blindage ; ce qui arrache une patte d'un coup passe toujours, et la zone use tout le monde pareil.
	if degats < Combat.ViePatte and auteur ~= r then
		degats *= Modifs.subit(equipement(r, if zone == "Patte" then patte else nil))
	end
	if auteur ~= r then
		degats /= resistance(r)
	end
	if auteur ~= r and CapaciteService.ferme(r.Modele) then
		-- La carapace couvre tout : ni patte arrachée, ni vitre, et presque rien ne passe.
		zone = if zone == "Tete" then "Tete" else "Corps"
		degats = CapaciteService.encaisser(r, math.min(degats, Combat.ViePatte))
	end
	if zone == "Tete" then
		r.Tete = math.max(0, r.Tete - degats * (if r.Corps <= 0 then Combat.TeteExposee else 1))
	elseif zone == "Vitre" and r.Vitre then
		if r.Vitre <= 0 then
			if auteur ~= r and degats > 0 and os.clock() >= r.Decouvert then
				detruire(r, auteur, "Tue")
			end
			return false
		end
		r.Vitre = math.max(0, r.Vitre - degats)
		-- La salve qui la brise ne tue jamais le pilote, même un rayon continu qui dure encore.
		r.Decouvert = math.max(os.clock() + Combat.Vitre.Repit, if auteur.Salve then auteur.Salve.Fin + 0.3 else 0)
		vitrer(r)
	elseif zone == "Patte" and patte and r.Pattes[patte] > 0 then
		r.Pattes[patte] = math.max(0, r.Pattes[patte] - degats)
		if r.Pattes[patte] == 0 then
			arrachee = true
			r.Corps = math.max(0, r.Corps - Combat.DegatsArrachee / math.sqrt(resistance(r)))
			local membre = detacher(r, patte, 15)
			desequilibrer(r, 40)
			if r.Etat.Restantes == 0 then
				lacher(r)
			end
			if ramasseur and ramasseur.Taille == 1 and r.Taille == 1 and not MembreService.porte(ramasseur.Modele) then
				MembreService.donner(membre, ramasseur.Modele)
			end
		end
	else
		r.Corps = math.max(0, r.Corps - degats)
	end
	if r.Tete <= 0 then
		detruire(r, auteur)
	else
		if r.Taille > 1 and not r.Rage and Taille.enrage(r.Tete, r.Corps) then
			r.Rage = true
			r.Force *= Taille.Geant.Rage.Force
			r.Modele:SetAttribute("Rage", true) -- Conduite et les écrans le lisent
		end
		ecrire(r)
	end
	return arrachee
end

local function rayonPour(tireur: Robot): RaycastParams
	local liste: { Instance } = { workspace:FindFirstChild("Arene") :: Instance }
	for modele, r in robots do
		if ennemis(tireur, r) and vivant(r) then
			table.insert(liste, modele)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = liste
	return params
end

-- Recul d'un robot touché par un laser. Renvoie la poussée, que le joueur touché applique lui-même.
local function reculer(cible: Robot, direction: Vector3, force: number, bloque: boolean): Vector3
	local poussee = peser(cible, direction * Vector3.new(1, 0, 1) * force * (if bloque then 0.3 else 1))
	cible.Recul = os.clock()
	if cible.Pousser and vivant(cible) then
		cible.Pousser(poussee)
	end
	return poussee
end

-- Touché par un canon cryo : il ralentit un moment.
local function refroidir(canon: Modifs.Canon, cible: Robot, bloque: boolean)
	if canon.Ralentit and not bloque and vivant(cible) and cible.Taille == 1 then
		cible.Ralenti = os.clock() + Modifs.Gel.Duree
		cible.Modele:SetAttribute("Ralenti", true)
	end
end

-- La carapace d'un crabe renvoie ce tir : il est à lui maintenant.
local renvois = 0
local function renvoyer(r: Robot, p: Projectile, place: Vector3)
	renvois -= 1 -- des numéros à part : ceux des joueurs sont positifs
	local d = Capacites.ricochet(p.Direction, math.random() * 2 - 1, math.random() * 2 - 1)
	table.insert(projectiles, { Tireur = r, Numero = renvois, Position = place + d * 1.5, Direction = d, Fin = os.clock() + Combat.Duree, Renvoi = Capacites.Carapace.Renvoi, Canon = p.Canon, Parcouru = p.Parcouru })
	evenements.TirVu:FireAllClients(r.Modele, renvois, place + d * 1.5, d, p.Tireur.Modele) -- il garde l'allure de celui qui l'a tiré
end

local function toucher(p: Projectile, resultat: RaycastResult)
	local canonTireur = p.Canon
	local modele = resultat.Instance:FindFirstAncestorOfClass("Model")
	local r = modele and robots[modele]
	local arrachee, bloque, zone, poussee = false, false, "Corps" :: Zone, nil :: Vector3?
	if r and os.clock() >= r.Protege then
		local patte
		zone, patte = zoneDe(resultat.Instance)
		local degats = (Combat.Rafale.Degats :: { [string]: number })[zone] * canonTireur.Force * Modifs.portee(canonTireur, p.Parcouru) * p.Tireur.Force * (p.Renvoi or 1)
		bloque = pare(r, p.Direction, degats)
		zone = abriter(r, zone, bloque)
		desequilibrer(r, (if bloque then 3 else 4) * canonTireur.Poussee / (canonTireur.Plombs or 1) ^ 0.6)
		arrachee = blesser(r, p.Tireur, zone, degats * (if bloque then canonTireur.Perce or Combat.Parade else 1), patte)
		poussee = reculer(r, p.Direction, Combat.Rafale.Poussee * canonTireur.Poussee / (canonTireur.Plombs or 1) ^ 0.6, bloque)
		if CapaciteService.ferme(r.Modele) and not p.Renvoi then
			bloque = true -- à l'écran, il ricoche
			renvoyer(r, p, resultat.Position)
		end
		refroidir(p.Canon, r, bloque)
	else
		r = nil
		heurter(p.Tireur, resultat.Position, 1.6)
		if p.Tireur.Taille > 1 then
			DemolitionService.toucher(Liste.Cartes[p.Tireur.Modele:GetAttribute("Carte") :: string], resultat.Instance, resultat.Position, p.Direction)
		end
	end
	evenements.ImpactVu:FireAllClients(p.Tireur.Modele, p.Numero, resultat.Position, resultat.Normal, r and r.Modele, {
		Zone = zone,
		Arrachee = arrachee,
		Bloque = bloque,
		Poussee = poussee,
	})
end

local function avancerProjectiles(dt: number)
	local maintenant = os.clock()
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		local delta = p.Direction * (p.Canon.Vitesse or Combat.Vitesse) * dt
		local touche = workspace:Spherecast(p.Position, Combat.Rayon * p.Tireur.Taille, delta, rayonPour(p.Tireur))
		ligne(p.Tireur, p.Position, p.Position + p.Direction * (if touche then touche.Distance else delta.Magnitude))
		p.Parcouru += if touche then touche.Distance else delta.Magnitude
		if touche then
			toucher(p, touche)
		end
		p.Position += delta
		if touche or maintenant > p.Fin then
			table.remove(projectiles, i)
		end
	end
end

local function retirerProtection(r: Robot)
	r.Agi = os.clock()
	r.Protege = 0
	r.Modele:SetAttribute("Protege", nil)
end

-- Commence à chauffer le canon. La salve entière est comptée d'avance : lâcher plus tôt ne fait rien gagner.
local function chauffer(r: Robot, mode: Combat.Mode)
	local maintenant = os.clock()
	if not vivant(r) or enGarde(r) or r.Salve or r.Chaleur.Trop or maintenant < r.Etourdi or maintenant < r.Tir - 0.15 then
		return
	end
	echauffer(r, Combat.Surchauffe.Laser)
	if Modifs.canon(r.Equipement).Balles then
		mode = "Rafale"
	end
	local salve = Combat.salve(mode, maintenant, Modifs.canon(r.Equipement))
	r.Salve = salve
	r.Tir = salve.Fin + Modifs.canon(r.Equipement).Recharge
	r.Modele:SetAttribute("Canon", "Chauffe")
	retirerProtection(r)
end

-- Termine la salve et tient à jour l'état du canon, que les autres voient à sa lumière.
local function canon(r: Robot)
	local maintenant = os.clock()
	local s = r.Salve
	if s and (maintenant > s.Fin + 0.5 or s.Coups <= 0 or enGarde(r) or not vivant(r)) then
		r.Salve = nil
		s = nil
	end
	local etat = if s then (if maintenant < s.Debut then "Chauffe" else "Tir") elseif maintenant < r.Tir then "Vide" else "Pret"
	r.Modele:SetAttribute("Canon", etat)
end

-- Rayon continu : touche tout de suite, un peu à chaque fois.
local function brulerVers(r: Robot, depart: Vector3, d: Vector3)
	local touche = workspace:Spherecast(depart, 0.3 * r.Taille, d * Combat.PorteeContinu, rayonPour(r))
	local point = if touche then touche.Position else depart + d * Combat.PorteeContinu
	ligne(r, depart, point)
	local modele = if touche then touche.Instance:FindFirstAncestorOfClass("Model") else nil
	local cible = if modele then robots[modele] else nil
	local info: any = nil
	if touche and cible and os.clock() >= cible.Protege then
		local zone, patte = zoneDe(touche.Instance)
		local degats = (Combat.Continu.Degats :: { [string]: number })[zone] * Modifs.canon(r.Equipement).Rayon * r.Force
		local bloque = pare(cible, d, degats)
		zone = abriter(cible, zone, bloque)
		desequilibrer(cible, 1.5)
		info = { Zone = zone, Bloque = bloque, Arrachee = blesser(cible, r, zone, degats * (if bloque then Combat.Parade else 1), patte), Poussee = reculer(cible, d, Combat.Continu.Poussee, bloque) }
		if CapaciteService.ferme(cible.Modele) then
			info.Bloque = true
		end
		refroidir(Modifs.canon(r.Equipement), cible, info.Bloque)
	elseif touche then
		heurter(r, touche.Position, 1.6)
	end
	if touche and not cible and r.Taille > 1 then
		DemolitionService.toucher(Liste.Cartes[r.Modele:GetAttribute("Carte") :: string], touche.Instance, touche.Position, d)
	end
	evenements.RayonVu:FireAllClients(r.Modele, point, if info then (cible :: Robot).Modele else nil, info)
end

local function tirer(r: Robot, origine: any, direction: any, numero: number)
	local salve = r.Salve
	if not salve or not vivant(r) or enGarde(r) then
		return
	end
	local depart, d = Combat.valider(r.Racine.Position, origine, direction, r.Taille)
	if not (depart and d) or not Combat.coupSuivant(salve, os.clock(), 0.15) then
		return
	end
	if salve.Mode == "Continu" then
		local tourelle = Combat.tourelle(r.Racine.Position, r.Taille)
		-- Un mur entre la tourelle et la bouche arrête le rayon.
		brulerVers(r, if workspace:Raycast(tourelle, depart - tourelle, rayonPour(r)) then tourelle else depart, d)
		return
	end
	-- Le recul bouscule un robot qui tient mal debout.
	desequilibrer(r, 4 * (1 - r.Etat.Stabilite))
	for _, joueur in Players:GetPlayers() do
		if joueur ~= r.Joueur then
			evenements.TirVu:FireClient(joueur, r.Modele, numero, depart, d)
		end
	end
	local arme = Modifs.canon(r.Equipement)
	-- De la tourelle à la bouche : un mur ou un robot collé au canon arrête déjà le tir.
	local tourelle = Combat.tourelle(r.Racine.Position, r.Taille)
	local touche = workspace:Spherecast(tourelle, Combat.Rayon * r.Taille, depart - tourelle, rayonPour(r))
	for k, vers in Modifs.plombs(arme, numero, d) do
		local p: Projectile = { Tireur = r, Numero = Modifs.plomb(arme, numero, k), Position = depart, Direction = vers, Fin = os.clock() + Combat.Duree, Canon = arme, Parcouru = 0 }
		if touche then
			toucher(p, touche)
		else
			table.insert(projectiles, p)
		end
	end
end

-- Robot ennemi à portée, et sa patte restante la plus proche. `vers` : seulement de ce côté. `portee` : entre deux robots ordinaires.
local function ennemiProche(r: Robot, portee: number, vers: Vector3?): (Robot?, number?, Vector3)
	local moi = r.Racine.Position
	local cible: Robot?, record = nil, 0
	for _, autre in robots do
		if ennemis(r, autre) and vivant(autre) and os.clock() >= autre.Protege then
			local ecart = entre(r, autre)
			local plat = Vector3.new(ecart.X, 0, ecart.Z)
			local devant = vers == nil or plat.Magnitude < 1 or plat.Unit:Dot(vers) > 0.35
			if vers and not devant and autre.Taille > r.Taille then
				-- Au pied d'un géant, on vise une patte : son centre peut être de l'autre côté.
				local _, pied = Equilibre.plusProche(autre.Racine.CFrame, autre.Etat.Absentes, moi, autre.Taille)
				local versPied = (pied - moi) * Vector3.new(1, 0, 1)
				devant = versPied.Magnitude < 1 or (versPied.Magnitude < portee and versPied.Unit:Dot(vers) > 0.35)
			end
			local loin = ecart.Magnitude - Taille.portee(portee, r.Taille, autre.Taille) -- négatif : à portée
			if devant and loin <= record then
				cible, record = autre, loin
			end
		end
	end
	if not cible then
		return nil, nil, moi
	end
	local patte, place = Equilibre.plusProche(cible.Racine.CFrame, cible.Etat.Absentes, moi, cible.Taille)
	return cible, patte, place
end

local function lacetLocal(r: Robot, vers: Vector3): number
	local d = r.Racine.CFrame:VectorToObjectSpace(vers)
	return math.atan2(-d.X, -d.Z)
end

-- Un coup de `r` atteint `cible` : garde, équilibre, dégâts, recul. `sens` : d'où il vient. Renvoie : patte arrachée,
-- bloqué, et la poussée reçue. `perce` : part des dégâts qui traverse la garde (foreuse).
local function assener(r: Robot, cible: Robot, zone: Zone, patte: number?, sens: Vector3, degats: number, choc: number, poussee: Vector3, perce: number?): (boolean, boolean, Vector3)
	local bloque = pare(cible, sens, degats * r.Force)
	cible.Pousse = os.clock()
	desequilibrer(cible, choc * (if bloque then 0.4 else 1))
	poussee = peser(cible, poussee) * (if bloque then 0.4 else 1)
	local arrachee = blesser(cible, r, abriter(cible, zone, bloque), degats * r.Force * (if bloque then perce or Combat.Parade else 1), patte)
	if cible.Pousser and vivant(cible) then
		cible.Pousser(poussee)
	end
	return arrachee, bloque, poussee
end

-- Prévient les écrans d'un coup qui n'est pas celui de la pince elle-même (plasma, séisme, tourbillon).
local function montrer(r: Robot, cible: Robot, zone: Zone, arrachee: boolean, bloque: boolean, poussee: Vector3)
	local vers = (r.Racine.Position - cible.Racine.Position) * Vector3.new(1, 0, 1)
	local place = cible.Racine.Position + ((if vers.Magnitude > 1 then vers.Unit * 2.6 else Vector3.zero) + Vector3.new(0, 0.6, 0)) * cible.Taille
	if cible.Taille > r.Taille then
		place = Vector3.new(place.X, math.min(place.Y, r.Racine.Position.Y + 4), place.Z) -- là où il peut l'atteindre
	end
	evenements.JetVu:FireAllClients(r.Modele, cible.Modele, place, poussee, { Zone = zone, Arrachee = arrachee, Bloque = bloque, Lourd = true })
end

-- Robots que `r` peut toucher à moins de `rayon` d'un point, vus de dessus, à peu près à la même hauteur.
local function autour(r: Robot, point: Vector3, rayon: number): { Robot }
	local liste = {}
	for _, cible in robots do
		local ecart = cible.Racine.Position - point
		if ennemis(r, cible) and vivant(cible) and os.clock() >= cible.Protege and (ecart * Vector3.new(1, 0, 1)).Magnitude < rayon + Taille.Geant.Marge * (cible.Taille - 1) and math.abs(ecart.Y) < 5 * math.max(r.Taille, cible.Taille) then
			table.insert(liste, cible)
		end
	end
	return liste
end

-- Épée : un croissant de plasma part droit devant.
local function trancher(r: Robot, vers: Vector3, deja: Robot?)
	local place = r.Racine.Position + vers * 3
	local touches: { [Model]: boolean } = {}
	if deja then
		touches[deja.Modele] = true -- la lame elle-même l'a déjà touché
	end
	table.insert(lames, { Auteur = r, Position = place, Vers = vers, Reste = Armes.Plasma.Portee, Touches = touches })
	evenements.PlasmaVu:FireAllClients(r.Modele, place, vers)
end

local function avancerLames(dt: number)
	local x = Armes.Plasma
	for i = #lames, 1, -1 do
		local l = lames[i]
		local pas = x.Vitesse * dt
		ligne(l.Auteur, l.Position, l.Position + l.Vers * pas, x.Largeur)
		for _, cible in autour(l.Auteur, l.Position, x.Largeur + pas + 3) do
			local ecart = (cible.Racine.Position - l.Position) * Vector3.new(1, 0, 1)
			local devant = ecart:Dot(l.Vers)
			if not l.Touches[cible.Modele] and devant > -3 and devant < pas + 3 and (ecart - l.Vers * devant).Magnitude < x.Largeur then
				l.Touches[cible.Modele] = true
				local arrachee, bloque, poussee = assener(l.Auteur, cible, "Corps", nil, l.Vers, x.Corps, x.Choc, l.Vers * x.Poussee)
				montrer(l.Auteur, cible, "Corps", arrachee, bloque, poussee)
			end
		end
		l.Reste -= pas
		if l.Reste <= 0 or workspace:Raycast(l.Position, l.Vers * pas, rayonSol) then
			table.remove(lames, i)
		end
		l.Position += l.Vers * pas
	end
end

-- Marteau : le sol tremble là où il s'abat ; au troisième coup, ceux qui ne se gardent pas tombent.
local function secouer(r: Robot, vers: Vector3, lourd: boolean, deja: Robot?)
	local x = Armes.Seisme
	local place = r.Racine.Position + vers * x.Avant
	local mur = workspace:Raycast(r.Racine.Position, vers * x.Avant, rayonSol)
	if mur then
		place = mur.Position - vers
	end
	evenements.SeismeVu:FireAllClients(r.Modele, place, lourd)
	souffler(r, place, if lourd then x.RayonLourd else x.Rayon)
	for _, cible in autour(r, place, if lourd then x.RayonLourd else x.Rayon) do
		if cible.Hauteur > 2 then
			continue -- en l'air, il ne sent rien
		end
		local ecart = (cible.Racine.Position - r.Racine.Position) * Vector3.new(1, 0, 1)
		local loin = if ecart.Magnitude > 0.5 then ecart.Unit else vers
		local bloque
		if cible == deja then
			bloque = pare(cible, loin, 0) -- déjà frappé par le marteau lui-même
		else
			local patte = Equilibre.plusProche(cible.Racine.CFrame, cible.Etat.Absentes, place, cible.Taille)
			assener(r, cible, "Corps", nil, loin, x.Corps, 0, Vector3.zero)
			if not vivant(cible) then
				continue
			end
			local arrachee, pousse2
			arrachee, bloque, pousse2 = assener(r, cible, if patte then "Patte" else "Corps", patte, loin, x.Patte, x.Choc, loin * x.Poussee)
			montrer(r, cible, "Patte", arrachee, bloque, pousse2)
		end
		if lourd and not bloque then
			cible.Renverse = true
		end
	end
end

-- Hache : un tour complet. Chaque robot autour perd net sa patte la plus proche, sauf s'il se garde.
local function tourbillonner(r: Robot): boolean
	local x = Armes.Tourbillon
	local touche = false
	souffler(r, r.Racine.Position, x.Rayon)
	for _, cible in autour(r, r.Racine.Position, x.Rayon) do
		touche = true
		local ecart = (cible.Racine.Position - r.Racine.Position) * Vector3.new(1, 0, 1)
		local loin = if ecart.Magnitude > 0.5 then ecart.Unit else r.Racine.CFrame.LookVector
		local patte = Equilibre.plusProche(cible.Racine.CFrame, cible.Etat.Absentes, r.Racine.Position, cible.Taille)
		assener(r, cible, "Corps", nil, loin, x.Corps, 0, Vector3.zero)
		if vivant(cible) then
			-- `r.Force` ne compte pas : la patte part d'un coup, quel que soit le niveau du robot.
			local arrachee, bloque, poussee = assener(r, cible, if patte then "Patte" else "Corps", patte, loin, if patte then (Combat.ViePatte + 1) / r.Force else x.Corps, x.Choc, loin * x.Poussee)
			montrer(r, cible, "Patte", arrachee, bloque, poussee)
		end
	end
	return touche
end

-- Dernier coup d'une série avec un marteau ou une fourche électrique, sans garde en face.
local PAUSE_PARALYSIE = 5 -- secondes avant de pouvoir être paralysé de nouveau
local function finir(cible: Robot, fin: string?)
	if cible.Taille > 1 then
		return -- trop lourd
	elseif fin == "Renverse" then
		cible.Renverse = true
	elseif fin == "Court" and os.clock() - cible.Paralyse > PAUSE_PARALYSIE then
		cible.Paralyse = os.clock()
		sonner(cible, 1.1)
	end
end

-- L'arme (ou la pince, ou l'outil) arrive : c'est maintenant qu'on regarde qui est devant.
local function porterCoup(r: Robot, massue: MembreService.Objet?, vers: Vector3, site: number, rang: number, nomOutil: string?)
	if not vivant(r) or os.clock() < r.Releve or enGarde(r) or MembreService.porte(r.Modele) ~= massue then
		return
	end
	local genre = if massue then massue.Genre else nil
	local arme = if genre then Armes.Liste[genre] else nil
	local lourd = rang == 3
	if lourd and massue and genre == "Hache" then
		if tourbillonner(r) then
			MembreService.user(massue, 1)
		end
		return
	end
	local outil = Modifs.Outils[nomOutil or "Pince"]
	local force = (if lourd then Combat.Lourd else 1) * (if arme then arme.Force else 1)
	local portee = if arme then arme.Portee else Combat.PorteeCoup
	local cible, patte, place = ennemiProche(r, portee, vers)
	-- Un homme à pied, devant : la pince balaie le sol. Aussi celui qu'il tient.
	PiloteService.faucher(r.Modele, function(ici)
		local ecart = (ici - r.Racine.Position) / r.Taille
		local plat = ecart * Vector3.new(1, 0, 1)
		return math.abs(ecart.Y) < 8 and plat.Magnitude < portee and (plat.Magnitude < 4 or plat.Unit:Dot(vers) > 0.6)
	end, vers)
	heurter(r, r.Racine.Position + vers * math.min(portee * 0.7, 9) * r.Taille, 4.5 * r.Taille)
	if r.Taille > 1 then
		local sol = r.Racine.Position.Y - Arachnide.Racine.Hauteur * r.Taille
		demolir(r, r.Racine.Position + vers * 7 * r.Taille, 9, sol, sol + 8 * r.Taille, vers, 1)
		force *= Taille.Geant.Pince
	end
	if cible then
		local ecart = entre(r, cible)
		-- Ses pinces ne montent pas jusqu'à la tête d'un géant : il faut voler, ou tirer.
		local atteint = if cible.Taille > r.Taille then 12 * r.Taille - ecart.Y else nil
		local zone: Zone = Combat.zone(site, ecart.Magnitude, deDos(cible, cible.Racine.Position - r.Racine.Position), cible.Taille, atteint)
		if zone == "Patte" and not patte then
			zone = "Corps"
		end
		if zone ~= "Patte" then
			place = cible.Racine.Position + (Vector3.new(0, if zone == "Vitre" then 4.4 elseif zone == "Tete" then 3.4 else 0.6, 0) - vers * 2.6) * cible.Taille
			if zone == "Vitre" then
				place = (cible.Racine.CFrame * (Pilote.Assis * cible.Taille)):Lerp(place, 0.35)
			end
		else
			place += Vector3.new(0, 2.5, 0)
		end
		if cible.Taille > r.Taille then
			place = Vector3.new(place.X, math.min(place.Y, r.Racine.Position.Y + 6), place.Z)
		end
		-- D'où vient le robot, pas où il regarde : un coup de travers reste un coup de face.
		local ligne = (cible.Racine.Position - r.Racine.Position) * Vector3.new(1, 0, 1)
		local degats = (Combat.Coup :: { [string]: number })[zone] * force * (if arme and zone == "Patte" then arme.Patte else 1) * (if zone == "Patte" then outil.Patte else outil.Force)
		local epines = Modifs.blindage(equipement(cible, if zone == "Patte" then patte else nil)).Epines
		local choc = 12 + Combat.ChocCoup * force + outil.Choc + (if arme then arme.Choc else 0)
		local arrachee, bloque, poussee = assener(r, cible, zone, patte, if ligne.Magnitude > 0.5 then ligne.Unit else vers, degats, choc, vers * Combat.Poussee * force * outil.Poussee, outil.Perce)
		if lourd and not bloque and vivant(cible) then
			finir(cible, outil.Fin)
		end
		if epines > 0 then
			blesser(r, cible, "Corps", epines) -- il se pique
		end
		evenements.CoupVu:FireAllClients(r.Modele, cible.Modele, place, poussee, { Lourd = lourd, Zone = zone, Arrachee = arrachee, Bloque = bloque, Arme = genre, Outil = nomOutil })
		if r.Taille > 1 then
			-- Sa pince est énorme : ceux qui sont à côté la prennent aussi.
			for _, autre in autour(r, cible.Racine.Position, Taille.Geant.Autour) do
				if autre ~= cible then
					local loin = (autre.Racine.Position - r.Racine.Position) * Vector3.new(1, 0, 1)
					local perdue, pare1, pousse1 = assener(r, autre, "Corps", nil, if loin.Magnitude > 0.5 then loin.Unit else vers, Combat.Coup.Corps * force * 0.7, choc, vers * Combat.Poussee * force)
					montrer(r, autre, "Corps", perdue, pare1, pousse1)
				end
			end
		end
	end
	if genre == "Marteau" then
		secouer(r, vers, lourd, cible)
	elseif genre == "Epee" and lourd then
		trancher(r, vers, cible)
	end
	if massue and (cible or (lourd and genre == "Epee")) then
		MembreService.user(massue, 1)
	end
end

function frapper(r: Robot, lacet: number, site: number)
	local maintenant = os.clock()
	if not vivant(r) or maintenant < r.Releve or r.Prise or r.Tend or enGarde(r) or r.Chaleur.Trop or r.Etat.Restantes == 0 then
		return
	end
	local massue = MembreService.porte(r.Modele)
	local arme = if massue then Armes.Liste[massue.Genre] else nil
	local rang = if maintenant - r.DernierCoup <= r.Recharge + Combat.SerieMax then r.Serie % 3 + 1 else 1
	local vers = Combat.direction(lacet, 0)
	local bras = Combat.bras(Equilibre.Pieds, r.Etat.Absentes, lacetLocal(r, vers), rang % 2 == 0, r.Outils)
	local nomOutil: string? = if massue then nil else Modifs.outil(r.Outils, bras)
	local recharge = if arme then arme.Recharge else Combat.RechargeCoup * Modifs.Outils[(nomOutil or "Pince") :: string].Recharge
	recharge *= if r.Rage then Taille.Geant.Rage.Recharge else 1
	local prochain = Combat.recharger(maintenant, r.Coup, recharge)
	if not prochain then
		return
	end
	r.Coup, r.Recharge = prochain, recharge
	r.Serie = rang
	r.DernierCoup = maintenant
	retirerProtection(r)
	echauffer(r, if rang == 3 then Combat.Surchauffe.Lourd else Combat.Surchauffe.Coup)
	desequilibrer(r, 3 * (if rang == 3 then Combat.Lourd else 1) * (if arme then arme.Force else 1))
	evenements.GesteVu:FireAllClients(r.Modele, bras, lacet, rang)
	-- L'écran du joueur a commencé le geste un peu plus tôt : on rattrape le délai du réseau.
	local retard = if r.Joueur then math.clamp(r.Joueur:GetNetworkPing(), 0, 0.12) else 0
	task.delay(math.max((if arme then arme.Contact else Combat.ContactCoup) - retard, 0), porterCoup, r, massue, vers, site, rang, nomOutil)
end

-- Tend ou replie la pince. Impossible en garde, en tombant, ou sans aucune pince (que des outils, ou plus de pattes).
local function tendre(r: Robot)
	local tend: boolean = r.VeutTendre
		and vivant(r)
		and not enGarde(r)
		and os.clock() >= r.Releve
		and Combat.bras(Equilibre.Pieds, r.Etat.Absentes, 0, false, r.Outils, true) ~= nil
	r.Tend = tend
	r.Modele:SetAttribute("Tend", if tend then true else nil)
	if enGarde(r) then
		r.Arme = false -- se mettre en garde annule le lancer
	end
	local m = MembreService.porte(r.Modele)
	if m then
		MembreService.armer(m, r.Arme and tend)
	elseif PiloteService.captif(r.Modele) then
		PiloteService.armer(r.Modele, r.Arme and tend)
	end
end

-- La pince tendue se referme sur la patte ennemie qu'elle touche. Demande un effort d'équilibre.
local function arracher(r: Robot)
	local maintenant = os.clock()
	if not r.Tend or r.Prise or MembreService.porte(r.Modele) or PiloteService.captif(r.Modele) then
		return
	end
	-- Un pilote à découvert : elle l'arrache à son siège. Son robot reste là, vide.
	local assis: Robot?, mieux = nil, math.huge
	for _, autre in robots do
		if autre.Vitre == 0 and r.Taille == 1 and ennemis(r, autre) and vivant(autre) and maintenant >= math.max(autre.Protege, autre.Decouvert) then
			local note = Pilote.saisissable(autre.Racine.CFrame * (Pilote.Assis * autre.Taille) - r.Racine.Position, regard(r), Combat.Vitre.Prise, Combat.Vitre.Large)
			if note and note < mieux then
				assis, mieux = autre, note
			end
		end
	end
	if assis then
		r.Arme = false -- le même appui ne le lance pas
		retirerProtection(r)
		r.Agi = maintenant
		detruire(assis, r, "Sorti")
		return
	end
	local cible: Robot?, patte: number?, record = nil, nil, math.huge
	for _, autre in robots do
		-- Les pattes d'un géant sont trop grosses pour une pince ordinaire.
		if maintenant >= r.Arrache and ennemis(r, autre) and vivant(autre) and not CapaciteService.ferme(autre.Modele) and maintenant >= autre.Protege and autre.Taille <= r.Taille then
			local i, ecart = Equilibre.saisissable(autre.Racine.CFrame, autre.Etat.Absentes, r.Racine.Position, regard(r), r.Taille)
			local loin = entre(r, autre).Magnitude > Combat.PorteeRompue * r.Taille
			if i and not loin and ecart < record then
				cible, patte, record = autre, i, ecart
			end
		end
	end
	if cible == nil or patte == nil then
		if r.Taille > 1 then
			return -- tout le reste est trop petit pour ses pinces
		end
		-- Pas de patte ennemie : elle attrape un pilote à pied, sinon ce qui traîne au sol.
		if PiloteService.attraper(r.Modele, r.Racine.Position, regard(r)) then
			r.Arme = false -- le même appui ne le lance pas
			retirerProtection(r)
			return
		end
		local m = MembreService.proche(r.Racine.Position, regard(r))
		if m then
			r.Arme = false
			MembreService.donner(m, r.Modele)
		end
		return
	end
	r.Arrache = maintenant + Combat.RechargeArracher
	r.Jauge = math.max(1, r.Jauge - Combat.EquilibreArracher)
	r.Pousse = maintenant
	r.Prise = { Cible = cible, Patte = patte :: number, Fin = maintenant + Combat.DureePrise }
	retirerProtection(r)
	ecrire(r)
	r.Modele:SetAttribute("Prise", true)
	r.Modele:SetAttribute("Tient", true)
	garder(cible) -- une prise ouvre la garde
	cible.Modele:SetAttribute("Prise", true)
	local vers = (cible.Racine.Position - r.Racine.Position) * Vector3.new(1, 0, 1)
	local elan = if vers.Magnitude > 8 * r.Taille then vers.Unit * Combat.ElanPrise else Vector3.zero
	if r.Pousser then
		r.Pousser(elan)
	end
	evenements.PriseVue:FireAllClients(r.Modele, cible.Modele, patte, elan)
end

-- Il se remet une patte arrachée : celle qu'il tient, sinon la plus proche au sol. Elle va là où elle aide le plus à tenir debout.
local function remettre(r: Robot)
	local maintenant = os.clock()
	if not vivant(r) or enGarde(r) or r.Modele:GetAttribute("Prise") or maintenant < r.Releve then
		return
	end
	local i = Equilibre.placeVide(r.Etat.Absentes)
	local tenu = MembreService.porte(r.Modele)
	local o = tenu or MembreService.autour(r.Racine.Position, Combat.Remise.Portee)
	if not i or not o or o.Genre ~= "Patte" then
		return
	end
	-- C'est la patte elle-même, pas une copie à ses couleurs : son outil, son blindage et sa peinture viennent avec elle.
	r.Outils = Modifs.changer(r.Outils, i, o.Fiche:GetAttribute("Outil") :: string?)
	r.Modele:SetAttribute("Outils", r.Outils)
	greffer(r, i, o.Fiche:GetAttribute("Equipement") :: string?)
	MembreService.prendre(o)
	r.Arme = false
	r.Coup = math.max(r.Coup, maintenant + Combat.Remise.Pause)
	r.Pattes[i] = Combat.Remise.Vie
	local z = r.Modele:FindFirstChild(`ZonePatte{i}`)
	if z and z:IsA("BasePart") then
		z.CanQuery = true
	end
	r.Etat = Equilibre.etat(Combat.texte(r.Pattes))
	ecrire(r)
end

-- Fin d'une prise : la patte part, sauf si la cible s'est dégagée ou si l'attaquant a lâché ou est tombé.
-- `violent` : arrachée d'un coup, en s'élançant en arrière.
local function conclure(r: Robot, prise: Prise, violent: boolean?)
	local cible: Robot = prise.Cible
	local tient = vivant(r) and vivant(cible) and r.Tend and cible.Pattes[prise.Patte] > 0
	if tient and not violent then
		tient = entre(r, cible).Magnitude <= Combat.PorteeRompue * r.Taille
	end
	if not tient or violent or os.clock() >= prise.Fin then
		r.Prise = nil
		r.Modele:SetAttribute("Prise", nil)
		r.Modele:SetAttribute("Tient", nil)
		cible.Modele:SetAttribute("Prise", nil)
		local place = cible.Racine.CFrame * (Equilibre.pied(prise.Patte) * cible.Taille)
		if tient then
			r.Arme = false -- le même appui ne la lance pas : il faut lâcher puis appuyer de nouveau
			ramasseur = r
			blesser(cible, r, "Patte", Combat.ViePatte, prise.Patte)
			ramasseur = nil
			if violent then
				desequilibrer(cible, Combat.Dechirure.Choc)
				blesser(cible, r, "Corps", Combat.Dechirure.Corps * r.Force)
			end
		end
		evenements.ArracheVu:FireAllClients(r.Modele, cible.Modele, place, tient)
	end
end

-- Lance ce qu'il porte vers le regard.
local function jeter(r: Robot, vitesse: Vector3)
	local m = MembreService.porte(r.Modele)
	r.Arme = false
	if not vivant(r) or enGarde(r) or os.clock() < r.Releve then
		return
	elseif not m then
		if PiloteService.captif(r.Modele) and vitesse.Magnitude > 1 then
			PiloteService.lacher(r.Modele, vitesse.Unit * Pilote.Lancer)
		end
		return
	end
	retirerProtection(r)
	MembreService.lancer(m, horsMur(r, r.Racine.Position + Vector3.new(0, 3.2, 0) + vitesse.Unit * 4.5, m.Genre == "Epave"), vitesse, r.Modele)
end

-- Un objet lancé touche un robot. Renvoie vrai si elle s'est brisée.
local function recevoir(o: MembreService.Objet, modele: Model, touche: RaycastResult, vitesse: Vector3): boolean
	local cible = robots[modele]
	local auteur = if o.Auteur then robots[o.Auteur] else nil
	if not cible or os.clock() < cible.Protege then
		return false
	end
	local zone, patte = zoneDe(touche.Instance)
	local degats = (Membre.Jet :: { [string]: number })[zone] * Armes.Liste[o.Genre].Force / Armes.Liste.Patte.Force * (if auteur then auteur.Force else 1)
	local bloque = pare(cible, vitesse.Unit, degats)
	zone = abriter(cible, zone, bloque)
	local part = if bloque then Combat.Parade else 1
	local plat = vitesse * Vector3.new(1, 0, 1)
	local poussee = peser(cible, (if plat.Magnitude > 1 then plat.Unit else Vector3.zero) * Membre.Jet.Poussee * (if bloque then 0.4 else 1) * (if o.Genre == "Epave" then Membre.Epave.Poussee else 1))
	cible.Pousse = os.clock()
	desequilibrer(cible, if bloque then Combat.ChocParade else Membre.Jet.Choc)
	cible.Renverse = cible.Renverse or (o.Genre == "Epave" and not bloque)
	local arrachee = blesser(cible, auteur or cible, zone, degats * part, patte)
	if cible.Pousser and vivant(cible) then
		cible.Pousser(poussee)
	end
	evenements.JetVu:FireAllClients(o.Auteur, modele, touche.Position, poussee, { Zone = zone, Arrachee = arrachee, Bloque = bloque, Lourd = true })
	if o.Genre == "Epave" then
		return true -- elle explose (voir eclater)
	end
	MembreService.user(o, 2)
	return o.Coups <= 0
end

-- Une épave lancée explose : souffle court sur tout ce qui l'entoure, sauf son lanceur et le robot déjà touché de plein fouet.
local function eclater(o: MembreService.Objet, place: Vector3, touche: Model?)
	local auteur = if o.Auteur then robots[o.Auteur] else nil
	if not auteur then
		return
	end
	local souffle = Membre.Epave.Souffle
	souffler(auteur, place, souffle.Rayon)
	heurter(auteur, place, souffle.Rayon)
	for _, cible in autour(auteur, place, souffle.Rayon) do
		if cible.Modele ~= touche then
			local ecart = (cible.Racine.Position - place) * Vector3.new(1, 0, 1)
			local loin = if ecart.Magnitude > 0.5 then ecart.Unit else Vector3.new(0, 1, 0)
			local arrachee, bloque, poussee = assener(auteur, cible, "Corps", nil, loin, souffle.Corps, souffle.Choc, loin * Vector3.new(1, 0, 1) * souffle.Poussee)
			if not bloque and vivant(cible) then
				blesser(cible, auteur, "Vitre", souffle.Vitre)
			end
			montrer(auteur, cible, "Corps", arrachee, bloque, poussee)
		end
	end
end

-- La grenade saute : tout ce qui est proche est en miettes. Elle épargne celui qui l'a lancée.
local function sauter(auteur: Robot, place: Vector3)
	local touches = {}
	PiloteService.faucher(auteur.Modele, function(ici)
		return Combat.explosion((ici - place).Magnitude) > 0
	end)
	heurter(auteur, place, Combat.Grenade.Rayon)
	demolir(auteur, place, Combat.Grenade.Plein + 4, place.Y - Combat.Grenade.Plein, place.Y + Combat.Grenade.Rayon, Vector3.zero, 1.2)
	for _, cible in table.clone(robots) do
		local ecart = cible.Racine.Position - place
		local part = Combat.explosion(math.max(ecart.Magnitude - Taille.Geant.Marge * (cible.Taille - 1), 0))
		if ennemis(auteur, cible) and part > 0 and vivant(cible) and os.clock() >= cible.Protege then
			local vers = if ecart.Magnitude > 0.5 then ecart.Unit else Vector3.new(0, 1, 0)
			local bloque = pare(cible, vers, 1e3) -- aucun bouclier n'y résiste
			part *= if bloque then Combat.Grenade.Parade else 1
			local plat = vers * Vector3.new(1, 0, 1)
			local poussee = peser(cible, (if plat.Magnitude > 0.1 then plat.Unit else Vector3.zero) * Combat.Grenade.Poussee * part)
			cible.Pousse = os.clock()
			desequilibrer(cible, Combat.Grenade.Choc * part)
			blesser(cible, auteur, "Corps", Combat.Grenade.Degats.Corps * part)
			if not bloque and vivant(cible) then
				blesser(cible, auteur, "Vitre", Combat.Grenade.Degats.Vitre * part)
			end
			if vivant(cible) then
				blesser(cible, auteur, "Tete", Combat.Grenade.Degats.Tete * part)
			end
			-- Les pattes en dernier : détruit, il reste en un seul morceau (voir laisserEpave).
			for i, vie in table.clone(cible.Pattes) do
				if vie > 0 and vivant(cible) then
					blesser(cible, auteur, "Patte", Combat.Grenade.Degats.Patte * part, i)
				end
			end
			if cible.Pousser and vivant(cible) then
				cible.Pousser(poussee)
			end
			table.insert(touches, { Cible = cible.Modele, Bloque = bloque, Poussee = poussee })
		end
	end
	evenements.GrenadeVue:FireAllClients(place, touches)
end

local function grenader(r: Robot, vitesse: Vector3)
	if r.Grenades <= 0 or not vivant(r) or enGarde(r) or r.Prise or os.clock() < r.Releve then
		return
	end
	r.Grenades -= 1
	r.Modele:SetAttribute("Grenades", r.Grenades)
	retirerProtection(r)
	local depart = horsMur(r, r.Racine.Position + (Vector3.new(0, 4.5, 0) + vitesse.Unit * 4) * r.Taille)
	MembreService.grenade(depart, vitesse, r.Modele, function(place)
		sauter(r, place)
	end)
end

-- Pendant un élan : le premier adversaire rencontré devant est percuté.
local function percuter(r: Robot)
	if os.clock() >= r.Elan or not vivant(r) then
		return
	end
	souffler(r, r.Racine.Position + r.ElanVers * 2.5 * r.Taille, 4.5 * r.Taille)
	for _, cible in robots do
		local ecart = entre(r, cible)
		local plat = ecart * Vector3.new(1, 0, 1)
		local devant = plat.Magnitude > 0.5 and plat.Unit:Dot(r.ElanVers) > 0.55
		if devant and ennemis(r, cible) and vivant(cible) and os.clock() >= cible.Protege and not r.Charges[cible.Modele] and plat.Magnitude < Taille.portee(Combat.Charge.Portee, r.Taille, cible.Taille) and math.abs(ecart.Y) < 4 * math.max(r.Taille, cible.Taille) then
			r.Charges[cible.Modele] = true
			if r.Taille == 1 then
				r.Elan = 0 -- un géant, lui, continue : il percute tous ceux qui sont sur sa route
			end
			retirerProtection(r)
			local vers = plat.Unit
			local pointes = Modifs.blindage(r.Equipement).Charge
			local bloque = pare(cible, vers, (Combat.Charge.Corps + Combat.Charge.Patte) * pointes * r.Force)
			local part = r.Force * pointes * (if bloque then Combat.Parade else 1)
			local poussee = peser(cible, vers * Combat.Charge.Poussee * (if bloque then 0.4 else 1))
			cible.Pousse, r.Pousse = os.clock(), os.clock()
			desequilibrer(cible, if bloque then Combat.ChocParade else Combat.Charge.Choc)
			if bloque then
				desequilibrer(r, Combat.Charge.Choc) -- il s'écrase sur le bouclier
			end
			blesser(cible, r, "Corps", Combat.Charge.Corps * part)
			-- Percuté par-derrière : la vitre prend le choc, ou le pilote si elle est déjà brisée.
			if not bloque and (deDos(cible, vers) or -1) > 0.35 then
				blesser(cible, r, "Vitre", Combat.Vitre.Charge * part)
			end
			if not vivant(cible) then
				evenements.ChargeVue:FireAllClients(r.Modele, cible.Modele, poussee, { Zone = "Vitre", Arrachee = false, Bloque = false })
				return
			end
			local patte = Equilibre.plusProche(cible.Racine.CFrame, cible.Etat.Absentes, r.Racine.Position, cible.Taille)
			local arrachee = if patte then blesser(cible, r, "Patte", Combat.Charge.Patte * part, patte) else false
			if cible.Pousser and vivant(cible) then
				cible.Pousser(poussee)
			end
			evenements.ChargeVue:FireAllClients(r.Modele, cible.Modele, poussee, { Zone = "Corps", Arrachee = arrachee, Bloque = bloque })
			return
		end
	end
end

-- Un robot retombe sur un autre, ou tout près : dégâts selon la hauteur de sa chute.
local function ecraser(r: Robot, cible: Robot, direct: boolean, force: number)
	local vers = (cible.Racine.Position - r.Racine.Position) * Vector3.new(1, 0, 1)
	vers = if vers.Magnitude > 0.5 then vers.Unit else r.Racine.CFrame.LookVector * Vector3.new(1, 0, 1)
	local poussee = peser(cible, vers * (if direct then 6 else Combat.Onde.Poussee * force))
	local arrachee = false
	local degats = if direct then Combat.Direct.Corps + Combat.Direct.Tete else Combat.Onde.Corps + Combat.Onde.Patte
	local bloque = pare(cible, if direct then Vector3.new(0, -1, 0) else vers, degats * force * r.Force)
	cible.Pousse = os.clock()
	if bloque then
		poussee *= 0.4
		force *= Combat.Parade
		desequilibrer(cible, Combat.ChocParade)
	end
	if direct then
		if not bloque then
			desequilibrer(cible, Combat.Direct.Choc * force)
		end
		blesser(cible, r, "Corps", Combat.Direct.Corps * force * r.Force)
		if not bloque then
			blesser(cible, r, "Vitre", Combat.Direct.Vitre * force * r.Force)
		end
		if vivant(cible) then
			blesser(cible, r, "Tete", Combat.Direct.Tete * force * r.Force)
		end
	else
		if not bloque then
			desequilibrer(cible, Combat.Onde.Choc * force)
		end
		blesser(cible, r, "Corps", Combat.Onde.Corps * force * r.Force)
		local patte = Equilibre.plusProche(cible.Racine.CFrame, cible.Etat.Absentes, r.Racine.Position, cible.Taille)
		if patte then
			arrachee = blesser(cible, r, "Patte", Combat.Onde.Patte * force * r.Force, patte)
		end
	end
	if cible.Pousser and vivant(cible) then
		cible.Pousser(poussee)
	end
	evenements.EcraseVu:FireAllClients(r.Modele, cible.Modele, direct, poussee, arrachee, bloque)
end

-- Suit la hauteur du robot, mesurée par le serveur, et juge sa retombée.
local function retomber(r: Robot)
	local p = r.Racine.Position
	local touche = workspace:Raycast(p, Vector3.new(0, -40, 0), rayonSol)
	local k = r.Taille
	local h = if touche then touche.Distance - Arachnide.Racine.Hauteur * k else 0
	r.Hauteur = math.max(0, h)
	if h < 1.2 and r.Sommet == -math.huge then
		return -- il marche
	end
	r.Sommet = math.max(r.Sommet, p.Y)
	-- Hauteur du saut au-dessus du sol, la même règle sur un robot ou à côté ; il doit être en train de retomber.
	-- Sous l'eau, on saute plus haut, mais on retombe doucement.
	local carte = Liste.Cartes[r.Modele:GetAttribute("Carte") :: string]
	local force = Combat.ecrasement((r.Sommet - (p.Y - h)) * (if carte and carte.Eau then Combat.ChuteEau elseif carte and carte.Lune then Combat.ChuteLune else 1))
	local pret = force and not r.Rebond and r.Sommet - p.Y > 2
	local direct = false
	if pret and k == 1 then
		for _, cible in robots do
			local ecart = entre(cible, r)
			local plat = Vector3.new(ecart.X, 0, ecart.Z).Magnitude
			local kc = cible.Taille
			if ennemis(r, cible) and vivant(cible) and os.clock() >= cible.Protege and plat < Combat.Direct.Rayon * kc and ecart.Y > 1.5 * kc and ecart.Y < 6.2 * kc then
				direct = true
				r.Rebond = true
				r.Ecrase = os.clock()
				r.Pousse = os.clock()
				retirerProtection(r)
				ecraser(r, cible, true, force :: number)
				if r.Pousser then
					r.Pousser(-ecart.Unit * Vector3.new(-10, 0, -10), 15) -- rebondit
				end
			end
		end
	end
	if direct then
		r.Sommet = p.Y
	elseif h < 1.2 then
		r.Sommet = -math.huge
		r.Rebond = false
		if pret and os.clock() - r.Ecrase > 0.8 and not (k > 1 and r.Chaleur.Trop) then
			r.Ecrase = os.clock()
			local rayon = Combat.Onde.Rayon * (if k > 1 then Taille.Geant.Onde else 1)
			souffler(r, p, rayon)
			heurter(r, p, rayon * 0.5)
			if k > 1 then
				-- Il écrase ceux qui sont dessous, et tout tremble autour.
				local sol = p.Y - Arachnide.Racine.Hauteur * k
				echauffer(r, Combat.Surchauffe.Lourd)
				demolir(r, p, rayon * 0.9, sol + 2.65, sol + 9 * k, Vector3.zero, 1.2)
			end
			for _, cible in robots do
				local loin = ((cible.Racine.Position - p) * Vector3.new(1, 0, 1)).Magnitude
				local auSol = cible.Hauteur < 2
				if ennemis(r, cible) and vivant(cible) and auSol and os.clock() >= cible.Protege and loin < rayon + Taille.Geant.Marge * (cible.Taille - 1) then
					retirerProtection(r)
					ecraser(r, cible, k > 1 and loin < rayon * 0.4, force :: number)
				end
			end
		end
	end
end

-- Le géant marche sur les robots qui restent sous son ventre : ses pattes les bousculent et cabossent leur corps.
local function pietiner(r: Robot, ecoule: number)
	local p = Taille.Geant.Pietine
	local avance = (r.Racine.Position - r.Avant) * Vector3.new(1, 0, 1) / math.max(ecoule, 0.01)
	r.Avant = r.Racine.Position
	if r.Taille == 1 or r.Hauteur > 1.5 or r.Gele > 0 or avance.Magnitude < p.Vitesse then
		return
	end
	for _, cible in robots do
		local ecart = entre(r, cible)
		local plat = ecart * Vector3.new(1, 0, 1)
		if ennemis(r, cible) and vivant(cible) and os.clock() >= cible.Protege and os.clock() - cible.Pietine > p.Repit and plat.Magnitude < p.Rayon * r.Taille and math.abs(ecart.Y) < 5 then
			cible.Pietine = os.clock()
			retirerProtection(r)
			-- Rejeté sur le côté où il est, un peu dans le sens de la marche.
			local cote = if plat.Magnitude > 0.5 then plat.Unit else r.Racine.CFrame.RightVector
			local arrachee, bloque, poussee = assener(r, cible, "Corps", nil, Vector3.new(0, -1, 0), p.Corps, p.Choc, (cote + avance.Unit * 0.5).Unit * p.Poussee)
			montrer(r, cible, "Corps", arrachee, bloque, poussee)
		end
	end
end

local dernierPas = os.clock()
local function equilibrer()
	local maintenant = os.clock()
	local ecoule = maintenant - dernierPas
	dernierPas = maintenant
	for _, r in robots do
		tendre(r)
		if r.Prise then
			conclure(r, r.Prise)
		end
		if not vivant(r) then
			continue
		end
		garder(r)
		arracher(r)
		canon(r)
		retomber(r)
		pietiner(r, ecoule)
		if not vivant(r) then
			continue
		end
		if r.Protege > 0 and maintenant >= r.Protege then
			retirerProtection(r)
		end
		if r.Gele > 0 and maintenant >= r.Gele then
			r.Gele = 0
			r.Modele:SetAttribute("Gele", nil)
		end
		if not r.Carcasse then
			Combat.rechargerBouclier(r.Bouclier, r.Bloque, maintenant, PAS_EQUILIBRE)
			montrerBouclier(r)
		end
		Combat.refroidir(r.Chaleur, maintenant, ecoule)
		montrerChaleur(r)
		if r.Modele:GetAttribute("Etourdi") and maintenant >= r.Etourdi then
			r.Modele:SetAttribute("Etourdi", nil)
			r.Jauge = math.max(r.Jauge, Combat.Bouclier.Reste)
		end
		if r.Ralenti > 0 and maintenant >= r.Ralenti then
			r.Ralenti = 0
			r.Modele:SetAttribute("Ralenti", nil)
		end
		local chute = maintenant < r.Releve
		if not chute then
			if r.Modele:GetAttribute("Chute") then
				r.Modele:SetAttribute("Chute", nil)
				r.Jauge = 60
			end
			local v = r.Racine.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			local effort = v.Magnitude / Arachnide.Vitesse + math.abs(r.Racine.AssemblyAngularVelocity.Y) * 0.15
			-- À terre pour de bon : il rampe, il ne peut plus tomber.
			r.Jauge = if r.Etat.Debout then Equilibre.jauge(r.Jauge, r.Etat.Stabilite, effort, PAS_EQUILIBRE) else 1
			if r.Jauge <= 0 or (r.Renverse and r.Etat.Debout and r.Taille == 1) then
				r.Releve = maintenant + DUREE_CHUTE
				lacher(r)
				r.Modele:SetAttribute("Chute", true)
				garder(r)
			end
		end
		r.Renverse = false
		r.Modele:SetAttribute("Equilibre", math.round(r.Jauge))
	end
end

-- `refaire` : appelé un moment après la destruction d'un robot IA.
function CombatService.inscrire(modele: Model, joueur: Player?, refaire: () -> (), pousser: ((Vector3, number?, Conduite.Traine?) -> ())?, force: number?)
	local pattes = {}
	for i in Arachnide.Pattes do
		pattes[i] = Combat.ViePatte
	end
	local porte = Modifs.lire(modele:GetAttribute("Equipement"))
	local r: Robot = {
		Equipement = porte,
		Outils = Modifs.outils(porte),
		Carcasse = false,
		Origines = {},
		Ralenti = 0,
		Paralyse = 0,
		Recharge = Combat.RechargeCoup,
		Modele = modele,
		Racine = modele.PrimaryPart :: BasePart,
		Joueur = joueur,
		Taille = Taille.de(modele),
		Charges = {},
		Equipe = (modele:GetAttribute("Equipe") or 0) :: number,
		Gele = 0,
		Compte = 0,
		Tete = Combat.Tete,
		Corps = Combat.Corps,
		Vitre = if modele:GetAttribute("Poste") then Combat.Vitre.Vie else nil,
		Decouvert = 0,
		VeutBloquer = false,
		Bloque = false,
		Bouclier = Combat.bouclier(),
		Etourdi = 0,
		Chaleur = Combat.chaleur(),
		VeutTendre = false,
		Tend = false,
		Arme = false,
		Elan = 0,
		ElanVers = Vector3.zero,
		Eliminations = 0,
		Grenades = 0,
		Pattes = pattes,
		Etat = Equilibre.etat(nil),
		Jauge = 100,
		Releve = 0,
		Protege = os.clock() + Combat.Protection,
		Tir = 0,
		Arrache = 0,
		Coup = 0,
		Serie = 0,
		DernierCoup = 0,
		Pousse = 0,
		ParQuand = 0,
		Prise = nil,
		Recul = 0,
		Renverse = false,
		Salve = nil,
		Sommet = -math.huge,
		Hauteur = 0,
		Ecrase = 0,
		Rebond = false,
		Force = (force or 1) * (if Taille.de(modele) > 1 then Taille.Geant.Force else 1),
		Pousser = pousser,
		Agi = 0,
		Rage = false,
		Pietine = 0,
		Avant = (modele.PrimaryPart :: BasePart).Position,
		Refaire = refaire,
	}
	robots[modele] = r
	CapaciteService.inscrire(r)
	modele:SetAttribute("Outils", r.Outils)
	ecrire(r)
	vitrer(r)
	montrerBouclier(r)
	modele:SetAttribute("Protege", true)
	modele.Destroying:Connect(function()
		-- Retiré en pleine prise : sa victime est libre.
		if r.Prise then
			r.Prise.Cible.Modele:SetAttribute("Prise", nil)
			r.Prise = nil
		end
		lacher(r)
		robots[modele] = nil
	end)
end

-- Ce robot tout juste inscrit est une épave où un pilote remonte : `pattes` (texte de Combat.texte) et leurs outils, d'où vient chacune.
-- Elle a peu de vie, et commence par se relever. `vitre` : ce qui reste de la sienne, en pour cent.
function CombatService.carcasse(modele: Model, pattes: string, outils: string, origines: { [number]: string }, vitre: number?)
	local r = robots[modele]
	if not r then
		return
	end
	local x = Combat.Carcasse
	local maintenant = os.clock()
	r.Carcasse, r.Tete, r.Corps, r.Outils = true, x.Tete, x.Corps, outils
	modele:SetAttribute("Carcasse", true)
	CapaciteService.inscrire(r)
	modele:SetAttribute("Outils", outils)
	for i in r.Pattes do
		local la = pattes:sub(i, i) ~= "0"
		r.Pattes[i] = if la then x.Patte else 0
		greffer(r, i, if la then origines[i] else nil)
		local z = modele:FindFirstChild(`ZonePatte{i}`)
		if z and z:IsA("BasePart") then
			z.CanQuery = la
		end
	end
	r.Etat = Equilibre.etat(Combat.texte(r.Pattes))
	r.Bouclier.Vie = 0
	r.Vitre = if r.Vitre then Combat.Vitre.Vie * (vitre or 100) / 100 else nil
	vitrer(r)
	r.Protege = maintenant + x.Protection
	r.Releve = maintenant + DUREE_CHUTE
	modele:SetAttribute("Chute", true)
	ecrire(r)
	montrerBouclier(r)
end

-- Appelé à chaque robot détruit : lui, celui qui l'a détruit (nil : personne), et la fin de son pilote (« Tue » ou « Sorti », voir detruire).
function CombatService.surDestruction(faire: (Model, Model?, string?) -> ())
	table.insert(surDestruction, faire)
end

-- Immobile et intouchable pendant ce temps : avant le départ d'une partie. Il ne peut rien faire non plus.
-- La scène de son entrée est finie : il peut bouger, avec la protection de celui qui vient d'arriver. Sauf si une partie va partir : il
-- attend son départ, comme les autres.
function CombatService.degeler(modele: Model)
	local r = robots[modele]
	local maintenant = os.clock()
	if r and r.Compte > maintenant then
		r.Gele = 0
		CombatService.geler(modele, r.Compte - maintenant)
	elseif r and r.Gele > 0 then
		r.Gele = 0
		r.Releve, r.Etourdi, r.Tir = maintenant, maintenant, math.min(r.Tir, maintenant)
		r.Protege = maintenant + Combat.Protection
		modele:SetAttribute("Gele", nil)
	end
end

-- `entree` : pour la scène de son entrée, et non pour le départ d'une partie.
function CombatService.geler(modele: Model, duree: number, entree: boolean?)
	local r = robots[modele]
	if r then
		local fin = os.clock() + duree
		r.Gele = math.max(r.Gele, fin)
		if not entree then
			r.Compte = fin
		end
		r.Releve, r.Etourdi = r.Gele, r.Gele
		r.Protege = r.Gele + 1
		r.Tir = math.max(r.Tir, r.Gele)
		modele:SetAttribute("Gele", true)
		modele:SetAttribute("Protege", true)
	end
end

-- Remis à neuf, avec toutes ses pattes : entre deux vagues.
function CombatService.reparer(modele: Model)
	local r = robots[modele]
	if not r or not vivant(r) then
		return
	end
	r.Tete, r.Corps, r.Jauge = Combat.Tete, Combat.Corps, 100
	r.Vitre = if r.Vitre then Combat.Vitre.Vie else nil
	vitrer(r)
	for i in r.Pattes do
		r.Pattes[i] = Combat.ViePatte
		greffer(r, i, nil)
		local z = r.Modele:FindFirstChild(`ZonePatte{i}`)
		if z and z:IsA("BasePart") then
			z.CanQuery = true
		end
	end
	r.Outils = Modifs.outils(r.Equipement)
	r.Modele:SetAttribute("Outils", r.Outils)
	r.Etat = Equilibre.etat(nil)
	r.Bouclier, r.Chaleur = Combat.bouclier(), Combat.chaleur()
	ecrire(r)
	montrerBouclier(r)
	montrerChaleur(r)
end

-- Hors de la zone (battle royale) : le corps puis la tête s'usent, sans que personne y gagne rien. `patte` : cette patte seulement.
function CombatService.user(modele: Model, degats: number, patte: number?)
	local r = robots[modele]
	if r and vivant(r) and os.clock() >= r.Protege then
		if patte then
			blesser(r, r, "Patte", degats, patte)
			return
		end
		blesser(r, r, "Corps", degats)
		blesser(r, r, "Tete", degats)
	end
end

export type Subi = { Corps: number?, Tete: number?, Patte: number?, Pattes: number?, Vitre: number?, Choc: number? }
-- Blessé par la carte elle-même : lave, train, baril. `auteur` : celui qui a fait sauter le baril. Sans lui, si quelqu'un vient de le
-- pousser là, c'est lui qui l'aura détruit. `Pattes` : combien en souffrent, la plus abîmée d'abord. Rend vrai s'il a été touché.
function CombatService.subir(modele: Model, x: Subi, auteur: Model?): boolean
	local r = robots[modele]
	if not r or not vivant(r) or os.clock() < r.Protege or r.Compte > 0 and os.clock() < r.Compte then
		return false
	end
	local autre = if auteur then robots[auteur] elseif r.Par and os.clock() - r.ParQuand < COUPABLE then robots[r.Par] else nil
	local par: Robot = if autre and ennemis(autre, r) then autre else r
	local part = if par == r then Modifs.subit(r.Equipement) / resistance(r) else 1
	r.Pousse = os.clock()
	if x.Choc then
		desequilibrer(r, x.Choc)
	end
	if x.Corps then
		blesser(r, par, "Corps", x.Corps * part)
	end
	if x.Vitre and vivant(r) and r.Vitre and r.Vitre > 0 then
		blesser(r, par, "Vitre", x.Vitre * part)
	end
	if x.Tete and vivant(r) then
		blesser(r, par, "Tete", x.Tete * part)
	end
	if x.Patte then
		local rangs: { number } = {}
		for i, vie in r.Pattes do
			if vie > 0 then
				table.insert(rangs, i)
			end
		end
		table.sort(rangs, function(a: number, b: number)
			return r.Pattes[a] < r.Pattes[b]
		end)
		for n = 1, math.min(x.Pattes or 1, #rangs) do
			if vivant(r) then
				blesser(r, par, "Patte", x.Patte * part, rangs[n])
			end
		end
	end
	return true
end

-- Tous les robots qui tiennent encore debout sur cette carte : le robot, sa place, sa hauteur au-dessus du sol, sa taille.
function CombatService.presents(carte: string): { { Modele: Model, Racine: BasePart, Hauteur: number, Taille: number, Corps: number, Robot: any } }
	local liste = {}
	for modele, r in robots do
		if vivant(r) and modele:GetAttribute("Carte") == carte then
			table.insert(liste, { Modele = modele, Racine = r.Racine, Hauteur = r.Hauteur, Taille = r.Taille, Corps = r.Corps, Robot = r })
		end
	end
	return liste
end

-- Poussé par la carte. Un joueur applique la poussée lui-même (événement PiegeVu) ; un robot IA la reçoit ici.
function CombatService.bousculer(modele: Model, poussee: Vector3, haut: number?)
	local r = robots[modele]
	if r then
		r.Pousse = os.clock()
		if r.Pousser and vivant(r) then
			r.Pousser(poussee, haut)
		end
	end
end

-- Appelé quand un tir, un coup ou un souffle touche la carte : son nom, où (dans le monde), sur quel rayon, et par quel robot.
function CombatService.surImpact(faire: (string, Vector3, number, Model) -> ())
	table.insert(impacts, faire)
end

-- Ce qui lui reste, tête et corps ; 0 s'il est détruit.
function CombatService.vie(modele: Model): number
	local r = robots[modele]
	return if r and vivant(r) then r.Tete + r.Corps else 0
end

-- Debout, au sol, les pinces libres, et rien fait ni reçu depuis cet instant : il peut jouer une émote.
function CombatService.calme(modele: Model, depuis: number?): boolean
	local r = robots[modele]
	if not r or not vivant(r) or (depuis and r.Agi > depuis) or r.Hauteur >= 1 or r.Salve or enGarde(r) or r.Tend or r.Prise then
		return false
	end
	local maintenant = os.clock()
	return (r.Gele > 0 or (maintenant >= r.Etourdi and maintenant >= r.Releve)) and not modele:GetAttribute("Prise") and not PiloteService.captif(modele)
end

function CombatService.allies(a: Model, b: Model): boolean
	return a ~= b and Modes.camarades(a, b)
end

function CombatService.allure(modele: Model): number
	local r = robots[modele]
	return if r then r.Etat.Allure * Modifs.allure(r.Equipement) * (if r.Ralenti > 0 then Modifs.Gel.Allure else 1) * (if r.Rage then Taille.Geant.Rage.Vitesse else 1) * CapaciteService.allure(modele) else 1
end

-- Hauteur au-dessus du sol, 0 quand il marche.
function CombatService.hauteur(modele: Model): number
	local r = robots[modele]
	return if r then r.Hauteur else 0
end

function CombatService.chauffer(modele: Model, mode: Combat.Mode)
	local r = robots[modele]
	if r then
		chauffer(r, mode)
	end
end

-- Salve prête à partir, et son mode ; nil : rien à tirer.
function CombatService.salve(modele: Model): Combat.Mode?
	local r = robots[modele]
	local s = if r then r.Salve else nil
	return if s and os.clock() >= s.Prochain then s.Mode else nil
end

function CombatService.vivant(modele: Model): boolean
	local r = robots[modele]
	return r ~= nil and vivant(r)
end

function CombatService.tirer(modele: Model, origine: Vector3, direction: Vector3, numero: number)
	local r = robots[modele]
	if r then
		tirer(r, origine, direction, numero)
	end
end

function CombatService.frapper(modele: Model, lacet: number, site: number)
	local r = robots[modele]
	if r then
		frapper(r, lacet, site)
	end
end

function CombatService.bloquer(modele: Model, veut: boolean)
	local r = robots[modele]
	if r then
		r.VeutBloquer = veut
		garder(r)
	end
end

-- Moment du dernier coup reçu.
function CombatService.dernierChoc(modele: Model): number
	local r = robots[modele]
	return if r then r.Pousse else 0
end

-- Vient d'être repoussé par un coup : son déplacement est alors normal.
function CombatService.pousse(modele: Model): boolean
	local r = robots[modele]
	return r ~= nil and os.clock() - math.max(r.Pousse, r.Recul) < 1.2
end

-- Tendre la pince pour arracher une patte, ou la replier.
function CombatService.tendre(modele: Model, veut: boolean)
	local r = robots[modele]
	if r then
		r.VeutTendre = veut
		tendre(r)
	end
end

-- Un élan commence, déjà accepté : il percute, ou arrache d'un coup la patte que la pince tient.
function CombatService.elancer(modele: Model, vers: Vector3)
	local r = robots[modele]
	if not r or not vivant(r) or os.clock() < r.Etourdi then
		return
	end
	local prise = r.Prise
	if prise then
		conclure(r, prise, true)
	else
		r.Elan, r.ElanVers, r.Charges = os.clock() + Combat.Charge.Duree, vers, {}
	end
end

function CombatService.remettre(modele: Model)
	local r = robots[modele]
	if r then
		remettre(r)
	end
end

function CombatService.jeter(modele: Model, vitesse: Vector3)
	local r = robots[modele]
	if r then
		jeter(r, vitesse)
	end
end

-- Il tient encore une patte ennemie, ou porte quelque chose : une patte, une arme, un pilote.
function CombatService.occupe(modele: Model): (boolean, boolean)
	local r = robots[modele]
	return r ~= nil and r.Prise ~= nil, MembreService.porte(modele) ~= nil or PiloteService.captif(modele) ~= nil
end

local function angle(x: any): boolean
	return typeof(x) == "number" and x == x and math.abs(x) < 10
end

local function robotDe(joueur: Player): Robot?
	for _, r in robots do
		if r.Joueur == joueur then
			return r
		end
	end
	return nil
end

function CombatService.demarrer()
	-- Les débris (sur chaque écran) ne doivent jamais bousculer les robots.
	PhysicsService:RegisterCollisionGroup("Robots")
	PhysicsService:RegisterCollisionGroup("Debris")
	PhysicsService:CollisionGroupSetCollidable("Robots", "Debris", false)
	-- Le corps d'un joueur qui tombe (ChuteController) : la poupée ne touche que le décor, et le vrai personnage caché, plus rien.
	PhysicsService:RegisterCollisionGroup("Poupees")
	PhysicsService:RegisterCollisionGroup("Fantomes")
	for _, autre in { "Robots", "Debris", "Poupees", "Fantomes" } do
		PhysicsService:CollisionGroupSetCollidable("Poupees", autre, false)
		PhysicsService:CollisionGroupSetCollidable("Fantomes", autre, false)
	end
	PhysicsService:CollisionGroupSetCollidable("Fantomes", "Default", false)

	for _, nom in { "Tirer", "Arracher", "TirVu", "ImpactVu", "ArracheVu", "Frapper", "CoupVu", "PriseVue", "Bloquer", "Remettre", "Charger", "RayonVu", "EcraseVu", "JetVu", "ChargeVue", "DetruitVu", "GrenadeVue", "Grenade", "GesteVu", "PlasmaVu", "SeismeVu" } do
		local e = Instance.new("RemoteEvent")
		e.Name = nom
		e.Parent = ReplicatedStorage
		evenements[nom] = e
	end
	rayonSol.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	CapaciteService.demarrer({
		Robots = robots,
		De = robotDe,
		Vivant = vivant,
		Libre = function(r: Robot): boolean
			local maintenant = os.clock()
			return vivant(r) and maintenant >= math.max(r.Gele, r.Releve, r.Etourdi) and r.Etat.Restantes > 0 and not r.Prise and not r.Modele:GetAttribute("Prise") and (not r.Bloque or Capacites.de(r.Equipement) == "Carapace")
		end,
		Proteger = retirerProtection,
		Rayon = rayonPour,
		Assener = assener :: any,
		Autour = autour,
		Ligne = ligne,
		Souffler = souffler,
		Heurter = heurter,
		Garder = garder,
	})
	evenements.Charger.OnServerEvent:Connect(function(joueur: Player, mode: any)
		local r = robotDe(joueur)
		if r and (mode == "Rafale" or mode == "Continu") then
			chauffer(r, mode)
		end
	end)
	evenements.Tirer.OnServerEvent:Connect(function(joueur: Player, origine: any, direction: any, numero: any)
		local r = robotDe(joueur)
		if r and typeof(numero) == "number" and numero == numero and math.abs(numero) < 1e9 then
			tirer(r, origine, direction, numero)
		end
	end)
	evenements.Remettre.OnServerEvent:Connect(function(joueur: Player)
		local r = robotDe(joueur)
		if r then
			remettre(r)
		end
	end)
	evenements.Bloquer.OnServerEvent:Connect(function(joueur: Player, veut: any)
		local r = robotDe(joueur)
		if r then
			r.VeutBloquer = veut == true
			garder(r)
		end
	end)
	evenements.Frapper.OnServerEvent:Connect(function(joueur: Player, lacet: any, site: any)
		local r = robotDe(joueur)
		if r and angle(lacet) and angle(site) then
			frapper(r, lacet, site)
		end
	end)
	evenements.Grenade.OnServerEvent:Connect(function(joueur: Player, lacet: any, site: any)
		local r = robotDe(joueur)
		if r and angle(lacet) and angle(site) then
			grenader(r, Combat.direction(lacet, math.clamp(site, -1.5, 1.3) + Combat.Grenade.Lever) * Combat.Grenade.Vitesse)
		end
	end)
	-- Appui : tend la pince, ou arme le lancer s'il porte une patte. Relâché : la patte armée part vers le regard.
	evenements.Arracher.OnServerEvent:Connect(function(joueur: Player, veut: any, lacet: any, site: any)
		local r = robotDe(joueur)
		if r then
			r.VeutTendre = veut == true
			if veut == true then
				r.Arme = MembreService.porte(r.Modele) ~= nil or PiloteService.captif(r.Modele) ~= nil
			elseif r.Arme and angle(lacet) and angle(site) then
				jeter(r, Combat.direction(lacet, math.clamp(site, -1.5, 1.4) + Membre.Lever) * Membre.Vitesse)
			end
			tendre(r)
		end
	end)

	local function score(joueur: Player)
		if joueur:FindFirstChild("leaderstats") then
			return
		end
		local dossier = Instance.new("Folder")
		dossier.Name = "leaderstats"
		for _, nom in { "Destructions", "Victoires" } do
			local valeur = Instance.new("IntValue")
			valeur.Name = nom
			valeur.Parent = dossier
		end
		dossier.Parent = joueur
	end
	Players.PlayerAdded:Connect(score)
	for _, joueur in Players:GetPlayers() do
		score(joueur)
	end

	MembreService.demarrer(function(auteur)
		local tireur = if auteur then robots[auteur] else nil
		return if tireur then rayonPour(tireur) else rayonSol
	end, recevoir, eclater, function(o, de, vers)
		local auteur = if o.Auteur then robots[o.Auteur] else nil
		if auteur then
			ligne(auteur, de, vers, Pilote.Taille + (if o.Genre == "Epave" then Membre.Epave.Rayon else 0))
		end
	end)
	RunService.Heartbeat:Connect(avancerProjectiles)
	RunService.Heartbeat:Connect(avancerLames)
	RunService.Heartbeat:Connect(function()
		for _, r in robots do
			percuter(r)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(PAS_EQUILIBRE)
			equilibrer()
		end
	end)
end

return CombatService
