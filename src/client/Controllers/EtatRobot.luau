--!strict
-- État d'un robot : sa silhouette vue de dessus (l'avant en haut), chaque partie teintée selon ce qu'il en reste, avec son pourcentage.
-- Dessous, la vitre de son pilote : brisée, il est à découvert.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Equilibre = require(ReplicatedStorage.Shared.Robots.Equilibre)

local EffetsController = require(script.Parent.EffetsController)
local Habillage = require(script.Parent.Habillage)

local EtatRobot = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local PERDU = Color3.fromRGB(62, 67, 77)
local ENTIER = Color3.fromRGB(196, 204, 216) -- acier : rien à signaler
local ABIME = Color3.fromRGB(255, 150, 40)
local CRITIQUE = Color3.fromRGB(245, 70, 58)
local SILHOUETTE = Vector2.new(140, 157.5) -- même forme que l'image
local MILIEU = Vector2.new(116, 162) -- son centre dans le panneau
local PIXELS = 157.5 / 13.4 -- pixels par stud : l'image montre 13,4 studs

EtatRobot.Taille = Vector2.new(232, 286)

export type Schema = {
	Textes: { TextLabel }, Cadre: ImageLabel, Titre: TextLabel, Tete: TextLabel, Corps: TextLabel, Pattes: { TextLabel }, Morceaux: { ImageLabel }, Bouclier: Habillage.Jauge, TexteBouclier: TextLabel, Vitre: TextLabel,
}

function EtatRobot.couleur(part: number): Color3
	return if part <= 0 then PERDU elseif part > 0.6 then ENTIER elseif part > 0.3 then ABIME else CRITIQUE
end

function EtatRobot.vies(modele: Model): (number, number, { number })
	local pattes = {}
	for i, n in ((modele:GetAttribute("PattesPourcent") or "") :: string):split(",") do
		pattes[i] = tonumber(n) or 100
	end
	local tete = (modele:GetAttribute("Tete") or Combat.Tete) :: number
	local corps = (modele:GetAttribute("Corps") or Combat.Corps) :: number
	return tete / Combat.Tete, corps / Combat.Corps, pattes
end

function EtatRobot.nouveau(parent: Instance, nom: string): Schema
	local cadre = Habillage.plaque(nil, "Plaque", UDim2.new(), UDim2.fromOffset(EtatRobot.Taille.X, EtatRobot.Taille.Y))
	cadre.Name = nom
	cadre.Visible = false
	local textes: { TextLabel } = {}
	local function case(x: number, y: number, large: number, corps: number, police: Font): TextLabel
		local t = Habillage.centrer(Habillage.texte(cadre, "", corps, police, UDim2.fromOffset(x, y), UDim2.fromOffset(large, corps + 2)))
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.TextTruncate = Enum.TextTruncate.None
		if police == P.Gras then
			table.insert(textes, t)
		end
		return t
	end
	local titre = case(116, 20, 176, 17, P.Titre)
	-- La silhouette : les pattes, puis la coque, puis la tête par-dessus.
	local image = Instance.new("Frame")
	image.Name = "Silhouette"
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position, image.Size = UDim2.fromOffset(MILIEU.X, MILIEU.Y), UDim2.fromOffset(SILHOUETTE.X, SILHOUETTE.Y)
	image.Parent = cadre
	local morceaux: { ImageLabel } = {}
	for i = 1, 2 + #Arachnide.Pattes do
		local m = Habillage.morceau(image, i)
		m.ZIndex = if i == 1 then 2 elseif i == 2 then 3 else 1
		morceaux[i] = m
	end
	local pattes = {}
	for i in Arachnide.Pattes do
		-- Le pourcentage au bout de la patte ; celles de devant et de derrière le portent au-dessus ou au-dessous.
		local pied = Equilibre.pied(i)
		local x, y = pied.X * PIXELS, pied.Z * PIXELS
		local cote = math.abs(x) > math.abs(y)
		pattes[i] = case(MILIEU.X + (if cote then math.sign(x) * 88 else x * 1.05), MILIEU.Y + (if cote then y * 1.35 else math.sign(y) * 84), 46, 17, P.Gras)
	end
	Habillage.icone(cadre, "Bloquer", UDim2.fromOffset(22, 267), 16, C.Pale)
	local bouclier = Habillage.jauge(cadre, UDim2.fromOffset(34, 262), UDim.new(1, -48), 10)
	local texte = case(116, 267, 176, 17, P.Gras)
	texte.ZIndex = 3
	Habillage.cerner(texte, 1.5)
	cadre.Parent = parent
	return {
		Textes = textes, Cadre = cadre, Titre = titre, Tete = case(64, 41, 104, 17, P.Gras), Corps = case(168, 41, 104, 17, P.Gras), Pattes = pattes, Morceaux = morceaux,
		Bouclier = bouclier, TexteBouclier = texte, Vitre = case(116, 60, 200, 17, P.Gras),
	}
end

-- Le schéma rétrécit sur un téléphone : ses chiffres, moins.
function EtatRobot.grossir(schema: Schema, echelle: number)
	local corps = math.clamp(math.round(13 / echelle), 17, 20)
	for _, t in schema.Textes do
		Habillage.grossir(t, corps)
	end
end

-- Vie du bouclier (0 à 1), et s'il est brisé.
function EtatRobot.bouclier(modele: Model): (number, boolean)
	return ((modele:GetAttribute("Bouclier") or Combat.Bouclier.Vie) :: number) / Combat.Bouclier.Vie, modele:GetAttribute("BouclierCasse") == true
end

-- Remplit une barre de bouclier : grise tant qu'il est brisé.
function EtatRobot.remplir(jauge: Habillage.Jauge, part: number, casse: boolean)
	Habillage.remplir(jauge, part, if casse then Color3.fromRGB(120, 126, 138) else EffetsController.couleurBouclier(part))
end

-- Teinte un morceau et écrit ce qu'il en reste. La couleur ne dit rien toute seule : le pourcentage est toujours là.
local function peindre(morceau: ImageLabel, texte: TextLabel, part: number)
	local couleur = EtatRobot.couleur(part)
	morceau.ImageColor3 = couleur
	morceau.ImageTransparency = if part <= 0 then 0.55 else 0
	texte.TextColor3 = if part <= 0 then C.Pale elseif part > 0.6 then C.Blanc else couleur
end

-- Affiche l'état d'un robot ; nil cache le schéma.
function EtatRobot.montrer(schema: Schema, modele: Model?, titre: string)
	schema.Cadre.Visible = modele ~= nil
	if not modele then
		return
	end
	schema.Titre.Text = titre
	local tete, corps, pattes = EtatRobot.vies(modele)
	schema.Tete.Text = `Tête {math.ceil(tete * 100)} %`
	schema.Corps.Text = `Corps {math.ceil(corps * 100)} %`
	peindre(schema.Morceaux[1], schema.Corps, corps)
	peindre(schema.Morceaux[2], schema.Tete, tete)
	local vitre = modele:GetAttribute("Vitre") :: number?
	schema.Vitre.Text = if not vitre then "Robot sans pilote" elseif vitre <= 0 then "Pilote à découvert" else `Vitre {vitre} %`
	schema.Vitre.TextColor3 = if not vitre then C.Pale elseif vitre <= 0 then CRITIQUE elseif vitre > 60 then C.Blanc else EtatRobot.couleur(vitre / 100)
	local part, casse = EtatRobot.bouclier(modele)
	EtatRobot.remplir(schema.Bouclier, part, casse)
	schema.TexteBouclier.Text = if modele:GetAttribute("Etourdi") then "SONNÉ" elseif modele:GetAttribute("Carcasse") then "Sans bouclier" elseif casse then `Bouclier brisé {math.ceil(part * 100)} %` else `Bouclier {math.ceil(part * 100)} %`
	for i, case in schema.Pattes do
		local n = pattes[i] or 100
		case.Text = if n <= 0 then "—" else `{n} %`
		peindre(schema.Morceaux[i + 2], case, n / 100)
	end
end

return EtatRobot
