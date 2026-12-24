--!strict
-- Effets de ce qui se passe sur les cartes (PiegesController) : barils, lave, tremplins, passages, train, courant qui saute.
-- Mêmes règles que ceux du combat : petits, fins, un éclat très bref puis une forme nette. Les recettes viennent d'EffetsController.

local Appareil = require(script.Parent.Appareil)
local EffetsController = require(script.Parent.EffetsController)
local SonController = require(script.Parent.SonController)
local O = EffetsController.Outils

local EffetsCarte = {}

local HAUT = Vector3.new(0, 1, 0)
local LEGER = Appareil.leger()
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local ORANGE = Color3.fromRGB(255, 140, 40)
local FEU = Color3.fromRGB(255, 96, 24)
local VIF = Color3.fromRGB(255, 244, 220)

-- La mèche d'un baril : un jet d'étincelles, le temps qu'il saute.
function EffetsCarte.meche(position: Vector3)
	local p = O.support(position + HAUT * 4.6, 0.8)
	O.eclat(p, 4, VIF, 0.12)
	O.eclair(p, 16, 0.3)
	O.etincelles(p, if LEGER then 10 else 24, ORANGE, 40)
	SonController.jouer("Meche", p)
end

-- Un baril explose : un éclair, une boule de feu qui monte, un anneau à la taille du souffle, des bouts de tôle.
function EffetsCarte.baril(position: Vector3, rayon: number)
	local p = O.support(position + HAUT * 2.4, 5)
	O.eclair(p, 48, 0.35)
	O.eclat(p, 24, VIF, 0.1)
	O.eclat(p, 16, ORANGE, 0.3)
	O.feu(p, if LEGER then 5 else 9, 15, 0.9, 20)
	O.anneau(position + HAUT * 0.6, HAUT, rayon * 2, 0.45, ORANGE, "Souffle", true)
	O.etincelles(p, if LEGER then 24 else 64)
	O.braises(p, if LEGER then 12 else 34, FEU)
	O.eclats(position + HAUT * 2, HAUT, if LEGER then 4 else 9)
	O.dome(position + HAUT, rayon * 0.85, FEU, 0.45)
	O.gerbe(position, 10, 1.4, FEU)
	O.secousse(position, 1.3)
	SonController.jouer("Baril", p)
	task.delay(0.12, function()
		local fumee = O.volutes(Color3.fromRGB(48, 46, 50), 13)
		fumee.Vie = { 1.6, 2.8 }
		fumee.Vitesse = { 6, 15 }
		O.emetteur(p, fumee):Emit(if LEGER then 4 else 9)
	end)
	local param = RaycastParams.new()
	param.FilterType = Enum.RaycastFilterType.Include
	param.FilterDescendantsInstances = { workspace:FindFirstChild("Arene") :: Instance }
	local touche = workspace:Raycast(position + HAUT * 2, -HAUT * 8, param)
	if touche then
		O.cratere(touche.Position, touche.Normal, 6.5, touche.Instance :: BasePart)
	end
end

-- Lancé par un tremplin : l'anneau se détend, un jet d'air le suit.
function EffetsCarte.tremplin(position: Vector3, couleur: Color3)
	local p = O.support(position + HAUT * 0.6, 1.6)
	O.eclair(p, 26, 0.25, couleur)
	O.eclat(p, 8, couleur, 0.14)
	for i, part in { 1, 0.66 } do
		task.delay((i - 1) * 0.08, function()
			O.anneau(position + HAUT * (0.5 + (i - 1) * 3), HAUT, 17 * part, 0.4, couleur, "Souffle")
		end)
	end
	O.colonne(position, 26, 7, couleur, 0.45)
	SonController.jouer("Tremplin", p)
end

export type Brulure = { Support: BasePart, Jets: { ParticleEmitter }, Son: SonController.Boucle, Lampe: PointLight }
-- Ce robot a les pattes dans la lave : flammes, gouttes de métal et fumée, tant que ça dure.
function EffetsCarte.brulure(): Brulure
	local p = O.support(Vector3.zero, math.huge)
	p.Size = Vector3.new(6, 0.2, 6)
	local jets = {
		O.emetteur(p, { Texture = "Feu", Anime = true, Couleur = ColorSequence.new(VIF, FEU), Taille = { 1.6, 2.6, 1.4 }, Transparence = { 0.1, 0.3, 1 }, Vie = { 0.35, 0.6 }, Vitesse = { 3, 7 }, Angle = 20, Tourne = 40, Debit = if LEGER then 9 else 20 }),
		O.emetteur(p, { Texture = "Trait", Couleur = ColorSequence.new(VIF, FEU), Taille = { 0.4, 0.08 }, Transparence = { 0, 0.4 }, Vie = { 0.3, 0.7 }, Vitesse = { 12, 24 }, Angle = 55, Pesanteur = -50, Sens = Enum.ParticleOrientation.VelocityParallel, Debit = if LEGER then 14 else 36 }),
	}
	local x = O.volutes(Color3.fromRGB(50, 46, 48), 4)
	x.Debit = if LEGER then 3 else 7
	x.Vie = { 0.9, 1.6 }
	x.Vitesse = { 6, 11 }
	table.insert(jets, O.emetteur(p, x))
	local lampe = Instance.new("PointLight")
	lampe.Color, lampe.Range, lampe.Brightness = FEU, 16, 2.4
	lampe.Parent = p
	for _, e in jets do
		e.Enabled = true
	end
	local son = SonController.boucle("Lave", p)
	SonController.doser(son, 1)
	SonController.jouer("LaveMord", p)
	return { Support = p, Jets = jets, Son = son, Lampe = lampe }
end

function EffetsCarte.eteindre(b: Brulure)
	for _, e in b.Jets do
		e.Enabled = false
	end
	SonController.doser(b.Son, 0)
	b.Lampe:Destroy()
	task.delay(1.8, function()
		b.Support:Destroy()
	end)
end

-- Quelqu'un entre dans un passage, ou en ressort : la déchirure s'ouvre et se referme.
function EffetsCarte.passage(cadre: CFrame, couleur: Color3)
	local place = (cadre * CFrame.new(0, 4.4, -0.6)).Position
	local p = O.support(place, 1.4)
	O.eclair(p, 22, 0.25, couleur)
	O.eclat(p, 9, couleur, 0.16)
	O.anneau(place, cadre.LookVector, 16, 0.35, couleur, "Souffle")
	O.crepiter(place, 5, 0.35, couleur)
	SonController.jouer("Passage", p)
end

-- Un tube reçoit le courant, ou le perd.
function EffetsCarte.gresiller(position: Vector3)
	local p = O.support(position, 1.2)
	O.etincelles(p, if LEGER then 6 else 14, Color3.fromRGB(214, 232, 255), 80)
end

-- Le train vient de cogner un robot.
function EffetsCarte.train(position: Vector3)
	local p = O.support(position + HAUT * 3, 2)
	O.eclair(p, 34, 0.25)
	O.eclat(p, 13, VIF, 0.12)
	O.anneau(position + HAUT * 3, HAUT, 22, 0.35, ORANGE, "Souffle")
	O.etincelles(p, if LEGER then 26 else 70)
	O.eclats(position + HAUT * 3, HAUT, if LEGER then 3 else 8)
	O.secousse(position, 1.8)
	SonController.jouer("TrainCogne", p)
end

return EffetsCarte
