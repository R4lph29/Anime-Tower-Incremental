--!strict
-- Every text of the Quais interface, in one table: room names, button and
-- tree node names and descriptions, chest item and title names, effect labels,
-- state labels and the patterns QuaisView fills in (string.format, %s / %d).
-- Pure data; QuaisView reads it, the GUI shows what QuaisView returns.
-- Everything the player reads is English.

local QuaisText = {
	-- the same names as on the floors and prompts (QuaisWorldLayout.names)
	rooms = {
		registre = "The Ledger",
		den = "Smugglers' Den",
		caisses = "The Crates",
		arbre = "Skill Tree",
		titres = "Titles",
		boss = "The Boss",
	},

	-- the guide sign of each room (QuaisGuideController): a title and three
	-- numbered lines saying what to do, by room id
	guides = {
		registre = {
			title = "Ledger",
			lines = {
				"Stand in the Ledger and your money grows by itself.",
				"Spend it on Yield, Frequency and Speed on the sign.",
				"Climb the stairs: every door you open leads to a new game.",
			},
		},
		den = {
			title = "Smuggler's Chest",
			lines = {
				"Stand in the square and you hit the chest on your own.",
				"Each chest can drop rare items that boost your money.",
				"The loot page shows what you found, the bonus page what it gives.",
			},
		},
		caisses = {
			title = "Crate Pier",
			lines = {
				"Crates show up on the pier: run over them to pick them up.",
				"Each crate gives jetons, and golden crates give more.",
				"Spend jetons on Crate Value, Spawn and the skill tree.",
			},
		},
		arbre = {
			title = "Skill Tree",
			lines = {
				"Walk onto a plate next to one you own to buy it.",
				"Each plate costs money or jetons, one currency per plate.",
				"The branches boost your chests, your money and your crates.",
			},
		},
		titres = {
			title = "Titles",
			lines = {
				"Stand in the circle to roll a random title. Each roll costs money.",
				"Rarer titles give bigger boosts. You keep them when you rebirth.",
				"Equip your best titles from the Titles window to get their bonus.",
			},
		},
		boss = {
			title = "Boss Arena",
			lines = {
				"Captain Bramble guards the way up: start the fight when you are ready.",
				"Hit him as often as you can. He hits back and you have three lives.",
				"Beat him to open the rebirth door.",
			},
		},
	},

	buttons = {
		rendement = { name = "Yield", description = "Every Ledger payout is bigger" },
		frequence = {
			name = "Frequency",
			description = "Ledger payouts come more often",
		},
		vitesse = { name = "Speed", description = "You walk faster (x2 at most)" },
		valeur = { name = "Crate Value", description = "More jetons per crate" },
		apparition = { name = "Spawn", description = "Crates show up faster" },
		boost = { name = "Money Boost", description = "Multiplies all your money" },
		titresChance = { name = "Luck", description = "Rare titles come up more often" },
		titresVitesse = {
			name = "Roll Speed",
			description = "The roulette spins faster",
		},
	},

	-- tree nodes of ArbreLayout; %s in a description is the node's effect value
	-- (a share such as goldenShare is shown in percent)
	nodes = {
		depart_argent = { name = "Start", description = "Money x%s" },
		chance_contrebande_1 = {
			name = "Strike Luck",
			description = "Rare chest items x%s more often",
		},
		coffres_argent_1 = { name = "Quick Hands", description = "You hit the chest x%s faster" },
		plus_coffres_1 = { name = "Strike Speed", description = "You hit the chest x%s faster" },
		argent_jetons_1 = { name = "Money Boost", description = "Money x%s" },
		plus_argent_2 = { name = "More Money", description = "Money x%s" },
		argent_jetons_2 = { name = "Money Boost II", description = "Money x%s" },
		plus_caisses_1 = { name = "More Crates", description = "+%s crates on the ground" },
		caisses_argent_1 = { name = "Crate Pile", description = "+%s crate on the ground" },
		portee_ramassage_1 = {
			name = "Pickup Reach",
			description = "Pick crates up +%s studs farther",
		},
		caisses_argent_2 = { name = "Long Arms", description = "Pick crates up +%s stud farther" },
		caisses_dorees_1 = { name = "Golden Crates", description = "%s %% of crates are golden" },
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
		arrimeur = "Stevedore",
		calfat = "Caulker",
		maitre_de_quai = "Quay Master",
		capitaine_de_port = "Harbor Captain",
		amiral_des_marees = "Tide Admiral",
	},

	-- effect labels: "Money x1.1"
	effects = {
		moneyMult = "Money",
		jetonsMult = "Jetons",
		pickupSpeedMult = "Pickup speed",
	},

	-- the state of a panel row
	states = {
		buy = "Buy",
		maxed = "MAX",
		poor = "Not enough",
		locked = "Locked",
		info = "",
	},

	hud = {
		perSecond = "+%s/s", -- money or jetons per second
		stairs = "Step %s / %s",
		nextRoomSteps = "%s: %s more steps",
		nextRoomStep = "%s: 1 more step",
		nextRoomDoor = "%s: buy the door",
	},

	panel = {
		walking = "On the way",
		level = "%s/%s",
		roulette = "Roulette",
		rouletteDetail = "Luck x%s · one roll every %s s · auto roll: %s",
		autoOn = "on",
		autoOff = "off",
		chestIndex = "Chest Index", -- the title of the index window (as ui.chests.index)
		boss = "Captain Bramble",
	},

	teleport = {
		door = "Door to buy: %s",
		freeDoor = "free",
		steps = "Steps missing",
		percent = "%s %% done", -- "40 % done"
	},

	titlesView = {
		effect = "%s x%s",
		odds = "1 in %s", -- the odds of a title
	},

	boss = {
		ready = "Ready to fight",
		fighting = "Fighting: %d lives",
		restart = "Try again in %d s",
		defeated = "Captain Bramble is defeated",
	},

	tree = {
		buy = "Buy · %s",
		owned = "Owned",
		locked = "Locked",
		poor = "Not enough",
	},

	notices = {
		title = "New title: %s",
		boss_won = "Captain Bramble is defeated!",
		boss_lost = "Fight lost",
		refused = "Unavailable",
	},

	-- the Studio-only dev panel (QuaisDevController), never shown on a live server
	dev = {
		button = "DEV",
		money = "+1T",
		unlock = "Unlock all",
		boss = "Beat boss",
		speedOff = "Speed x3",
		speedOn = "Speed x3: on",
	},

	-- the rebirth: the door behind the boss, the panel on its sign, the confirmation
	-- window, the small HUD line (QuaisView.rebirth*, QuaisView.hud), English
	rebirth = {
		title = "Rebirth",
		count = "Rebirths: %s",
		multiplier = "Money x%s -> x%s",
		resets = "Resets: stairs, money, jetons, upgrades, tree, doors",
		stays = "Stays: titles, chest finds, rebirths",
		price = "Price: %s money",
		button = "Rebirth",
		cancel = "Cancel",
		doorPrice = "%s money",
		hud = "Rebirth %s · Money x%s",
		confirmTitle = "Rebirth?",
		confirmPrice = "You pay %s money.",
		confirmGain = "Money x%s -> x%s for good.",
		confirmResets = "Stairs, money, jetons, upgrades, the skill tree and doors reset.",
		confirmStays = "Titles and chest finds stay.",
	},

	-- the titles index on the titres room's wall (QuaisView.titlesIndex), English
	titlesIndex = {
		title = "Titles Index",
		foundLine = "%d/%d found",
		odds = "1/%s",
		common = "Common",
		times = "x%s", -- times rolled
		found = "Found",
		notFound = "Not found",
	},

	-- the roll HUD of the titres room (QuaisReelController), English
	rollHud = {
		roll = "Roll",
		rolling = "Rolling...",
		auto = "Auto: %s",
		autoOn = "On",
		autoOff = "Off",
		footer = "%s per roll  -  %d title a roll",
		footerMany = "%s per roll  -  %d titles a roll",
		none = "None yet",
		autoLine = "Title: %s", -- the feed line of an auto-roll win
	},

	-- the title reel cards (QuaisView.reel), English
	reel = {
		title = "Title Roll",
		open = "Roll",
		roll = "Roll",
		rolling = "Rolling...",
		auto = "Auto roll: %s",
		autoOn = "on",
		autoOff = "off",
		price = "%s %s",
		hint = "Roll in the Titles room",
		won = "You won",
		autoLine = "Title: %s", -- the feed line of an auto-roll win
		odds = "1 in %s",
		noEffect = "No effect yet",
		effect = "%s x%s",
		effects = {
			moneyMult = "Money",
			jetonsMult = "Jetons",
			pickupSpeedMult = "Pickup speed",
		},
		pointer = "v",
	},

	-- the roulette controls of the titres (QuaisView.roulette)
	roulette = {
		auto = "Auto roll: %s",
		cooldown = "Next roll in %s s",
		ready = "Roll ready",
		price = "%s %s",
	},

	-- the refusal reasons of the QuaisService methods
	-- (docs/quais-client-contract.md), shown in the toast (QuaisView.refusal)
	reasons = {
		rate_limited = "Too many requests",
		bad_request = "Invalid request",
		too_far = "Too far",
		error = "Unavailable",
		timeout = "The server is not answering",
		max_level = "Maximum level reached",
		not_enough_money = "Not enough money",
		not_enough_jetons = "Not enough jetons",
		locked = "Locked",
		wrong_room = "Not in the right room",
		stale_level = "Already bought",
		already_owned = "Already bought",
		no_crate = "Crate already picked up",
		cooldown = "Not ready yet",
		not_owned = "Title not rolled yet",
		already_equipped = "Already equipped",
		full = "Two titles are already equipped",
		not_equipped = "This title is not equipped",
		defeated = "Captain Bramble is already defeated",
		boss = "Defeat Captain Bramble first", -- a rebirth before the boss of this run
		fighting = "A fight is under way",
		not_fighting = "No fight under way",
		no_character = "Character not found",
	},

	-- the fixed words of the interface (buttons, headers, empty states)
	ui = {
		jetons = "Jetons: %s  %s",
		titles = "Titles",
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
		teleport = "Teleport",
		teleportShort = "Teleport", -- the label of the left menu button
		maxed = "MAXED", -- the buy button of a button at its max level
		buy = "Buy", -- the green button of a column (its price is written above)
		maximum = "Maximum", -- the gold button: as many levels as the money pays
		buyMax = "MAX", -- the button that buys as many levels as the money pays
		effectChange = "%s » %s", -- a button's effect now » after the next level
		seconds = "%s s",
		jetonsEach = "%s jetons",
		multiplier = "x%s",
		alert = "!",
		close = "X",
		locked = "Locked", -- the red tag on a door's price plate
		-- the line under a door's price (QuaisView.doorLook)
		doorBuy = "Walk up to buy",
		doorPoor = "Not enough money",
		doorStep = "1 more step",
		doorSteps = "%s more steps",
		roll = "Roll",
		equip = "Equip",
		unequip = "Remove",
		notOwned = "Not rolled yet",
		slots = "%s slots · %s equipped",
		noTitle = "No title rolled yet",
		start = "Fight",
		hit = "Hit",
		lives = "Lives: %s",
		waiting = "Connecting to the server...",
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
