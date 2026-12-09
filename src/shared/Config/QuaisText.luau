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
		den = "The Smuggler's Chest",
		caisses = "The Crates",
		arbre = "Upgrade Tree",
		titres = "Titles",
		boss = "The Boss",
	},

	-- the zones' names in English, by WorldConfig zone id: the left tabs of
	-- the Titles and Teleport windows (rules 110, 111)
	zones = {
		quais = "The Docks",
		citernes = "Helion Sands",
	},

	-- the worlds' names in English, by WorldConfig world id: the left tabs of
	-- the Teleport window (rule 119)
	worlds = {
		world1 = "World 1",
	},

	-- the Titles, Index and Teleport windows (rules 110, 111, QuaisWindows)
	windows = {
		oneIn = "1 in %s", -- the odds on a card
		common = "Common", -- the odds of what every roll / hit gives
		unknown = "???", -- a title not rolled yet, a place not reached yet
		unfound = "?", -- a chest item never found
		titleBonus = "x%s %s", -- "x1.1 Money"
		itemBonus = "x%s %s", -- "x1.08 Money/s"
		itemCurrencies = { money = "Money/s", jetons = "Tokens", luck = "Luck" },
		count = "%s/%s", -- "3/30": held over the cap
		found = "%d/%d found", -- the Index's found box
		metres = "%s m", -- a place's height
		reach = "Reach %s m", -- a place not reached yet
		placeInfo = "%s · %s", -- "8 m · 40 % done": a place card with its picture
		go = "Go",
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
				"Spend jetons on Crate Value, Spawn and the upgrade tree.",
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
				"Step into the round arena and press Fight: the gates shut.",
				"Click to swing your sword, or hold. Each hit deals your money/s.",
				"Dodge the red zones (3 lives). Win the key of the rebirth door.",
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
		-- the chest room's 3 upgrades (rule 87)
		denLoot = { name = "More Loot", description = "More finds at each hit" },
		denSpeed = { name = "Faster Hits", description = "You hit the chest faster" },
		denLuck = { name = "Chest Luck", description = "Rare chest items come up more often" },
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
		cordier = "Rope Hand",
		mousse = "Cabin Boy",
		pecheur = "Net Caster",
		arrimeur = "Stevedore",
		sondeur = "Lead Line",
		calfat = "Caulker",
		maitre_de_quai = "Quay Master",
		pilote = "Harbor Pilot",
		capitaine_de_port = "Harbor Captain",
		gardien_du_phare = "Lamp Keeper",
		maitre_contrebandier = "Smuggler King",
		chasseur_de_kraken = "Kraken Hunter",
		amiral_des_marees = "Tide Admiral",
		souverain_des_mers = "Sea Sovereign",
		capitaine_fantome = "Ghost Captain",
		oracle_de_la_perle = "Pearl Oracle",
		leviathan_etoile = "Starlit Leviathan",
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
		ready = "Press Fight in the arena",
		fighting = "Fighting: %d lives",
		sword = "Sword", -- the sword given in the boss room (rule 76)
		defeated = "Captain Bramble is defeated",
		hp = "%s / %s", -- the health bar: hp left / max hp
		key = "Rebirth key", -- the key icon of the HUD (rule 67)
		damage = "-%s", -- a hit's number over him (rule 66)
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
		boost = "Boost x2", -- ServerBoostService:DevBoost, one boost in Studio
	},

	-- the server boost (rules 107 and 108, QuaisBoostController, ServerBoostService)
	boost = {
		soon = "Coming soon", -- the button while the product has no id yet
		timer = "x%s BOOST %s", -- "x2 BOOST 14:59"
		banner = "%s just boosted the whole server x%s!",
		boardTitle = "Top Boosters",
		boardMonth = "This month (%s)", -- "This month (2026-12)"
		boardEmpty = "No boosts yet this month. Be the first!",
		boardOne = "1 boost",
		boardMany = "%s boosts",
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
		doorKey = "Boss key", -- the shut rebirth door's plate: the key opens it, free (rule 67)
		hud = "Rebirth %s · Money x%s",
		confirmTitle = "Rebirth?",
		confirmPrice = "You pay %s money.",
		confirmGain = "Money x%s -> x%s for good.",
		confirmResets = "Stairs, money, jetons, upgrades, the upgrade tree and doors reset.",
		confirmStays = "Titles and chest finds stay.",
	},

	-- the recap board on the rebirth room's wall (rule 67, QuaisView.rebirthRecap):
	-- what a rebirth takes and what it gives; the numbers come from QuaisTuning
	recap = {
		title = "What a rebirth does",
		lostTitle = "You lose",
		-- four lines at most: the board has room for four (rule 85 merged
		-- money and steps to make room for the chest room)
		lost = {
			"Your money and stair steps",
			"Buttons and their levels",
			"Rooms, jetons and the tree",
			"Chest finds and chest upgrades",
		},
		gainedTitle = "You gain",
		money = "Money x%s for good",
		crates = "Crate value x%s", -- rule 88: on the value, never the count
		chestLuck = "Chest luck +%s%% each, up to x%s", -- the chest room's loot (rule 83)
		titles = "Your titles stay",
	},

	-- the sign on the shut doorway to the next zone's stairs (rule 67)
	nextZone = {
		soon = "Coming soon",
		price = "First step: %s money",
	},

	-- the titles index on the titres room's wall (QuaisView.titlesIndex), English
	titlesIndex = {
		title = "Titles Index",
		foundLine = "%d/%d found",
		odds = "1/%s",
		common = "Common",
		times = "x%s", -- times rolled
	},

	-- the roll HUD of the titres room (QuaisReelController), English
	rollHud = {
		scale = 0.7502, -- uniform scale for the Roll a Title HUD
		roll = "Roll",
		rolling = "Rolling...",
		auto = "Auto: %s",
		autoOn = "On",
		autoOff = "Off",
		footer = "%s per roll  -  %d title a roll",
		footerMany = "%s per roll  -  %d titles a roll",
		none = "None yet",
		autoLine = "Title: %s", -- the feed line of an auto-roll win
		-- the sign over the middle of the roll circle (rule 81)
		lastTitle = "Last title",
		lastRarity = "%s  -  %s", -- "Rare  -  1 in 600"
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
		common = "Common", -- the odds of the title found at every roll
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
		not_equipped = "This title is not equipped",
		defeated = "Captain Bramble is already defeated",
		boss = "Defeat Captain Bramble first", -- a rebirth before the boss of this run
		fighting = "A fight is under way",
		not_fighting = "No fight under way",
		no_character = "Character not found",
		zone_done = "Already done", -- this zone's rebirth is already made
		out_of_stock = "Out of stock",
		not_enough_relics = "Not enough relics",
		rebirth = "Rebirth first", -- the zone 2 tree opens after the first rebirth
	},

	-- the fixed words of the interface (buttons, headers, empty states)
	ui = {
		jetons = "Jetons: %s  %s",
		titles = "Titles",
		index = "Index",
		treeButton = "Tree", -- the label of the left menu button
		treeTitle = "Upgrade Tree", -- the title of the tree window (rule 72)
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
		rollsPerHit = "%s per hit", -- More Loot: rolls of the chest per hit
		-- the title of the chest room's upgrades board (rule 87, reference 99)
		chestUpgradesTitle = "Chest Upgrades",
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
		-- the titles window's header: one title worn at a time (rule 84)
		worn = "Worn: %s",
		noneWorn = "No title worn",
		noTitle = "No title rolled yet",
		start = "Fight",
		hit = "Hit",
		lives = "Lives: %s",
		waiting = "Connecting to the server...",
		price = "%s %s",
		-- the Chests floors: the board on the wall of one and its index (left menu)
		chests = {
			-- the title of each Chests floor, "[floor] Chests", by ChestsDef id
			names = { quais = "The Smuggler's Chest" },
			subtitle = "Chests", -- the mechanic, under the name of the floor
			chest = "Smuggler's Chest", -- the floating chest the hammer hits
			title = "Smuggler's Chest", -- the title of the loot page (rules 117, 118; owner, 2026-12-08)
			strikes = "%s chests broken", -- "5.2K chests broken"
			moneyPerStrike = "%s money per hit", -- "1.2K money per hit"
			odds = "1/%s", -- "1/20", "1/1K", "1/1M"
			common = "Common", -- the odds of the item found at every hit
			progress = "%s/%s", -- "7/30"
			maxed = "MAX",
			maxedProgress = "MAX %s/%s", -- the bar of an index card at its cap
			shiny = "Shiny %s/%s",
			shinyFind = "Shiny %s", -- the name of a shiny find, in its toast
			-- the bonus page of the chest room (QuaisView.denBonuses, rule 117)
			bonuses = {
				title = "Chest Bonuses",
				finds = "From your chest finds",
				tree = "Upgrade tree",
				luck = "Luck",
				jetons = "Jetons",
				money = "Money/s",
				speed = "Strike speed",
				value = "x%s", -- "x1.5"
				footer = "Every item found raises these totals",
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
		-- the left menu's Shop and Daily buttons and their windows (rule 95)
		shop = {
			button = "Shop", -- the left menu's button; it opens the place's MainHUD.ShopMenu (rule 99)
		},
		-- the zone 2 merchant's window (rule 96), not shown in zone 1
		merchant = {
			title = "Merchant",
			pill = "Robux items: coming soon",
			stock = "Coming soon",
			soon = "Coming soon!", -- the float and toast of an inert Robux button
		},
		daily = {
			button = "Daily",
			title = "Daily Rewards",
			day = "DAY %d",
			claim = "CLAIM",
			claimed = "CLAIMED",
			locked = "LOCKED",
			money = "$%s", -- the money a day pays
			jetons = "+%s jetons", -- and its jetons
			nextIn = 'Next reward in <font color="#FFD23F">%s</font>',
			ready = 'Day <font color="#FFD23F">%d</font> is ready!',
			claimedToast = "Day %d claimed!",
		},
		-- the friends badge at the bottom left (rule 95)
		friends = "Friends %d/%d  +%d%% luck",
		-- the titles window built from the kit (rule 94)
		titlesWindow = {
			roll = "Roll",
			pick = "Pick a title",
			wornTag = "WORN",
			lockedName = "Not rolled yet",
			all = "All",
		},
	},
	-- zone 2, Helion Sands (snapshot fields of docs/quais-client-contract.md).
	-- Kept apart from `rooms` (exactly zone 1's six, QuaisWorldLayout.names).
	-- Item names are provisional until Game design confirms them.
	zone2 = {
		rooms = {
			sables = "Sand Vault",
			incubateurs = "Sandstorm Incubators",
			marchand = "Caravan Bazaar",
			profonds = "Sunken Tomb",
			speciales = "Sun Observatory",
			palais = "Sun Palace",
		},
		-- the loot page of each chest room (landings 99 and 154)
		chests = {
			sables = "Sand Chest",
			profonds = "Tomb Chest",
		},
		items = {
			sable = "Sand Grain",
			tesson = "Pottery Shard",
			scarabee = "Scarab",
			dent = "Jackal Fang",
			amulette = "Amulet",
			masque = "Gold Mask",
			sceptre = "Sun Sceptre",
			urne = "Canopic Urn",
			carte = "Star Map",
			oeil = "Eye of Helion",
			os = "Old Bone",
			jarre = "Clay Jar",
			lame = "Bronze Blade",
			talisman = "Talisman",
			couronne = "Sunken Crown",
			idole = "Idol",
			sarcophage = "Sarcophagus",
			joyau = "Desert Jewel",
			astrolabe = "Astrolabe",
			coeur = "Heart of the Dunes",
		},
		-- the footer of a loot page: what the finds give, "Money x2  Relics x1.5"
		bonus = "%s x%s",
		bonusNone = "Hit the chest to find relics of the sands",
		currencies = { money = "Money", relics = "Relics", luck = "Luck" },
		relics = "%s relics", -- the HUD pill
		relic = "1 relic",
		-- the incubators (landing 110)
		incubators = {
			title = "Incubator Upgrades",
			owned = "%d/%d incubators",
			relics = "%s relics",
			upgrades = {
				value = "Relic Value",
				speed = "Storm Speed",
				money = "Money Boost",
			},
			level = "Lv %d/%d",
			price = "%s relics",
			maxed = "MAX",
			next = "Next Incubator",
			allOwned = "All incubators owned",
			spinning = "%d%%", -- a machine's tornado, done so far
			ready = "READY +%s relics",
			collect = "Step on the red plate",
			locked = "%s relics",
			lockedLater = "Locked",
			moneyBoost = "Money x%s",
			gained = "+%s relics",
		},
		-- the Dune Sovereign (landing 176): the boss HUD's name, the notices
		boss = {
			name = "Dune Sovereign",
			won = "The Dune Sovereign is defeated!",
			lost = "Fight lost",
		},
		-- the tree annex's plates (zone 2's upgrade tree, behind the cards room)
		tree2 = {
			effects = {
				moneyMult = "Money x%s",
				relicsMult = "Relics x%s",
				spinSpeed = "Storm speed x%s",
				strikeLuck = "Chest luck x%s",
				strikeSpeed = "Chest speed x%s",
			},
			money = "$%s",
			relics = "%s relics",
			owned = "Owned",
			locked = "Locked",
			buy = "Buy",
			prompt = "Tree plate",
		},
		-- rebirth 2 at the Sovereign's throne (landing 176): its board and prompt
		rebirth2 = {
			title = "Rebirth 2",
			price = "Price: %s money",
			gain = "Gain: money x%s, crates x%s, relics x%s",
			loseZone1 = "You lose zone 1: money, steps, doors, upgrades, jetons, finds, tree",
			loseZone2 = "You lose zone 2: relics, incubators, bazaar, luck, speed",
			keptZone1 = "Zone 1 kept (Keep Zone 1)",
			keep = "You keep: titles, special upgrades",
			locked = "Defeat the Dune Sovereign first",
			poor = "Not enough money",
			done = "Done",
			ready = "Rebirth 2",
			portal = "Zone 3 - Coming soon", -- the portal of light, once rebirth 2 is done
			prompt = "Rebirth 2", -- the throne's prompt (ObjectText)
		},
		-- the bazaar (landing 132): its window and its stalls
		bazaar = {
			title = "Caravan Bazaar",
			restock = 'New stock in <font color="#FFD23F">%s</font>',
			restockSign = "New stock in %s",
			items = {
				fortune = "Lucky Coin",
				poussiere = "Relic Dust",
				flair = "Treasure Nose",
				vent = "Desert Wind",
				mirage = "Mirage Lens",
				oasis = "Oasis Spring",
			},
			effects = {
				moneyMult = "+%s%% money",
				relicsMult = "+%s%% relics",
				strikeLuck = "+%s%% chest luck",
				spinSpeed = "+%s%% storm speed",
			},
			perLevel = "%s per level",
			level = "Lv %d/%d",
			outOfStock = "Out of stock",
			maxed = "MAX",
			price = "$%s",
			trade = "Trade",
		},
		-- the observatory's prompts (landing 165)
		specials = {
			names = {
				garderZone1 = "Keep Zone 1",
				ramassage = "Auto Pickup",
				grandBoost = "Grand Boost",
			},
			object = "%s  Lv %d/%d", -- the prompt's ObjectText
			buy = "Buy  $%s", -- its ActionText
			maxed = "MAX",
		},
	},
}

return QuaisText
