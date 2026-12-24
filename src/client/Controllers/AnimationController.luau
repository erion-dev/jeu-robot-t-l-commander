--!strict
-- Montre et anime tous les robots sur cet écran. Le serveur ne connaît que la racine ; les pièces
-- visibles n'existent que chez chaque joueur et sont déplacées ensemble juste avant l'affichage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Demarche = require(Robots.Demarche)
local Visee = require(Robots.Visee)
local Equilibre = require(Robots.Equilibre)
local Armes = require(Robots.Armes)
local Combat = require(Robots.Combat)
local ChassisFiche = require(Robots.ChassisFiche)
local Cinematique = require(Robots.Cinematique)
local Gestes = require(Robots.Gestes)
local Membre = require(Robots.Membre)
local Modifs = require(Robots.Modifs)
local Pilote = require(Robots.Pilote)
local Taille = require(Robots.Taille)
local Turbo = require(Robots.Turbo)
local Appareil = require(script.Parent.Appareil)
local EffetsController = require(script.Parent.EffetsController)
local EtatRobot = require(script.Parent.EtatRobot)
local PartieController = require(script.Parent.PartieController)
local MembreController = require(script.Parent.MembreController)
local Modeles = require(script.Parent.Modeles)
local OmbreController = require(script.Parent.OmbreController)
local Demolition = require(ReplicatedStorage.Shared.Cartes.Demolition)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Emotes = require(ReplicatedStorage.Shared.Robots.Emotes)
local RobotPieces = require(script.Parent.RobotPieces)
local SonController = require(script.Parent.SonController)
local ViseeController = require(script.Parent.ViseeController)
local VisionController = require(script.Parent.VisionController)

local DISTANCE_POUSSIERE = 140
local SERRE_CORPS = 0.5 -- ouverture des mâchoires autour d'un pilote

type Piece = RobotPieces.Piece
-- Coup de pince ; `Lacet` dans le monde.
type Geste = { Debut: number, Lacet: number, Place: Vector3?, Part: number?, Outil: string? }
-- Un géant (combat de boss) est calculé à la taille d'un robot ordinaire, dans un monde rétréci d'autant autour de son origine : la marche,
-- les gestes et la visée n'en savent rien. `Racine` est alors une copie de la vraie, rétrécie (`recaler`) ; `lieu` et `grand` rendent
-- la vraie place de ce qui a été calculé.
type Visuel = {
	Modele: Model,
	Racine: BasePart,
	Vraie: BasePart,
	K: number, -- sa taille : 1, ou celle du géant
	Pousse: { Debut: number, Pied: Vector3, Part: number, Etapes: number, Tailles: { [BasePart]: Vector3 } }?, -- il grandit
	Brasier: EffetsController.Brasier?, -- cheminées, yeux et gueule du géant
	Marche: any,
	Visee: any,
	Pieces: { Piece },
	Habit: RobotPieces.Habit, -- modifications et couleurs
	Couleurs: { Accent: Color3, Noyau: Color3 },
	Dossier: Folder,
	Liens: { RBXScriptConnection }, -- à couper avec son image
	Ombres: OmbreController.Ombres,
	Poussiere: { ParticleEmitter },
	Sol: string?, -- le son du sol sous ses pas (`Sons.Sol…`) ; nil : du dur
	Tour: number,
	Voisins: { Vector3 }, -- robots tout proches
	Absentes: { boolean }?, -- pattes déjà retirées de l'écran
	Recul: number,
	Frappe: number, -- 1 au moment de toucher, négatif en prenant son élan, puis revient à 0
	CoteFrappe: Vector3,
	Fumee: ParticleEmitter,
	Etincelles: ParticleEmitter,
	Remettre: (Visuel, number) -> (), -- monte une patte remise
	Remises: { [number]: { Depart: Vector3, Debut: number } }, -- pattes en train d'être remontées
	Contour: Highlight,
	Flash: number, -- 1 quand un laser vient de le toucher
	Secousse: Vector3, -- côté où ce tir le pousse
	Hoche: Vector3, -- pareil, pour la tête seule
	Marques: { { Piece: Piece, Fin: number } }, -- points brûlants laissés par les lasers
	Bulle: BasePart,
	GardeHaute: number, -- 0 devant, 1 au-dessus de la tête
	Garde: number, -- 0 baissée, 1 levée
	Sonne: number, -- 1 : sonné, bouclier brisé ; il s'affaisse
	BrasGarde: { number },
	Creux: number, -- vitesse verticale la plus basse de ce vol : une remontée brusque est un double saut
	Gestes: { [number]: Geste },
	Tendu: number, -- pince tendue pour arracher : 0 repliée, 1 devant
	BrasTendu: number?,
	Relais: { Place: Vector3, Debut: number }?, -- d'où part la pince quand elle prolonge un coup
	LacetTendu: number,
	Ouverture: number, -- angle des mâchoires de ce bras
	Prise: { Cible: Model, Patte: number, Debut: number }?, -- patte ennemie que notre pince tient
	Membre: Instance?, -- ce qu'il porte (fiche de MembreController)
	BrasPorte: number?, -- pince qui la porte
	Mains: { [number]: Main }, -- pinces qui portent un robot détruit, à deux
	Duo: { number },
	Epave: CFrame?, -- et sa place voulue
	Porte: number, -- 0 bras au sol, 1 bras levé
	BrasCaptif: number?, -- pince qui tient un pilote à pied
	PartCaptif: number, -- 0 bras au sol, 1 bras qui le tient
	MainCaptif: Vector3?, -- place de cette pince, vue du centre du robot
	MancheG: Vector2, -- les manches du poste, de -1 à 1
	MancheD: Vector2,
	Tenue: Gestes.Pose?, -- posture de l'arme, vue du robot
	Assaut: { Coup: Gestes.Coup, Debut: number, Lacet: number, Cote: number }?, -- coup en cours avec ce qu'il porte
	Bond: number, -- hauteur sautée pour ce coup
	Pivote: number, -- angle dont le corps a tourné sur lui-même
	Appui: number,
	Volets: number, -- carapace : 0 ouverte, 1 fermée
	Piqure: number, -- 1 quand les queues frappent, puis revient à 0
	Teinte: Color3, -- couleur de ses tirs
	EmoteVu: string?, -- la dernière demandée (attribut du robot)
	Emote: string?, -- celle qu'il joue
	EmoteDebut: number,
	EmotePart: number, -- 1 ; baisse dès qu'il fait autre chose
	EmoteStop: boolean,
	EmoteChocs: number,
	Salut: number, -- 1 : son pilote fait signe
	Fend: boolean, -- l'arme laisse sa traînée
	DirVue: Vector3?, -- vers où pointe l'arme, et où regarde son tranchant
	FilVue: Vector3?,
	Saisie: { Par: Model, Patte: number, Debut: number }?, -- une pince tient notre patte
	Vol: boolean,
	Buses: { Attachment }, -- sorties des turbos
	Flammes: { EffetsController.Flamme },
	Sommet: number, -- hauteur la plus haute depuis le décollage
	SonTurbo: SonController.Boucle,
	Voyants: { BasePart }, -- lumières sur le canon, de l'arrière vers la bouche
	Foyer: BasePart,
	Aspire: ParticleEmitter,
	Vapeur: ParticleEmitter,
	Ecran: EffetsController.Ecran,
	Elan: boolean, -- en plein dash
	Prochain: { Fantome: number, Arc: number, Sonne: number, Pas: number }, -- instants des effets répétés
	Sillages: { [number]: BasePart }, -- rubans des pinces qui frappent
	Rails: { Piece }, -- bras du canon, allongé quand il vise vers le bas
	Sortie: number,
	Lueur: EffetsController.Lueur,
	Boule: BasePart, -- lumière qui grossit à la bouche pendant la chauffe
	Lampe: PointLight,
	CanonEtat: string?,
	CanonQuand: number,
	CanonVu: string,
	Bouche: CFrame?,
	Dernier: any, -- segments de l'image précédente
	Vise: any, -- tourelle et canon de l'image précédente
	Retenu: number, -- secondes des images sautées, quand il est loin
	MainVue: CFrame?, -- place de ce qu'il porte, à la dernière image dessinée
	Rang: number,
	Neons: { [BasePart]: Color3 }?, -- pièces que la cinématique allume, et leur couleur
	NeonsVus: number?,
}

-- Pince qui tient un côté d'un robot détruit. `Cible` : place de la cheville, depuis le centre du robot.
type Main = { Part: number, Tient: boolean, Cible: Vector3 }

-- Ce que la cinématique impose à son robot, à chaque image (shared/Film/Ouverture).
export type Film = {
	Vitesse: Vector3,
	Penche: Vector3,
	Baisse: number,
	Tete: CFrame,
	Bras: { [number]: { Place: Vector3, Part: number, Bascule: number } },
	Ouverture: number,
	Lumiere: number, -- 0 éteint, 1 allumé
	Canon: number, -- part des résistances allumées
	Charge: number,
	Lacet: number,
	Site: number,
}

local AnimationController = {}
local films: { [Model]: Film } = {}
local visuels: { [Model]: Visuel } = {}
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function sol(p: Vector3): number?
	local touche = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -12, 0), rayon)
	return if touche then touche.Position.Y else nil
end

-- Le géant casse ce qu'il touche : ses pieds ne se posent que sur ce qui tient toujours.
local terrains: { [string]: any } = {}
local function solPour(modele: Model, k: number): Demarche.Sol
	if k == 1 then
		return sol
	end
	local carte = Liste.Cartes[(modele:GetAttribute("Carte") or Liste.Accueil) :: string]
	local ici: any = terrains[carte.Nom] or Murs.nouveau(carte, nil, Demolition.fragiles(carte))
	terrains[carte.Nom] = ici
	return function(p: Vector3): number?
		local q = p * k - carte.Centre
		local y: number? = ici:sol(q.X, q.Z, q.Y + k)
		return if y then (y + carte.Centre.Y) / k else nil
	end
end

-- Une place calculée pour ce robot, dans le vrai monde ; et l'inverse.
local function lieu(v: Visuel, p: Vector3): Vector3
	if v.K == 1 then
		return p
	end
	local q = p * v.K
	local pousse = v.Pousse
	return if pousse then pousse.Pied + (q - pousse.Pied) * pousse.Part else q
end

local function grand(v: Visuel, cf: CFrame): CFrame
	return if v.K == 1 then cf else cf.Rotation + lieu(v, cf.Position)
end

local function petit(v: Visuel, p: Vector3): Vector3
	return p / v.K
end

local function recaler(v: Visuel)
	if v.K ~= 1 then
		local vraie, copie = v.Vraie, v.Racine :: any
		copie.Position = petit(v, vraie.Position)
		copie.CFrame = vraie.CFrame.Rotation + copie.Position
		copie.AssemblyLinearVelocity = vraie.AssemblyLinearVelocity / v.K
		copie.AssemblyAngularVelocity = vraie.AssemblyAngularVelocity
	end
end

local function emetteurs(dossier: Instance, nombre: number, k: number, sol: string?): { ParticleEmitter }
	local support = Instance.new("Part")
	support.Name = "Poussiere"
	support.Anchored = true
	support.CanCollide = false
	support.CanQuery = false
	support.CanTouch = false
	support.Transparency = 1
	support.Size = Vector3.one
	support.Parent = dossier
	local liste = {}
	for _ = 1, nombre do
		local attache = Instance.new("Attachment")
		attache.Parent = support
		local e = EffetsController.poussiere(attache, k, sol)
		table.insert(liste, e)
	end
	return liste
end

local function bulle(dossier: Folder, k: number): BasePart
	local p = Instance.new("Part")
	p.Name = "Protection"
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.ForceField
	p.Color = Color3.fromRGB(90, 170, 255)
	p.Transparency = 1
	p.Size = Vector3.one * 17 * k
	p.Parent = dossier
	return p
end

local CYAN = Color3.fromRGB(40, 190, 255)
local BLANC = Color3.fromRGB(225, 250, 255)
local CLAIR = Color3.fromRGB(255, 205, 150)
local GIVRE = Color3.fromRGB(150, 236, 255)
local AMBRE = Color3.fromRGB(255, 140, 30)
local ORANGE_VIF = Color3.fromRGB(255, 120, 40)
local ROUGE = Color3.fromRGB(255, 45, 30)
local BRAISE = Color3.fromRGB(150, 52, 8)
local VOYANTS = RobotPieces.Voyants
local TURBOS = RobotPieces.Turbos

local TELECHARGE = 3 -- secondes au plus, une seule fois, avant de montrer un robot changé dont les formes arrivent encore

local eteindre: (Model) -> ()

-- Seuls les robots de la carte où l'on est ont une image.
local function ici(modele: Model): boolean
	return modele:GetAttribute("Carte") == Players.LocalPlayer:GetAttribute("Carte")
end

-- Retire l'image de ce robot et tout ce qui la suivait.
local function demonter(modele: Model)
	local v = visuels[modele]
	if v then
		visuels[modele] = nil
		for _, lien in v.Liens do
			lien:Disconnect()
		end
		v.Dossier:Destroy()
	end
end

local nombreVisuels = 0
local function monter(modele: Model)
	if visuels[modele] or not ici(modele) then
		return
	end
	local nom = modele:GetAttribute("Robot") :: string
	local genre = RobotPieces.genre(nom)
	local racine = modele:WaitForChild("Racine", 30) :: BasePart?
	local source = if genre then RobotPieces.source(nom, Taille.de(modele) > 1) else nil
	if not (genre and racine and source and modele.Parent) or visuels[modele] or not ici(modele) then
		return
	end

	local k = Taille.de(modele)
	local dossier = Instance.new("Folder")
	dossier.Name = modele.Name
	local coque = Instance.new("Model") -- un Highlight entoure un Model, pas un Folder
	coque.Name = "Coque"
	coque.Parent = dossier
	local habit = RobotPieces.habit(modele)
	local assemblage = RobotPieces.assembler(coque, source, nom, habit)
	local pieces = assemblage.Pieces
	RobotPieces.grossir(pieces, k)
	-- Une carcasse remise en marche fume et crache des étincelles.
	local fume = false
	local function fumer()
		if modele:GetAttribute("Carcasse") and not fume then
			fume = true
			for _, piece in pieces do
				if piece.Part.Name == "Corps_Coque" then
					EffetsController.agoniser(piece.Part)
				end
			end
		end
	end
	fumer()
	local liens = { modele:GetAttributeChangedSignal("Carcasse"):Connect(fumer) }
	-- Une patte est remise : elle glisse de la pince (ou du sol) jusqu'à sa hanche.
	local function remettre(v: Visuel, i: number)
		v.Habit = RobotPieces.habit(modele) -- cette patte vient avec son outil, son blindage et ses couleurs
		RobotPieces.patte(coque, source, nom, i, v.Habit, v.Pieces)
		local marche: any = v.Marche
		local place = marche:place(i, marche.position, marche.lacet)
		marche.pieds[i] = { Position = place, Depart = place, Arrivee = place, Avance = nil }
		local main = if v.Dernier and v.BrasPorte then v.Dernier.Pattes[v.BrasPorte].Pince.Position else place
		v.Remises[i] = { Depart = main, Debut = os.clock() }
	end
	local lieuDit = (Liste.Cartes :: any)[modele:GetAttribute("Carte") or ""]
	local sol: string? = if lieuDit then lieuDit.Sol else nil
	local poussiere = emetteurs(dossier, 8, k, sol)
	local buses, flammes = {}, {}
	for _ in TURBOS do
		local bus = Instance.new("Attachment")
		bus.Parent = poussiere[1].Parent and (poussiere[1].Parent :: Instance).Parent
		table.insert(buses, bus)
		table.insert(flammes, EffetsController.flamme(bus, k))
	end
	local function bouche(taille: number, matiere: Enum.Material): BasePart
		local part = RobotPieces.forme(dossier, Enum.PartType.Ball, Vector3.one * taille * k, BLANC, matiere)
		part.Transparency = 1
		table.insert(pieces, { Part = part, Place = CFrame.new(0, 0, -genre.Reglages.LongueurCanon - 0.1), Segment = "Canon", Patte = nil, Machoire = nil, Rotor = nil })
		return part
	end
	local contour = Instance.new("Highlight")
	contour.FillColor = CLAIR
	contour.OutlineTransparency = 1
	contour.DepthMode = Enum.HighlightDepthMode.Occluded
	contour.Enabled = false
	contour.Adornee = coque
	contour.Parent = dossier
	local brasier = if k > 1 then EffetsController.brasier(pieces, k) else nil
	local teinte = EffetsController.teinte(modele)
	local boule = bouche(0.1, Enum.Material.Neon)
	local foyer = bouche(4.5, Enum.Material.SmoothPlastic)
	local lampe = Instance.new("PointLight")
	lampe.Range = 7
	lampe.Parent = boule
	local blessure = Instance.new("Attachment")
	blessure.Name = "Blessure"
	blessure.Parent = poussiere[1].Parent and (poussiere[1].Parent :: Instance).Parent
	local fumee = EffetsController.fumee(blessure, k)
	if Liste.ici(racine.Position).Eau then
		EffetsController.bulles(blessure)
	end
	local etincelles = EffetsController.etincelles(blessure)
	local _, lacet = racine.CFrame:ToOrientation()
	dossier.Parent = workspace:WaitForChild("Visuels")
	nombreVisuels += 1
	local pied = racine.Position - Vector3.new(0, genre.Reglages.Racine.Hauteur * k, 0)
	visuels[modele] = {
		Modele = modele,
		Racine = if k == 1 then racine else {} :: any,
		Vraie = racine,
		K = k,
		Pousse = nil,
		Brasier = brasier,
		Marche = Demarche.new(genre.Reglages, genre.Fiche, racine.CFrame.Rotation + racine.Position / k, solPour(modele, k)),
		Visee = Visee.new({
			PivotTourelle = genre.Reglages.ReduireTete(genre.Fiche.PivotTourelle),
			InclinaisonTourelle = genre.Fiche.InclinaisonTourelle,
			Tourillon = genre.Fiche.Tourillon,
		}, genre.Reglages.Visee, lacet),
		Creux = math.huge,
		Garde = 0,
		Sonne = 0,
		GardeHaute = 0,
		BrasGarde = {},
		Pieces = pieces,
		Habit = habit,
		Couleurs = { Accent = Modifs.couleur(habit.Equipement, "Lumiere"), Noyau = Modifs.couleur(habit.Equipement, "Noyau") },
		Dossier = dossier,
		Liens = liens,
		Ombres = OmbreController.creer(dossier, #genre.Reglages.Pattes, k),
		Poussiere = poussiere,
		Sol = if sol then `Sol{sol}` else nil,
		Tour = 0,
		Voisins = {},
		Absentes = nil,
		Recul = 0,
		Frappe = 0,
		CoteFrappe = Vector3.zero,
		Fumee = fumee,
		Etincelles = etincelles,
		Remettre = remettre,
		Remises = {},
		Contour = contour,
		Flash = 0,
		Secousse = Vector3.zero,
		Hoche = Vector3.zero,
		Marques = {},
		Bulle = bulle(dossier, k),
		Gestes = {},
		Tendu = 0,
		BrasTendu = nil,
		Relais = nil,
		LacetTendu = 0,
		Ouverture = 0,
		Prise = nil,
		Membre = nil,
		BrasPorte = nil,
		Mains = {},
		Duo = {},
		Epave = nil,
		Porte = 0,
		BrasCaptif = nil,
		PartCaptif = 0,
		MainCaptif = nil,
		MancheG = Vector2.zero,
		MancheD = Vector2.zero,
		Tenue = nil,
		Assaut = nil,
		Bond = 0,
		Pivote = 0,
		Appui = 0,
		Volets = 0,
		Piqure = 0,
		Teinte = teinte,
		EmoteVu = nil,
		Emote = nil,
		EmoteDebut = 0,
		EmotePart = 0,
		EmoteStop = false,
		EmoteChocs = 0,
		Salut = 0,
		Fend = false,
		DirVue = nil,
		FilVue = nil,
		Saisie = nil,
		Vol = false,
		Buses = buses,
		Flammes = flammes,
		Sommet = 0,
		SonTurbo = SonController.boucle("Turbo", buses[1]),
		Voyants = assemblage.Voyants,
		Rails = assemblage.Rails,
		Sortie = 0,
		Lueur = EffetsController.lueur(boule, teinte),
		Foyer = foyer,
		Aspire = EffetsController.aspirer(foyer, k, teinte),
		Vapeur = EffetsController.vapeur(boule),
		Ecran = EffetsController.ecran(dossier),
		Elan = false,
		Prochain = { Fantome = 0, Arc = 0, Sonne = 0, Pas = 0 },
		Sillages = {},
		Boule = boule,
		Lampe = lampe,
		CanonEtat = nil,
		CanonQuand = 0,
		CanonVu = "",
		Bouche = nil,
		Dernier = nil,
		Vise = nil,
		Retenu = 0,
		MainVue = nil,
		Rang = nombreVisuels,
	}
	if not modele:IsDescendantOf(workspace) or modele:GetAttribute("Detruit") then
		demonter(modele)
		return
	end
	if not modele:GetAttribute("Film") then
		EffetsController.apparition(pied, if modele:GetAttribute("Pilote") == 0 then AMBRE else CYAN)
	end
	if k > 1 then
		-- Le géant arrive à la taille d'un robot, puis grandit sous les yeux de tous.
		local v = visuels[modele]
		local tailles = { [v.Bulle] = v.Bulle.Size }
		for _, piece in v.Pieces do
			tailles[piece.Part] = piece.Part.Size
		end
		v.Pousse = { Debut = os.clock() + 0.5, Pied = pied, Part = 1 / k, Etapes = 0, Tailles = tailles }
	end
	-- La vitre du pilote se fend, puis éclate.
	local vitre = habit.Vitre
	table.insert(liens, modele:GetAttributeChangedSignal("Vitre"):Connect(function()
		local reste = (modele:GetAttribute("Vitre") or 100) :: number
		local v = visuels[modele]
		if v and reste <= 0 and vitre > 0 and v.Dernier then
			EffetsController.briserVitre(grand(v, v.Dernier.Corps), k)
		end
		vitre = reste
		RobotPieces.vitrer(pieces, reste)
	end))
	table.insert(liens, modele:GetAttributeChangedSignal("Detruit"):Connect(function()
		eteindre(modele)
	end))
end

local function versDehors(v: Visuel, i: number): Vector3
	return v.Racine.CFrame:VectorToWorldSpace(Equilibre.pied(i).Unit) :: Vector3
end

-- Pattes arrachées depuis la dernière image.
local function perdre(v: Visuel, absentes: { boolean })
	local avant = v.Absentes
	if avant == absentes then
		return
	end
	v.Absentes = absentes
	for i, absente in absentes do
		if avant and avant[i] and not absente then
			v.Remettre(v, i)
		elseif absente and not (avant and avant[i]) then
			-- La patte arrachée devient un objet à part, dessiné par MembreController.
			local garde = {}
			for _, piece in v.Pieces do
				if piece.Patte == i then
					piece.Part:Destroy()
				else
					table.insert(garde, piece)
				end
			end
			v.Pieces = garde
		end
	end
end

-- Robot détruit : son image devient celle de l'épave (MembreController), qui part exactement de cette pose.
function eteindre(modele: Model)
	local v = visuels[modele]
	if not v then
		return
	end
	local s, vise = v.Dernier, v.Vise
	if s and vise then
		local reperes: { [string]: CFrame } = { Corps = s.Corps, Tete = s.Tete, Tourelle = vise.Tourelle, Canon = vise.Canon, Bras = vise.Bras }
		for i, patte in s.Pattes do
			reperes[`Cuisse{i}`], reperes[`Tibia{i}`], reperes[`Pince{i}`] = patte.Cuisse, patte.Tibia, patte.Pince
		end
		for nom, cf in reperes do
			reperes[nom] = grand(v, cf)
		end
		MembreController.quitter(modele.Name, reperes)
	end
	EffetsController.extinction(v.Vraie.Position + Vector3.new(0, 1.5 * v.K, 0), v.K)
	demonter(modele)
end

-- Recul du canon à chaque coup d'une rafale.
function AnimationController.reculer(modele: Model)
	local v = visuels[modele]
	if v then
		v.Recul = 0.6
	end
end

-- Le scorpion lance son harpon : ses queues frappent vers l'avant.
function AnimationController.piquer(modele: Model)
	local v = visuels[modele]
	if v then
		v.Piqure = 1
	end
end

-- Bout des deux queues du scorpion, tel qu'on le voit ; vide pour un autre robot.
function AnimationController.dards(modele: Model): { Vector3 }
	local v = visuels[modele]
	local liste = {}
	for _, piece in if v then v.Pieces else {} do
		if piece.Queue and piece.Part.Name:match("_Corps$") then
			table.insert(liste, piece.Part.CFrame * (piece.Queue.Dedans:Inverse() * ChassisFiche.Axes.Dard))
		end
	end
	return liste
end

-- Bout du canon affiché.
function AnimationController.bouche(modele: Model): CFrame?
	local v = visuels[modele]
	return if v then v.Bouche else nil
end

-- Le robot de la cinématique s'allume peu à peu.
local function allumer(v: Visuel, film: Film)
	local couleurs = v.Couleurs
	local neons = v.Neons
	if not neons then
		local liste: { [BasePart]: Color3 } = {}
		for _, piece in v.Pieces do
			if piece.Part.Material == Enum.Material.Neon and piece.Part.Transparency < 1 and not table.find(v.Voyants, piece.Part) then
				liste[piece.Part] = piece.Part.Color
			end
		end
		neons, v.Neons = liste, liste
	end
	if v.NeonsVus ~= film.Lumiere then
		v.NeonsVus = film.Lumiere
		for part, couleur in neons :: { [BasePart]: Color3 } do
			part.Color = couleurs.Noyau:Lerp(couleur, film.Lumiere)
			part.Material = if film.Lumiere > 0.05 then Enum.Material.Neon else Enum.Material.Metal
		end
	end
	local allumes = math.floor(film.Canon * VOYANTS + 0.01)
	if v.CanonVu ~= `film{allumes}` then
		v.CanonVu = `film{allumes}`
		for n, voyant in v.Voyants do
			voyant.Color = if n <= allumes then couleurs.Accent else couleurs.Noyau
			voyant.Material = if n <= allumes then Enum.Material.Neon else Enum.Material.Metal
		end
	end
	EffetsController.luire(v.Lueur, film.Charge)
	v.Lampe.Color = if film.Charge > 0.05 then CYAN else AMBRE
	v.Lampe.Brightness = film.Canon + 4 * film.Charge
	v.Lampe.Range = 7 + 9 * film.Charge
end

-- Pinces de la cinématique, dans la forme que `Demarche` attend.
local function brasDuFilm(v: Visuel, film: Film): { [number]: any }
	local bras = {}
	for i, g in film.Bras do
		bras[i] = { Cible = v.Racine.CFrame * g.Place, Part = g.Part, Bascule = g.Bascule }
	end
	return bras
end

-- Résistances du canon : orange vif prêt, blanches pendant la chauffe, éteintes puis rallumées une à une en recharge ; rouges, avec de la
-- vapeur, en surchauffe.
local function eclairer(v: Visuel)
	local etat = (v.Modele:GetAttribute("Canon") or "Pret") :: string
	local maintenant = os.clock()
	if etat ~= v.CanonEtat then
		if etat == "Chauffe" and v.CanonEtat then
			SonController.jouer("Charge", v.Boule)
			EffetsController.focaliser(v.Foyer, Combat.Chauffe, v.K, v.Teinte)
		end
		v.CanonEtat, v.CanonQuand = etat, maintenant
		v.Aspire.Enabled = etat == "Chauffe"
	end
	local t = maintenant - v.CanonQuand
	local chauffe = if etat == "Chauffe" then math.clamp(t / Combat.Chauffe, 0, 1) elseif etat == "Tir" then 1 else 0
	v.Teinte = Modifs.laser(v.Habit.Equipement)
	local part = if etat == "Vide" then t / Modifs.canon(v.Habit.Equipement).Recharge elseif etat == "Chauffe" then chauffe else 1
	local chaud = v.Modele:GetAttribute("Surchauffe") == true
	if chaud ~= v.Vapeur.Enabled then
		v.Vapeur.Enabled = chaud
		if chaud then
			SonController.jouer("Surchauffe", v.Boule)
		end
	end
	chaud = chaud and chauffe == 0 -- un laser déjà parti va au bout
	local allumes = if chaud then VOYANTS else math.clamp(math.floor(part * VOYANTS + 0.01), 0, VOYANTS)
	local vu = if chaud then "Surchauffe" else etat .. allumes
	if vu ~= v.CanonVu then
		v.CanonVu = vu
		local couleur = if chaud then ROUGE elseif etat == "Vide" then BRAISE elseif etat == "Pret" then v.Couleurs.Accent else BLANC
		for n, voyant in v.Voyants do
			local allume = n <= allumes
			voyant.Color = if allume then couleur else v.Couleurs.Noyau
			voyant.Material = if allume then Enum.Material.Neon else Enum.Material.Metal
		end
		v.Lampe.Color = if chauffe > 0 then v.Teinte else AMBRE
	end
	local vibre = 1 + 0.15 * math.sin(maintenant * 60)
	EffetsController.luire(v.Lueur, chauffe * vibre * v.K)
	v.Lampe.Brightness = if etat == "Vide" then 0.3 else 1 + 5 * chauffe
	v.Lampe.Range = (7 + 9 * chauffe) * v.K
end

-- Bouclier brisé : l'écran vole en éclats, puis le robot s'affaisse et crépite tant qu'il est sonné.
local function sonner(v: Visuel, dt: number)
	local sonne = v.Modele:GetAttribute("Etourdi") == true
	if sonne and v.Sonne == 0 then
		EffetsController.briserEcran(v.Ecran.Part.CFrame, v.K)
	end
	v.Sonne = math.clamp(v.Sonne + (if sonne then dt / 0.18 else -dt / 0.35), if sonne then 0.01 else 0, 1)
	if v.Sonne > 0 then
		local maintenant = os.clock()
		v.Lampe.Brightness *= if math.noise(maintenant * 11, 7) > 0 then 1 else 0.1
		if sonne and maintenant >= v.Prochain.Sonne and v.Dernier then
			v.Prochain.Sonne = maintenant + 0.09
			EffetsController.sonne(grand(v, v.Dernier.Corps), v.K)
		end
	end
end

-- Il grandit en trois secousses, et le sol tremble à chacune.
local ETAPE = 0.46
local function pousser(v: Visuel)
	local x = v.Pousse
	if not x then
		return
	end
	local t = (os.clock() - x.Debut) / ETAPE
	local n = math.clamp(math.floor(t) + 1, 0, 3)
	local u = math.clamp((t - n + 1) / 0.6, 0, 1)
	local bond = 1 - (1 - u) ^ 3 + 0.22 * math.sin(math.pi * u) -- il dépasse un peu, et se tasse
	x.Part = 1 / v.K + (1 - 1 / v.K) * math.max(n - 1 + bond, 0) / 3
	if n > x.Etapes then
		x.Etapes = n
		EffetsController.grandir(x.Pied, v.K * n / 3)
	end
	if t >= 3 then
		x.Part = 1
		v.Pousse = nil
		if v.Brasier and v.Dernier then
			EffetsController.rugir(grand(v, v.Dernier.Tete * CFrame.new(0, 6, -5)), v.K, false)
		end
	end
	for part, taille in x.Tailles do
		part.Size = taille * x.Part
	end
end

-- Ruban de lumière derrière une pince qui frappe.
local function sillonner(v: Visuel, segments: any)
	for i, part in v.Sillages do
		if not v.Gestes[i] then
			v.Sillages[i] = nil
			local ruban = part:FindFirstChildOfClass("Trail")
			if ruban then
				ruban.Enabled = false
			end
			task.delay(0.4, part.Destroy, part)
		end
	end
	for i in v.Gestes do
		local part = v.Sillages[i]
		local pince: CFrame = segments.Pattes[i].Pince
		if not part then
			part = EffetsController.ruban(v.Dossier, grand(v, pince), nil, nil, nil, v.K)
			v.Sillages[i] = part
		end
		part.CFrame = grand(v, pince * CFrame.new(0, -0.9, 0))
	end
end

local function coques(v: Visuel): { BasePart }
	local liste = {}
	for _, piece in v.Pieces do
		if piece.Part.Name:match("_Coque$") then
			table.insert(liste, piece.Part)
		end
	end
	return liste
end

-- En l'air ? Mesuré pareil pour tous les robots. Montre aussi la retombée et les flammes des turbos.
local function voler(v: Visuel, corps: CFrame?, dt: number)
	local k = v.K
	local p = v.Vraie.Position
	local touche = workspace:Raycast(p, Vector3.new(0, -40 * k, 0), rayon)
	local hauteur = if touche then touche.Distance - v.Marche.robot.Racine.Hauteur * k else 0
	local film = films[v.Modele]
	local vitesse = if film then film.Vitesse else v.Vraie.AssemblyLinearVelocity
	if v.Vol then
		v.Sommet = math.max(v.Sommet, p.Y)
		if vitesse.Y > 16 and vitesse.Y > v.Creux + 5 then
			EffetsController.doubleSaut(p - Vector3.new(0, 1.5 * k, 0), k)
			v.Creux = math.huge
		end
		v.Creux = math.min(v.Creux, vitesse.Y)
	end
	if v.Vol and hauteur < 0.6 * k then
		v.Vol = false
		if touche then
			EffetsController.atterrir(touche.Position, touche.Normal, v.Sommet - p.Y, touche.Instance :: BasePart, k)
		end
	elseif hauteur > 1.1 * k and not v.Vol then
		v.Vol = true
		v.Sommet, v.Creux = p.Y, vitesse.Y
	end
	local plat = vitesse * Vector3.new(1, 0, 1)
	local maintenant = os.clock()
	-- Un dash se voit à sa vitesse, chez tout le monde ; un coup reçu pousse moins fort.
	local elan = plat.Magnitude > (if film then v.Marche.robot.Vitesse * 1.9 else Turbo.VitesseDash * 0.82 * (if k > 1 then Taille.Geant.Elan else 1))
	local pousse = elan or (v.Vol and vitesse.Y > -4)
	if elan and not v.Elan then
		EffetsController.elan(p + Vector3.new(0, k, 0), plat.Unit, k)
		if ViseeController.pilote(v.Vraie) then
			VisionController.elancer()
		elseif not film then
			SonController.jouer("Dash", v.Vraie)
		end
	end
	v.Elan = elan
	if elan and maintenant > v.Prochain.Fantome then
		v.Prochain.Fantome = maintenant + 0.055
		EffetsController.fantome(coques(v))
	end
	if corps then
		-- Vers le bas en vol, à l'opposé du mouvement pendant un élan.
		local sens = if elan then (-plat.Unit - corps.UpVector * 0.3).Unit else -corps.UpVector
		local cote = corps.RightVector
		if math.abs(cote:Dot(sens)) > 0.9 then
			cote = corps.LookVector
		end
		for n, bus in v.Buses do
			bus.WorldCFrame = CFrame.fromMatrix(lieu(v, corps * (TURBOS[n] - Vector3.new(0, 1.1, 0))), sens:Cross(cote).Unit, sens)
		end
	end
	for _, flamme in v.Flammes do
		EffetsController.bruler(flamme, pousse, elan, dt)
	end
	SonController.doser(v.SonTurbo, if pousse then 1 else 0, 0.2)
end

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Notre robot tend sa pince dès l'appui, sans attendre le serveur.
local tendMoi = false
function AnimationController.tendre(oui: boolean)
	tendMoi = oui
end

local function veutTendre(v: Visuel): boolean
	if ViseeController.pilote(v.Vraie) then
		return tendMoi
	end
	return v.Modele:GetAttribute("Tend") == true
end

-- Pince la mieux placée pour saisir ou tenir. Les outils ne saisissent rien ; s'il ne reste qu'eux, ils portent quand même.
local function pinceVers(v: Visuel, absentes: { boolean }, lacet: number, alterne: boolean): number?
	return Combat.bras(Equilibre.Pieds, absentes, lacet, alterne, v.Habit.Outils, true) or Combat.bras(Equilibre.Pieds, absentes, lacet, alterne)
end

-- Pince tendue devant, ouverte, puis refermée sur la patte ennemie qu'elle tire.
local HAUT = Vector3.new(0, 1, 0)
local function tendre(v: Visuel, absentes: { boolean }, dt: number, resultat: { [number]: any })
	if v.Membre or v.Modele:GetAttribute("Captif") then
		v.Tendu, v.BrasTendu, v.Ouverture, v.Relais = 0, nil, 0, nil -- cette pince est prise
		return
	end
	local veut = veutTendre(v)
	v.Tendu = math.clamp(v.Tendu + (if veut then dt else -dt) / 0.18, 0, 1)
	local machoire = v.Marche.robot.Machoire
	if v.Prise and not visuels[v.Prise.Cible] then
		v.Prise = nil -- la cible a disparu
	end
	local prise = v.Prise
	local tenu = if prise then os.clock() - prise.Debut else 0
	local ferme = prise ~= nil and tenu > 0.16
	local angle = if not veut then 0 elseif ferme then machoire.Serree else machoire.Ouverte
	v.Ouverture += (angle - v.Ouverture) * (1 - math.exp(-(if ferme then 30 else 14) * dt))
	if v.Tendu <= 0 then
		v.BrasTendu, v.Ouverture, v.Relais = nil, 0, nil
		return
	end

	local lacet, site = ViseeController.regard(v.Vraie)
	lacet = lacet or (v.Modele:GetAttribute("ViseeLacet") or 0) :: number
	site = site or (v.Modele:GetAttribute("ViseeSite") or 0) :: number
	local _, cap = v.Racine.CFrame:ToOrientation()
	local bras = v.BrasTendu
	if bras == nil then
		v.LacetTendu = lacet :: number
		-- La patte qui vient de frapper reste devant et s'ouvre, sans revenir au sol.
		for i, g in v.Gestes do
			if g.Place and not absentes[i] and not g.Outil then
				bras, v.BrasTendu = i, i
				v.Relais = { Place = g.Place, Debut = os.clock() }
				v.Tendu = math.max(v.Tendu, g.Part or 0)
				v.Gestes[i] = nil
				break
			end
		end
	end
	local reste = ((lacet :: number) - v.LacetTendu + math.pi) % (2 * math.pi) - math.pi
	v.LacetTendu += reste * (1 - math.exp(-20 * dt))
	local avant = Combat.direction(v.LacetTendu, 0)
	-- Autre patte si celle-ci manque ou se retrouve dans le dos.
	local libre = not prise
	if bras == nil or absentes[bras] or (libre and versDehors(v, bras):Dot(avant) < 0.2) then
		bras = Combat.bras(Equilibre.Pieds, absentes, v.LacetTendu - cap, false, v.Habit.Outils, true)
		v.BrasTendu = bras
		if bras then
			SonController.jouer("Geste", v.Boule, 1.1)
		end
	end
	if not bras then
		return
	end
	local centre = v.Racine.Position
	-- Un peu de côté et à hauteur des yeux : le pilote voit ses mâchoires, pas seulement sa patte.
	local droite = Vector3.new(-avant.Z, 0, avant.X)
	local cote = droite * (if versDehors(v, bras):Dot(droite) < 0 then -2.2 else 2.2)
	local hauteur = math.clamp(2.9 + math.tan(math.clamp(site :: number, -1, 1)) * 3, -0.5, 3.3)
	if v.K > 1 then
		hauteur = math.clamp(0.4 + math.tan(math.clamp(site :: number, -1, 1)) * 5, -2.6, 3.3) -- ses proies sont à ses pieds
	end
	local place = centre + avant * 6.4 + cote + HAUT * hauteur
	local relais = v.Relais
	if relais then
		place = (centre + relais.Place):Lerp(place, doux((os.clock() - relais.Debut) / 0.2))
	end
	local autre = if prise then visuels[prise.Cible] else nil
	if prise and autre then
		if os.clock() > v.Prochain.Arc and tenu > 0.16 and v.Dernier then
			v.Prochain.Arc = os.clock() + 0.07
			local pince = lieu(v, v.Dernier.Pattes[bras].Pince.Position)
			local moignon = if autre.Dernier then lieu(autre, autre.Dernier.Pattes[prise.Patte].Cuisse.Position) else pince
			EffetsController.arc(pince, moignon, ORANGE_VIF:Lerp(BLANC, math.clamp(tenu / Combat.DureePrise, 0, 1)), 0.1)
		end
		-- Va chercher la patte, puis tire vers soi en forçant.
		local pied = petit(v, lieu(autre, autre.Marche.pieds[prise.Patte].Position + HAUT * 1.6))
		local force = math.clamp(tenu / Combat.DureePrise, 0, 1)
		local t = os.clock()
		local tremble = Vector3.new(math.sin(t * 47), math.sin(t * 61), math.sin(t * 53)) * 0.14 * force
		local tire = centre + avant * (6.4 - 0.6 * force) + cote + HAUT * (2.4 + 0.7 * force) + tremble
		if v.K > autre.K then
			-- Un géant tire vers lui au ras du sol, là où est l'autre.
			local sien = petit(v, autre.Vraie.Position)
			local ici = (centre - sien) * Vector3.new(1, 0, 1)
			tire = sien + (if ici.Magnitude > 0.1 then ici.Unit else -avant) * (2.5 + 0.5 * force) + HAUT * (0.5 + 0.5 * force) + tremble
		end
		place = place:Lerp(pied, doux(tenu / 0.16)):Lerp(tire, doux((tenu - 0.16) / 0.3))
	end
	resultat[bras] = { Cible = place, Part = doux(v.Tendu), Bascule = 1.8, Roule = true }
end

-- Vecteur vu du robot (voir Gestes) vers le monde. `cote` : côté du bras.
local function versMonde(x: Vector3, cote: Vector3, avant: Vector3): Vector3
	return cote * x.X + HAUT * x.Y + avant * x.Z
end

-- Côté du bras : à droite ou à gauche de `avant`.
local function coteDe(v: Visuel, bras: number, avant: Vector3): Vector3
	local droite = avant:Cross(HAUT)
	return droite * (if versDehors(v, bras):Dot(droite) < 0 then -1 else 1)
end

-- Ce que tient la pince : posture au repos, bras en arrière avant un lancer, et coups propres à chaque arme (Gestes).
local function porter(v: Visuel, absentes: { boolean }, dt: number, resultat: { [number]: any })
	v.Bond, v.Pivote, v.Appui = 0, 0, 0
	local membre = MembreController.porte(v.Modele)
	if membre ~= v.Membre then
		if membre and MembreController.genre(membre) == "Epave" then
			if v.BrasTendu then
				v.Mains[v.BrasTendu] = { Part = v.Tendu, Tient = true, Cible = Vector3.zero }
			end
			v.BrasPorte, v.Duo, v.Tenue = nil, {}, nil
		elseif membre then
			v.BrasPorte = v.BrasTendu or v.BrasPorte
			v.Porte = math.max(v.Porte, v.Tendu)
		end
		v.Membre, v.Assaut = membre, nil
	end
	local epave = membre ~= nil and MembreController.genre(membre) == "Epave"
	v.Epave = nil
	v.Porte = math.clamp(v.Porte + (if membre then dt else -dt) / 0.28, 0, 1)
	if v.Porte <= 0 and not membre then
		v.BrasPorte, v.Tenue = nil, nil
		return
	end
	local lacet = ViseeController.regard(v.Vraie) or (v.Modele:GetAttribute("ViseeLacet") or 0) :: number
	local avant = Combat.direction(lacet, 0)
	local bras = v.BrasPorte
	-- La pince se retrouve dans le dos : une autre prend le relais.
	if membre and not epave and (bras == nil or absentes[bras] or (not v.Assaut and versDehors(v, bras):Dot(avant) < -0.1)) then
		local _, cap = v.Racine.CFrame:ToOrientation()
		bras = pinceVers(v, absentes, lacet - cap, false)
		v.BrasPorte = bras
	end
	if not epave and (not bras or absentes[bras]) then
		return
	end
	local centre = v.Racine.Position
	if not membre and bras then
		resultat[bras] = { Cible = centre + avant * 7.6 + HAUT * 3, Part = doux(v.Porte), Bascule = 1.8, Roule = true } -- fin du lancer
		return
	elseif not membre then
		return
	end
	local genre = MembreController.genre(membre)
	local but = if membre:GetAttribute("Arme") then Gestes.armer(genre) else Gestes.repos(genre)
	local tenue = v.Tenue or but
	local lisse = 1 - math.exp(-13 * dt)
	tenue = { Main = tenue.Main:Lerp(but.Main, lisse), Dir = tenue.Dir:Lerp(but.Dir.Unit, lisse).Unit, Fil = tenue.Fil:Lerp(but.Fil.Unit, lisse) }
	v.Tenue = tenue
	local cote = if bras then coteDe(v, bras, avant) else avant:Cross(HAUT)
	-- En marchant, l'arme balance au rythme du robot.
	local allure = math.min(v.Racine.AssemblyLinearVelocity.Magnitude / v.Marche.robot.Vitesse, 1)
	local balance = HAUT * (0.12 * math.sin(os.clock() * 2) + 0.3 * allure * math.sin(v.Marche.phase * 4 * math.pi))
	local main = versMonde(tenue.Main, cote, avant) + balance
	local dir, fil = versMonde(tenue.Dir, cote, avant), versMonde(tenue.Fil, cote, avant)
	local assaut = v.Assaut
	if assaut then
		local x = (os.clock() - assaut.Debut) / Armes.Liste[genre].Duree
		if x >= 1 then
			v.Assaut = nil
		else
			local avantCoup = Combat.direction(assaut.Lacet, 0)
			local coteCoup = avantCoup:Cross(HAUT) * assaut.Cote
			local pose, part = Gestes.pose(assaut.Coup, x)
			main = main:Lerp(versMonde(pose.Main, coteCoup, avantCoup), part)
			dir = dir:Lerp(versMonde(pose.Dir, coteCoup, avantCoup), part)
			fil = fil:Lerp(versMonde(pose.Fil, coteCoup, avantCoup), part)
			local tour
			v.Bond, tour, v.Appui = Gestes.corps(assaut.Coup, Gestes.contact(genre), x)
			v.Pivote = tour * 2 * math.pi * assaut.Cote
			v.Fend = Gestes.fend(assaut.Coup, x)
		end
	end
	local pointe = if dir.Magnitude > 0.05 then dir.Unit else avant
	v.DirVue, v.FilVue = pointe, fil
	if not bras then
		v.Epave = Membre.repere(centre + main, pointe, fil)
		return
	end
	resultat[bras] = { Cible = centre + main, Part = doux(v.Porte), Bascule = 1.8, Roule = true }
end

-- Un pilote à pied dans la pince : elle le promène partout où le robot regarde.
local function captiver(v: Visuel, absentes: { boolean }, dt: number, resultat: { [number]: any })
	local tient = v.Modele:GetAttribute("Captif") ~= nil
	local bras = v.BrasCaptif
	if tient and not bras then
		bras = v.BrasTendu
		v.PartCaptif = if bras then v.Tendu else 0
	end
	v.PartCaptif = math.clamp(v.PartCaptif + (if tient then dt / 0.2 else -dt / 0.35), 0, 1)
	if v.PartCaptif <= 0 and not tient then
		v.BrasCaptif, v.MainCaptif = nil, nil
		return
	end
	local lacet, site = ViseeController.regard(v.Vraie)
	lacet = lacet or (v.Modele:GetAttribute("ViseeLacet") or 0) :: number
	site = site or (v.Modele:GetAttribute("ViseeSite") or 0) :: number
	local avant = Combat.direction(lacet :: number, 0)
	if tient and (bras == nil or absentes[bras] or versDehors(v, bras):Dot(avant) < -0.2) then
		local _, cap = v.Racine.CFrame:ToOrientation()
		bras = pinceVers(v, absentes, (lacet :: number) - cap, false)
	end
	v.BrasCaptif = bras
	if not bras or absentes[bras] then
		return
	end
	-- Lâché, le bras finit son geste devant lui.
	local but = if tient then Pilote.tenu(lacet :: number, site :: number, v.Modele:GetAttribute("CaptifArme") == true) else avant * 8 + HAUT * 3.4
	local main = (v.MainCaptif or but):Lerp(but, 1 - math.exp(-(if tient then 11 else 24) * dt))
	v.MainCaptif = main
	resultat[bras] = { Cible = v.Racine.Position + main, Part = doux(v.PartCaptif), Bascule = 1.8, Roule = true }
end

-- Un robot détruit se porte à deux pinces, une sur chaque turbo. Quand le regard tourne, les pattes se relaient.
-- Avec une ou deux pattes seulement, une pince suffit : il garde l'autre au sol.
local function porterADeux(v: Visuel, absentes: { boolean }, dt: number, resultat: { [number]: any })
	local place = v.Epave
	local centre = v.Racine.Position
	if place then
		local lacet = ViseeController.regard(v.Vraie) or (v.Modele:GetAttribute("ViseeLacet") or 0) :: number
		local avant = Combat.direction(lacet, 0)
		local droite = avant:Cross(HAUT)
		local garde = #v.Duo == 2
		for _, i in v.Duo do
			garde = garde and not absentes[i] and versDehors(v, i):Dot(avant) > 0.25
		end
		if not garde then
			local _, cap = v.Racine.CFrame:ToOrientation()
			local un = pinceVers(v, absentes, lacet - cap, false)
			local deux = pinceVers(v, absentes, lacet - cap, true)
			local reste = 0
			for i in Equilibre.Pieds do
				reste += if absentes[i] then 0 else 1
			end
			v.Duo = if un and deux and un ~= deux and reste > 2 then { un, deux } elseif un then { un } else {}
		end
		local function aDroite(i: number): number
			return v.Racine.CFrame:VectorToWorldSpace(Equilibre.pied(i)):Dot(droite)
		end
		local sens = if place.RightVector:Dot(droite) < 0 then -1 else 1
		for n, i in v.Duo do
			local autre = v.Duo[3 - n]
			local cote = if aDroite(i) > (if autre then aDroite(autre) else 0) then sens else -sens
			local prise = place * Vector3.new(cote * Membre.Epave.Poignee, 0, 0)
			local hanche = v.Racine.CFrame * (v.Marche.robot.Pattes[i].Hanche - Vector3.new(0, v.Marche.robot.Racine.Hauteur, 0))
			local main = v.Mains[i] or { Part = 0, Tient = true, Cible = Vector3.zero }
			main.Tient, main.Cible = true, Membre.cheville(hanche, prise) - centre
			v.Mains[i] = main
		end
	end
	for i, main in v.Mains do
		main.Part = math.clamp(main.Part + (if main.Tient then dt else -dt) / 0.2, 0, 1)
		if main.Part > 0 and not absentes[i] then
			resultat[i] = { Cible = centre + main.Cible, Part = doux(main.Part), Bascule = 1.8, Roule = true }
		elseif not main.Tient then
			v.Mains[i] = nil
		end
		main.Tient = false
	end
end

-- Coup de chaque outil : où il s'arme, où il touche (vus du robot : côté du bras, haut, devant), et combien de temps il y reste.
type Style = { Arme: Vector3, Touche: Vector3, Reste: number, Duree: number }
local STYLES: { [string]: Style } = {
	Pince = { Arme = Vector3.new(0, 5.2, 4), Touche = Vector3.new(0, 1.4, 7.8), Reste = 0.6, Duree = 1 },
	Marteau = { Arme = Vector3.new(0.8, 8.4, 2.6), Touche = Vector3.new(0, 0.9, 7.6), Reste = 0.62, Duree = 1.5 }, -- s'abat de très haut
	Scie = { Arme = Vector3.new(4.6, 2.6, 5), Touche = Vector3.new(-2.6, 2, 7.8), Reste = 0.6, Duree = 1.1 }, -- fauche de côté
	Foreuse = { Arme = Vector3.new(1.4, 3.2, 3), Touche = Vector3.new(0, 2.8, 8.4), Reste = 0.78, Duree = 1.35 }, -- s'enfonce et insiste
	Poing = { Arme = Vector3.new(1.8, 3, 2.2), Touche = Vector3.new(0, 3, 9.2), Reste = 0.55, Duree = 1.2 }, -- tout droit
	Fourche = { Arme = Vector3.new(1, 4, 3), Touche = Vector3.new(0, 2.4, 8.4), Reste = 0.68, Duree = 1.1 },
}

-- Où va chaque pince occupée à se battre, pour cette image.
local function gestes(v: Visuel, absentes: { boolean }, dt: number): { [number]: any }
	local maintenant = os.clock()
	local resultat: { [number]: any } = {}
	local centre = v.Racine.Position
	porter(v, absentes, dt, resultat)
	porterADeux(v, absentes, dt, resultat)
	captiver(v, absentes, dt, resultat)
	for i, g in v.Gestes do
		local t = maintenant - g.Debut
		local avant = Combat.direction(g.Lacet, 0)
		-- Armer en hauteur, frapper d'un coup sec, revenir.
		local style = STYLES[g.Outil or "Pince"]
		local cote = if g.Outil then coteDe(v, i, avant) else avant:Cross(HAUT)
		local arme = centre + versMonde(style.Arme, cote, avant)
		local touche = centre + versMonde(style.Touche, cote, avant)
		if v.K > 1 then
			-- Un géant lève sa patte bien plus haut, et l'abat au sol : c'est là que sont les autres.
			arme += HAUT * 1.6
			touche -= HAUT * (style.Touche.Y + 2.4)
		end
		-- Il touche toujours au même instant ; seul le retour dure plus ou moins.
		local x = t / Combat.DureeCoup
		local fin = (t / Combat.DureeCoup - 0.45) / style.Duree + 0.45
		local cible = arme:Lerp(touche, doux((x - 0.25) / 0.2))
		if g.Outil == "Foreuse" and x > 0.4 and fin < style.Reste then
			cible += Vector3.new(math.sin(maintenant * 90), math.sin(maintenant * 77), math.sin(maintenant * 83)) * 0.12
		end
		resultat[i] = {
			Cible = cible,
			Part = if x < 0.25 then doux(x / 0.25) else 1 - doux((fin - style.Reste) / (1 - style.Reste)),
			Bascule = if v.K > 1 then 0.5 elseif g.Outil and g.Outil ~= "Marteau" then 1.5 else nil,
		}
		x = if x < 0.45 then x else fin
		g.Place, g.Part = resultat[i].Cible - centre, resultat[i].Part
		if x >= 1 then
			v.Gestes[i] = nil
		end
	end
	tendre(v, absentes, dt, resultat)
	-- Garde : les deux pattes de devant se lèvent côte à côte derrière un écran d'énergie.
	-- La carapace du crabe : il se tasse derrière ses deux grandes pinces, volets dressés, sans écran.
	local ferme = v.Modele:GetAttribute("Carapace") == true
	v.Volets = math.clamp(v.Volets + (if ferme then dt / 0.13 else -dt / 0.2), 0, 1)
	v.Garde = math.clamp(v.Garde + (if ferme or v.Modele:GetAttribute("Bloque") then dt else -dt) / 0.14, 0, 1)
	local _, siteMoi = ViseeController.regard(v.Vraie)
	local site = siteMoi or (v.Modele:GetAttribute("ViseeSite") or 0) :: number
	v.GardeHaute = math.clamp(v.GardeHaute + (if Combat.gardeHaute(site) then dt else -dt) / 0.16, 0, 1)
	local leve = doux(v.GardeHaute)
	if v.Garde > 0 then
		local lacet = (v.Modele:GetAttribute("ViseeLacet") or 0) :: number
		if #v.BrasGarde == 0 then
			local _, cap = v.Racine.CFrame:ToOrientation()
			local un = Combat.bras(Equilibre.Pieds, absentes, lacet - cap, false)
			local deux = Combat.bras(Equilibre.Pieds, absentes, lacet - cap, true)
			v.BrasGarde = if un and deux and un ~= deux then { un, deux } elseif un then { un } else {}
		end
		local avant = Combat.direction(lacet, 0)
		local droite = Vector3.new(-avant.Z, 0, avant.X)
		-- Face à un robot tout proche, les bras se replient pour ne pas entrer dans les siens.
		local devant = 6
		for _, place in v.Voisins do
			local ecart = (place - centre) * Vector3.new(1, 0, 1)
			if ecart.Magnitude > 1 and ecart.Unit:Dot(avant) > 0.5 then
				devant = math.min(devant, math.max(ecart.Magnitude / 2 - 0.7, 4))
			end
		end
		-- Repliés, ils montent et s'écartent un peu pour garder la même distance entre eux.
		local replie = (6 - devant) / 2
		local ecartement, hauteur = 2.4 - 0.2 * replie, 3 + 2.2 * replie
		-- En regardant vers le haut, ils passent au-dessus de la tête.
		devant += (3.4 - devant) * leve
		ecartement += (2.2 - ecartement) * leve
		hauteur += (6 - hauteur) * leve
		local function versDroite(i: number): number
			return v.Racine.CFrame:VectorToWorldSpace(Equilibre.pied(i)):Dot(droite)
		end
		for n, i in v.BrasGarde do
			if not absentes[i] and not v.Gestes[i] and i ~= v.BrasTendu and i ~= v.BrasPorte and i ~= v.BrasCaptif and not v.Mains[i] then
				-- Chaque bras reste de son côté : côte à côte, ils ne se traversent jamais.
				local autreBras = v.BrasGarde[3 - n]
				local cote = if autreBras then (if versDroite(i) > versDroite(autreBras) then ecartement else -ecartement) else 0
				resultat[i] = { Cible = centre + avant * devant + droite * cote + HAUT * hauteur, Part = doux(v.Garde) }
			end
		end
	else
		table.clear(v.BrasGarde)
	end
	local regard = Combat.direction((v.Modele:GetAttribute("ViseeLacet") or 0) :: number, 0)
	local pivote = leve * 1.05 -- levé, il penche en arrière : il couvre le devant et le dessus
	local face = regard * math.cos(pivote) + HAUT * math.sin(pivote)
	local dessus = HAUT * math.cos(pivote) - regard * math.sin(pivote)
	EffetsController.tenirEcran(v.Ecran, grand(v, CFrame.lookAlong(centre + face * 6.5 + HAUT * 0.4, face, dessus)), doux(v.Garde) * (1 - v.Volets), ((v.Modele:GetAttribute("Bouclier") or 100) :: number) / Combat.Bouclier.Vie, v.K)
	-- Notre patte est tenue : la cheville reste entre les mâchoires de l'attaquant.
	local saisie = v.Saisie
	local par = if saisie then visuels[saisie.Par] else nil
	if saisie and par and par.Dernier and par.BrasTendu then
		local pince: CFrame = par.Dernier.Pattes[par.BrasTendu].Pince
		resultat[saisie.Patte] = {
			Cible = petit(v, lieu(par, pince * Vector3.new(0, -0.8, 0))) - HAUT * 0.35,
			Part = doux((maintenant - saisie.Debut - 0.1) / 0.12),
			Bascule = 0.2,
		}
	end
	return resultat
end

-- Entoure la patte ennemie qu'on peut arracher ; nil : aucune.
local designee: { Modele: Model?, Patte: number?, Contours: { Highlight } } = { Modele = nil, Patte = nil, Contours = {} }
function AnimationController.designer(modele: Model?, patte: number?)
	if modele == designee.Modele and patte == designee.Patte then
		return
	end
	for _, c in designee.Contours do
		c:Destroy()
	end
	designee = { Modele = modele, Patte = patte, Contours = {} }
	local v = if modele then visuels[modele] else nil
	for _, piece in if v and patte then v.Pieces else {} do
		if piece.Patte == patte then
			local c = Instance.new("Highlight")
			c.FillColor = Color3.fromRGB(255, 70, 50)
			c.FillTransparency = 0.55
			c.OutlineColor = Color3.new(1, 1, 1)
			c.Adornee = piece.Part
			c.Parent = piece.Part
			table.insert(designee.Contours, c)
		end
	end
end

-- Un robot frappe : avec sa pince `bras`, ou avec ce qu'il tient. `rang` : place du coup dans la série (1 à 3).
local POIDS = { Marteau = 1.5, Epave = 1.4, Hache = 1.15 }
function AnimationController.coup(modele: Model, bras: number?, lacet: number, rang: number)
	local v = visuels[modele]
	if not v then
		return
	end
	local vers = Combat.direction(lacet, 0)
	local genre = if v.Membre and (v.BrasPorte or v.Epave) then MembreController.genre(v.Membre) else nil
	local contact, poids = Combat.ContactCoup, 1
	if genre then
		local gauche = v.BrasPorte ~= nil and versDehors(v, v.BrasPorte):Dot(vers:Cross(HAUT)) < 0
		v.Assaut = { Coup = Gestes.coup(genre, rang), Debut = os.clock(), Lacet = lacet, Cote = if gauche then -1 else 1 }
		contact, poids = Armes.Liste[genre].Contact, (POIDS :: any)[genre] or 1
		task.delay(contact * 0.55, function()
			if visuels[modele] == v then
				SonController.jouer(if genre == "Epee" then "Lame" else "Fauche", v.Boule)
				if genre == "Hache" and rang == 3 then
					EffetsController.tourbillon(v.Vraie.Position)
				end
			end
		end)
	elseif bras and bras ~= v.BrasTendu then
		v.Gestes[bras] = { Debut = os.clock(), Lacet = lacet, Outil = Modifs.outil(v.Habit.Outils, bras) }
		SonController.jouer("Geste", v.Boule)
		task.delay(contact, function()
			if visuels[modele] == v then
				if v.K > 1 then
					SonController.jouer("Fauche", v.Boule, 0.7, 1)
					EffetsController.assener(lieu(v, v.Racine.Position + vers * 7.6 - HAUT * v.Marche.robot.Racine.Hauteur), v.K)
				else
					SonController.jouer("Fauche", v.Boule, 1.2, 0.5)
					EffetsController.griffe(v.Racine.Position + vers * 7.4 + Vector3.new(0, 2.4, 0))
				end
			end
		end)
	else
		return
	end
	-- Tout le corps suit : il prend son élan en arrière, puis se jette dans le coup.
	v.CoteFrappe = v.Racine.CFrame:VectorToObjectSpace(vers)
	v.Frappe = -0.5 * poids
	task.delay(contact * 0.7, function()
		v.Frappe = poids
	end)
end

-- Un laser touche ce robot : il s'illumine, encaisse et garde une marque brûlante. `position` est sur sa zone invisible ;
-- renvoie la place sur le métal qu'on voit.
function AnimationController.encaisser(modele: Model, position: Vector3, direction: Vector3, force: number, marque: boolean): Vector3
	local v = visuels[modele]
	if not v then
		return position
	end
	local choix: Piece?, record, place = nil, math.huge, Vector3.zero
	for _, piece in v.Pieces do
		local part = piece.Part
		if part.Transparency < 1 and part.Size.Magnitude > 1 then
			local ici = part.CFrame:PointToObjectSpace(position)
			local bord = part.Size * 0.42
			local p = Vector3.new(math.clamp(ici.X, -bord.X, bord.X), math.clamp(ici.Y, -bord.Y, bord.Y), math.clamp(ici.Z, -bord.Z, bord.Z))
			if (p - ici).Magnitude < record then
				choix, record, place = piece, (p - ici).Magnitude, p
			end
		end
	end
	if not choix then
		return position
	end
	v.Flash = math.max(v.Flash, force)
	local sens = v.Racine.CFrame:VectorToObjectSpace(direction * Vector3.new(1, 0, 1))
	v.Secousse += sens * 0.16 * force
	if v.Secousse.Magnitude > 0.3 then
		v.Secousse = v.Secousse.Unit * 0.3
	end
	if choix.Segment == "Tete" or choix.Segment == "Tourelle" or choix.Segment == "Canon" then
		v.Hoche = sens * 0.35 * force
	end
	if marque and #v.Marques < 8 then
		local part = RobotPieces.forme(v.Dossier, Enum.PartType.Ball, Vector3.one * (0.3 + 0.25 * force) * v.K, BLANC, Enum.Material.Neon)
		local piece: Piece = { Part = part, Place = choix.Place * CFrame.new(place / v.K), Segment = choix.Segment, Patte = choix.Patte, Machoire = nil, Rotor = nil }
		table.insert(v.Pieces, piece)
		table.insert(v.Marques, { Piece = piece, Fin = os.clock() + EffetsController.refroidir(part) })
	end
	return choix.Part.CFrame * place
end

-- Direction pour s'éloigner du robot dont on tient une patte ; nil : on ne tient rien.
function AnimationController.recul(racine: BasePart): Vector3?
	local v = visuels[racine.Parent :: Model]
	local autre = if v and v.Prise then visuels[v.Prise.Cible] else nil
	local ecart = if autre then (racine.Position - autre.Vraie.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	return if ecart.Magnitude > 0.5 then ecart.Unit else nil
end

function AnimationController.saisir(modele: Model, cible: Model, patte: number)
	local v, autre = visuels[modele], visuels[cible]
	if v and autre then
		v.Prise = { Cible = cible, Patte = patte, Debut = os.clock() }
		autre.Saisie = { Par = modele, Patte = patte, Debut = os.clock() }
	end
end

-- Fin de la prise. Laisse le temps à l'état des pattes d'arriver avant d'oublier qui tenait quoi.
function AnimationController.relacher(modele: Model, cible: Model, reussi: boolean)
	local v, autre = visuels[modele], visuels[cible]
	if v then
		v.Prise = nil
	end
	if autre then
		local saisie = autre.Saisie
		task.delay(if reussi then 0.5 else 0, function()
			if autre.Saisie == saisie then
				autre.Saisie = nil
			end
		end)
	end
end

-- Marques de laser refroidies : elles disparaissent.
local function oublier(v: Visuel, maintenant: number)
	for n = #v.Marques, 1, -1 do
		local m = v.Marques[n]
		if maintenant >= m.Fin then
			table.remove(v.Marques, n)
			local rang = table.find(v.Pieces, m.Piece)
			if rang then
				table.remove(v.Pieces, rang)
			end
			m.Piece.Part:Destroy()
		end
	end
end

-- Les manches du poste suivent ce que fait le robot : à gauche où il va, à droite s'il tourne, saute ou frappe.
local function gouverner(v: Visuel, vitesse: Vector3, dt: number)
	local ici = v.Racine.CFrame:VectorToObjectSpace(vitesse) / v.Marche.robot.Vitesse
	local gauche = Vector2.new(math.clamp(ici.X, -1, 1), math.clamp(-ici.Z, -1, 1))
	local droite = Vector2.new(math.clamp(-v.Racine.AssemblyAngularVelocity.Y * 0.6, -1, 1), math.clamp(ici.Y + v.Frappe, -1, 1))
	local vite = 1 - math.exp(-14 * dt)
	v.MancheG, v.MancheD = v.MancheG:Lerp(gauche, vite), v.MancheD:Lerp(droite, vite)
end

-- Bond et tour complet : tout le robot bouge d'un bloc. La tête ne tourne pas, elle garde sa cible.
local function lancerCorps(v: Visuel, s: any): CFrame
	local centre = v.Racine.Position
	local monte = CFrame.new(HAUT * v.Bond)
	local t = CFrame.new(centre + HAUT * v.Bond) * CFrame.Angles(0, v.Pivote, 0) * CFrame.new(-centre)
	s.Corps, s.Tete = t * s.Corps, monte * s.Tete
	for _, patte in s.Pattes do
		patte.Cuisse, patte.Tibia, patte.Pince = t * patte.Cuisse, t * patte.Tibia, t * patte.Pince
	end
	return t
end

-- Pose de son émote, et la part à en montrer ; nil : il n'en joue pas. Elle s'efface dès qu'il fait autre chose.
local function emoter(v: Visuel, dt: number): (Emotes.Pose?, number)
	local texte = v.Modele:GetAttribute("Emote") :: string?
	local maintenant = os.clock()
	if texte and texte ~= v.EmoteVu and not v.Emote then
		v.EmoteVu, v.Emote = texte, texte:match("^%a+")
		v.EmoteDebut, v.EmotePart, v.EmoteStop, v.EmoteChocs = maintenant, 1, false, 0
	end
	local cle = v.Emote
	v.Salut = 0
	if not cle then
		return nil, 0
	end
	v.EmoteStop = v.EmoteStop or texte ~= v.EmoteVu or v.Vol or v.Racine.AssemblyLinearVelocity.Magnitude > Emotes.Immobile
	if v.EmoteStop then
		v.EmotePart -= dt / 0.2
	end
	local pose = if v.EmotePart > 0 then Emotes.pose(cle, maintenant - v.EmoteDebut) else nil
	if not pose then
		v.Emote = nil
		return nil, 0
	end
	if pose.Chocs > v.EmoteChocs then
		v.EmoteChocs = pose.Chocs
		SonController.jouer("Pas", v.Boule)
	end
	v.Salut = pose.Salut * v.EmotePart
	return pose, doux(v.EmotePart)
end

local REMISE = 0.32 -- secondes pour remonter une patte
-- Un robot loin de la caméra n'est redessiné qu'une image sur deux, ou sur trois : à douze robots, c'est ce qui coûte le plus.
local LEGER = Appareil.leger()
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local numeroImage = 0
local function attendre(v: Visuel, camera: Camera?): boolean
	if not v.Dernier or films[v.Modele] or not camera or ViseeController.pilote(v.Vraie) then
		return false
	end
	local seuil = if LEGER then 45 else 75
	local vers = v.Vraie.Position - camera.CFrame.Position
	local loin = vers.Magnitude / v.K
	-- Dans le dos de la caméra, on n'en voit que l'ombre.
	local pas = if loin > 2 * seuil or (loin > 30 and vers:Dot(camera.CFrame.LookVector) < 0) then 3 elseif loin > seuil then 2 else 1
	return v.Pousse == nil and (numeroImage + v.Rang) % pas ~= 0
end

local function afficher(image: number)
	local maintenant = os.clock()
	numeroImage += 1
	local camera = workspace.CurrentCamera
	local parts: { BasePart }, places: { CFrame } = {}, {}
	local mains: { [string]: CFrame }, frappes: { [string]: boolean } = {}, {}
	for _, v in visuels do
		local dt = v.Retenu + image
		if attendre(v, camera) then
			v.Retenu = dt
			mains[v.Modele.Name], frappes[v.Modele.Name] = v.MainVue :: any, v.Fend
			continue
		end
		v.Retenu = 0
		recaler(v)
		pousser(v)
		local etat = Equilibre.etat(v.Modele:GetAttribute("Pattes") :: string?)
		perdre(v, etat.Absentes)
		local chute = v.Modele:GetAttribute("Chute") == true
		oublier(v, maintenant)
		v.Recul *= math.exp(-9 * dt)
		v.Flash *= math.exp(-7 * dt)
		v.Secousse *= math.exp(-7 * dt)
		v.Hoche *= math.exp(-9 * dt)
		v.Piqure = math.max(v.Piqure - dt / 0.42, 0)
		local givre = v.Modele:GetAttribute("Ralenti") == true -- touché par un canon cryo : il givre
		v.Contour.Enabled = v.Flash > 0.04 or givre
		v.Contour.FillColor = if givre then GIVRE else CLAIR
		v.Contour.FillTransparency = math.min(1 - 0.45 * v.Flash, if givre then 0.7 else 1)
		v.Frappe *= math.exp(-5 * dt)
		-- En tombant, il bascule plus fort du côté où il lui manque des pattes.
		local penche = etat.Penche * (if chute then 1.5 else 1) + v.CoteFrappe * 0.2 * v.Frappe + v.Secousse
		local film = films[v.Modele]
		voler(v, if v.Dernier then v.Dernier.Corps else nil, dt)
		if film then
			allumer(v, film)
			penche += film.Penche
		else
			eclairer(v)
		end
		sonner(v, dt)
		local mou = doux(v.Sonne)
		penche += Vector3.new(math.sin(maintenant * 5.3), 0, math.cos(maintenant * 4.1)) * 0.06 * mou
		table.clear(v.Voisins)
		for _, autre in visuels do
			if v.K ~= 1 or autre.K ~= 1 then
				continue -- un géant passe au-dessus des autres
			end
			local ecart = autre.Racine.Position - v.Racine.Position
			if autre ~= v and math.abs(ecart.Y) < 3 and ecart.Magnitude < 14 then
				table.insert(v.Voisins, autre.Racine.Position)
			end
		end
		v.Fend = false
		if v.Modele:GetAttribute("Socle") then
			v.Marche:tourner(v.Racine.CFrame)
		end
		local bras = if film then brasDuFilm(v, film) else gestes(v, etat.Absentes, dt)
		local emote: Emotes.Pose?, part = nil, 0
		if not film then
			emote, part = emoter(v, dt)
		end
		local baisse = if film then film.Baisse elseif chute or not etat.Debout then 1.9 else math.max(v.Appui, 1.1 * mou, 1.5 * doux(v.Volets))
		if emote then
			penche += emote.Penche * part
			baisse += emote.Baisse * part
			v.Bond += emote.Bond * part
			v.Pivote += ((emote.Pivote + math.pi) % (2 * math.pi) - math.pi) * part
			for i, g in emote.Bras do
				if not etat.Absentes[i] and not bras[i] then
					bras[i] = { Cible = v.Racine.CFrame * g.Place, Part = g.Part * part, Bascule = g.Bascule }
				end
			end
		end
		local s = v.Marche:avancer(v.Racine.CFrame, dt, {
			Voisins = v.Voisins,
			Vol = v.Vol,
			Absentes = etat.Absentes,
			Penche = penche,
			Baisse = baisse,
			Bras = bras,
			Nerf = if film then 12 elseif math.abs(v.Frappe) > 0.1 or v.Secousse.Magnitude > 0.02 then 15 else nil,
		})
		local lance = lancerCorps(v, s)
		local cou = v.Marche.robot.PivotTete
		s.Tete *= CFrame.new(cou) * CFrame.Angles(v.Hoche.Z - 0.3 * mou, 0, -v.Hoche.X) * (if film then film.Tete elseif emote then CFrame.identity:Lerp(emote.Tete, part) else CFrame.identity) * CFrame.new(-cou)
		v.Dernier = s
		if v.Brasier and not v.Pousse and EffetsController.attiser(v.Brasier, v.Modele:GetAttribute("Rage") == true, dt) then
			EffetsController.rugir(grand(v, s.Tete * CFrame.new(0, 6, -5)), v.K, true)
		end
		gouverner(v, if film then film.Vitesse else v.Racine.AssemblyLinearVelocity, dt)
		-- Ses pas : huit pattes se posent vite, on n'en fait entendre que quelques-unes, plus fort quand il court.
		if v.K > 1 and #s.Poses > 0 and maintenant > v.Prochain.Pas then
			v.Prochain.Pas = maintenant + 0.3
			EffetsController.pasGeant(lieu(v, s.Poses[1]), v.K, math.clamp(v.Vraie.AssemblyLinearVelocity.Magnitude / 16, 0.5, 1))
		elseif #s.Poses > 0 and not film and maintenant > v.Prochain.Pas then
			v.Prochain.Pas = maintenant + 0.12
			local fort = math.clamp(v.Marche.vitesse.Magnitude / v.Marche.robot.Vitesse, 0.35, 1)
			SonController.jouer("Pas", v.Boule, 1, if v.Sol then 0.7 * fort else fort)
			if v.Sol then
				SonController.jouer(v.Sol, v.Boule, 1, fort)
			end
		end
		sillonner(v, s)
		local tete, coque = EtatRobot.vies(v.Modele)
		local pire = math.min(tete, coque)
		v.Fumee.Enabled = pire < 0.5
		v.Etincelles.Enabled = pire < 0.25 or etat.Restantes < 5
		;(v.Fumee.Parent :: Attachment).WorldPosition = lieu(v, s.Corps * Vector3.new(0, 5, 0))
		v.Bulle.Transparency = if v.Modele:GetAttribute("Protege") and not film then 0 else 1
		v.Bulle.CFrame = grand(v, s.Corps * CFrame.new(0, 5, 0))
		-- Son propre robot suit le regard tout de suite ; les autres, la visée reçue du serveur.
		local lacet, siteMoi = ViseeController.viser(v.Vraie)
		if film then
			lacet, siteMoi = nil, film.Site
		end
		local site = (siteMoi or v.Modele:GetAttribute("ViseeSite") or v.Visee.site) :: number
		site += (-0.55 - site) * mou -- sonné, le canon pend
		local vise = v.Visee:avancer(
			s.Tete,
			lacet or (if film then film.Lacet else nil) or v.Modele:GetAttribute("ViseeLacet") or v.Visee.lacet,
			site,
			dt,
			lacet ~= nil
		)
		v.Vise = vise
		ViseeController.suivre(v.Vraie, grand(v, vise.Canon), grand(v, s.Corps - HAUT * v.Bond * 0.7), dt)
		v.Bouche = grand(v, vise.Canon * CFrame.new(0, 0, -v.Marche.robot.LongueurCanon))
		vise.Canon *= CFrame.new(0, 0, v.Recul * 0.6)
		if math.abs(vise.Sortie - v.Sortie) > 0.01 and not v.Pousse then
			v.Sortie = vise.Sortie
			RobotPieces.sortir(v.Rails, v.Sortie, v.K)
		end
		local tire = v.CanonEtat == "Chauffe" or v.CanonEtat == "Tir"
		for _, piece in v.Pieces do
			if piece.Rotor then
				RobotPieces.tourner(piece, if piece.Patte then v.Gestes[piece.Patte] ~= nil else tire, dt)
			elseif piece.Manche then
				RobotPieces.pencher(piece, v.MancheG, v.MancheD)
			elseif piece.Volet then
				-- Au repos, ils respirent à peine ; fermés d'un coup sec, ils dépassent un peu.
				RobotPieces.fermer(piece, doux(v.Volets) + 0.1 * math.sin(math.pi * v.Volets) + 0.02 * math.sin(maintenant * 1.5 + v.Rang))
			elseif piece.Queue then
				local coup = math.sin(math.pi * math.clamp(v.Piqure, 0, 1) ^ 1.6)
				local vite = v.Racine.CFrame:VectorToObjectSpace(v.Racine.AssemblyLinearVelocity)
				RobotPieces.balancer(
					piece,
					0.05 * math.sin(maintenant * 1.7 + piece.Queue.Cote) + 0.62 * coup + math.clamp(vite.Z, -30, 30) * 0.006 - 0.35 * mou,
					0.05 * math.sin(maintenant * 1.1 + 2 * piece.Queue.Cote) - math.clamp(vite.X, -30, 30) * 0.007
				)
			end
			local repere = if piece.Patte then s.Pattes[piece.Patte][piece.Segment] else s[piece.Segment] or vise[piece.Segment]
			table.insert(parts, piece.Part)
			local porte = v.Membre ~= nil and piece.Patte ~= nil and (piece.Patte == v.BrasPorte or v.Mains[piece.Patte] ~= nil)
			if piece.Machoire and (porte or piece.Patte == v.BrasTendu) then
				local m = v.Marche.robot
				repere *= Cinematique.machoire(m.Machoire.Charniere * m.EchellePince, piece.Machoire, if porte then m.Machoire.Serree else v.Ouverture)
			end
			if piece.Machoire and piece.Patte and piece.Patte == v.BrasCaptif then
				local m = v.Marche.robot
				repere *= Cinematique.machoire(m.Machoire.Charniere * m.EchellePince, piece.Machoire, if v.Modele:GetAttribute("Captif") then SERRE_CORPS else m.Machoire.Ouverte)
			end
			local pose: { Bras: { [number]: { Part: number } }, Ouverture: number }? = (film or emote) :: any
			local geste = if pose and piece.Machoire and piece.Patte and not porte then pose.Bras[piece.Patte] else nil
			if pose and geste and piece.Machoire then
				local m = v.Marche.robot
				repere *= Cinematique.machoire(m.Machoire.Charniere * m.EchellePince, piece.Machoire, pose.Ouverture * geste.Part * (if film then 1 else part))
			end
			local remise = if piece.Patte then v.Remises[piece.Patte] else nil
			if remise and piece.Patte then
				-- Elle vole de la pince à la hanche.
				local x = math.clamp((maintenant - remise.Debut) / REMISE, 0, 1)
				repere += (remise.Depart - s.Pattes[piece.Patte].Cuisse.Position) * (1 - x * x)
			end
			table.insert(places, grand(v, repere * piece.Place))
		end
		-- Les petites ombres des pieds : seulement d'assez près pour les voir.
		local proche = not camera or (camera.CFrame.Position - v.Vraie.Position).Magnitude / v.K < (if LEGER then 60 else 130)
		local pieds = {}
		for i, patte in s.Pattes do
			if proche and not etat.Absentes[i] then
				pieds[i] = lieu(v, patte.Pince.Position - HAUT * v.Marche.mesures.HauteurPince)
			end
		end
		OmbreController.suivre(v.Ombres, lieu(v, s.Corps * Vector3.new(0, 0.2, 0)), pieds, parts, places, PartieController.couleur(v.Modele))
		for i, remise in v.Remises do
			if maintenant - remise.Debut >= REMISE then
				v.Remises[i] = nil
				EffetsController.soudure(lieu(v, s.Pattes[i].Cuisse.Position))
			end
		end
		local dir, fil = v.DirVue, v.FilVue
		if v.Epave then
			mains[v.Modele.Name] = lance * v.Epave
			frappes[v.Modele.Name] = v.Fend
		elseif v.Membre and v.BrasPorte and dir and fil then
			local main: Vector3 = s.Pattes[v.BrasPorte].Pince * Vector3.new(0, -0.8, 0)
			mains[v.Modele.Name] = Membre.repere(main, lance:VectorToWorldSpace(dir), lance:VectorToWorldSpace(fil)) * CFrame.new(0, 0, -Membre.Poignee)
			frappes[v.Modele.Name] = v.Fend
		end
		v.MainVue = mains[v.Modele.Name]
		if camera and (camera.CFrame.Position - v.Vraie.Position).Magnitude < DISTANCE_POUSSIERE then
			for _, position in s.Poses do
				v.Tour = v.Tour % #v.Poussiere + 1
				local e = v.Poussiere[v.Tour];
				(e.Parent :: Attachment).WorldPosition = lieu(v, position)
				e:Emit(if v.K > 1 then 3 else 1)
			end
		end
	end
	MembreController.avancer(parts, places, mains, frappes)
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Le poste de pilotage à la dernière image : corps du robot, manches et taille ; nil : ce robot n'est pas affiché.
function AnimationController.poste(modele: Model): (CFrame?, Vector2, Vector2, number)
	local v = visuels[modele]
	if v and v.Dernier then
		return grand(v, v.Dernier.Corps), v.MancheG, v.MancheD, v.K * (if v.Pousse then v.Pousse.Part else 1)
	end
	return nil, Vector2.zero, Vector2.zero, 1
end

-- Son pilote fait-il signe ? De 0, les mains sur les manches, à 1.
function AnimationController.salut(modele: Model): number
	local v = visuels[modele]
	return if v then v.Salut else 0
end

-- Entre les mâchoires qui tiennent un pilote, à la dernière image.
function AnimationController.prise(modele: Model): CFrame?
	local v = visuels[modele]
	return if v and v.Dernier and v.BrasCaptif then grand(v, v.Dernier.Pattes[v.BrasCaptif].Pince * CFrame.new(0, -1.25, 0)) else nil
end

-- Ses pièces ou ses couleurs ont changé : on le remonte (garage). L'ancien reste là, et bouge, tant que le neuf n'est pas prêt à se montrer ;
-- puis l'un remplace l'autre d'un coup. Seul le dernier changement demandé compte : jamais deux robots l'un dans l'autre.
local tours: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
function AnimationController.rhabiller(modele: Model)
	local tour = (tours[modele] or 0) + 1
	tours[modele] = tour
	RobotPieces.source(modele:GetAttribute("Robot") :: string, Taille.de(modele) > 1)
	Modeles.patienter({ "Chassis", "Modifs", Modeles.Peintures }, TELECHARGE)
	if tours[modele] == tour then
		demonter(modele)
		monter(modele)
	end
end

-- Le robot de la cinématique a-t-il son image ?
function AnimationController.monte(modele: Model): boolean
	return visuels[modele] ~= nil
end

-- Pose voulue pour cette image ; nil : la cinématique est finie.
function AnimationController.film(modele: Model, pose: Film?)
	films[modele] = pose
end

-- Montre ce robot là où est `part` plutôt qu'à sa vraie place ; nil : il y revient. Son vrai corps, lui, ne bouge pas.
function AnimationController.detacher(modele: Model, part: BasePart?)
	local v = visuels[modele]
	local vraie = modele:FindFirstChild("Racine") :: BasePart?
	if v and (part or vraie) then
		v.Vraie = part or vraie :: BasePart
		if v.K == 1 then
			v.Racine = v.Vraie
		end
	end
end

function AnimationController.demarrer()
	local dossierVisuels = Instance.new("Folder")
	dossierVisuels.Name = "Visuels"
	dossierVisuels.Parent = workspace
	task.spawn(function()
		rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
		local robots = workspace:WaitForChild("Robots")
		robots.ChildAdded:Connect(function(modele)
			monter(modele :: Model)
		end)
		robots.ChildRemoved:Connect(function(modele)
			demonter(modele :: Model)
		end)
		-- Arrivés après les autres : les robots déjà là reçoivent ce qui leur manquait.
		for _, nom in { "Chassis", "Modifs" } do
			Modeles.guetter(nom, function()
				for modele in table.clone(visuels) do
					task.spawn(AnimationController.rhabiller, modele)
				end
			end)
		end
		local function monterTous()
			for _, modele in robots:GetChildren() do
				task.spawn(monter, modele :: Model)
			end
		end
		Players.LocalPlayer:GetAttributeChangedSignal("Carte"):Connect(function()
			for modele in table.clone(visuels) do
				if not ici(modele) then
					demonter(modele)
				end
			end
			monterTous()
		end)
		monterTous()
	end)
	-- Juste après la caméra de Roblox : le canon suit le regard de cette image, sans retard.
	RunService:BindToRenderStep("AfficherRobots", Enum.RenderPriority.Camera.Value + 1, afficher)
end

return AnimationController
