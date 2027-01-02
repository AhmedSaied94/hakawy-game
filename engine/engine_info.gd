class_name EngineInfo
## What this copy of the game can play. Packs are matched against it.
##
## A pack may only use what is listed here. When the engine learns something new,
## raise [constant LEVEL] by one and list the new thing with that number. Never remove
## or change an old line: packs that are already on players' phones depend on it.

## Goes up by one with every game release that can do more than the one before.
const LEVEL := 8

## Everything a pack can ask for, and the engine level that brought it.
const FEATURES: Dictionary[String, int] = {
	"part.drinks": 1, "part.people": 1, "part.groups": 1, "part.places": 1, "part.nights": 1, "part.upgrades": 1,
	"cup.glass": 1, "cup.tall": 1, "cup.cup": 1, "cup.mug": 1, "cup.shisha": 1, "cup.plate": 1, "cup.slice": 1, "cup.bowl": 1,
	"goal.serve": 1, "goal.money": 1, "goal.perfect": 1, "goal.vip": 1, "goal.lost": 1, "goal.drum": 1, "goal.joy": 1,
	"goal.run": 1, "goal.tips": 1, "goal.sell": 1,
	"event.ball": 1, "event.cat": 1, "event.dark": 1, "event.drum": 1,
	"event.bus": 1, "event.goat": 1, "event.coal": 1, "event.inspector": 1, "event.wind": 1, "event.hawi": 1,
	"mood.rain": 1, "mood.party": 1, "mood.dark": 1, "mood.sand": 1,
	"effect.patience": 1, "effect.gap": 1, "effect.tips": 1, "effect.young_tips": 1, "effect.speed": 1,
	"effect.seconds": 1, "effect.cost": 1, "effect.bonus": 1, "effect.fame": 1, "effect.stoves": 1,
	"effect.tables": 1, "effect.torch": 1, "effect.goal": 1, "effect.tray": 1,
	"effect.brewing": 1, "effect.rounds": 1, "effect.helper": 1, "effect.cashier": 1,
	"shelf.tools": 1, "shelf.menu": 1, "shelf.decor": 1,
	"look.grinder": 1, "look.fan": 1, "look.lanterns": 1, "look.stove": 1, "look.cushions": 1, "look.till": 1, "look.tv": 1,
	"look.grill": 1, "look.case": 1, "look.helper": 1, "look.cashier": 1, "look.plants": 1, "look.lights": 1, "look.sign": 1,
	"look.gramophone": 1, "look.lamps": 1, "look.rug": 1, "look.fountain": 1,
	"part.stages": 2, "shelf.cafe": 2, "look.stage": 2,
	"shape.box": 2, "shape.cylinder": 2, "shape.ball": 2, "shape.lathe": 2, "shape.pipe": 2, "shape.both": 2, "shape.ring": 2,
	"paint.crate": 2, "paint.sack": 2, "paint.blue": 2, "paint.tin": 2, "paint.straw": 2, "paint.wood": 2, "paint.dark_wood": 2,
	"paint.cream_wood": 2, "paint.ebony": 2, "paint.iron": 2, "paint.brass": 2, "paint.copper": 2, "paint.gilt": 2, "paint.marble": 2,
	"paint.marble_dark": 2, "paint.china": 2, "paint.maroon": 2, "paint.kilim": 2, "paint.velvet": 2, "paint.leather": 2,
	"paint.shell": 2, "paint.red_lac": 2, "paint.teal": 2, "paint.tile_green": 2, "paint.enamel_green": 2, "paint.lamp": 2,
	"paint.milk": 2, "paint.mishkat": 2, "paint.crystal": 2, "paint.glass": 2, "paint.glass_red": 2, "paint.glass_green": 2,
	"paint.glass_gold": 2,
	"part.things": 3, "upgrade.thing": 3, "shape.picture": 3, "motion.swing": 3, "motion.swim": 3,
	"paint.clay": 3, "paint.leaf": 3, "paint.canary": 3, "paint.honey": 3, "paint.cream": 3,
	"paint.ginger": 3, "paint.red": 3, "paint.glass_water": 3,
	"part.street": 4, "part.moves": 4, "choice.later": 4,
	"part.parties": 5, "part.acts": 5, "moment.beat": 5, "moment.touch_all": 5,
	"paint.pink": 5, "paint.steel": 5, "paint.fire": 5,
	"grip.left": 5, "grip.right": 5, "grip.mouth": 5, "grip.belly": 5, "grip.high": 5,
	"pose.none": 5, "pose.chat": 5, "pose.talk": 5, "pose.clap": 5, "pose.hip": 5, "pose.call": 5, "pose.drum": 5, "pose.dance": 5,
	"pose.sing": 5, "pose.blow": 5, "pose.cheer": 5,
	"part.sights": 5, "part.lands": 5, "part.stations": 5, "ground.street": 5, "ground.sand": 5, "ground.field": 5,
	"paint.stone": 5, "paint.dark_stone": 5, "paint.sand_plaster": 5, "paint.rose_plaster": 5, "paint.grass": 5, "paint.coal": 5,
	"part.accounts": 6, "shift.shows": 6, "drink.goods": 6, "holder.jar": 6, "holder.crate": 6, "holder.tray": 6,
	"accounts.trade": 7,
	"shift.chats": 8,
}


## The engine level that can do [param feature], or 0 if no engine can.
static func level_of(feature: String) -> int:
	return FEATURES.get(feature, 0)
