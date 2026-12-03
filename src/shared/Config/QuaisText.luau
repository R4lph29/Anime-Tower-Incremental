--!strict
-- Every text of the Quais interface, in one table: room names, button and
-- tree node names and descriptions, chest item and title names, effect labels,
-- state labels and the patterns QuaisView fills in (string.format, %s / %d).
-- Pure data; QuaisView reads it, the GUI shows what QuaisView returns.
-- The game is going to English: everything of the Smugglers' Den (the Chests
-- floor of zone 1) is in English already, the other texts are still French.

local QuaisText = {
	-- the same names as on the floors and prompts (QuaisWorldLayout.names)
	rooms = {
		registre = "Le Registre",
		den = "Smugglers' Den",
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
		depart_argent = { name = "Start", description = "Money x%s" },
		plus_argent_2 = { name = "More Money", description = "Money x%s" },
		plus_argent_3 = { name = "Big Money", description = "Money x%s" },
		plus_argent_4 = { name = "Rich Money", description = "Money x%s" },
		plus_argent_5 = { name = "Huge Money", description = "Money x%s" },
		plus_argent_6 = { name = "Endless Money", description = "Money x%s" },
		titres_chance_1 = { name = "Lucky Roll", description = "Title rolls x%s luckier" },
		titres_chance_2 = { name = "Lucky Roll II", description = "Title rolls x%s luckier" },
		titres_chance_3 = { name = "Lucky Roll III", description = "Title rolls x%s luckier" },
		titres_chance_4 = { name = "Lucky Roll IV", description = "Title rolls x%s luckier" },
		plus_coffres_1 = { name = "Strike Speed", description = "You hit the chest x%s faster" },
		vitesse_coffres_2 = {
			name = "Strike Speed II",
			description = "You hit the chest x%s faster",
		},
		vitesse_coffres_3 = {
			name = "Strike Speed III",
			description = "You hit the chest x%s faster",
		},
		vitesse_coffres_4 = {
			name = "Strike Speed IV",
			description = "You hit the chest x%s faster",
		},
		chance_contrebande_1 = {
			name = "Strike Luck",
			description = "Rare chest items x%s more often",
		},
		chance_contrebande_2 = {
			name = "Strike Luck II",
			description = "Rare chest items x%s more often",
		},
		chance_contrebande_3 = {
			name = "Strike Luck III",
			description = "Rare chest items x%s more often",
		},
		chance_contrebande_4 = {
			name = "Strike Luck IV",
			description = "Rare chest items x%s more often",
		},
		plus_caisses_1 = { name = "More Crates", description = "+%s crates on the ground" },
		plus_caisses_2 = { name = "More Crates II", description = "+%s crates on the ground" },
		plus_caisses_3 = { name = "More Crates III", description = "+%s crates on the ground" },
		portee_ramassage_1 = {
			name = "Pickup Reach",
			description = "Pick crates up +%s studs farther",
		},
		portee_ramassage_2 = {
			name = "Pickup Reach II",
			description = "Pick crates up +%s studs farther",
		},
		portee_ramassage_3 = {
			name = "Pickup Reach III",
			description = "Pick crates up +%s studs farther",
		},
		caisses_dorees_1 = { name = "Golden Crates", description = "%s %% of crates are golden" },
		caisses_dorees_2 = {
			name = "Golden Crates II",
			description = "+%s %% of crates are golden",
		},
		caisses_dorees_3 = {
			name = "Golden Crates III",
			description = "+%s %% of crates are golden",
		},
		jetons_plus_1 = { name = "More Jetons", description = "Jetons x%s" },
		jetons_plus_2 = { name = "More Jetons II", description = "Jetons x%s" },
		jetons_plus_3 = { name = "More Jetons III", description = "Jetons x%s" },
	},

	currencies = {
		argent = "money",
		jetons = "jetons",
	},

	-- the chest items of zone 1 (the Smugglers' Den), by id (QuaisTuning.SmugglersDen.items)
	chestItems = {
		nail = "Bent Nail",
		rope = "Frayed Rope",
		salt = "Salt Crystal",
		hook = "Rusty Hook",
		compass = "Cracked Compass",
		spyglass = "Brass Spyglass",
		spice = "Spice Tin",
		ring = "Captain's Ring",
		map = "Treasure Map",
		pearl = "Midnight Pearl",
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
		chestIndex = "Chest Index", -- the title of the index window (as ui.chests.index)
		boss = "Capitaine Ronce",
	},

	teleport = {
		door = "Porte à acheter : %s",
		freeDoor = "gratuite",
		steps = "Marches manquantes",
		percent = "%s %% terminé", -- "40 % terminé"
	},

	titlesView = {
		effect = "%s x%s",
		odds = "1 sur %s", -- the odds of a title
	},

	boss = {
		ready = "Prêt au combat",
		fighting = "Combat en cours : %d vie(s)",
		restart = "Nouvel essai dans %d s",
		defeated = "Capitaine Ronce est vaincu",
	},

	tree = {
		buy = "Buy · %s",
		owned = "Owned",
		locked = "Locked",
		poor = "Not enough",
	},

	notices = {
		title = "Nouveau titre : %s",
		boss_won = "Capitaine Ronce est vaincu !",
		boss_lost = "Combat perdu",
		refused = "Indisponible",
	},

	-- the roulette controls of the titres (QuaisView.roulette)
	roulette = {
		auto = "Tirage auto : %s",
		cooldown = "Prochain tirage dans %s s",
		ready = "Tirage prêt",
		price = "%s %s",
	},

	-- the refusal reasons of the QuaisService methods
	-- (docs/quais-client-contract.md), shown in the toast (QuaisView.refusal)
	reasons = {
		rate_limited = "Trop de demandes",
		bad_request = "Demande invalide",
		too_far = "Trop loin",
		error = "Indisponible",
		timeout = "Le serveur ne répond pas",
		max_level = "Niveau maximum atteint",
		not_enough_money = "Pas assez d'argent",
		not_enough_jetons = "Pas assez de jetons",
		locked = "Verrouillé",
		wrong_room = "Pas dans la bonne salle",
		stale_level = "Déjà acheté",
		already_owned = "Déjà acheté",
		no_crate = "Caisse déjà ramassée",
		cooldown = "Pas encore prêt",
		not_owned = "Titre pas encore tiré",
		already_equipped = "Déjà équipé",
		full = "Deux titres sont déjà équipés",
		not_equipped = "Ce titre n'est pas équipé",
		defeated = "Capitaine Ronce est déjà vaincu",
		fighting = "Un combat est en cours",
		not_fighting = "Aucun combat en cours",
		no_character = "Personnage introuvable",
	},

	-- the fixed words of the interface (buttons, headers, empty states)
	ui = {
		jetons = "Jetons : %s  %s",
		titles = "Titres",
		index = "Index",
		treeButton = "Tree", -- the label of the left menu button
		treeTitle = "Skill Tree", -- the title of the tree window
		treeOpen = "Open", -- the prompt in the arbre room
		treeStates = {
			owned = "Owned",
			buy = "Click to buy",
			poor = "Not enough",
			locked = "Locked: buy a linked node first",
		},
		treeMoney = "money", -- after the amount, in the tree window
		treeJetons = "jetons",
		treePrice = "Price: %s %s", -- "Price: 450 jetons"
		teleport = "Téléportation",
		teleportShort = "Téléport", -- the label of the left menu button
		maxed = "AU MAXIMUM", -- the buy button of a button at its max level
		buy = "Acheter", -- the green button of a column (its price is written above)
		maximum = "Maximum", -- the gold button: as many levels as the money pays
		buyMax = "MAX", -- the button that buys as many levels as the money pays
		effectChange = "%s » %s", -- a button's effect now » after the next level
		seconds = "%s s",
		jetonsEach = "%s jetons",
		multiplier = "x%s",
		alert = "!",
		close = "X",
		locked = "Verrouillé", -- the red tag on a door's price plate
		-- the line under a door's price (QuaisView.doorLook)
		doorBuy = "Avance pour acheter",
		doorPoor = "Pas assez d'argent",
		doorStep = "Encore 1 marche",
		doorSteps = "Encore %s marches",
		roll = "Lancer",
		equip = "Équiper",
		unequip = "Retirer",
		notOwned = "Pas encore tiré",
		slots = "%s emplacements · %s équipé(s)",
		noTitle = "Aucun titre tiré pour l'instant",
		start = "Combattre",
		hit = "Frapper",
		lives = "Vies : %s",
		waiting = "Connexion au serveur...",
		price = "%s %s",
		-- the Chests floors: the board on the wall of one and its index (left menu)
		chests = {
			-- the title of each Chests floor, "[floor] Chests", by ChestsDef id
			names = { quais = "Smuggler Chests" },
			subtitle = "Chests", -- the mechanic, under the name of the floor
			chest = "Smuggler's Chest", -- the floating chest the hammer hits
			title = "Smuggler's Loot", -- the title of the loot board
			strikes = "%s chests broken", -- "5.2K chests broken"
			moneyPerStrike = "%s money per hit", -- "1.2K money per hit"
			odds = "1/%s", -- "1/20", "1/1K", "1/1M"
			common = "Common", -- the odds of the item found at every hit
			progress = "%s/%s", -- "7/30"
			maxed = "MAX",
			maxedProgress = "MAX %s/%s", -- the bar of an index card at its cap
			shiny = "Shiny %s/%s",
			shinyFind = "Shiny %s", -- the name of a shiny find, in its toast
			-- the bonus page of the den (QuaisView.denBonuses)
			bonuses = {
				title = "Bonuses",
				finds = "Chest finds",
				tree = "Skill tree",
				luck = "Luck",
				jetons = "Jetons",
				money = "Money",
				speed = "Strike speed",
				value = "x%s", -- "x1.5"
				footer = "From chest finds and the skill tree",
			},
			findCount = "+%d", -- the number received, in a find toast
			findTotal = "x%s", -- the total now owned, in a find toast
			bonus = "%s x%s", -- "Money x1.5"
			separator = " · ", -- between the bonuses of one item
			hidden = "???", -- an item never found
			index = "Chest Index",
			found = "%s / %s items found",
			currencies = { money = "Money", jetons = "Tokens", luck = "Luck" },
		},
	},
}

return QuaisText
