#namespace zm_bots_config;

// Settings for the BO7 port of "BO2 Zombies Plutonium Bots" (original: the dvar list at the top of zm_bo2_bots.gsc).
// Each setting reads a dvar with getdvarint/getdvar (function_b4b0c0cb1ac2b968 / function_cf1241c266463447,
// both take (@"name", default): zm script_1005a9f8fa0fdb60.gsc:537, srvbase script_108faf3dabbc3e99.gsc:2372).
// An unset dvar returns the default, so the defaults below are what you get unless something sets the dvar.
// unverified in game: whether a dvar typed by the user (console "set zb_count 2") reaches these reads.
// To change a setting for sure: edit the default (the second argument) in the block below.
// Grief-only settings of the original (bot_grief_*) are left out: BO7 Zombies has no Grief.
// No int locals (they read back undefined in game): everything goes into level.* fields.

autoexec init()
{
    // ===================== USER SETTINGS: edit the second argument =====================
    // Only settings a module really applies are listed. The original's other options (skill, lava immunity,
    // knife/grenade/monkey use, collision, emotes, boss callouts, smart flee, swarm,
    // retreat boost/drive/far/shoot, wallshoot) have no BO7 port yet, see docs/limitations.md.
    level.zb_cfg_count = getdvarint( @"zb_count", 3 );                   // zm_bots: bots to add (1-7, 8-player squad; 5 bots tested in game 2026-11-22)
    level.zb_cfg_fill = getdvarint( @"zb_fill", 0 );                     // zm_bots_fill: 1 = only fill the 8-player squad (bots = 8 - humans, at most zb_count)
    level.zb_cfg_mode = getdvar( @"zb_mode", "wander" );                 // zm_bot_default_mode: stay | wander | wander_further | follow (default wander, as the original)
    level.zb_cfg_hud = getdvarint( @"zb_hud", 1 );                       // zm_bot_hud: 0 = off, 1 = mode line only, 2 = mode line + one stats line per bot
    level.zb_cfg_chatter = getdvarint( @"zb_chatter", 1 );               // zm_bot_chatter: bot chat lines
    level.zb_cfg_hints = getdvarint( @"zb_hints", 1 );                   // zm_bot_hints: control hint for humans after 6 s
    level.zb_cfg_perk_round = getdvarint( @"zb_perk_round", 8 );         // bot_perk_round: first round for perk buys
    level.zb_cfg_pap_round = getdvarint( @"zb_pap_round", 10 );          // bot_pap_round: first round for Pack-a-Punch
    level.zb_cfg_personalities = getdvarint( @"zb_personalities", 1 );   // bot_personalities: 0 = every bot is an allrounder
    level.zb_cfg_retreat = getdvarint( @"zb_retreat", 1 );               // bot_low_health_retreat
    level.zb_cfg_retreat_health = getdvarint( @"zb_retreat_health", 75 ); // bot_retreat_health: percent (clamped 30-90)
    level.zb_cfg_keep_distance = getdvarint( @"zb_keep_distance", 1 );   // bot_keep_distance
    level.zb_cfg_max_health = getdvarint( @"zb_max_health", 500 );       // bot_max_health: bot health, doubled with Juggernog (0 = game default)
    level.zb_cfg_health_round = getdvarint( @"zb_health_round", 15 );    // not in the original: +N% bot health per round after round 10 (zombie hits grow with the round)
    level.zb_cfg_damage_pct = getdvarint( @"zb_damage_pct", 60 );        // not in the original: bots take N% of zombie damage (100 = normal)
    level.zb_cfg_hit_cap = getdvarint( @"zb_hit_cap", 15 );              // not in the original: one zombie hit takes at most N% of the bot's max health (0 = off)
    level.zb_cfg_hazard_pct = getdvarint( @"zb_hazard_pct", 10 );        // not in the original: bots take N% of lava / gas / trigger_hurt damage
    level.zb_cfg_armor_absorb = getdvarint( @"zb_armor_absorb", 80 );     // not in the original: armor takes N% of each hit (game: 45/58/65 by vest tier; 0 = game default)
    level.zb_cfg_armor_refill = getdvarint( @"zb_armor_refill", 1 );     // not in the original: 1 = bots put a plate in every second, even under hits, and never run out of plates
    level.zb_cfg_keep_perks = getdvarint( @"zb_keep_perks", 1 );         // not in the original: 1 = bots get back the perks the game takes when they are revived
    level.zb_cfg_spawn_vest = getdvarint( @"zb_spawn_vest", 3 );         // not in the original: bots spawn with this vest level (1-3), full armor and plates (0 = off)
    level.zb_cfg_spawn_vst = getdvarint( @"zb_spawn_vst", 1 );           // not in the original: 1 = bots spawn with a plain VST (0 = off)
    level.zb_cfg_fast_regen = getdvarint( @"zb_fast_regen", 1 );         // not in the original: 1 = bots heal 1.5x faster and start healing sooner
    level.zb_cfg_train = getdvarint( @"zb_train", 1 );                   // not in the original: 1 = circle around the horde (training) instead of short kite steps
    level.zb_cfg_train_round = getdvarint( @"zb_train_round", 12 );       // first round for training (earlier with 3+ zombies within 600 or one chasing the bot)
    level.zb_cfg_self_revive = getdvarint( @"zb_self_revive", 10 );      // not in the original: a downed bot gets up by itself after N s (0 = off)
    level.zb_cfg_self_revive_round = getdvarint( @"zb_self_revive_round", 1 ); // at most N of those per bot per round
    level.zb_cfg_grace = getdvarint( @"zb_grace", 1000 );                // not in the original: N ms of no damage when a hit leaves the bot under 35% (every 5 s at most), 3x after getting up
    level.zb_cfg_infinite_ammo = getdvarint( @"zb_infinite_ammo", 1 );   // bot_infinite_ammo: refill bot reserve ammo every 5 s
    level.zb_cfg_powerups = getdvarint( @"zb_powerups", 1 );             // bot_powerups: pick up power-ups (original rules for nuke / insta-kill / double points)
    level.zb_cfg_revive_safe = getdvarint( @"zb_revive_safe", 3 );       // not in the original: no revive/guard while N+ zombies are within 300 of the downed player (0 = always go)
    level.zb_cfg_last_alive = getdvarint( @"zb_last_alive", 1 );         // bot_last_alive_mode: the last one up kites and only revives when no zombie is within 900
    level.zb_cfg_debug = getdvarint( @"zb_debug", 0 );                   // 1 = show the "zmbots ..." debug lines and the per-round stats lines
    level.zb_cfg_auto_teleport =getdvarint( @"zb_auto_teleport", 0 );   // not in the original (it never teleports): 1 = a bot 1500+ from you for 20 s teleports to you
    level.zb_cfg_keep_last = getdvarint( @"zb_keep_last", 0 );         // not in the original: 1 = bots stop shooting when one zombie is left (round fully spawned)
    level.zb_cfg_vote_yes = getdvarint( @"zb_vote_yes", 1 );           // not in the original: 1 = bots vote yes (Rampage Inducer, exfil, continue playing)
    // ===================================================================================

    // clamps from the original
    if ( level.zb_cfg_count < 1 )
        level.zb_cfg_count = 1;
    if ( level.zb_cfg_count > 7 )
        level.zb_cfg_count = 7;
    if ( level.zb_cfg_retreat_health < 30 )
        level.zb_cfg_retreat_health = 30;
    if ( level.zb_cfg_retreat_health > 90 )
        level.zb_cfg_retreat_health = 90;
    if ( level.zb_cfg_mode != "stay" && level.zb_cfg_mode != "wander" && level.zb_cfg_mode != "wander_further" )
        level.zb_cfg_mode = "follow";
    // the core reads level.zb_count about 14 s after the host spawns
    level.zb_count = level.zb_cfg_count;
    // Bots answer every squad vote with this engine dvar, default 0 = no (srvbase script_162f01e3286930e2.gsc:1183,
    // exfil script_499d04fa6ff12c91.gsc:1795, continue playing script_c1369b1abe9a0d1.gsc:4060).
    if ( level.zb_cfg_vote_yes == 1 )
        setdvar( @"hash_6e8b31590c83b6", 1 );
    if ( level.zb_cfg_fill == 1 )
        level thread apply_fill();
    level thread live();
}

// Tuning settings are re-read every 2 s so a dvar set during the match applies (the reads above run once at load).
// The current value is the default, so an unset dvar keeps it. Bot count, fill, mode and votes stay load-time only.
live()
{
    for ( ;; )
    {
        wait 2;
        level.zb_cfg_debug = getdvarint( @"zb_debug", level.zb_cfg_debug );
        level.zb_cfg_retreat = getdvarint( @"zb_retreat", level.zb_cfg_retreat );
        level.zb_cfg_revive_safe = getdvarint( @"zb_revive_safe", level.zb_cfg_revive_safe );
        level.zb_cfg_keep_distance = getdvarint( @"zb_keep_distance", level.zb_cfg_keep_distance );
        level.zb_cfg_max_health = getdvarint( @"zb_max_health", level.zb_cfg_max_health );
        level.zb_cfg_health_round = getdvarint( @"zb_health_round", level.zb_cfg_health_round );
        level.zb_cfg_damage_pct = getdvarint( @"zb_damage_pct", level.zb_cfg_damage_pct );
        level.zb_cfg_hit_cap = getdvarint( @"zb_hit_cap", level.zb_cfg_hit_cap );
        level.zb_cfg_hazard_pct = getdvarint( @"zb_hazard_pct", level.zb_cfg_hazard_pct );
        level.zb_cfg_armor_absorb = getdvarint( @"zb_armor_absorb", level.zb_cfg_armor_absorb );
        level.zb_cfg_armor_refill = getdvarint( @"zb_armor_refill", level.zb_cfg_armor_refill );
        level.zb_cfg_keep_perks = getdvarint( @"zb_keep_perks", level.zb_cfg_keep_perks );
        level.zb_cfg_fast_regen = getdvarint( @"zb_fast_regen", level.zb_cfg_fast_regen );
        level.zb_cfg_train = getdvarint( @"zb_train", level.zb_cfg_train );
        level.zb_cfg_train_round = getdvarint( @"zb_train_round", level.zb_cfg_train_round );
        level.zb_cfg_self_revive = getdvarint( @"zb_self_revive", level.zb_cfg_self_revive );
        level.zb_cfg_self_revive_round = getdvarint( @"zb_self_revive_round", level.zb_cfg_self_revive_round );
        level.zb_cfg_grace = getdvarint( @"zb_grace", level.zb_cfg_grace );
    }
}

// zm_bots_fill: bots = 8 - humans (squad size 8), at most zb_count, at least 1.
// shortcut: counts humans present ~1 s after the first one spawns; later joiners don't lower it.
apply_fill()
{
    while ( !isdefined( level.players ) || level.players.size == 0 )
        wait 0.25;
    wait 1;
    level.zb_cfg_humans = 0;
    foreach ( p in level.players )
        if ( isdefined( p ) && !isbot( p ) )
            level.zb_cfg_humans = level.zb_cfg_humans + 1;
    level.zb_count = 8 - level.zb_cfg_humans;
    if ( level.zb_count > level.zb_cfg_count )
        level.zb_count = level.zb_cfg_count;
    if ( level.zb_count < 1 )
        level.zb_count = 1;
}
