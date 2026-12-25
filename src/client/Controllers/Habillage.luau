--!strict
-- Le style de toute l'interface, celui du robot en plus net : plaques sombres et plates aux coins coupés, traits fins, orange. Chaque écran
-- prend ici ses couleurs, ses polices, ses plaques, ses boutons, ses jauges et ses icônes ; rien ne se redéfinit ailleurs.
-- Les images viennent de tools/interface.py : grises, elles prennent la couleur qu'on leur donne.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Images = require(ReplicatedStorage.Shared.Assets).Interface
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent

local Habillage = {}

local rgb = Color3.fromRGB
Habillage.Couleurs = {
	Accent = Accent,
	Noir = rgb(13, 14, 18),
	Fond = rgb(22, 25, 31),
	Ligne = rgb(46, 52, 63), -- ligne d'un menu
	Acier = rgb(92, 102, 119), -- bouton ordinaire
	Sombre = rgb(62, 70, 83), -- bouton discret, ou éteint
	Touche = rgb(224, 229, 237), -- touche de clavier, écrite en noir
	Pale = rgb(170, 180, 196), -- petit texte
	Blanc = Color3.new(1, 1, 1),
	Rouge = rgb(235, 70, 60),
	Bleu = rgb(90, 170, 255),
	Mouvement = rgb(40, 140, 190), -- boutons tactiles pour bouger
}
local C = Habillage.Couleurs

-- Deux polices, données par Roblox à tous les jeux (magasin de créations) : Rajdhani, droite et serrée, pour les titres et les boutons ; Barlow,
-- très lisible, pour le reste. Elles ont tous les accents français.
local MACHINE, FINE = "rbxassetid://12187375422", "rbxassetid://12187372847"
Habillage.Polices = {
	Choc = Font.new(MACHINE, Enum.FontWeight.Bold),
	Titre = Font.new(MACHINE, Enum.FontWeight.Bold),
	Gras = Font.new(FINE, Enum.FontWeight.Bold),
	Texte = Font.new(FINE, Enum.FontWeight.SemiBold),
}
-- Une même taille ne donne pas des lettres de même hauteur d'une police à l'autre : tout passe par `corps`.
local GROSSEUR: { [string]: number } = { [MACHINE] = 1.12, [FINE] = 0.88 }
function Habillage.corps(police: Font, corps: number): number
	return math.round(corps * (GROSSEUR[police.Family] or 1))
end

-- Change la taille d'un texte, et sa police si on en donne une.
function Habillage.grossir(t: TextLabel | TextButton | TextBox, corps: number, police: Font?)
	local x = t :: TextLabel
	if police then
		x.FontFace = police
	end
	x.TextSize = Habillage.corps(x.FontFace, corps)
end

-- Où couper chaque plaque pour l'étirer : côté de l'image, et bord qui ne se déforme pas. Dessinées deux fois plus grandes qu'à l'écran.
export type Genre = "Panneau" | "Plaque" | "Bouton" | "Contour" | "Case" | "Touche"
local COUPES: { [string]: { number } } = {
	Panneau = { 200, 54 }, Plaque = { 128, 38 }, Bouton = { 96, 26 }, Contour = { 96, 26 }, Case = { 80, 20 }, Touche = { 64, 16 },
}
local ICONES = {
	"Coup", "Arracher", "Ramasser", "Lancer", "Tir", "Rafale", "Rayon", "Bloquer", "Saut", "Dash", "Sprint", "Grenade", "Remettre", "Hangar", "Reglages",
	"Araignee", "Libre", "Duel", "Equipes", "Royale", "Roi", "Chacun", "Survie", "Touches", "Camera", "Viseur", "Son", "Equilibre", "Turbo", "Robot", "Serie",
	"Fermer", "Aide", "Choisi", "Retour", "Emote", "Garage", "Peinture", "Pince", "Marteau", "Scie", "Foreuse", "Poing", "Fourche", "Main", "Musique", "Coupe",
	"Tour", "Haltere", "Colere", "Dodo", "Montrer", "Assis", "Flocon", "Plume", "Pointes", "Verin", "Boss",
	"Filet", "Harpon", "Carapace", "Scorpion", "Crabe", "Balles", "Cartouche", "Precision", "Eclair",
}
local COLONNES = 9 -- icônes par ligne dans l'image (tools/interface.py)
local ARENES = { "Arene", "Casse", "Fonderie", "Entrepot", "Abysses", "Niveau0", "Banquise", "Gare", "Usine", "Tempete", "Lune" }

local function adresse(nom: string): string
	return `rbxassetid://{(Images :: any)[nom]}`
end

-- Un ScreenGui comme les autres : il survit à la mort, et ce qui est dans un objet passe toujours devant lui.
function Habillage.ecran(nom: string, ordre: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = nom
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = ordre or 0
	return gui
end

-- Donne une plaque à une image. `echelle` : plus petite, pour un objet trop bas pour ses coins.
function Habillage.vetir(objet: ImageLabel | ImageButton, genre: Genre, echelle: number?)
	local x = objet :: ImageLabel
	local coupe = COUPES[genre]
	x.BackgroundTransparency = 1
	x.BorderSizePixel = 0
	x.Image = adresse(genre)
	x.ScaleType = Enum.ScaleType.Slice
	x.SliceCenter = Rect.new(coupe[2], coupe[2], coupe[1] - coupe[2], coupe[1] - coupe[2])
	x.SliceScale = 0.5 * (echelle or 1)
end

function Habillage.plaque(parent: Instance?, genre: Genre, place: UDim2, taille: UDim2, couleur: Color3?, echelle: number?): ImageLabel
	local p = Instance.new("ImageLabel")
	Habillage.vetir(p, genre, echelle)
	p.Position, p.Size = place, taille
	if couleur then
		p.ImageColor3 = couleur
	end
	p.Parent = parent
	return p
end

-- Texte aligné à gauche, sur une ligne, coupé s'il déborde.
function Habillage.texte(parent: Instance?, contenu: string, corps: number, police: Font, place: UDim2?, taille: UDim2?, couleur: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = police
	t.TextSize = Habillage.corps(police, corps)
	t.TextColor3 = couleur or C.Blanc
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Position, t.Size = place or UDim2.new(), taille or UDim2.fromScale(1, 1)
	t.Text = contenu
	t.Parent = parent
	return t
end

function Habillage.centrer(t: TextLabel): TextLabel
	t.TextXAlignment = Enum.TextXAlignment.Center
	return t
end

-- Un texte trop long pour sa place rétrécit au lieu d'être coupé ; `corps` : sa taille normale.
function Habillage.ajuster(t: TextLabel, corps: number)
	t.TextTruncate = Enum.TextTruncate.None
	t.TextScaled = true
	local borne = Instance.new("UITextSizeConstraint")
	borne.MaxTextSize = Habillage.corps(t.FontFace, corps)
	borne.Parent = t
end

-- Bord noir autour des lettres, pour un texte posé sur le jeu.
function Habillage.cerner(t: TextLabel, epais: number?): UIStroke
	local bord = Instance.new("UIStroke")
	bord.Color = C.Noir
	bord.Thickness = (epais or 2) * 0.7
	bord.Transparency = 0.35
	bord.Parent = t
	return bord
end

function Habillage.dessiner(image: ImageLabel, icone: string)
	local i = (table.find(ICONES, icone) or error(`pas d'icône {icone}`)) - 1
	image.ImageRectOffset = Vector2.new(i % COLONNES * 104 + 4, i // COLONNES * 104 + 4)
end

-- `place` : le centre de l'icône.
function Habillage.icone(parent: Instance?, nom: string, place: UDim2, cote: number, couleur: Color3?): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = "Icone"
	i.BackgroundTransparency = 1
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position, i.Size = place, UDim2.fromOffset(cote, cote)
	i.Image = adresse("Icones")
	i.ImageRectSize = Vector2.new(96, 96)
	i.ImageColor3 = couleur or C.Blanc
	Habillage.dessiner(i, nom)
	i.Parent = parent
	return i
end

-- Photo d'une arène, seize neuvièmes ; rangées trois par ligne (tools/interface.py --photos).
Habillage.Photo = Vector2.new(340, 191)
function Habillage.photo(parent: Instance?, carte: string): ImageLabel
	local i = (table.find(ARENES, carte) or error(`pas de photo de {carte}`)) - 1
	local p = Instance.new("ImageLabel")
	p.Name = "Photo"
	p.BackgroundTransparency = 1
	p.Size = UDim2.fromScale(1, 1)
	p.Image = adresse("Arenes")
	p.ImageRectOffset = Vector2.new(i % 3 * Habillage.Photo.X, i // 3 * Habillage.Photo.Y)
	p.ImageRectSize = Habillage.Photo
	p.Parent = parent
	return p
end

-- Morceau du schéma du robot : 1 le corps, 2 la tête, 3 à 10 les pattes. Tous de la même taille, à empiler.
function Habillage.morceau(parent: Instance?, i: number): ImageLabel
	local p = Instance.new("ImageLabel")
	p.BackgroundTransparency = 1
	p.Size = UDim2.fromScale(1, 1)
	p.Image = adresse("Schema")
	p.ImageRectOffset = Vector2.new((i - 1) % 4 * 256, (i - 1) // 4 * 288)
	p.ImageRectSize = Vector2.new(256, 288)
	p.Parent = parent
	return p
end

local function carreler(parent: Instance?, nom: string, cote: Vector2, place: UDim2, taille: UDim2, couleur: Color3): ImageLabel
	local p = Instance.new("ImageLabel")
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.Image = adresse(nom)
	p.ScaleType = Enum.ScaleType.Tile
	p.TileSize = UDim2.fromOffset(cote.X, cote.Y)
	p.ImageColor3 = couleur
	p.Position, p.Size = place, taille
	p.Parent = parent
	return p
end

-- Bande de chantier.
function Habillage.danger(parent: Instance?, place: UDim2, taille: UDim2, couleur: Color3?, cote: number?): ImageLabel
	local d = cote or 16
	local p = carreler(parent, "Danger", Vector2.new(d, d), place, taille, couleur or Accent)
	p.Name = "Danger"
	return p
end

-- Trait fin qui s'efface à ses bouts : souligne un titre. `milieu` : il part du centre ; sinon il s'efface seulement à droite.
function Habillage.filet(parent: Instance?, place: UDim2, taille: UDim2, milieu: boolean?, couleur: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = "Filet"
	f.BackgroundColor3, f.BorderSizePixel = couleur or Accent, 0
	f.Position, f.Size = place, taille
	local bouts = Instance.new("UIGradient")
	bouts.Transparency = NumberSequence.new(
		if milieu
			then { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) }
			else { NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.1), NumberSequenceKeypoint.new(1, 1) }
	)
	bouts.Parent = f
	f.Parent = parent
	return f
end

-- Un menu qui s'ouvre monte à sa place d'un petit élan. `cadre` : centré sur l'écran.
function Habillage.surgir(cadre: GuiObject)
	local place = UDim2.fromScale(0.5, 0.5)
	cadre.Position = place + UDim2.fromOffset(0, 22)
	Habillage.Bruit("Ouvre")
	TweenService:Create(cadre, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = place }):Play()
end

-- Jauge à longs segments. `haut` : sa hauteur en pixels, pour garder les crans bien droits.
export type Jauge = { Fond: Frame, Plein: ImageLabel }
function Habillage.jauge(parent: Instance?, place: UDim2, large: UDim, haut: number, couleur: Color3?): Jauge
	local fond = Instance.new("Frame")
	fond.Name = "Jauge"
	fond.BackgroundColor3 = C.Noir
	fond.BackgroundTransparency = 0.45
	fond.BorderSizePixel = 0
	fond.Position, fond.Size = place, UDim2.new(large, UDim.new(0, haut))
	fond.Parent = parent
	local plein = carreler(fond, "Jauge", Vector2.new(math.max(haut * 2, 14), haut), UDim2.new(), UDim2.fromScale(1, 1), couleur or Accent)
	plein.Name = "Plein"
	return { Fond = fond, Plein = plein }
end

function Habillage.remplir(j: Jauge, part: number, couleur: Color3?)
	j.Plein.Size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
	if couleur then
		j.Plein.ImageColor3 = couleur
	end
end

-- Un bouton : `Objet` se place et se clique, `Texte` s'écrit, `Peindre` change sa couleur. Il s'éclaire sous la souris et s'enfonce.
export type Bouton = { Objet: ImageButton, Texte: TextLabel, Icone: ImageLabel?, Choisi: ImageLabel, Peindre: (Color3, number?) -> () }

-- Le bruit des menus : « Survol », « Clic » ou « Ouvre ». Branché au démarrage du jeu (Main).
Habillage.Bruit = function(_: string) end

local function vivre(b: ImageButton, dedans: { GuiObject }): (Color3, number?) -> ()
	local base = b.ImageColor3 -- sa couleur de départ : beaucoup de boutons n'en changent jamais
	local survol, appui, enfonce = false, false, false
	local function montrer()
		b.ImageColor3 = if appui then base:Lerp(C.Noir, 0.22) elseif survol then base:Lerp(C.Blanc, 0.16) else base
		if appui ~= enfonce then
			enfonce = appui
			for _, x in dedans do
				x.Position += UDim2.fromOffset(0, if appui then 2 else -2)
			end
		end
	end
	local function presse(entree: InputObject): boolean
		return entree.UserInputType == Enum.UserInputType.MouseButton1 or entree.UserInputType == Enum.UserInputType.Touch
	end
	b.InputBegan:Connect(function(entree)
		appui = appui or presse(entree)
		if entree.UserInputType == Enum.UserInputType.MouseMovement and not survol then
			survol = true
			Habillage.Bruit("Survol")
		end
		montrer()
	end)
	b.InputEnded:Connect(function(entree)
		appui = appui and not presse(entree)
		if entree.UserInputType == Enum.UserInputType.MouseMovement then
			survol, appui = false, false
		end
		montrer()
	end)
	b.SelectionGained:Connect(function()
		survol = true
		Habillage.Bruit("Survol")
		montrer()
	end)
	b.SelectionLost:Connect(function()
		survol = false
		montrer()
	end)
	return function(couleur, transparence)
		if couleur ~= base or (transparence or 0) ~= b.ImageTransparency then
			base = couleur
			b.ImageTransparency = transparence or 0
			montrer()
		end
	end
end

-- `icone` : à gauche du texte, ou seule au milieu si le texte est vide.
function Habillage.bouton(parent: Instance?, nom: string, texte: string, place: UDim2, taille: UDim2, couleur: Color3, icone: string?): Bouton
	local b = Instance.new("ImageButton")
	b.Name = nom
	Habillage.vetir(b, "Bouton")
	b.AutoButtonColor = false
	b.Position, b.Size = place, taille
	b.ImageColor3 = couleur
	local haut = if taille.Y.Offset > 0 then taille.Y.Offset else 34
	local cote = math.round(haut * (if texte == "" then 0.62 else 0.56))
	local t = Habillage.centrer(Habillage.texte(b, texte, math.clamp(math.round(haut * 0.5), 14, 19), Habillage.Polices.Titre, UDim2.fromOffset(6, 0), UDim2.new(1, -12, 1, -3)))
	t.Name = "Texte"
	local dedans: { GuiObject } = { t }
	local i: ImageLabel? = nil
	if icone then
		local image = Habillage.icone(b, icone, if texte == "" then UDim2.new(0.5, 0, 0.5, -1) else UDim2.new(0, 10 + cote / 2, 0.5, -1), cote)
		if texte ~= "" then
			t.Position = UDim2.fromOffset(cote + 12, 0)
			t.Size = UDim2.new(1, -cote - 18, 1, -3)
		end
		table.insert(dedans, image)
		i = image
	end
	local choisi = Habillage.plaque(b, "Contour", UDim2.new(), UDim2.fromScale(1, 1), C.Blanc)
	choisi.Name = "Choisi"
	choisi.Visible = false
	b.Activated:Connect(function()
		Habillage.Bruit("Clic")
	end)
	b.Parent = parent
	return { Objet = b, Texte = t, Icone = i, Choisi = choisi, Peindre = vivre(b, dedans) }
end

-- Les boutons du haut de l'écran, chacun à sa place : { milieu, largeur }. Un seul endroit, pour qu'aucun n'en cache un autre.
Habillage.Rangee = {
	Hangar = { Garage = { -186, 150 }, Jouer = { 0, 210 }, Reglages = { 134, 46 }, Emote = { 186, 46 } },
	Arene = { Jouer = { -88, 170 }, Hangar = { 88, 170 }, Reglages = { 202, 46 }, Aide = { 254, 46 }, Emote = { 306, 46 } },
} :: { [string]: { [string]: { number } } }
function Habillage.ranger(b: Bouton, nom: string, arene: boolean)
	local x = Habillage.Rangee[if arene then "Arene" else "Hangar"][nom]
	if x then
		b.Objet.AnchorPoint = Vector2.new(0.5, 0)
		b.Objet.Position = UDim2.new(0.5, x[1], 0, 6)
		b.Objet.Size = UDim2.fromOffset(x[2], 38)
	end
end

-- Bouton tactile : un écrou à huit pans, l'icône au milieu et le nom dessous. `place` : son centre.
function Habillage.tactile(parent: Instance?, nom: string, icone: string, texte: string, couleur: Color3): Bouton
	local b = Instance.new("ImageButton")
	b.Name = nom
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundTransparency = 1
	b.Image = adresse("Rond")
	b.ImageColor3 = couleur
	b.AutoButtonColor = false
	b.Selectable = false
	local i = Habillage.icone(b, icone, UDim2.fromScale(0.5, 0.4), 0)
	i.Size = UDim2.fromScale(0.4, 0.4)
	local t = Habillage.centrer(Habillage.texte(b, texte, 14, Habillage.Polices.Titre, UDim2.fromScale(-0.1, 0.6), UDim2.fromScale(1.2, 0.2)))
	t.Name = "Texte"
	Habillage.cerner(t, 1.5)
	local choisi = Habillage.plaque(b, "Contour", UDim2.new(), UDim2.fromScale(1, 1), C.Blanc)
	choisi.Name = "Choisi"
	choisi.Visible = false
	b.Parent = parent
	return { Objet = b, Texte = t, Icone = i, Choisi = choisi, Peindre = vivre(b, { i, t }) }
end

-- Écran tactile. `reglage` : la taille choisie, en pour cent. Rend l'échelle des boutons de droite, puis le milieu et la largeur de la place libre en
-- bas, entre le pouce gauche et ces boutons.
function Habillage.doigt(ecran: Vector2, reglage: number): (number, number, number)
	local k = math.min(math.clamp(math.min(ecran.X / 844, ecran.Y / 390), 0.8, 1.25) * reglage / 100, (ecran.Y - 36) / 300) -- jamais plus haut que l'écran
	local debut, fin = ecran.X * 0.19, ecran.X - 384 * k
	return k, (debut + fin) / 2, math.max(fin - debut, 150)
end

-- Sur un grand écran, l'état du robot et les touches grandissent.
function Habillage.grand(ecran: Vector2): number
	return math.clamp(ecran.Y / 860, 1, 1.4)
end

-- Les jauges du bas (équilibre, turbos, chaleur, capacité) : leur taille, leur échelle, et la hauteur qu'elles prennent en bas de l'écran.
Habillage.Jauges = Vector2.new(324, 100)
function Habillage.jauges(ecran: Vector2, tactile: boolean, reglage: number): (number, number)
	local _, _, large = Habillage.doigt(ecran, reglage)
	local k = if tactile then math.min(large / Habillage.Jauges.X, 0.85) else Habillage.grand(ecran)
	return k, (if tactile then 6 else 10) + Habillage.Jauges.Y * k
end

-- Hauteur que le vote prend en bas de l'écran (VoteController) : les conseils (AideController) restent au-dessus.
Habillage.Reserve = 0
Habillage.Vote = false -- on vote sans quitter son robot : ses jauges, ses boutons tactiles et les conseils laissent la place

-- À pied, au doigt : dash et course (MarcheController), à gauche du bouton de saut de Roblox, qui grandit sur tablette. Rend leur côté, puis la
-- place du dash depuis le coin en bas à droite.
function Habillage.marche(ecran: Vector2, reglage: number): (number, Vector2)
	local petit = math.min(ecran.X, ecran.Y) <= 500
	local cote = (if petit then 62 else 92) * reglage / 100
	return cote, if petit then Vector2.new(108 + cote / 2, 52) else Vector2.new(186 + cote / 2, 140)
end

-- Échelle des scores du haut, et où commence ce qui vient dessous.
function Habillage.scores(ecran: Vector2): (number, number)
	local k = math.clamp(math.min(ecran.X / 900, ecran.Y / 536), 0.68, 1.3)
	return k, 50 + 52 * k + 6
end

-- Un bouton tactile qui ne sert à rien tout de suite s'éteint.
function Habillage.allumer(b: Bouton, couleur: Color3, utile: boolean)
	b.Peindre(couleur, if utile then 0.05 else 0.55)
	local pale = if utile then 0 else 0.45
	b.Texte.TextTransparency = pale
	if b.Icone then
		b.Icone.ImageTransparency = pale
	end
end

-- Le haut d'un menu : l'emblème, le titre, un trait fin et la croix, toujours à la même place.
function Habillage.entete(cadre: GuiObject, titre: string, large: number, fermer: () -> ()): Bouton
	local blason = Habillage.icone(cadre, "Araignee", UDim2.fromOffset(43, 28), 30, Accent)
	blason.Name = "Blason"
	local t = Habillage.texte(cadre, titre, 28, Habillage.Polices.Choc, UDim2.fromOffset(68, 10), UDim2.fromOffset(large, 36))
	t.Name = "Titre"
	Habillage.filet(cadre, UDim2.fromOffset(20, 48), UDim2.new(1, -40, 0, 2))
	local b = Habillage.bouton(cadre, "Fermer", "", UDim2.new(1, -52, 0, 11), UDim2.fromOffset(36, 32), C.Sombre, "Fermer")
	b.Objet.Modal = true -- rend la souris libre pendant le pilotage
	b.Objet.Activated:Connect(function()
		fermer()
	end)
	return b
end

-- Dessin d'une touche de clavier, large comme son nom.
export type Capsule = { Fond: ImageLabel, Texte: TextLabel }
function Habillage.capsule(parent: Instance?, haut: number, corps: number): Capsule
	local f = Habillage.plaque(nil, "Touche", UDim2.new(), UDim2.fromOffset(haut, haut), C.Touche, math.min(haut / 24, 1))
	f.Name = "Capsule"
	f.AutomaticSize = Enum.AutomaticSize.X
	local marge = Instance.new("UIPadding")
	marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 7), UDim.new(0, 7)
	marge.Parent = f
	local t = Habillage.centrer(Habillage.texte(f, "", corps, Habillage.Polices.Titre, UDim2.new(), UDim2.new(0, math.max(haut - 14, 6), 1, -math.round(haut * 0.1)), C.Noir))
	t.TextTruncate = Enum.TextTruncate.None
	t.AutomaticSize = Enum.AutomaticSize.X
	f.Parent = parent
	return { Fond = f, Texte = t }
end

-- Les images sont prêtes avant qu'on ouvre un menu.
function Habillage.demarrer()
	task.spawn(function()
		local liste: { any } = {}
		for nom in Images :: any do
			local i = Instance.new("ImageLabel")
			i.Image = adresse(nom)
			table.insert(liste, i)
		end
		for _, police in { Habillage.Polices.Titre, Habillage.Polices.Gras, Habillage.Polices.Texte } do -- les polices aussi se téléchargent
			local t = Instance.new("TextLabel")
			t.FontFace, t.Text = police, "Aé"
			table.insert(liste, t)
		end
		pcall(function()
			ContentProvider:PreloadAsync(liste)
		end)
	end)
end

return Habillage
