# ZM Bots

AI teammates for BO7 Zombies on Kronos. Up to 7 bots join your squad: they fight, revive you, buy perks and guns, open doors and follow your orders.

This is a BO7 port of **Call of Duty Black Ops 2 Zombies Plutonium Bots V4.0** by supergamer9787, based on the original *ZM Bots* by RlKk01.

**Version 0.5.1, test version.** Some features are not tested in game yet (see "Not tested yet" below). Please report anything that breaks.

## Install

Use [FuzMods](https://github.com/Fuzion28/fuzmods), or by hand:

1. Download the files of the [latest release](https://github.com/Fuzion28/zmbots/releases/latest).
2. Put them in `kronos\mods\zmbots\`:
   - `mod.json` in the folder itself;
   - the `.gsc` files in `scripts\`;
   - `zm_bots_hud_post.lua` in `lua\`.
3. Start Kronos and a Zombies match. The bots join a few seconds after you spawn.

To remove the mod, delete the `kronos\mods\zmbots\` folder.

## Features

### Bots
- Up to 7 bots join the host's squad (8 players in all; 5 bots tested).
  The game only shows names and squad colors for 4 players, so bots past the third have no name above their head. They still play normally.
- They fight zombies with the game's own bot AI.
- They revive downed players. At most 2 bots go for the same player; the others nearby guard them.
- 500 health (1000 with Juggernog) and refilled reserve ammo, as in the original. From round 11, bot health grows 15% per round, as zombie hits do.
- Tougher than in the original: they take 60% of zombie damage, one hit takes at most 15% of their max health, and lava, gas and other map hazards do 10% damage.
- A hit that leaves a bot under 35% health gives it 1 s without damage to run. They heal 1.5x faster.
- A downed bot gets up by itself after 10 s, once per round.
- They spawn with a level 3 vest, full armor and plates, and a plain VST. Armor takes 80% of each hit.
- They put an armor plate in every second until the armor is full, even while taking hits, and never run out of plates.
- Perks the game takes away when a bot is revived come back 2 s later. A bot that bleeds out respawns with no perks, as players do.
- If you play a story character (Weaver, Maya, Grey or Carver, or one of the four other story characters), each bot wears another member of that crew. Otherwise bots keep a random operator. Console: `set zb_cmd skin` dresses every bot in your operator and skin.
- Each bot gets a name from the original list and a personality: slayer, medic, gambler, engineer or allrounder.
  - Medic buys Quick Revive first.
  - Gambler uses the Mystery Box more.
  - Engineer opens doors from farther away.

### Modes
- **Follow:** stay close to you.
- **Stay:** hold their spot.
- **Wander** (default): roam around you.
- **Wander further:** roam the map, up to 3000 units away.

### Buying
- Perks from round 8 (Juggernog, Speed Cola, Quick Revive, Double Tap, PhD, Deadshot, Stamin-Up, Mule Kick, then the rest).
- Wall guns and wall ammo.
- Pack-a-Punch from round 10.
- Mystery Box, with a cooldown that grows with the round (none during a Fire Sale).
- Doors and debris near them, with their own points.

With no gun bought yet, a bot keeps 1500 points after a door. They only buy when nobody is down, and only things within 1000 units of themselves (1500 for the box with a Gambler), so a wandering bot shops where it is.

### Movement
- They no longer walk into the horde to fight it. From round 12, or earlier when zombies chase them, they run in circles around the horde (training) and shoot it, like a player.
- Stuck in a corner or boxed in by zombies, they stop sprinting to shoot a gap, then head for open space.
- They stay standing (the game's bot AI used to crouch them in the horde).
- They back off when their health is low and zombies are close.
- They keep their distance from zombies.
- Hit by a ground zone (Z-Rex toxic gas, frost zones), they sprint out of it and avoid it for a few seconds.
- They only revive when fewer than 3 zombies are around the downed player, and stop buying or grabbing a power-up when zombies get close.
- They close in around you when your health is low.
- The last bot standing kites the zombies and only revives when it is safe.
- A bot with 2 or more zombies on it while reviving backs off, then comes back.
- In follow mode each bot takes its own spot behind you instead of bunching up.

### Power-ups
- Bots grab power-ups near them. No Nuke while zombies are alive, no Insta-Kill or Double Points when none is left.
- The first bot to go for one calls it out: "Grabbing the Max Ammo!".
- If a bot is stuck, it jumps, strafes, then picks a new goal.

### HUD and chatter
- A panel on the left shows the bot mode, then one line per bot: personality, state, health, kills, downs, revives, perks owned, guns bought and doors opened.
- The bots talk in the kill feed with the original lines: "I'm down! Need a revive!", "Reviving <name>!", "I'm back in! Let's go!" and more.

## Controls

| Input | Action |
|---|---|
| Aim + Use (press Use again to scroll, release and wait 2 s to run) | Command wheel: follow, stay, wander, wander further, hold where I look, teleport to me, reroll personalities, status |
| Double-tap Dpad Down | Cycle stay, wander, wander further, follow |
| Hold Dpad Down | Bots hold the spot you look at |
| Double-tap Dpad Left | Teleport the bots to you |

On mouse and keyboard, use the command wheel (right click + your interact key).

## Settings

Settings are the dvars at the top of `scripts/zm_bots_config.gsc`. To change one, edit its default (the second argument) and restart the match.
The health, damage, retreat, training, revive and debug settings can also be set in the console during a match (`set zb_damage_pct 40`); they apply within 2 s.

| Dvar | Default | What it does |
|---|---|---|
| `zb_count` | 3 | Number of bots (1-7) |
| `zb_fill` | 0 | 1 = only fill the empty slots of the 8-player squad |
| `zb_mode` | wander | Start mode: stay, wander, wander_further or follow |
| `zb_hud` | 1 | HUD panel: 0 = off, 1 = bot mode only, 2 = mode + one stats line per bot |
| `zb_chatter` | 1 | Bot chat lines |
| `zb_hints` | 1 | Control hint at the start |
| `zb_perk_round` | 8 | First round for perk buys |
| `zb_pap_round` | 10 | First round for Pack-a-Punch |
| `zb_personalities` | 1 | 0 = every bot is an allrounder |
| `zb_retreat` | 1 | Back off at low health |
| `zb_retreat_health` | 75 | Health percent for backing off (30-90) |
| `zb_keep_distance` | 1 | Keep distance from zombies |
| `zb_max_health` | 500 | Bot health, doubled with Juggernog (0 = game default) |
| `zb_health_round` | 15 | +N% bot health per round after round 10 |
| `zb_damage_pct` | 60 | Bots take N% of zombie damage (100 = normal) |
| `zb_hit_cap` | 15 | One hit takes at most N% of the bot's max health (0 = off) |
| `zb_hazard_pct` | 10 | Bots take N% of lava, gas and other hazard damage |
| `zb_armor_absorb` | 80 | Armor takes N% of each hit (0 = game default: 45/58/65% by vest level) |
| `zb_armor_refill` | 1 | 1 = a plate every second even under hits, plates never run out; 0 = only with plates and after 2 s without armor damage |
| `zb_keep_perks` | 1 | 1 = bots get back the perks they lose when revived (0 = game default) |
| `zb_spawn_vest` | 3 | Vest level (1-3) bots spawn with, full armor and plates (0 = off) |
| `zb_spawn_vst` | 1 | 1 = bots spawn with a plain VST (0 = off) |
| `zb_fast_regen` | 1 | 1 = bots heal 1.5x faster and start healing sooner |
| `zb_train` | 1 | 1 = run in circles around the horde instead of short back-off steps |
| `zb_train_round` | 12 | First round for training (earlier when 3+ zombies are close or one chases the bot) |
| `zb_self_revive` | 10 | A downed bot gets up by itself after N s (0 = off) |
| `zb_self_revive_round` | 1 | At most N self revives per bot per round |
| `zb_grace` | 1000 | N ms without damage when a hit leaves the bot under 35% health (0 = off) |
| `zb_revive_safe` | 3 | No revive while N+ zombies are within 300 of the downed player (0 = always go) |
| `zb_infinite_ammo` | 1 | Refill bot reserve ammo |
| `zb_debug` | 0 | 1 = show the yellow "zmbots ..." debug lines and the per-round stats lines |
| `zb_auto_teleport` | 0 | 1 = a bot far from you for 20 s teleports to you |
| `zb_powerups` | 1 | Grab power-ups |
| `zb_last_alive` | 1 | Last bot standing kites and revives only when safe |
| `zb_keep_last` | 0 | 1 = bots stop shooting when one zombie is left, so you decide when the round ends (console: `set zb_cmd keeplast` toggles it) |
| `zb_vote_yes` | 1 | 1 = bots vote yes on squad votes (Rampage Inducer, exfil, continue playing); 0 = the game default, bots vote no |

## Not tested yet
- Bot health 500/1000 and the ammo refill.
- The 2-bot revive limit and guarding.
- Wander further.
- Buying guns, Pack-a-Punch and the box.
- New in 0.5.1: armor refill, keeping perks after a revive and running out of ground zones. They compile, but none is checked in game yet.
- New in 0.5.0: training is tested and works better, but bots still get caught in the horde sometimes. The spawn VST and vest are tested. Not checked one by one in game: the damage cut, hit cap, hazard damage, armor absorb, faster regen, grace, self revive, revive safety, follow spots and the console settings.
- New in 0.4.0: bots switch to a wonder weapon they got from the box (they used to keep it holstered), and the story crew for the four other story characters (the Weaver crew is tested).
- New in 0.3.9: fewer path requests while a player is down (suspected FPS drop), two `add` commands no longer take over the same bot, a perk is no longer bought twice, the box is freed when its bot is kicked, and bots skip the box while holding their Pack-a-Punch gun.
- New in 0.3.8: `set zb_cmd kick` kicks the last bot added.
- New in 0.3.7: bots vote yes on squad votes, a downed bot stops re-pathing (possible fix for the FPS drop while a bot is down).
- New in 0.3.6: compact HUD (zb_hud 1 = mode only, 2 = full), buy range measured from the bot.
- New in 0.3.5: armor plates, Double Tap / Mule Kick buys, more than 5 bots.
- Everything new in 0.3: power-ups, Fire Sale, box cooldown, names, the door money guard, last-alive mode and revive abandon.

## Not ported
- Full immunity to lava and map hazards (bots take 10% of that damage instead).
- The box tier list, knife, grenade and shield use.
- Grief (BO7 Zombies has no Grief).

## Credits
- **RlKk01**: original *ZM Bots* mod for BO2 Zombies (Plutonium), with GerardS0406, BySc and techboy04gaming.
- **supergamer9787**: *Zombie Bots* v3.0 / v4.0 for BO2 Zombies. The chatter and HUD texts come from it.
- **Fuzion28**: BO7 port.

This is an unofficial port. If you are one of the original authors and want it changed or removed, open an issue.
