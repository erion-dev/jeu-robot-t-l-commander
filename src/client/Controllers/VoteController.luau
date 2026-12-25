--!strict
-- Le vote du serveur, en bas de l'écran : une carte par choix, on clique dessus. D'abord le mode, puis l'arène, puis la partie, qu'on rejoint d'un clic
-- même sans avoir voté ; et le cycle recommence (voir VoteService). Voter ou rejoindre : jamais obligé.
-- Au hangar, la barre est dépliée. Dans une arène, on se bat : il n'en reste qu'une pastille, qu'une touche (« Invoquer ») ou un doigt déplie ; la
-- souris est alors rendue au joueur jusqu'à ce qu'il la replie. Sur un petit écran, elle se replie toute seule une fois qu'on a voté.
-- Au clavier, les chiffres votent aussi. Rien ne se montre pendant la partie où l'on est.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Difficultes = require(ReplicatedStorage.Shared.Robots.Difficultes)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Modes = require(ReplicatedStorage.Shared.Modes)
local Vote = require(ReplicatedStorage.Shared.Vote)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local PartieController = require(script.Parent.PartieController)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)
local ViseeController = require(script.Parent.ViseeController)

local VoteController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local CADENCE = 0.2 -- secondes entre deux lectures de la fiche
local RESULTAT = 3 -- secondes pour lire le résultat d'une partie avant que la barre se déplie
local BORD = 10 -- sous la barre
local CHIFFRES = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }
-- La barre : large sur un ordinateur, sur deux rangées quand la place manque.
local FORMES = {
	Large = { Large = 812, Mode = { Colonnes = 7, Haut = 74 }, Carte = { Colonnes = 6, Haut = 74 } },
	Etroite = { Large = 470, Mode = { Colonnes = 4, Haut = 42 }, Carte = { Colonnes = 3, Haut = 48 } },
}
local TETE, PIED, MARGE, ECART = 46, 28, 12, 6 -- hauteurs du haut et du bas de la barre, bord et espace entre deux cartes
local PASTILLE, FICHE = Vector2.new(330, 42), Vector2.new(540, 92)

export type Lecture = {
	Etat: "Mode" | "Carte" | "Partie",
	Reste: number, -- secondes avant que l'étape se ferme
	Votants: number,
	Mode: Modes.Mode?, -- celui qui a gagné, une fois choisi
	Carte: string?, -- de la partie en cours
	Robots: number,
	Arenes: { string }, -- proposées à ce cycle
}
type Carton = { Bouton: Habillage.Bouton, Voix: ImageLabel, Nombre: TextLabel, Chiffre: TextLabel, Resume: TextLabel?, Photo: ImageLabel?, Cle: string }

local joueur = Players.LocalPlayer
local scrutin: Configuration?
local gui: ScreenGui
local barre: ImageLabel -- les cartes du vote
local titre: TextLabel
local compte: TextLabel -- secondes qui restent
local combien: TextLabel
local temps: Habillage.Jauge
local dire: TextLabel -- la règle du mode ou la particularité de l'arène
local boutonRobots: Habillage.Bouton
local boutonLibre: Habillage.Bouton
local boutonPlier: Habillage.Bouton
local fiche: ImageLabel -- la partie en cours
local photos: { [string]: ImageLabel } = {}
local iconeFiche: ImageLabel
local titreFiche: TextLabel
local sousFiche: TextLabel
local regleFiche: TextLabel
local boutonRejoindre: Habillage.Bouton
local pastille: ImageLabel -- repliée
local iconePastille: ImageLabel
local textePastille: TextLabel
local boutonPastille: Habillage.Bouton
local echelles: { [ImageLabel]: UIScale } = {}
local modes: { [string]: Carton } = {}
local cartes: { [string]: Carton } = {}
local montrees: { Carton } = {} -- celles qu'on voit, dans l'ordre
local dispose = "" -- disposition déjà faite
local places: { [ImageLabel]: UDim2 } = {}
local survole: string? = nil -- carte sous la souris

local suiveurs: { () -> () } = {}
local libre = function() end -- ouvre le menu du combat libre
local cachee = false -- le menu du combat libre est ouvert
local pliee = false -- repliée par le joueur : elle le reste
local lue = "" -- petit écran : étape où l'on a déjà voté
local tenue = false -- dans une arène, ou à la manette : la barre a la main
local resultat: number? = nil -- depuis quand le résultat d'une partie est à l'écran ; -1 : la barre s'est déjà dépliée
local vue = "" -- ce qui est montré : Barre, Fiche, Pastille ou rien

function VoteController.lire(): Lecture
	local f = scrutin
	local a: any = if f then f:GetAttributes() else {}
	return {
		Etat = a.Etat or "Mode",
		Reste = math.max((a.Fin or 0) - workspace:GetServerTimeNow(), 0),
		Votants = a.Votants or 0,
		Mode = Modes.ParCle[a.Mode or ""],
		Carte = a.Carte,
		Robots = a.Robots or 0,
		Arenes = if a.Arenes then string.split(a.Arenes, ",") else {},
	}
end

local function demander(...: any)
	local evenement = ReplicatedStorage:FindFirstChild("Vote") :: RemoteEvent?
	if evenement then
		evenement:FireServer(...)
	end
end

function VoteController.rejoindre()
	local carte = VoteController.lire().Carte
	if carte then
		DecorController.preparer(carte)
		demander("Rejoindre")
	end
end

-- Aller dans une arène sans partie.
function VoteController.libre(carte: string)
	DecorController.preparer(carte)
	demander("Libre", carte)
end

function VoteController.surChangement(faire: () -> ())
	table.insert(suiveurs, faire)
end

function VoteController.surLibre(faire: () -> ())
	libre = faire
end

-- « commence dans 8 s · 3 joueurs »...
function VoteController.avancee(carte: string): string
	local f = PartieController.fiche(carte)
	if not f then
		return ""
	end
	local joueurs = 0
	for _, j in Players:GetPlayers() do
		joueurs += if j:GetAttribute("Carte") == carte then 1 else 0
	end
	local ceux = if joueurs == 0 then "personne pour l'instant" elseif joueurs == 1 then "1 joueur" else `{joueurs} joueurs`
	if f:GetAttribute("Etat") ~= "Attente" then
		return `en cours · {ceux}`
	end
	local reste = ((f:GetAttribute("Fin") or 0) :: number) - workspace:GetServerTimeNow()
	return if reste > 0 then `dans {math.ceil(reste)} s · {ceux}` else ceux
end

-- Ce qui nous attend si on rejoint la partie maintenant, et la phrase qui le dit.
local function arrivee(x: Lecture): (Modes.Arrivee, string)
	local f = if x.Carte then PartieController.fiche(x.Carte) else nil
	local mode = x.Mode
	if not (f and mode) then
		return "Joue", ""
	end
	local quoi = PartieVue.arrivee(mode, f:GetAttributes())
	if quoi == "Joue" then
		return quoi, if f:GetAttribute("Etat") == "Attente" then "Elle va commencer : tout le monde peut venir." else "Tu joues dès que tu arrives."
	elseif quoi == "Bientot" then
		return quoi, if mode.Cle == "Survie" then "Tu entres à la prochaine vague." else "Tu entres à la prochaine manche."
	elseif mode.Cle == "Royale" then
		return quoi, "Une seule vie : on n'y entre plus."
	end
	return quoi, "Partie complète pour l'instant."
end

-- ---- Voter

local function etape(x: Lecture): string
	return `{x.Etat}/{table.concat(x.Arenes, ",")}`
end

local function choisir(quoi: Vote.Quoi, cle: string)
	demander("Voter", quoi, cle)
	if quoi == "Carte" then
		DecorController.preparer(cle)
	end
	lue = etape(VoteController.lire())
end

local function monNiveau(): number
	return (joueur:GetAttribute("VoteRobots") or 0) :: number
end

-- La barre prend ou rend la main : souris libre, actions du robot arrêtées, sélection à la manette.
local function tenir(oui: boolean)
	if oui == tenue then
		return
	end
	tenue = oui
	Habillage.Vote = oui
	PreferencesController.bloquer("Vote", oui)
	ViseeController.liberer(oui)
	if oui then
		UserInputService.MouseIconEnabled = true
		ContextActionService:BindActionAtPriority("FermerVote", function(_, etat)
			if etat == Enum.UserInputState.Begin then
				tenir(false)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 5, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction("FermerVote")
		GuiService.SelectedObject = nil
	end
end

-- ---- Ce qu'on voit

local function tactile(): boolean
	return PreferencesController.appareil() == "Tactile"
end

-- Au doigt : la place des boutons de droite.
local function droite(ecran: Vector2): number
	local cote, place = Habillage.marche(ecran, PreferencesController.valeurs().BoutonsTactiles)
	return place.X + cote / 2 + 6
end

-- La largeur libre en bas : à gauche des boutons au doigt, entre les états des deux robots quand on pilote.
local function largeur(ecran: Vector2): number
	return ecran.X - (if tactile() then droite(ecran) + 40 elseif ViseeController.tir() then 490 * Habillage.grand(ecran) else 40)
end

-- La place manque : deux rangées de cartes.
local function etroite(ecran: Vector2): boolean
	return largeur(ecran) < FORMES.Large.Large * (if tactile() then 1.2 else 0.85) or ecran.Y < 480
end

-- Place les cartes de cette étape.
local function disposer(x: Lecture)
	local ecran = gui.AbsoluteSize
	local petit = etroite(ecran)
	local clavier = PreferencesController.appareil() == "Clavier"
	local cle = `{etape(x)}/{petit}/{clavier}`
	if cle == dispose then
		return
	end
	dispose = cle
	survole = nil
	local forme = if petit then FORMES.Etroite else FORMES.Large
	local grille = if x.Etat == "Carte" then forme.Carte else forme.Mode
	for _, liste in { modes, cartes } do
		for _, c in liste do
			c.Bouton.Objet.Visible = false
		end
	end
	table.clear(montrees)
	if x.Etat == "Carte" then
		for _, nom in x.Arenes do
			table.insert(montrees, cartes[nom])
		end
	else
		for _, nom in Vote.Modes do
			table.insert(montrees, modes[nom])
		end
	end
	local n, colonnes = #montrees, grille.Colonnes
	local large = (forme.Large - MARGE * 2 - ECART * (colonnes - 1)) / colonnes
	local rangees = math.ceil(n / colonnes)
	for i, c in montrees do
		local rang = (i - 1) // colonnes
		local ici = if rang == rangees - 1 then n - rang * colonnes else colonnes -- la dernière rangée est centrée
		local debut = MARGE + (colonnes - ici) * (large + ECART) / 2
		local objet = c.Bouton.Objet
		objet.Position = UDim2.fromOffset(debut + (i - 1) % colonnes * (large + ECART), TETE + rang * (grille.Haut + ECART))
		objet.Size = UDim2.fromOffset(large, grille.Haut)
		objet.LayoutOrder = i
		objet.Visible = true
		c.Chiffre.Visible = clavier and not petit
		c.Chiffre.Text = tostring(i)
		if c.Photo then
			-- La photo est coupée en haut et en bas pour remplir la carte sans se déformer.
			local rang2 = c.Photo:GetAttribute("Haut") :: number
			local haut = math.min(math.round(Habillage.Photo.X * (grille.Haut - 8) / (large - 6)), Habillage.Photo.Y)
			c.Photo.ImageRectSize = Vector2.new(Habillage.Photo.X, haut)
			c.Photo.ImageRectOffset = Vector2.new(c.Photo.ImageRectOffset.X, rang2 + (Habillage.Photo.Y - haut) / 2)
		elseif c.Resume then
			local icone, nom = c.Bouton.Icone :: ImageLabel, c.Bouton.Texte
			c.Resume.Visible = not petit
			icone.Size = if petit then UDim2.fromOffset(22, 22) else UDim2.fromOffset(28, 28)
			icone.Position = if petit then UDim2.new(0, 16, 0.5, -1) else UDim2.new(0.5, 0, 0, 21)
			nom.Position = if petit then UDim2.fromOffset(28, 0) else UDim2.fromOffset(5, 35)
			nom.Size = if petit then UDim2.new(1, -31, 1, -3) else UDim2.new(1, -10, 0, 18)
		end
	end
	local haut = TETE + rangees * (grille.Haut + ECART) - ECART + PIED
	barre.Size = UDim2.fromOffset(forme.Large, haut)
	boutonLibre.Objet.Visible = not petit
	combien.Visible = not petit
	titre.Size = UDim2.fromOffset(if petit then 178 else 250, 26)
	compte.Position = UDim2.fromOffset(if petit then 200 else 274, 8)
end

local function etiqueter(x: Lecture)
	local quoi = if x.Etat == "Carte" then "Carte" else "Mode"
	local mien = joueur:GetAttribute(`Vote{quoi}`)
	local f = scrutin
	local record = 0
	local voix: { [string]: number } = {}
	for _, c in montrees do
		local v = if f then (f:GetAttribute(`{quoi}_{c.Cle}`) or 0) :: number else 0
		voix[c.Cle] = v
		record = math.max(record, v)
	end
	for _, c in montrees do
		local v = voix[c.Cle]
		local oui = c.Cle == mien
		c.Voix.Visible = v > 0
		c.Nombre.Text = tostring(v)
		c.Bouton.Choisi.Visible = oui
		c.Bouton.Texte.TextColor3 = if v > 0 and v == record then C.Accent else C.Blanc -- en tête
		c.Bouton.Peindre(if oui then C.Acier else C.Sombre, if oui then 0 else 0.12)
		if c.Resume then
			(c.Bouton.Icone :: ImageLabel).ImageColor3 = if oui or (v > 0 and v == record) then C.Accent else C.Pale
		end
	end
	titre.Text = if x.Etat == "Carte" and x.Mode then `{PartieVue.majuscules(x.Mode.Nom)} : L'ARÈNE` else "VOTE : LE MODE"
	compte.Text = `{math.ceil(x.Reste)} s`
	combien.Text = if x.Votants == 0 then "" elseif x.Votants == 1 then "1 vote" else `{x.Votants} votes`
	Habillage.remplir(temps, x.Reste / (if quoi == "Carte" then Vote.Duree.Carte else Vote.Duree.Mode), if x.Reste < 4 then C.Rouge else C.Accent)

	local niveau = monNiveau()
	boutonRobots.Texte.Text = `Robots IA : {if niveau == 0 then "sans" else Difficultes[niveau].Nom:lower()}`
	boutonRobots.Peindre(if niveau == 0 then C.Sombre else Difficultes[niveau].Couleur)

	local regarde = survole or mien :: string?
	local conseil = false
	if regarde and x.Etat == "Carte" and Liste.Cartes[regarde] then
		dire.Text = Liste.Cartes[regarde].Texte
	elseif regarde and Modes.ParCle[regarde] then
		dire.Text = Modes.ParCle[regarde].Texte
	else
		dire.Text = if x.Etat == "Carte" then "Où va-t-on se battre ? Tu pourras rejoindre la partie même sans voter." else "À quoi joue-t-on ensuite ? Tu pourras rejoindre la partie même sans voter."
	end
	local voulu = if x.Etat == "Carte" then x.Mode else Modes.ParCle[(mien or "") :: string]
	if voulu and not survole and niveau == 0 and not Modes.possible(voulu, #Players:GetPlayers(), 0) then
		dire.Text, conseil = "Tu es seul ici : ajoute des robots IA pour te battre.", true
	end
	dire.TextColor3 = if conseil then C.Accent else C.Pale
end

local function decrire(x: Lecture)
	if not (x.Mode and x.Carte) then
		return
	end
	local quoi, phrase = arrivee(x)
	for nom, p in photos do
		p.Visible = nom == x.Carte
	end
	Habillage.dessiner(iconeFiche, x.Mode.Cle)
	titreFiche.Text = PartieVue.majuscules(x.Mode.Nom)
	sousFiche.Text = `{Liste.Cartes[x.Carte].Titre} · {VoteController.avancee(x.Carte)}`
	regleFiche.Text = phrase
	regleFiche.TextColor3 = if quoi == "Regarde" then C.Accent else C.Blanc
	boutonRejoindre.Texte.Text = if quoi == "Regarde" then "REGARDER" else "REJOINDRE"
	boutonRejoindre.Peindre(if quoi == "Regarde" then C.Acier else C.Accent)
end

local function resumer(x: Lecture)
	local touche = PreferencesController.indice("Invoquer")
	if x.Etat == "Partie" and x.Mode and x.Carte then
		local quoi = arrivee(x)
		Habillage.dessiner(iconePastille, x.Mode.Cle)
		textePastille.Text = `{x.Mode.Nom} · {VoteController.avancee(x.Carte)}`
		boutonPastille.Texte.Text = (if quoi == "Regarde" then "Regarder" else "Rejoindre") .. touche
		boutonPastille.Peindre(if quoi == "Regarde" then C.Acier else C.Accent)
	else
		local mien = joueur:GetAttribute(if x.Etat == "Carte" then "VoteCarte" else "VoteMode") :: string?
		Habillage.dessiner(iconePastille, "Choisi")
		local nom = if not mien then (if x.Etat == "Carte" then "Vote : l'arène" else "Vote : le mode")
			elseif x.Etat == "Carte" then `Voté : {Liste.Cartes[mien].Titre:lower()}`
			else `Voté : {Modes.ParCle[mien].Nom:lower()}`
		textePastille.Text = `{nom} · {math.ceil(x.Reste)} s`
		boutonPastille.Texte.Text = (if mien then "Changer" else "Voter") .. touche
		boutonPastille.Peindre(if mien then C.Acier else C.Accent)
	end
end

-- Combien ce qui est montré prend en bas de l'écran.
local function placer(quoi: ImageLabel?)
	local ecran = gui.AbsoluteSize
	if not quoi then
		Habillage.Reserve = 0
		return
	end
	local doigts = tactile()
	local boutons = PreferencesController.valeurs().BoutonsTactiles
	local entier = ecran + Vector2.new(0, 36) -- la barre de Roblox
	local taille = quoi.Size
	local k: number
	if quoi == pastille then
		local _, _, place = Habillage.doigt(entier, boutons)
		k = if doigts then math.clamp((if DecorController.arene() then place + 10 else 330) / PASTILLE.X, 0.7, 1) else Habillage.grand(entier)
	else
		-- Jamais plus de deux cinquièmes de la hauteur.
		k = math.clamp(math.min(largeur(ecran) / taille.X.Offset, ecran.Y * 0.42 / taille.Y.Offset), 0.6, if etroite(ecran) then (if ecran.Y < 480 then 1.05 else 1.25) else Habillage.grand(entier))
	end
	echelles[quoi].Scale = k
	local bas, x = BORD, UDim.new(0.5, 0)
	if doigts then
		x = UDim.new(0, math.min(ecran.X / 2, ecran.X - droite(ecran) - taille.X.Offset * k / 2))
	end
	if quoi == pastille and ViseeController.tir() then
		-- Au-dessus des jauges du robot.
		local _, jauges = Habillage.jauges(entier, doigts, boutons)
		bas = jauges + 6
		if doigts then
			local _, milieu = Habillage.doigt(entier, boutons)
			x = UDim.new(0, milieu)
		end
	end
	local ici = UDim2.new(x, UDim.new(1, -bas))
	if places[quoi] ~= ici then
		places[quoi], quoi.Position = ici, ici
	end
	Habillage.Reserve = bas + taille.Y.Offset * k + 4
end

local function montrer(nom: string)
	local quoi = if nom == "Barre" then barre elseif nom == "Fiche" then fiche elseif nom == "Pastille" then pastille else nil
	for _, x in { barre, fiche, pastille } do
		x.Visible = x == quoi
	end
	placer(quoi)
	if nom ~= vue then
		vue = nom
		if quoi and nom ~= "Pastille" then
			-- Elle monte d'un petit élan.
			local place = places[quoi]
			quoi.Position = place + UDim2.fromOffset(0, 26)
			TweenService:Create(quoi, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = place }):Play()
		end
	end
	if tenue and PreferencesController.appareil() == "Manette" then
		local choix = GuiService.SelectedObject
		if not (choix and choix.Visible and quoi and choix:IsDescendantOf(quoi)) then
			GuiService.SelectedObject = if nom == "Fiche" then boutonRejoindre.Objet elseif nom == "Barre" and montrees[1] then montrees[1].Bouton.Objet else nil
		end
	end
end

-- La partie d'ici ; nil : rien ne s'y joue.
local function etatIci(): string?
	local f = if DecorController.arene() then PartieController.fiche() else nil
	return if f and f:GetAttribute("Mode") then f:GetAttribute("Etat") :: string? else nil
end

local function dessiner()
	if not gui then
		return
	end
	local x = VoteController.lire()
	local arene = DecorController.arene()
	local ici = etatIci()
	-- Le résultat d'une partie : on le lit, puis la barre se déplie une fois.
	if ici ~= "Fin" then
		resultat = nil
	elseif not resultat then
		resultat = os.clock()
	elseif resultat > 0 and os.clock() - resultat > RESULTAT and not PreferencesController.bloque() then
		resultat = -1
		tenir(true)
	end
	local dedans = ici ~= nil and ici ~= "Fin" -- une partie se joue ici : le vote attendra
	if tenue and (dedans or cachee or not scrutin) then
		tenir(false)
	end
	if not scrutin or cachee or dedans or PreferencesController.pris("Vote") then
		montrer("")
		return
	end
	disposer(x)
	local petit = etroite(gui.AbsoluteSize)
	local ouverte = tenue or not (arene or pliee or (petit and x.Etat ~= "Partie" and lue == etape(x)))
	for _, c in montrees do
		c.Bouton.Objet.Selectable = tenue
	end
	if not ouverte then
		resumer(x)
		montrer("Pastille")
	elseif x.Etat == "Partie" then
		decrire(x)
		montrer("Fiche")
	else
		etiqueter(x)
		montrer("Barre")
	end
end

-- Déplie ou replie. Faux : il n'y a rien à montrer ici (une partie se joue).
function VoteController.basculer(): boolean
	if vue == "" then
		return false
	end
	local ouverte = vue ~= "Pastille"
	if DecorController.arene() or PreferencesController.appareil() == "Manette" then
		tenir(not tenue)
	end
	if not DecorController.arene() then
		pliee = ouverte and not tenue
	end
	lue = ""
	dessiner()
	return true
end

-- Le portail du milieu du hangar : la partie s'il y en a une, sinon le vote.
function VoteController.franchir()
	if VoteController.lire().Etat == "Partie" then
		VoteController.rejoindre()
	elseif vue == "Pastille" then
		VoteController.basculer()
	end
end

-- Le menu ouvert prend toute la place.
function VoteController.cacher(oui: boolean)
	cachee = oui
	dessiner()
end

-- ---- L'écran

local function panneau(nom: string, taille: Vector2): ImageLabel
	local p = Habillage.plaque(gui, "Plaque", UDim2.new(0.5, 0, 1, -BORD), UDim2.fromOffset(taille.X, taille.Y))
	p.Name = nom
	p.AnchorPoint = Vector2.new(0.5, 1)
	p.Active = true -- un clic à côté d'une carte ne traverse pas
	p.Visible = false
	local k = Instance.new("UIScale")
	k.Parent = p
	echelles[p] = k
	return p
end

local function carton(quoi: Vote.Quoi, cle: string): Carton
	local b = Habillage.bouton(barre, cle, " ", UDim2.new(), UDim2.fromOffset(108, 74), C.Sombre, if quoi == "Mode" then cle else nil)
	b.Choisi.ImageColor3, b.Choisi.ZIndex = C.Accent, 3
	b.Objet.Selectable = false
	b.Objet.Visible = false
	b.Texte.ZIndex = 2
	local resume: TextLabel?, photo: ImageLabel? = nil, nil
	if quoi == "Mode" then
		local mode = Modes.ParCle[cle]
		b.Texte.Text = mode.Nom
		Habillage.ajuster(b.Texte, 16)
		local r = Habillage.centrer(Habillage.texte(b.Objet, mode.Resume, 14, P.Texte, UDim2.fromOffset(5, 51), UDim2.new(1, -10, 0, 16), C.Pale))
		Habillage.ajuster(r, 14)
		resume = r
	else
		local vuePhoto = Habillage.photo(b.Objet, cle)
		vuePhoto.Position, vuePhoto.Size = UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -8)
		vuePhoto.ZIndex = 0
		vuePhoto:SetAttribute("Haut", vuePhoto.ImageRectOffset.Y)
		photo = vuePhoto
		b.Texte.FontFace = P.Titre
		b.Texte.Text = Liste.Cartes[cle].Titre
		Habillage.ajuster(b.Texte, 16)
		Habillage.cerner(b.Texte, 1.5)
		b.Texte.AnchorPoint = Vector2.new(0, 1)
		b.Texte.Position, b.Texte.Size = UDim2.new(0, 4, 1, -5), UDim2.new(1, -8, 0, 18)
	end
	local voix = Habillage.plaque(b.Objet, "Case", UDim2.new(1, -20, 0, -4), UDim2.fromOffset(26, 23), C.Accent)
	voix.Name = "Voix"
	voix.ZIndex = 4
	voix.Visible = false
	local nombre = Habillage.centrer(Habillage.texte(voix, "", 16, P.Titre, nil, nil, C.Noir))
	local chiffre = Habillage.texte(b.Objet, "", 14, P.Titre, UDim2.fromOffset(8, 5), UDim2.fromOffset(14, 16), C.Pale)
	chiffre.Name = "Chiffre"
	chiffre.ZIndex = 2
	Habillage.cerner(chiffre, 1.5)
	local function regarder(oui: boolean)
		if oui then
			survole = cle
		elseif survole == cle then
			survole = nil
		end
		dessiner()
	end
	b.Objet.MouseEnter:Connect(function()
		regarder(true)
	end)
	b.Objet.MouseLeave:Connect(function()
		regarder(false)
	end)
	b.Objet.SelectionGained:Connect(function()
		regarder(true)
	end)
	b.Objet.Activated:Connect(function()
		choisir(quoi, cle)
	end)
	return { Bouton = b, Voix = voix, Nombre = nombre, Chiffre = chiffre, Resume = resume, Photo = photo, Cle = cle }
end

function VoteController.interface(parent: Instance)
	gui = Habillage.ecran("Vote", 3)

	barre = panneau("Barre", Vector2.new(FORMES.Large.Large, 148))
	temps = Habillage.jauge(barre, UDim2.fromOffset(MARGE, 37), UDim.new(1, -MARGE * 2), 4)
	titre = Habillage.texte(barre, "", 20, P.Choc, UDim2.fromOffset(16, 8), UDim2.fromOffset(250, 26))
	titre.Name = "Titre"
	Habillage.ajuster(titre, 20)
	boutonPlier = Habillage.bouton(barre, "Plier", "", UDim2.new(1, -MARGE - 34, 0, 6), UDim2.fromOffset(34, 28), C.Sombre, "Fermer")
	boutonPlier.Objet.Activated:Connect(function()
		VoteController.basculer()
	end)
	boutonRobots = Habillage.bouton(barre, "Robots", " ", UDim2.new(1, -MARGE - 34 - 6 - 166, 0, 6), UDim2.fromOffset(166, 28), C.Sombre, "Robot")
	Habillage.ajuster(boutonRobots.Texte, 16)
	boutonRobots.Objet.Activated:Connect(function()
		local niveau = (monNiveau() + 1) % (#Difficultes + 1)
		demander("Voter", "Robots", niveau)
	end)
	boutonLibre = Habillage.bouton(barre, "Libre", "Combat libre", UDim2.new(1, -MARGE - 34 - 12 - 166 - 146, 0, 6), UDim2.fromOffset(146, 28), C.Sombre, "Libre")
	Habillage.grossir(boutonLibre.Texte, 16)
	boutonLibre.Objet.Activated:Connect(function()
		libre()
	end)
	compte = Habillage.texte(barre, "", 20, P.Choc, UDim2.fromOffset(274, 8), UDim2.fromOffset(48, 26), C.Accent)
	compte.Name = "Compte"
	combien = Habillage.texte(barre, "", 16, P.Gras, UDim2.fromOffset(330, 8), UDim2.fromOffset(80, 26), C.Pale)
	dire = Habillage.centrer(Habillage.texte(barre, "", 16, P.Gras, UDim2.new(0, MARGE, 1, -PIED), UDim2.new(1, -MARGE * 2, 0, 20), C.Pale))
	dire.Name = "Dire"
	Habillage.ajuster(dire, 16)
	for _, nom in Vote.Modes do
		modes[nom] = carton("Mode", nom)
	end
	for _, nom in Vote.Cartes do
		cartes[nom] = carton("Carte", nom)
	end

	fiche = panneau("Fiche", FICHE)
	local cadre = Instance.new("Frame")
	cadre.Name = "Vue"
	cadre.BackgroundColor3, cadre.BorderSizePixel = C.Noir, 0
	cadre.Position, cadre.Size = UDim2.fromOffset(12, 12), UDim2.fromOffset(119, 67)
	cadre.Parent = fiche
	for _, nom in Vote.Cartes do
		photos[nom] = Habillage.photo(cadre, nom)
		photos[nom].Visible = false
	end
	iconeFiche = Habillage.icone(fiche, "Duel", UDim2.fromOffset(156, 24), 28, C.Accent)
	titreFiche = Habillage.texte(fiche, "", 21, P.Choc, UDim2.fromOffset(176, 11), UDim2.fromOffset(216, 26))
	titreFiche.Name = "Titre"
	Habillage.ajuster(titreFiche, 21)
	sousFiche = Habillage.texte(fiche, "", 16, P.Gras, UDim2.fromOffset(143, 39), UDim2.fromOffset(250, 18), C.Pale)
	sousFiche.Name = "Sous"
	Habillage.ajuster(sousFiche, 16)
	regleFiche = Habillage.texte(fiche, "", 16, P.Gras, UDim2.fromOffset(143, 59), UDim2.fromOffset(250, 20), C.Blanc)
	regleFiche.Name = "Regle"
	Habillage.ajuster(regleFiche, 16)
	boutonRejoindre = Habillage.bouton(fiche, "Rejoindre", " ", UDim2.new(1, -140, 0, 13), UDim2.fromOffset(128, 38), C.Accent)
	Habillage.ajuster(boutonRejoindre.Texte, 18)
	boutonRejoindre.Objet.Activated:Connect(VoteController.rejoindre)
	local autre = Habillage.bouton(fiche, "Libre", "Combat libre", UDim2.new(1, -140, 0, 55), UDim2.fromOffset(128, 25), C.Sombre)
	Habillage.ajuster(autre.Texte, 14)
	autre.Objet.Activated:Connect(function()
		libre()
	end)

	pastille = panneau("Pastille", PASTILLE)
	iconePastille = Habillage.icone(pastille, "Choisi", UDim2.fromOffset(24, 20), 24, C.Accent)
	textePastille = Habillage.texte(pastille, "", 17, P.Gras, UDim2.fromOffset(43, 9), UDim2.fromOffset(152, 22))
	textePastille.Name = "Texte"
	Habillage.ajuster(textePastille, 17)
	boutonPastille = Habillage.bouton(pastille, "Agir", " ", UDim2.new(1, -127, 0, 6), UDim2.fromOffset(119, 30), C.Accent)
	Habillage.ajuster(boutonPastille.Texte, 16)
	boutonPastille.Objet.Selectable = false
	boutonPastille.Objet.Activated:Connect(function()
		if VoteController.lire().Etat == "Partie" then
			VoteController.rejoindre()
		else
			VoteController.basculer()
		end
	end)

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		dispose = ""
		dessiner()
	end)
	gui.Parent = parent
end

function VoteController.demarrer()
	VoteController.interface(joueur:WaitForChild("PlayerGui"))
	joueur:GetAttributeChangedSignal("Carte"):Connect(function()
		tenir(false)
		dessiner()
	end)
	for _, nom in { "VoteMode", "VoteCarte", "VoteRobots" } do
		joueur:GetAttributeChangedSignal(nom):Connect(dessiner)
	end
	-- Au clavier, un chiffre vote. À côté de la barre, un clic rend la main au robot.
	UserInputService.InputBegan:Connect(function(entree, prise)
		if prise then
			return
		elseif tenue and entree.UserInputType == Enum.UserInputType.MouseButton1 then
			tenir(false)
			dessiner()
			return
		end
		local i = table.find(CHIFFRES, entree.KeyCode.Name)
		if i and vue == "Barre" and montrees[i] and not PreferencesController.pris("Vote") then
			choisir(if VoteController.lire().Etat == "Carte" then "Carte" else "Mode", montrees[i].Cle)
			Habillage.Bruit("Clic")
		end
	end)
	task.spawn(function()
		local f = ReplicatedStorage:WaitForChild("Scrutin") :: Configuration
		scrutin = f
		f:GetAttributeChangedSignal("Etat"):Connect(function()
			local carte = VoteController.lire().Carte
			if carte then
				DecorController.preparer(carte) -- qui la rejoint n'attend pas son décor
			end
			dessiner()
		end)
		while true do
			dessiner()
			for _, faire in suiveurs do
				faire()
			end
			task.wait(CADENCE)
		end
	end)
	PreferencesController.surChangement(dessiner)
end

return VoteController
