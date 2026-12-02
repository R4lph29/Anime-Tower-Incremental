--!strict
-- Every French text of the Quais interface, in one table: room names, button
-- and tree node names and descriptions, rarity and title names, effect labels,
-- state labels and the patterns QuaisView fills in (string.format, %s / %d).
-- Pure data; QuaisView reads it, the GUI shows what QuaisView returns.

local QuaisText = {
	-- the same names as on the floors and prompts (QuaisWorldLayout.names)
	rooms = {
		registre = "Le Registre",
		cale = "La Cale",
		caisses = "Les Caisses",
		arbre = "L'Arbre",
		titres = "Les Titres",
		boss = "Le Boss",
	},

	buttons = {
		rendement = { name = "Rendement", description = "Chaque gain du Registre est plus gros" },
		frequence = {
			name = "Fréquence",
			description = "Les gains du Registre tombent plus souvent",
		},
		vitesse = { name = "Vitesse", description = "Tu marches plus vite (x2 au plus)" },
		valeur = { name = "Valeur des caisses", description = "Plus de jetons par caisse" },
		apparition = { name = "Apparition", description = "Les caisses arrivent plus vite" },
		boost = { name = "Boost d'argent", description = "Multiplie tout ton argent" },
		titresChance = { name = "Chance", description = "Les titres rares sortent plus souvent" },
		titresVitesse = {
			name = "Vitesse de roulement",
			description = "La roulette tourne plus vite",
		},
	},

	-- tree nodes of ArbreLayout; %s in a description is the node's effect value
	-- (a share such as goldenShare is shown in percent)
	nodes = {
		depart_argent = { name = "Départ", description = "Argent x%s" },
		plus_argent_2 = { name = "Plus d'argent", description = "Argent x%s" },
		plus_coffres_1 = { name = "Plus de coffres", description = "+%s coffre à la Cale" },
		chance_contrebande_1 = {
			name = "Chance de contrebande",
			description = "Contrebande rare x%s plus souvent",
		},
		plus_caisses_1 = { name = "Plus de caisses", description = "+%s caisses au sol" },
		portee_ramassage_1 = {
			name = "Portée de ramassage",
			description = "Ramassage +%s studs plus loin",
		},
		caisses_dorees_1 = { name = "Caisses dorées", description = "%s %% de caisses dorées" },
	},

	currencies = {
		argent = "argent",
		jetons = "jetons",
	},

	-- the contraband of the Cale, by rarity id (QuaisTuning.Cale.contraband)
	rarities = {
		commune = "Commune",
		rare = "Rare",
		epique = "Épique",
		legendaire = "Légendaire",
	},

	-- titles of the roulette (QuaisTuning.Titres.list)
	titles = {
		docker = "Docker",
		arrimeur = "Arrimeur",
		calfat = "Calfat",
		maitre_de_quai = "Maître de quai",
		capitaine_de_port = "Capitaine de port",
		amiral_des_marees = "Amiral des marées",
	},

	-- effect labels: "Argent x1.1"
	effects = {
		moneyMult = "Argent",
		jetonsMult = "Jetons",
		pickupSpeedMult = "Vitesse de ramassage",
	},

	-- the state of a panel row
	states = {
		buy = "Acheter",
		maxed = "MAX",
		poor = "Pas assez",
		locked = "Verrouillé",
		info = "",
	},

	hud = {
		perSecond = "+%s/s", -- money or jetons per second
		stairs = "Marche %s / %s",
		nextRoomSteps = "%s : encore %s marches",
		nextRoomStep = "%s : encore 1 marche",
		nextRoomDoor = "%s : acheter la porte",
	},

	panel = {
		walking = "En chemin",
		level = "%s/%s",
		roulette = "Roulette",
		rouletteDetail = "Chance x%s · un tirage toutes les %s s · tirage auto : %s",
		autoOn = "activé",
		autoOff = "désactivé",
		caleChests = "Coffres",
		caleChestsDetail = "Un coffre s'ouvre tant que tu restes dans la salle",
		caleIncome = "Revenu ici",
		caleIndex = "Index de la Cale",
		caleIndexDetail = "%s / %s contrebandes trouvées",
		boss = "Capitaine Ronce",
	},

	teleport = {
		door = "Porte à acheter : %s",
		freeDoor = "gratuite",
		steps = "Marches manquantes",
	},

	cale = {
		odds = "1 sur %s",
		progress = "%s/%s",
		maxed = "MAX %s/%s",
		hidden = "???",
		-- "Argent : +12 % (+1 % par exemplaire)"
		buff = "Argent : +%s %% (+%s %% par exemplaire)",
		unknownBuff = "Buff : voir la Cale",
	},

	titlesView = {
		effect = "%s x%s",
	},

	boss = {
		ready = "Prêt au combat",
		fighting = "Combat en cours : %d vie(s)",
		restart = "Nouvel essai dans %d s",
		defeated = "Capitaine Ronce est vaincu",
	},

	tree = {
		buy = "Acheter · %s",
		owned = "Déjà acheté",
		locked = "Verrouillé",
		poor = "Pas assez",
	},

	notices = {
		title = "Nouveau titre : %s",
		boss_won = "Capitaine Ronce est vaincu !",
		boss_lost = "Combat perdu",
		refused = "Indisponible",
	},
}

return QuaisText
