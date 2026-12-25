--!strict
-- Ce que l'écran d'un joueur doit dire d'une partie, d'après sa fiche (voir PartieService). Aucun objet ici : testé avec de vraies parties.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modes = require(ReplicatedStorage.Shared.Modes)

export type Camp = "Moi" | "Eux" | "Neutre"
export type Case = { Titre: string, Valeur: string, Part: number, Camp: Camp }
export type Vue = {
	Mode: Modes.Mode,
	Etat: string,
	Gauche: Case?,
	Droite: Case?,
	Milieu: string,
	Sous: string, -- petit texte sous le milieu
	Alerte: boolean, -- le milieu bat en rouge
	Grand: string?, -- au centre de l'écran
	Petit: string?, -- dessous
	Ton: Camp, -- couleur du grand texte
	Boss: { Robot: string, Titre: string, Camp: Camp }?, -- le géant : sa vie se montre sous les scores (PartieController)
}

local PartieVue = {}

local function duree(s: number): string
	local n = math.max(math.ceil(s), 0)
	return `{n // 60}:{string.format("%02d", n % 60)}`
end

-- `string.upper` ne connaît pas les accents.
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["ç"] = "Ç", ["î"] = "Î", ["ô"] = "Ô", ["û"] = "Û" }
function PartieVue.majuscules(x: any): string
	return (string.upper(tostring(x or "")):gsub("[\194-\244][\128-\191]+", ACCENTS :: any))
end
local majuscules = PartieVue.majuscules

local function rang(n: number): string
	return if n == 1 then "1er" else `{n}e`
end

-- Ce qui attend quelqu'un qui arriverait maintenant dans cette partie.
function PartieVue.arrivee(mode: Modes.Mode, fiche: { [string]: any }): Modes.Arrivee
	local a: any = fiche
	return Modes.arrivee(mode, a.Etat or "Attente", a.Joueurs or 0, a.Niveau or 0)
end

-- Il regarde, mais une place l'attend : en survie, même détruit, on revient à la vague suivante.
function PartieVue.attend(mode: Modes.Mode, fiche: { [string]: any }, id: number): boolean
	local dedans = fiche[Modes.cle("Camp", id)] ~= nil
	return if dedans then mode.Cle == "Survie" else PartieVue.arrivee(mode, fiche) == "Bientot"
end

-- `a` : attributs de la fiche. `id` : ce joueur. `t` : heure du serveur. nil : rien ne se joue.
function PartieVue.lire(fiche: { [string]: any }, id: number, t: number): Vue?
	local a: any = fiche
	local mode = Modes.ParCle[a.Mode or ""]
	if not mode or not a.Etat then
		return nil
	end
	local cle, etat = mode.Cle, a.Etat
	local reste = (a.Fin or t) - t
	local joue = a[Modes.cle("Camp", id)] ~= nil -- sinon il regarde
	local moi = if a[Modes.cle("Camp", id)] == 2 then 2 else 1
	local v: Vue = { Mode = mode, Etat = etat, Gauche = nil, Droite = nil, Milieu = majuscules(mode.Nom), Sous = "", Alerte = false, Grand = nil, Petit = nil, Ton = "Neutre", Boss = nil }
	local geant = cle == "Boss" and joue and moi == 2
	if etat == "Attente" then
		v.Sous = if a.Manque then "il manque un joueur" elseif reste > 0 then `commence dans {math.ceil(reste)} s` else "les robots entrent"
		v.Petit = if a.Manque then "Personne en face pour l'instant. Pour jouer seul, vote pour des robots IA." else nil
		return v
	end

	-- Les scores
	local depuis = t - (a.Depuis or t)
	local points = (a[Modes.cle("Points", id)] or 0) :: number
	if cle == "Royale" then
		v.Gauche = { Titre = "EN VIE", Valeur = tostring(a.Vivants), Part = a.Vivants / math.max(a.Total, 1), Camp = "Neutre" }
		v.Droite = if joue then { Titre = "DÉTRUITS", Valeur = tostring(points), Part = 0, Camp = "Moi" } else nil
	elseif cle == "Survie" then
		v.Gauche = { Titre = "VAGUE", Valeur = `{a.Manche}/{mode.But}`, Part = a.Manche / mode.But, Camp = "Moi" }
		v.Droite = { Titre = "ROBOTS", Valeur = tostring(a.Vivants), Part = 0, Camp = "Eux" }
	elseif cle == "Boss" then
		-- Ce que le géant a détruit, et ce qui tient encore debout en face.
		local fait, faut = a.Score2 or 0, a.But or mode.But
		local eux: Camp = if geant then "Eux" else "Moi"
		v.Gauche = { Titre = "DÉTRUITS", Valeur = `{fait}/{faut}`, Part = math.min(fait / math.max(faut, 1), 1), Camp = if geant then "Moi" else "Eux" }
		v.Droite = { Titre = if geant then "EN FACE" else "DEBOUT", Valeur = tostring(a.Debout or 0), Part = 0, Camp = eux }
		if a.Boss and etat ~= "Fin" then
			v.Boss = { Robot = a.Boss, Titre = if geant then "TA VIE" else `BOSS · {majuscules(a.BossTitre)}`, Camp = if geant then "Moi" else "Eux" }
		end
	elseif cle == "Chacun" then
		local premier = a.PremierPoints or 0
		v.Gauche = if joue then { Titre = "TOI", Valeur = tostring(points), Part = points / mode.But, Camp = "Moi" } else nil
		v.Droite = { Titre = if a.Premier then majuscules(a.Premier) else "PREMIER", Valeur = tostring(premier), Part = premier / mode.But, Camp = "Eux" }
	else
		local noms = if cle == "Duel" then { a.Titre1 or "", a.Titre2 or "" } else { "BLEUS", "ROUGES" }
		if joue then
			noms[moi] = if cle == "Duel" then "TOI" else "NOUS"
			noms[3 - moi] = if cle == "Duel" then noms[3 - moi] else "EUX"
		end
		local function case(camp: number): Case
			local score = (a[`Score{camp}`] or 0) :: number
			return { Titre = majuscules(noms[camp]), Valeur = tostring(score), Part = math.min(score / mode.But, 1), Camp = if camp == moi then "Moi" else "Eux" }
		end
		v.Gauche, v.Droite = case(moi), case(3 - moi)
	end

	-- Le milieu
	if etat == "Compte" or etat == "Jeu" then
		local ici = if etat == "Jeu" then depuis else 0
		if cle == "Royale" then
			local part, _, avant = Modes.zone(ici)
			v.Milieu = if avant > 0 then duree(avant) else "ZONE"
			v.Sous = if avant > 0 then "avant la zone" elseif part > 0 then "elle se referme !" else "fermée !"
			v.Alerte = etat == "Jeu" and avant < 5
		elseif mode.Duree then
			local fin = mode.Duree - ici
			v.Milieu = duree(fin)
			v.Alerte = fin < 10
			if cle == "Duel" then
				v.Sous = `manche {a.Manche}`
			elseif cle == "Boss" then
				v.Sous = if geant then `détruis {a.But or mode.But} robots` else "détruisez le boss"
			elseif cle == "Roi" then
				local tient = a.Tient or 0
				v.Sous = if tient == 3 then "zone disputée" elseif tient == 0 then "zone libre" elseif tient == moi then (if joue then "on la tient !" else "aux bleus") else (if joue then "ils la tiennent !" else "aux rouges")
			else
				v.Sous = `premier à {mode.But}`
			end
		end
	end

	if etat == "Jeu" and a.Manque then
		v.Sous, v.Alerte = "plus d'adversaire", true
	end

	-- Le centre
	if etat == "Compte" then
		v.Grand = if reste <= 3 then tostring(math.max(math.ceil(reste), 1)) else majuscules(mode.Nom)
		v.Petit = if a.Manche > 1 then `Manche {a.Manche}` else mode.Texte
		if geant then
			v.Grand = if reste <= 3 then v.Grand else "TU ES LE BOSS"
			v.Ton = if reste <= 3 then "Neutre" else "Moi"
			v.Petit = `Détruis {a.But or mode.But} robots, ou tiens jusqu'à la fin du temps. Tu casses tout le décor, sauf le sol.`
		elseif cle == "Boss" then
			v.Petit = `{a.BossTitre or "Le boss"} est le robot géant. Détruisez-le avant la fin du temps !`
		end
	elseif etat == "Jeu" and a.Depuis and depuis < 0.9 and (cle ~= "Survie" or a.Manche == 1) then
		v.Grand = "COMBAT !"
	elseif etat == "Pause" then
		if cle == "Survie" then
			v.Grand, v.Ton = `VAGUE {a.Manche} TERMINÉE`, "Moi"
			v.Sous = `suivante dans {math.max(math.ceil(reste), 0)} s`
		else
			local gagne = tonumber(a.Gagnant or "")
			v.Sous = `manche {a.Manche + 1} dans {math.max(math.ceil(reste), 0)} s`
			v.Ton = if not gagne then "Neutre" elseif gagne == moi then "Moi" else "Eux"
			v.Grand = if not gagne then "MANCHE NULLE" elseif not joue then `MANCHE POUR {majuscules(a[`Titre{gagne}`])}` elseif gagne == moi then "MANCHE GAGNÉE" else "MANCHE PERDUE"
		end
	elseif etat == "Fin" then
		v.Sous = "terminé"
		local gagne = a.Gagnant or ""
		if cle == "Survie" then
			local tenues = if gagne == "1" then a.Manche else a.Manche - 1
			v.Ton = if gagne == "1" then "Moi" else "Eux"
			v.Grand = if gagne == "1" then "VICTOIRE" else "DÉFAITE"
			v.Petit = if tenues > 1 then `{tenues} vagues tenues` else `{tenues} vague tenue`
		elseif cle == "Boss" and gagne ~= "" then
			local bon = gagne == tostring(moi)
			local fini = (a.Score2 or 0) >= (a.But or mode.But)
			v.Ton = if bon then "Moi" else "Eux"
			v.Grand = if joue then (if bon then "VICTOIRE" else "DÉFAITE") elseif gagne == "1" then "LE BOSS A PERDU" else "LE BOSS GAGNE"
			v.Petit = if gagne == "1" then (if geant then "Ton robot géant est détruit" else "Le robot géant est détruit")
				elseif fini then (if geant then `Tu as détruit {a.Score2} robots` else `Il a détruit {a.Score2} robots`)
				elseif geant then "Tu as tenu jusqu'au bout"
				else "Il a tenu jusqu'au bout"
		elseif gagne == "" then
			v.Grand = "ÉGALITÉ"
		elseif mode.Equipes then
			local bon = gagne == tostring(moi)
			v.Ton = if bon then "Moi" else "Eux"
			v.Grand = if joue then (if bon then "VICTOIRE" else "DÉFAITE") elseif cle == "Duel" then `{majuscules(a.GagnantTitre)} GAGNE` elseif gagne == "1" then "LES BLEUS GAGNENT" else "LES ROUGES GAGNENT"
			v.Petit = if joue then `{(v.Gauche :: Case).Valeur} à {(v.Droite :: Case).Valeur}` else nil
		elseif gagne == `Robot_{id}` then
			v.Grand, v.Ton = "VICTOIRE", "Moi"
			v.Petit = if points == 0 then nil elseif points == 1 then "1 robot détruit" else `{points} robots détruits`
		else
			local place = a[Modes.cle("Rang", id)]
			v.Grand = if place then `{rang(place)} SUR {a.Total}` else `{majuscules(a.GagnantTitre)} GAGNE`
			v.Petit = if place then `{a.GagnantTitre or "?"} gagne la partie` else nil
			v.Ton = "Eux"
		end
	end
	return v
end

return PartieVue
