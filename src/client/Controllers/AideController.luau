--!strict
-- Touches du jeu à l'écran, selon ce que le joueur utilise (clavier, manette ou doigts) : la liste complète à droite, qu'on
-- cache d'une touche, et au-dessus du panneau ce qu'on peut faire tout de suite. CombatController dit quoi montrer.

local Players = game:GetService("Players")
local EtatRobot = require(script.Parent.EtatRobot)
local Habillage = require(script.Parent.Habillage)
local PreferencesController = require(script.Parent.PreferencesController)

local AideController = {}

local ETAT = EtatRobot.Taille.Y -- hauteur du panneau de notre robot, sous la liste

-- `Touche` : une action des paramètres, ou Bouger, Lancer. `Vif` : bat pour attirer l'œil.
export type Conseil = { Touche: string, Texte: string, Vif: boolean? }
type Ligne = { Cadre: Frame, Fond: ImageLabel, Touche: TextLabel, Texte: TextLabel }

local C, P = Habillage.Couleurs, Habillage.Polices
local Accent, BLANC = C.Accent, C.Blanc

-- Au clavier et à la manette, les touches sont celles des paramètres. Au doigt : le nom des boutons à l'écran.
local TACTILE: { [string]: string } = {
	Bouger = "Manche", Frapper = "COUP", Saisir = "ARRACHER", Lancer = "LANCER", Laser = "TIR", Mode = "RAFALE", Bloquer = "BLOQUER",
	Sauter = "SAUT", Dash = "DASH", Sprint = "SPRINT", Grenade = "GRENADE", Capacite = "SPÉCIAL", Remettre = "REMETTRE", Emote = "En haut", Invoquer = "En haut",
	Hangar = "En haut", Reglages = "En haut", Cacher = "?",
}
-- Ordre de la liste. Le texte de certaines lignes change en jeu (voir `montrer`).
local LISTE = {
	{ "Bouger", "Marcher" },
	{ "Frapper", "Frapper" },
	{ "Saisir", "Saisir, arracher, ramasser" },
	{ "Laser", "Laser" },
	{ "Mode", "Changer de laser" },
	{ "Capacite", "Capacité du robot" },
	{ "Bloquer", "Bloquer" },
	{ "Sauter", "Sauter (x2) · maintenir : voler" },
	{ "Dash", "Foncer" },
	{ "Sprint", "Maintenir : courir" },
	{ "Grenade", "Grenade" },
	{ "Remettre", "Se remettre une patte" },
	{ "Emote", "Émotes" },
	{ "Invoquer", "Modes de jeu" },
	{ "Hangar", "Retour au hangar" },
	{ "Reglages", "Paramètres" },
	{ "Cacher", "Cacher les touches" },
}
local LARGEUR, HAUT_LIGNE = 290, 25

local gui: ScreenGui
local panneau: ImageLabel
local taille: UIScale
local boutonAide: Habillage.Bouton
local rangee: Frame
local tailleRangee: UIScale
local lignes: { [string]: Ligne } = {}
local appareil: PreferencesController.Appareil = "Clavier"
local ouvert: boolean? -- choix du joueur ; nil : celui des paramètres
local affiche = "" -- conseils déjà dessinés
local pastilles: { ImageLabel } = {}

local function nomDe(cle: string): string
	if appareil == "Tactile" then
		return TACTILE[cle]
	elseif cle == "Bouger" then
		if appareil == "Manette" then
			return "Stick gauche"
		end
		local nom = ""
		for _, t in { "W", "A", "S", "D" } do
			nom ..= PreferencesController.nomDe(t)
		end
		return nom
	elseif cle == "Saisir" or cle == "Lancer" then
		-- Maintenir la touche qui frappe fait la même chose que la touche pour saisir.
		local t = PreferencesController.touche("Frapper", appareil)
		if t:match("^Mouse") then
			return "Maintenir clic"
		elseif t ~= "" then
			return `Maintenir {PreferencesController.nomDe(t)}`
		end
		cle = "Saisir"
	elseif cle == "Hangar" and PreferencesController.touche("Hangar", appareil) == "" then
		cle = "Invoquer" -- ce menu a aussi le retour au hangar et les paramètres
	elseif cle == "Reglages" and PreferencesController.touche("Reglages", appareil) == "" then
		cle = "Invoquer"
	end
	return PreferencesController.nomDe(PreferencesController.touche(cle, appareil))
end

local function nommer()
	for cle, ligne in lignes do
		ligne.Touche.Text = nomDe(cle)
	end
	affiche = ""
end

-- Deux couleurs battent entre elles.
local function battre(a: Color3, b: Color3): Color3
	return a:Lerp(b, 0.5 + 0.5 * math.sin(os.clock() * 7))
end

-- `piloter` : le joueur commande un robot. `textes` : texte du moment pour certaines lignes ; `vives` : celles à utiliser
-- maintenant. `conseils` : ce qu'on peut faire tout de suite.
function AideController.montrer(piloter: boolean, textes: { [string]: string }, vives: { [string]: boolean }, conseils: { Conseil })
	local tactile = appareil == "Tactile"
	if tactile and #conseils > 2 then
		conseils = { conseils[1], conseils[2] } -- peu de place : l'essentiel, assez grand pour être lu
	end
	local montre = ouvert
	if montre == nil then
		montre = PreferencesController.valeurs().ListeTouches and not tactile
	end
	panneau.Visible = piloter and montre == true
	boutonAide.Objet.Visible = piloter and tactile
	rangee.Visible = #conseils > 0

	local camera = workspace.CurrentCamera
	local ecran = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local haut = #LISTE * HAUT_LIGNE + 56
	-- PC et manette : à droite, au-dessus de l'état de l'adversaire. Téléphone : au milieu, le temps de lire.
	panneau.AnchorPoint = if tactile then Vector2.new(0.5, 0.5) else Vector2.new(1, 1)
	local grand = Habillage.grand(ecran)
	panneau.Position = if tactile then UDim2.fromScale(0.5, 0.5) else UDim2.new(1, -12, 1, -22 - ETAT * grand)
	taille.Scale = math.clamp((ecran.Y - (if tactile then 60 else 82 + ETAT * grand)) / haut, 0.55, grand)
	-- La rangée tient au-dessus des jauges, entre les deux schémas du bas (entre les pouces, sur téléphone) : elle rétrécit s'il le faut.
	local boutons = PreferencesController.valeurs().BoutonsTactiles
	local _, milieu, place = Habillage.doigt(ecran, boutons)
	local _, jauges = Habillage.jauges(ecran, tactile, boutons)
	local large = rangee.AbsoluteSize.X / tailleRangee.Scale
	tailleRangee.Scale = math.clamp((if tactile then place + 22 else ecran.X - 500 * grand) / math.max(large, 1), 0.5, if tactile then 0.8 else grand)
	rangee.Position = if tactile then UDim2.new(0, milieu, 1, -6 - jauges) else UDim2.new(0.5, 0, 1, -8 - jauges)
	if panneau.Visible then
		for _, l in LISTE do
			local cle = l[1]
			local ligne = lignes[cle]
			ligne.Texte.Text = textes[cle] or l[2]
			ligne.Fond.ImageColor3 = if vives[cle] then battre(Accent, C.Rouge) else C.Touche
			ligne.Texte.TextColor3 = if vives[cle] then Color3.fromRGB(255, 205, 150) else BLANC
		end
	end

	local cle = ""
	for _, c in conseils do
		cle ..= `{c.Touche}/{c.Texte}/{c.Vif};`
	end
	if cle ~= affiche then
		affiche = cle
		for _, enfant in rangee:GetChildren() do
			if enfant:IsA("GuiObject") then
				enfant:Destroy()
			end
		end
		table.clear(pastilles)
		for i, c in conseils do
			local groupe = Habillage.plaque(nil, "Bouton", UDim2.new(), UDim2.fromOffset(0, 40), C.Sombre)
			groupe.AutomaticSize = Enum.AutomaticSize.X
			groupe.LayoutOrder = i
			groupe.Parent = rangee
			local ordre = Instance.new("UIListLayout")
			ordre.FillDirection = Enum.FillDirection.Horizontal
			ordre.VerticalAlignment = Enum.VerticalAlignment.Center
			ordre.SortOrder = Enum.SortOrder.LayoutOrder
			ordre.Padding = UDim.new(0, 8)
			ordre.Parent = groupe
			local marge = Instance.new("UIPadding")
			marge.PaddingLeft, marge.PaddingRight, marge.PaddingBottom = UDim.new(0, 8), UDim.new(0, 14), UDim.new(0, 3)
			marge.Parent = groupe
			local touche = Habillage.capsule(groupe, 27, 17)
			touche.Fond.LayoutOrder = 1
			touche.Texte.Text = nomDe(c.Touche)
			local t = Habillage.texte(groupe, c.Texte, 19, P.Gras, UDim2.new(), UDim2.fromOffset(0, 36))
			t.TextTruncate = Enum.TextTruncate.None
			t.AutomaticSize = Enum.AutomaticSize.X
			t.LayoutOrder = 2
			if c.Vif then
				table.insert(pastilles, groupe)
			end
		end
	end
	for _, p in pastilles do
		p.ImageColor3 = battre(Accent, C.Rouge)
	end
end

local function basculer()
	ouvert = not panneau.Visible
end

function AideController.demarrer()
	gui = Habillage.ecran("Aide")
	panneau = Habillage.plaque(gui, "Plaque", UDim2.new(), UDim2.fromOffset(LARGEUR, 0))
	panneau.Name = "Touches"
	panneau.AutomaticSize = Enum.AutomaticSize.XY
	panneau.Visible = false
	taille = Instance.new("UIScale")
	taille.Parent = panneau
	local marge = Instance.new("UIPadding")
	marge.PaddingTop, marge.PaddingBottom = UDim.new(0, 14), UDim.new(0, 14)
	marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 16), UDim.new(0, 16)
	marge.Parent = panneau
	local pile = Instance.new("UIListLayout")
	pile.SortOrder = Enum.SortOrder.LayoutOrder
	pile.Parent = panneau
	Habillage.texte(panneau, "TOUCHES", 18, P.Titre, UDim2.new(), UDim2.fromOffset(LARGEUR - 32, 24), Accent)
	for i, l in LISTE do
		local cadre = Instance.new("Frame")
		cadre.BackgroundTransparency = 1
		cadre.AutomaticSize = Enum.AutomaticSize.X
		cadre.Size = UDim2.fromOffset(LARGEUR - 32, HAUT_LIGNE)
		cadre.LayoutOrder = i
		cadre.Parent = panneau
		local ordre = Instance.new("UIListLayout")
		ordre.FillDirection = Enum.FillDirection.Horizontal
		ordre.VerticalAlignment = Enum.VerticalAlignment.Center
		ordre.SortOrder = Enum.SortOrder.LayoutOrder
		ordre.Padding = UDim.new(0, 8)
		ordre.Parent = cadre
		local touche = Habillage.capsule(cadre, 21, 14)
		local texte = Habillage.texte(cadre, "", 16, P.Texte, UDim2.new(), UDim2.fromOffset(0, HAUT_LIGNE))
		texte.TextTruncate = Enum.TextTruncate.None
		texte.AutomaticSize = Enum.AutomaticSize.X
		texte.LayoutOrder = 2
		lignes[l[1]] = { Cadre = cadre, Fond = touche.Fond, Touche = touche.Texte, Texte = texte }
	end

	rangee = Instance.new("Frame")
	rangee.Name = "Conseils"
	rangee.AnchorPoint = Vector2.new(0.5, 1)
	rangee.AutomaticSize = Enum.AutomaticSize.X
	rangee.Size = UDim2.fromOffset(0, 40)
	rangee.BackgroundTransparency = 1
	rangee.Visible = false
	rangee.Parent = gui
	tailleRangee = Instance.new("UIScale")
	tailleRangee.Parent = rangee
	local ligne = Instance.new("UIListLayout")
	ligne.FillDirection = Enum.FillDirection.Horizontal
	ligne.HorizontalAlignment = Enum.HorizontalAlignment.Center
	ligne.SortOrder = Enum.SortOrder.LayoutOrder
	ligne.Padding = UDim.new(0, 10)
	ligne.Parent = rangee

	boutonAide = Habillage.bouton(gui, "Ouvrir", "", UDim2.new(), UDim2.fromOffset(46, 38), C.Sombre, "Aide")
	Habillage.ranger(boutonAide, "Aide", true)
	boutonAide.Objet.Visible = false
	boutonAide.Objet.Selectable = false
	boutonAide.Objet.Activated:Connect(basculer)
	PreferencesController.lier("Cacher", function(etat)
		if etat == Enum.UserInputState.Begin then
			basculer()
		end
		return nil
	end)
	local liste = true
	PreferencesController.surChangement(function(v)
		appareil = PreferencesController.appareil()
		nommer()
		if v.ListeTouches ~= liste then
			liste = v.ListeTouches
			ouvert = nil
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return AideController
