#using scripts\common\utility;

#namespace zm_bots_move;

// Movement & survival module (port of zm_bo2_bots.gsc): retreat/keep distance, protect host, doors, wander, anti-stuck, zb_doors_opened.
// zb_kills / zb_downs are written by zm_bots_hud.gsc (same sources), so not here to avoid double counting.
// Priority per tick: retreat/train/kite > protect low-health host > doors (idle only) > wander > anti-stuck.
// Never moves while someone is downed (core revives). No number locals: all state in self.zb_mv_* fields.
// Builtins with evidence (dumps: srvbase = SB, zm = ZM):
// - zombie list function_926af5fe60499e85( "team_two_hundred" )  ZM script_18317bad0c071e03.gsc:1811 (getaiarray)
// - closest navmesh point function_df9f501a2a0cbf4( pos ), may be undefined  SB script_23db6f5c71b1807a.gsc:500
// - randomint function_de284a0228a3400e( n )  SB script_23db6f5c71b1807a.gsc:498 / script_120270bd0a747a35.gsc:5101
// - randomfloatrange function_e6b922a34162edc2( a, b )  SB script_23db6f5c71b1807a.gsc:497
// - anglestoforward function_44e25da2d51a2988( angles )  SB script_23db6f5c71b1807a.gsc:498
// - length( v )  SB script_14f857806c1ea0cc.gsc:391
// - health / maxHealth  SB script_110f3a07c5099e1c.gsc:1670
// - jump: Bot function_aba9ac6f872dc502( "jump" )  ZM script_18d7039086efdb01.gsc:2064

autoexec init()
{
    if ( !isdefined( level.zb_mods ) )
        level.zb_mods = [];
    level.zb_mods[ level.zb_mods.size ] = &think;
}

think()
{
    self endon( #"disconnect" );
    self.zb_mv_anchor = self.origin;
    self.zb_mv_anct = gettime();
    self.zb_mv_stage = 0;
    for ( ;; )
    {
        wait 0.25;
        if ( !isalive( self ) || istrue( self.var_d0697a2251283e17 ) )
            continue;
        if ( !isdefined( self.zb_busy ) && gas() )
        {
            stand();
            stuck_reset();
            continue;
        }
        self.zb_mv_host = [[ level.zb_host ]]();
        if ( isdefined( self.zb_mv_host ) && escape() )
        {
            stuck_reset();
            continue;
        }
        // zombies are never a path target: the engine combat AI otherwise walks the bot into the horde
        self function_9dfcfc6e680af2db( "dont_path_to_enemy", 1 ); // botsetflag
        // the engine combat AI crouches to aim, which slows the bot in the horde: keep it standing
        // getstance function_65c063de25dbce56 SB script_1311c5c284dd1537.gsc:3537; setstance function_f2c5a19a0241c3c9( "stand" ) SB script_18d7039086efdb01.gsc:1624
        stand();
        // only the bots the core sends to revive or guard stop moving; the others keep kiting while someone is down
        if ( !isdefined( self.zb_mv_host ) || helping() )
        {
            stuck_reset();
            continue;
        }
        if ( retreat() || protect() || doors() )
        {
            stuck_reset();
            continue;
        }
        wander();
        unstuck();
    }
}

// the core (zm_bots.gsc bot_revive) set this bot to revive or guard a downed player
helping()
{
    return isdefined( self.zb_rev ) || isdefined( self.zb_guard );
}

any_downed()
{
    foreach ( p in level.players )
        if ( isdefined( p ) && istrue( p.var_d0697a2251283e17 ) )
            return 1;
    return 0;
}

// counts zombies around the bot and builds the original's flee vector: sum of (bot - zombie) / d weighted (900 - d) / 900
scan()
{
    self.zb_mv_away = ( 0, 0, 0 );
    self.zb_mv_n300 = 0;
    self.zb_mv_n350 = 0;
    self.zb_mv_n430 = 0;
    self.zb_mv_n600 = 0;
    self.zb_mv_n900 = 0;
    self.zb_mv_zs = function_926af5fe60499e85( "team_two_hundred" ); // getaiarray, ZM script_18317bad0c071e03.gsc:1811
    if ( !isdefined( self.zb_mv_zs ) )
        return;
    foreach ( z in self.zb_mv_zs )
    {
        if ( !isdefined( z ) || !isalive( z ) )
            continue;
        self.zb_mv_d = distance( self.origin, z.origin );
        if ( self.zb_mv_d < 900 && self.zb_mv_d > 1 )
            self.zb_mv_away = self.zb_mv_away + ( self.origin - z.origin ) * ( ( 900 - self.zb_mv_d ) / ( 900 * self.zb_mv_d ) );
        if ( self.zb_mv_d < 300 )
            self.zb_mv_n300 = self.zb_mv_n300 + 1;
        if ( self.zb_mv_d < 350 )
            self.zb_mv_n350 = self.zb_mv_n350 + 1;
        if ( self.zb_mv_d < 430 )
            self.zb_mv_n430 = self.zb_mv_n430 + 1;
        if ( self.zb_mv_d < 600 )
            self.zb_mv_n600 = self.zb_mv_n600 + 1;
        if ( self.zb_mv_d < 900 )
            self.zb_mv_n900 = self.zb_mv_n900 + 1;
    }
}

// runs even while someone is downed: "last" = original build 44 last-alive mode (the last one up kites while a zombie
// is within 900, the core skips the revive meanwhile); "swarm" = the core gave up a revive because the bot was surrounded
escape()
{
    if ( isdefined( self.zb_busy ) )
        return 0;
    if ( gettime() < ( self.zb_rev_wait ?? 0 ) )
        self.zb_mv_kind = "swarm";
    else if ( ( level.zb_cfg_last_alive ?? 1 ) == 1 && isdefined( level.zb_last ) && self [[ level.zb_last ]]() )
        self.zb_mv_kind = "last";
    else
        return 0;
    scan();
    if ( self.zb_mv_kind == "last" && self.zb_mv_n900 == 0 )
        return 0;
    if ( self.zb_mv_kind == "last" && ( level.zb_cfg_train ?? 1 ) == 1 )
    {
        if ( isdefined( level.zb_chat ) )
            self [[ level.zb_chat ]]( "retreat_last", undefined );
        return train(); // straight flee steps (below) end at the map edge
    }
    self.zb_busy = "escape";
    level.zb_status = "move escape " + self.zb_mv_kind + " " + self.name;
    if ( isdefined( level.zb_chat ) )
        self [[ level.zb_chat ]]( self.zb_mv_kind == "last" ? "retreat_last" : "retreat_swarm", undefined );
    self.zb_mv_until = gettime() + ( self.zb_mv_kind == "last" ? 30000 : 4000 );
    self.zb_mv_pick = 0;
    self function_9dfcfc6e680af2db( "force_sprint", 1 );
    while ( gettime() < self.zb_mv_until && isalive( self ) && !istrue( self.var_d0697a2251283e17 ) && self.zb_busy === "escape" )
    {
        if ( gas() )
            self.zb_mv_pick = 0;
        else if ( gettime() >= self.zb_mv_pick || ( isdefined( self.zb_mv_goal ) && distance( self.origin, self.zb_mv_goal ) < 48 ) )
            if ( flee_pick() )
                self.zb_mv_pick = gettime() + 1000;
        stand();
        wait 0.15;
        scan();
        if ( self.zb_mv_kind == "last" && ( self.zb_mv_n900 == 0 || !( self [[ level.zb_last ]]() ) ) )
            break;
    }
    self function_9dfcfc6e680af2db( "force_sprint", 0 );
    // zb_cmd unstick can free the bot and another module take it: clear only what is still ours
    if ( self.zb_busy === "escape" )
    {
        self function_cb0d368fa87a2b78(); // botclearscriptgoal
        self.zb_busy = undefined;
    }
    self.zb_mv_goal = undefined;
    self.zb_mv_wgoal = undefined;
    return 1;
}

// Ground zone (Z-Rex toxic gas, frost aoe): zm_bots_survive.gsc keeps the zone centre from the damage point. Hit by one
// within 1.2 s: sprint to a navmesh point 400 past the centre on the bot's side (the zone grows from it). 1 while doing so.
// Called from think() and the escape / retreat / train loops, which otherwise keep their own goal.
gas()
{
    if ( !isdefined( self.zb_gas_org ) || gettime() - ( self.zb_gas_t ?? 0 ) > 1200 )
    {
        if ( isdefined( self.zb_gas_goal ) )
        {
            self.zb_gas_goal = undefined;
            self function_9dfcfc6e680af2db( "force_sprint", 0 );
        }
        return 0;
    }
    if ( !isdefined( self.zb_gas_goal ) || gettime() >= ( self.zb_gas_pick ?? 0 ) )
    {
        self.zb_gas_v = ( self.origin[ 0 ] - self.zb_gas_org[ 0 ], self.origin[ 1 ] - self.zb_gas_org[ 1 ], 0 );
        if ( length( self.zb_gas_v ) < 16 ) // on the centre: any way out
            self.zb_gas_v = function_44e25da2d51a2988( ( 0, function_de284a0228a3400e( 360 ), 0 ) );
        self.zb_gas_goal = function_df9f501a2a0cbf4( self.zb_gas_org + function_578d50d999d25ed0( self.zb_gas_v ) * 400 );
        if ( !isdefined( self.zb_gas_goal ) )
            return 0;
        self function_75794c5ddff5c061( self.zb_gas_goal, 48, "critical" ); // botsetscriptgoal
        self function_9dfcfc6e680af2db( "force_sprint", 1 );
        self.zb_gas_pick = gettime() + 1000;
        level.zb_status = "move gas " + self.name;
    }
    return 1;
}

// 1 if p is in a ground zone that hit the bot in the last 6 s
in_gas( p )
{
    return isdefined( self.zb_gas_org ) && gettime() - ( self.zb_gas_t ?? 0 ) < 6000 && distance( p, self.zb_gas_org ) < 380;
}

// also called from the escape and train loops: they run for up to 90 s without coming back to think()
stand()
{
    if ( self function_65c063de25dbce56() != "stand" )
        self function_f2c5a19a0241c3c9( "stand" );
}

hp()
{
    if ( ( self.maxhealth ?? 0 ) <= 0 )
        return 1;
    return self.health / self.maxhealth; // SB script_110f3a07c5099e1c.gsc:1670
}

// bot_retreat_think / bot_do_retreat ("health") and bot_keep_distance_think ("kite": short steps away = training zombies)
retreat()
{
    if ( isdefined( self.zb_busy ) )
        return 0;
    scan();
    if ( train_ok() )
        return train();
    if ( self.zb_mv_n350 == 0 )
        return 0;
    if ( ( level.zb_cfg_retreat ?? 1 ) == 1 && hp() <= ( level.zb_cfg_retreat_health ?? 75 ) / 100.0 )
        self.zb_mv_kind = "health";
    else if ( ( level.zb_cfg_keep_distance ?? 1 ) == 1 && self.zb_mode != "stay" && gettime() >= ( self.zb_mv_kitecd ?? 0 ) )
        self.zb_mv_kind = "kite";
    else
        return 0;
    self.zb_busy = self.zb_mv_kind == "health" ? "retreat" : "kite";
    self.zb_mv_own = self.zb_busy;
    if ( self.zb_mv_kind == "health" )
    {
        level.zb_status = "move retreat " + self.name;
        if ( isdefined( level.zb_chat ) )
            self [[ level.zb_chat ]]( "retreat_low", undefined );
    }
    self.zb_mv_until = gettime() + ( self.zb_mv_kind == "health" ? 20000 : 2500 );
    self.zb_mv_pick = 0;
    self function_9dfcfc6e680af2db( "force_sprint", self.zb_mv_kind == "health" ? 1 : 0 );
    while ( gettime() < self.zb_mv_until && isalive( self ) && !istrue( self.var_d0697a2251283e17 ) && !helping() && self.zb_busy === self.zb_mv_own )
    {
        // re-pick on a timer or at the spot (the original also re-picks when a zombie is ahead; no verified dot product here)
        if ( gas() )
            self.zb_mv_pick = 0;
        else if ( gettime() >= self.zb_mv_pick || ( isdefined( self.zb_mv_goal ) && distance( self.origin, self.zb_mv_goal ) < 48 ) )
            if ( flee_pick() )
                self.zb_mv_pick = gettime() + ( self.zb_mv_kind == "health" ? 1500 : 800 );
        wait 0.15;
        scan();
        if ( self.zb_mv_kind == "health" && ( self.zb_mv_n600 == 0 || ( hp() >= 0.9 && self.zb_mv_n300 == 0 ) ) )
            break;
        if ( self.zb_mv_kind == "kite" && self.zb_mv_n430 == 0 )
            break;
    }
    self function_9dfcfc6e680af2db( "force_sprint", 0 );
    if ( self.zb_busy === self.zb_mv_own )
    {
        self function_cb0d368fa87a2b78(); // botclearscriptgoal
        self.zb_busy = undefined;
    }
    self.zb_mv_goal = undefined;
    self.zb_mv_wgoal = undefined;
    self.zb_mv_kitecd = gettime() + 600;
    return 1;
}

// bot_pick_flee_node: point along the flee vector, snapped to the navmesh; 1 if a goal was set
flee_pick()
{
    self.zb_mv_away = ( self.zb_mv_away[ 0 ], self.zb_mv_away[ 1 ], 0 );
    if ( length( self.zb_mv_away ) < 0.001 ) // SB script_14f857806c1ea0cc.gsc:391
        return 0;
    self.zb_mv_goal = function_df9f501a2a0cbf4( self.origin + self.zb_mv_away / length( self.zb_mv_away ) * ( self.zb_mv_kind == "kite" ? 250 : 450 ) ); // SB script_23db6f5c71b1807a.gsc:500
    if ( !isdefined( self.zb_mv_goal ) )
        return 0;
    self function_75794c5ddff5c061( self.zb_mv_goal, 48, "critical" ); // botsetscriptgoal
    return 1;
}

// Training (not in the original): orbit the horde like a player. Each pick takes random navmesh points around the bot
// (function_693614048320ba35( origin, radius, count ) returns vectors, ZM script_4ceb91afc83c5e1.gsc:252) and keeps the one
// that goes most sideways around the horde centre and a little away from it, with no zombie on it and a short path to it.
// Stuck (under 40 units in 1 s): turn around, then a stick move away + jump (function_aa816ed702e5243b( world yaw, secs, speed )
// SB script_18d7039086efdb01.gsc:1223), then any close point. Builtins: vectortoangles function_f20800b12e131138,
// vectordot function_429a27ff306f2454, vectornormalize function_578d50d999d25ed0, zombies in radius function_e93520ec766414ac
// SB script_1ce525b1c9956c2b.gsc:752, findpath function_b52ae56993e9cc76 returns vectors SB script_734ea6311b19a424.gsc:1424.
train_ok()
{
    if ( ( level.zb_cfg_train ?? 1 ) == 0 || ( level.zb_cfg_keep_distance ?? 1 ) == 0 || self.zb_mode == "stay" || gettime() < ( self.zb_mv_kitecd ?? 0 ) )
        return 0;
    if ( function_e93520ec766414ac( self.origin, 250 ).size > 0 ) // a zombie this close always comes first
        return 1;
    if ( self.zb_mv_n600 >= 3 )
        return 1;
    if ( self.zb_mv_n900 == 0 )
        return 0;
    if ( ( level.round_number ?? 0 ) >= ( level.zb_cfg_train_round ?? 12 ) )
        return 1;
    foreach ( z in function_e93520ec766414ac( self.origin, 900 ) )
        if ( isalive( z ) && z.enemy === self ) // ZM script_18bb3fe62d9b28f2.gsc:212
            return 1;
    return 0;
}

train()
{
    self.zb_busy = "train";
    level.zb_status = "move train " + self.name;
    self.zb_tr_until = gettime() + 90000;
    self.zb_tr_quiet = gettime();
    self.zb_tr_spr = 0;
    self.zb_tr_dir = function_de284a0228a3400e( 2 ) == 0 ? 1 : -1;
    self.zb_tr_pick = 0;
    self.zb_tr_goal = undefined;
    self.zb_tr_stage = 0;
    self.zb_tr_crumb1 = undefined;
    self.zb_tr_crumb2 = undefined;
    self.zb_tr_prog = self.origin;
    self.zb_tr_progt = gettime();
    self.zb_tr_prog3 = self.origin;
    self.zb_tr_progt3 = gettime();
    while ( gettime() < self.zb_tr_until && isalive( self ) && !istrue( self.var_d0697a2251283e17 ) && !helping() && self.zb_busy === "train" )
    {
        horde();
        if ( self.zb_tr_hn > 0 )
            self.zb_tr_quiet = gettime();
        if ( gettime() - self.zb_tr_quiet > 3000 )
        {
            self.zb_tr_why = "no zombie";
            break;
        }
        if ( gas() )
            self.zb_tr_goal = undefined; // a fresh orbit pick (away from the zone) once out
        else if ( gettime() >= self.zb_tr_pick || !isdefined( self.zb_tr_goal ) || distance( self.origin, self.zb_tr_goal ) < 90 || ( gettime() >= self.zb_tr_pick - 400 && ahead_blocked() ) || ( self.zb_tr_near < 130 && gettime() >= self.zb_tr_pick - 350 ) )
            orbit_pick();
        if ( gettime() - self.zb_tr_progt >= 1000 )
        {
            if ( distance( self.origin, self.zb_tr_prog ) < 40 )
                train_unstick();
            else
            {
                self.zb_tr_stage = 0;
                // breadcrumbs: where the bot was 1-2 s ago while running freely (known reachable, known open)
                self.zb_tr_crumb2 = self.zb_tr_crumb1;
                self.zb_tr_crumb1 = self.zb_tr_prog;
            }
            self.zb_tr_prog = self.origin;
            self.zb_tr_progt = gettime();
            // back and forth in one spot (a corner) also passes the 1 s check: straight to the open-space pick
            if ( gettime() - self.zb_tr_progt3 >= 3000 )
            {
                if ( distance( self.origin, self.zb_tr_prog3 ) < 150 && self.zb_tr_stage < 3 )
                {
                    self.zb_tr_stage = 3;
                    train_unstick();
                }
                self.zb_tr_prog3 = self.origin;
                self.zb_tr_progt3 = gettime();
            }
            if ( self.zb_tr_stage >= 5 )
            {
                self.zb_tr_why = "stuck";
                self.zb_tr_stuckend = 1;
                break;
            }
        }
        train_sprint();
        stand();
        wait 0.15;
    }
    self function_9dfcfc6e680af2db( "force_sprint", 0 );
    level.zb_status = "move train end (" + ( self.zb_tr_why ?? "time/down" ) + ") " + self.name;
    self.zb_tr_why = undefined;
    if ( self.zb_busy === "train" )
    {
        self function_cb0d368fa87a2b78(); // botclearscriptgoal
        self.zb_busy = undefined;
    }
    self.zb_mv_wgoal = undefined;
    // after "stuck", 2.5 s of the plain flee/unstuck code before training again, so it does not restart in the same corner
    self.zb_mv_kitecd = gettime() + ( self.zb_tr_stuckend === 1 ? 2500 : 600 );
    self.zb_tr_stuckend = undefined;
    return 1;
}

// zb_tr_aw = away vector (closest zombies weigh most), zombie count and closest zombie within 900
horde()
{
    self.zb_tr_hn = 0;
    self.zb_tr_near = 9999;
    self.zb_tr_aw = ( 0, 0, 0 );
    foreach ( z in function_e93520ec766414ac( self.origin, 900 ) )
    {
        if ( !isalive( z ) )
            continue;
        self.zb_tr_zd = ( self.origin[ 0 ] - z.origin[ 0 ], self.origin[ 1 ] - z.origin[ 1 ], 0 );
        if ( length( self.zb_tr_zd ) > 1 )
            self.zb_tr_aw = self.zb_tr_aw + function_578d50d999d25ed0( self.zb_tr_zd ) * ( 300 / max( length( self.zb_tr_zd ), 60 ) );
        self.zb_tr_hn = self.zb_tr_hn + 1;
        if ( distance( self.origin, z.origin ) < self.zb_tr_near )
            self.zb_tr_near = distance( self.origin, z.origin );
    }
}

// running direction: sideways around the zombies, pushed away from them (closest weigh most) when close or health is low
orbit_want()
{
    self.zb_tr_away = self.zb_tr_aw;
    if ( length( self.zb_tr_away ) < 1 )
        self.zb_tr_away = function_44e25da2d51a2988( ( 0, function_de284a0228a3400e( 360 ), 0 ) );
    self.zb_tr_away = function_578d50d999d25ed0( self.zb_tr_away );
    // the closer the nearest zombie, the more the run turns straight away from the horde
    self.zb_tr_w = 0.35;
    if ( self.zb_tr_near < 400 )
        self.zb_tr_w = 0.7;
    if ( self.zb_tr_near < 250 )
        self.zb_tr_w = 1.4;
    if ( self.zb_tr_near < 150 )
        self.zb_tr_w = 2.0;
    if ( hp() <= ( level.zb_cfg_retreat_health ?? 75 ) / 100.0 && self.zb_tr_w < 1.6 )
        self.zb_tr_w = 1.6;
    self.zb_tr_want = function_578d50d999d25ed0( ( 0 - self.zb_tr_away[ 1 ], self.zb_tr_away[ 0 ], 0 ) * self.zb_tr_dir * 0.85 + self.zb_tr_away * self.zb_tr_w );
}

// new goal; other direction if nothing fits, then a plain flee step
orbit_pick()
{
    self.zb_tr_pick = gettime() + 900;
    self.zb_tr_prevd = ( 0, 0, 0 );
    if ( isdefined( self.zb_tr_goal ) && distance( self.zb_tr_goal, self.origin ) > 1 )
        self.zb_tr_prevd = function_578d50d999d25ed0( ( self.zb_tr_goal[ 0 ] - self.origin[ 0 ], self.zb_tr_goal[ 1 ] - self.origin[ 1 ], 0 ) );
    open_dir();
    orbit_want();
    if ( orbit_try( 420, 0.5 ) )
        return;
    self.zb_tr_dir = self.zb_tr_dir * -1;
    orbit_want();
    if ( orbit_try( 420, -999 ) ) // cornered: best point there is, rather than the straight flee below (it runs into walls)
        return;
    scan();
    self.zb_mv_kind = "kite";
    if ( flee_pick() )
        self.zb_tr_goal = self.zb_mv_goal;
}

// best of 16 navmesh points within r scoring above minscore: direction match x3, -2 per zombie within 160, -1 per zombie
// within 300, -1 near another bot's goal, -0.9 per wall side (wall_n), -1.5 if no room past the point (map edge).
// Only points 180+ away on the same floor; the path must exist and be under 1.6x the straight distance.
orbit_try( r, minscore )
{
    self.zb_tr_best = undefined;
    self.zb_tr_bests = minscore;
    self.zb_tr_pts = function_693614048320ba35( self.origin, r, 16 );
    if ( !isdefined( self.zb_tr_pts ) )
        return 0;
    foreach ( p in self.zb_tr_pts )
    {
        if ( !isdefined( p ) )
            continue;
        self.zb_tr_dz = p[ 2 ] - self.origin[ 2 ];
        self.zb_tr_flat = ( p[ 0 ] - self.origin[ 0 ], p[ 1 ] - self.origin[ 1 ], 0 );
        if ( self.zb_tr_dz > 64 || self.zb_tr_dz < -64 || length( self.zb_tr_flat ) < 180 )
            continue;
        self.zb_tr_s = function_429a27ff306f2454( function_578d50d999d25ed0( self.zb_tr_flat ), self.zb_tr_want ) * 3 - 2 * function_e93520ec766414ac( p, 160 ).size - function_e93520ec766414ac( p, 300 ).size + function_429a27ff306f2454( function_578d50d999d25ed0( self.zb_tr_flat ), self.zb_tr_prevd ) + function_429a27ff306f2454( function_578d50d999d25ed0( self.zb_tr_flat ), self.zb_tr_open ) * self.zb_tr_openw;
        foreach ( o in level.players )
            if ( isdefined( o ) && o != self && isdefined( o.zb_tr_goal ) && distance( o.zb_tr_goal, p ) < 150 )
                self.zb_tr_s = self.zb_tr_s - 1;
        if ( self.zb_tr_s <= self.zb_tr_bests )
            continue;
        self.zb_tr_s = self.zb_tr_s - 0.9 * wall_n( p ) - 1.5 * dead_end( p ) - 4 * in_gas( p );
        if ( self.zb_tr_s <= self.zb_tr_bests )
            continue;
        self.zb_tr_path = self function_b52ae56993e9cc76( self.origin, p );
        if ( !isdefined( self.zb_tr_path ) || self.zb_tr_path.size == 0 )
            continue;
        self.zb_tr_len = 0;
        self.zb_tr_prev = self.origin;
        foreach ( q in self.zb_tr_path )
        {
            self.zb_tr_len = self.zb_tr_len + distance( self.zb_tr_prev, q );
            self.zb_tr_prev = q;
        }
        if ( self.zb_tr_len > distance( self.origin, p ) * 1.6 + 64 )
            continue;
        self.zb_tr_best = p;
        self.zb_tr_bests = self.zb_tr_s;
    }
    if ( !isdefined( self.zb_tr_best ) )
        return 0;
    self.zb_tr_goal = self.zb_tr_best;
    self function_75794c5ddff5c061( self.zb_tr_goal, 32, "critical" ); // botsetscriptgoal
    return 1;
}

// 1: turn around; 2: stick move away from the horde + jump; 3+: any point within 200
train_unstick()
{
    self.zb_tr_stage = self.zb_tr_stage + 1;
    level.zb_status = "move train stuck " + self.zb_tr_stage + " " + self.name;
    if ( self.zb_tr_stage == 1 )
    {
        self.zb_tr_dir = self.zb_tr_dir * -1;
        orbit_pick();
        return;
    }
    if ( self.zb_tr_stage == 2 )
    {
        orbit_want();
        self function_aa816ed702e5243b( function_f20800b12e131138( self.zb_tr_away )[ 1 ], 0.6, 1 );
        self function_aba9ac6f872dc502( "jump", 0.2 );
        self.zb_tr_pick = gettime() + 700; // let the stick move play before a new goal
        return;
    }
    // 3: run back the way it came, if that spot is free of zombies (the way in is the way out of a corner)
    if ( self.zb_tr_stage == 3 && isdefined( self.zb_tr_crumb2 ) && distance( self.zb_tr_crumb2, self.origin ) > 80 && function_e93520ec766414ac( self.zb_tr_crumb2, 140 ).size == 0 )
    {
        self.zb_tr_goal = self.zb_tr_crumb2;
        self.zb_tr_crumb2 = undefined;
        self function_75794c5ddff5c061( self.zb_tr_goal, 32, "critical" );
        self.zb_tr_pick = gettime() + 1200;
        return;
    }
    // the most open close point, toward the middle of the walkable area
    open_dir();
    self.zb_tr_best = undefined;
    self.zb_tr_bests = -999;
    self.zb_tr_pts = function_693614048320ba35( self.origin, 300, 8 );
    if ( isdefined( self.zb_tr_pts ) )
        foreach ( p in self.zb_tr_pts )
        {
            if ( !isdefined( p ) || distance( p, self.origin ) < 100 )
                continue;
            self.zb_tr_s = 0 - wall_n( p ) - dead_end( p ) - 4 * in_gas( p ) - 2 * function_e93520ec766414ac( p, 160 ).size + 2 * function_429a27ff306f2454( function_578d50d999d25ed0( ( p[ 0 ] - self.origin[ 0 ], p[ 1 ] - self.origin[ 1 ], 0 ) ), self.zb_tr_open );
            if ( self.zb_tr_s <= self.zb_tr_bests )
                continue;
            self.zb_tr_path = self function_b52ae56993e9cc76( self.origin, p ); // unreachable points kept the bot in place
            if ( isdefined( self.zb_tr_path ) && self.zb_tr_path.size > 0 )
            {
                self.zb_tr_best = p;
                self.zb_tr_bests = self.zb_tr_s;
            }
        }
    if ( isdefined( self.zb_tr_best ) )
    {
        self.zb_tr_goal = self.zb_tr_best;
        self function_75794c5ddff5c061( self.zb_tr_goal, 32, "critical" );
        self.zb_tr_pick = gettime() + 900;
    }
}

// zb_tr_open = flat direction to the middle of the walkable area within 900 (mean of random navmesh points on this floor),
// zero when the bot is already there. zb_tr_openw = its weight in orbit picks: 0 in the open, up to 2 with walls on all sides.
open_dir()
{
    self.zb_tr_open = ( 0, 0, 0 );
    self.zb_tr_openw = 0.5 * wall_n( self.origin );
    self.zb_tr_osum = ( 0, 0, 0 );
    self.zb_tr_on = 0;
    self.zb_tr_opts = function_693614048320ba35( self.origin, 900, 12 );
    if ( !isdefined( self.zb_tr_opts ) )
        return;
    foreach ( q in self.zb_tr_opts )
        if ( isdefined( q ) && q[ 2 ] - self.origin[ 2 ] < 100 && self.origin[ 2 ] - q[ 2 ] < 100 )
        {
            self.zb_tr_osum = self.zb_tr_osum + q;
            self.zb_tr_on = self.zb_tr_on + 1;
        }
    if ( self.zb_tr_on == 0 )
        return;
    self.zb_tr_ov = self.zb_tr_osum / self.zb_tr_on - self.origin;
    self.zb_tr_ov = ( self.zb_tr_ov[ 0 ], self.zb_tr_ov[ 1 ], 0 );
    if ( length( self.zb_tr_ov ) > 60 )
        self.zb_tr_open = function_578d50d999d25ed0( self.zb_tr_ov );
}

// 1 if the navmesh stops within 220 past p in the running direction: running there ends at the map edge
dead_end( p )
{
    self.zb_tr_dask = p + function_578d50d999d25ed0( ( p[ 0 ] - self.origin[ 0 ], p[ 1 ] - self.origin[ 1 ], 0 ) ) * 220;
    self.zb_tr_dp = function_df9f501a2a0cbf4( self.zb_tr_dask );
    if ( !isdefined( self.zb_tr_dp ) || distance( ( self.zb_tr_dp[ 0 ], self.zb_tr_dp[ 1 ], 0 ), ( self.zb_tr_dask[ 0 ], self.zb_tr_dask[ 1 ], 0 ) ) > 60 || self.zb_tr_dp[ 2 ] - p[ 2 ] > 64 || p[ 2 ] - self.zb_tr_dp[ 2 ] > 64 )
        return 1;
    return 0;
}

// 0-4: sides of p where the navmesh stops within 110 (the snap lands elsewhere or on another floor)
wall_n( p )
{
    self.zb_tr_wn = 0;
    foreach ( a in [ 0, 90, 180, 270 ] )
    {
        self.zb_tr_wask = p + function_44e25da2d51a2988( ( 0, a, 0 ) ) * 110;
        self.zb_tr_wp = function_df9f501a2a0cbf4( self.zb_tr_wask );
        if ( !isdefined( self.zb_tr_wp ) || distance( ( self.zb_tr_wp[ 0 ], self.zb_tr_wp[ 1 ], 0 ), ( self.zb_tr_wask[ 0 ], self.zb_tr_wask[ 1 ], 0 ) ) > 40 || self.zb_tr_wp[ 2 ] - p[ 2 ] > 48 || p[ 2 ] - self.zb_tr_wp[ 2 ] > 48 )
            self.zb_tr_wn = self.zb_tr_wn + 1;
    }
    return self.zb_tr_wn;
}

// zombie near the next goal, or a close zombie roughly in the running direction
ahead_blocked()
{
    if ( !isdefined( self.zb_tr_goal ) )
        return 1;
    if ( function_e93520ec766414ac( self.zb_tr_goal, 120 ).size > 0 )
        return 1;
    self.zb_tr_fw = function_578d50d999d25ed0( self.zb_tr_goal - self.origin );
    foreach ( z in function_e93520ec766414ac( self.origin, 220 ) )
        if ( isalive( z ) && function_429a27ff306f2454( function_578d50d999d25ed0( z.origin - self.origin ), self.zb_tr_fw ) > 0.7 )
            return 1;
    return 0;
}

// sprint to open a gap; walk once there is one so the engine aim can shoot (zb_tr_near from horde())
train_sprint()
{
    if ( self.zb_tr_spr == 0 && self.zb_tr_near < 260 )
        self.zb_tr_spr = 1;
    else if ( self.zb_tr_spr == 1 && self.zb_tr_near > 420 )
        self.zb_tr_spr = 0;
    // boxed in (3+ zombies within 120, or the bot is not moving): sprinting can't push through bodies and
    // a sprinting bot does not shoot, so stop sprinting and let the engine aim shoot a gap
    if ( self.zb_tr_stage > 0 || function_e93520ec766414ac( self.origin, 120 ).size >= 3 )
        self.zb_tr_spr = 0;
    self function_9dfcfc6e680af2db( "force_sprint", self.zb_tr_spr );
}

// protect players: hug a low-health host (downed host is the core revive's job)
protect()
{
    if ( isdefined( self.zb_busy ) || self.zb_mode == "stay" || !isalive( self.zb_mv_host ) || self.zb_mv_host hp() >= 0.5 )
        return 0;
    self.zb_busy = "protect";
    level.zb_status = "move protect host " + self.name;
    self.zb_mv_until = gettime() + 10000;
    while ( gettime() < self.zb_mv_until && isalive( self ) && isalive( self.zb_mv_host ) && !any_downed() && self.zb_mv_host hp() < 0.6 && self.zb_busy === "protect" && function_e93520ec766414ac( self.origin, 180 ).size == 0 )
    {
        if ( distance( self.origin, self.zb_mv_host.origin ) > 150 )
            self function_75794c5ddff5c061( self.zb_mv_host.origin, 100, "critical" );
        wait 0.5;
    }
    if ( self.zb_busy === "protect" )
    {
        self function_cb0d368fa87a2b78();
        self.zb_busy = undefined;
    }
    self.zb_mv_wgoal = undefined;
    return 1;
}

// bot_buy_door / bot_clear_debris: remote buy of the closest door within 300 (engineer 500), one bot per door for 4 s
// BO7 doors and debris are both doorbuy triggers in level.var_7cfb92ddbd4165 (SB script_681a06cc8e9fcb34.gsc:414)
doors()
{
    if ( isdefined( self.zb_busy ) || !isdefined( level.zb_door_buy ) || !isdefined( level.var_7cfb92ddbd4165 ) || gettime() < ( self.zb_mv_doorcd ?? 0 ) )
        return 0;
    self.zb_mv_doorcd = gettime() + 1000;
    self.zb_mv_range = ( ( self.zb_pers ?? "allrounder" ) == "engineer" ? 500 : 300 );
    self.zb_door = undefined;
    foreach ( t in level.var_7cfb92ddbd4165 )
    {
        // interact .var_82e5b92a84918d29 = bought (:1115), .var_df00f5fbf4a6d195 = disabled (:973); cost .var_e2ea5c9302351a97
        if ( !isdefined( t ) || !isdefined( t.var_4cf63ec91b753a3c ) || istrue( t.var_4cf63ec91b753a3c.var_82e5b92a84918d29 ) || istrue( t.var_4cf63ec91b753a3c.var_df00f5fbf4a6d195 ) )
            continue;
        if ( ( t.script_noteworthy ?? "" ) == "barrier_unpurchaseable_trigger" || ( t.var_e2ea5c9302351a97 ?? 0 ) <= 0 )
            continue;
        // original bot_can_spend_on_map: on starter guns, keep 1500 after the door (shortcut: starter = no gun bought yet, no BO7 weapon tier)
        if ( ( self.zb_weapons_bought ?? 0 ) == 0 && isdefined( self.var_8b69ecbd466a79fa ) && ( self.var_8b69ecbd466a79fa[ "score" ] ?? 0 ) - t.var_e2ea5c9302351a97 < 1500 )
            continue;
        if ( gettime() < ( t.zb_fail ?? 0 ) || ( gettime() < ( t.zb_claim ?? 0 ) && t.zb_claimer != self ) )
            continue;
        if ( distance( self.origin, t.origin ) > self.zb_mv_range )
            continue;
        if ( !isdefined( self.zb_door ) || distance( self.origin, t.origin ) < distance( self.origin, self.zb_door.origin ) )
            self.zb_door = t;
    }
    if ( !isdefined( self.zb_door ) )
        return 0;
    self.zb_door.zb_claim = gettime() + 4000;
    self.zb_door.zb_claimer = self;
    self.zb_mv_pts0 = isdefined( self.var_8b69ecbd466a79fa ) ? ( self.var_8b69ecbd466a79fa[ "score" ] ?? 0 ) : 0;
    self thread [[ level.zb_door_buy ]](); // zm_bots_move_api.gsc
    wait 3; // bought flag may only be set after the door anim; 1.5 s counted some buys as failures
    // in game the doors opened but the counter stayed 0: the bought flag is not set (or not there), so points spent count too
    if ( isdefined( self.zb_door ) && ( istrue( self.zb_door.var_4cf63ec91b753a3c.var_82e5b92a84918d29 ) || ( isdefined( self.var_8b69ecbd466a79fa ) && ( self.var_8b69ecbd466a79fa[ "score" ] ?? 0 ) < self.zb_mv_pts0 ) ) )
    {
        self.zb_doors_opened = ( self.zb_doors_opened ?? 0 ) + 1;
        level.zb_status = "move door opened by " + self.name;
    }
    else if ( isdefined( self.zb_door ) )
        self.zb_door.zb_fail = gettime() + 30000; // not affordable, power off or buy failed: retry later
    return 1;
}

// bot_update_wander / get_wander_location: random navmesh spot 120-600 around the host, radius 100, not within 150 of another bot's spot
wander()
{
    // another module owns movement (buy, power-up): drop the spot, its goal was cleared or replaced
    if ( isdefined( self.zb_busy ) || ( self.zb_mode != "wander" && self.zb_mode != "wander_further" ) )
    {
        self.zb_mv_wgoal = undefined;
        self.zb_mv_wandering = undefined;
        return;
    }
    if ( isdefined( self.zb_mv_wgoal ) && distance( self.origin, self.zb_mv_wgoal ) > 100 && gettime() < self.zb_mv_wuntil )
        return;
    if ( !istrue( self.zb_mv_wandering ) )
        level.zb_status = "move wander " + self.name;
    self.zb_mv_wandering = 1;
    self.zb_mv_wgoal = function_df9f501a2a0cbf4( self.zb_mv_host.origin + function_44e25da2d51a2988( ( 0, function_de284a0228a3400e( 360 ), 0 ) ) * function_e6b922a34162edc2( 120, 600 ) ); // SB script_23db6f5c71b1807a.gsc:497-500
    // original wander_further_get_wander_location: a spot up to 3000 from the bot itself, at least 20% of that away.
    // shortcut: no visited-spot memory (the original skips recently seen spots); add it if bots keep looping back.
    if ( self.zb_mode == "wander_further" )
        self.zb_mv_wgoal = function_df9f501a2a0cbf4( self.origin + function_44e25da2d51a2988( ( 0, function_de284a0228a3400e( 360 ), 0 ) ) * function_e6b922a34162edc2( 600, 3000 ) );
    if ( !isdefined( self.zb_mv_wgoal ) )
        return;
    foreach ( p in level.players )
        if ( isdefined( p ) && p != self && isdefined( p.zb_mv_wgoal ) && distance( p.zb_mv_wgoal, self.zb_mv_wgoal ) < 150 )
            self.zb_mv_wgoal = undefined;
    if ( !isdefined( self.zb_mv_wgoal ) )
        return;
    self.zb_mv_wuntil = gettime() + ( self.zb_mode == "wander_further" ? 30000 : 12000 );
    self function_75794c5ddff5c061( self.zb_mv_wgoal, 100, "critical" );
}

stuck_reset()
{
    self.zb_mv_anchor = self.origin;
    self.zb_mv_anct = gettime();
    self.zb_mv_stage = 0;
    self.zb_mv_fart = undefined;
}

// bot_watchdog_think / bot_unstick: no 120-unit progress while not legitimately idle -> 4 s jump, 6 s strafe, 10 s new goal
// Teleport to host is NOT in the original ("never teleports"): off unless zb_auto_teleport 1, then only when free and > 1500 from host for 20 s.
unstuck()
{
    if ( isdefined( self.zb_busy ) || self.zb_mode == "stay" )
    {
        stuck_reset();
        return;
    }
    if ( distance( self.origin, self.zb_mv_anchor ) > 120 || ( self.zb_mode == "follow" && distance( self.origin, self.zb_mv_host.origin ) < 400 ) ) // above the core follow range (350) so a parked bot is not "stuck"
    {
        self.zb_mv_anchor = self.origin;
        self.zb_mv_anct = gettime();
        self.zb_mv_stage = 0;
    }
    if ( self.zb_mv_stage == 0 && gettime() - self.zb_mv_anct > 4000 )
    {
        self.zb_mv_stage = 1;
        level.zb_status = "move unstuck jump " + self.name;
        self function_aba9ac6f872dc502( "jump", 0.2 ); // ZM script_18d7039086efdb01.gsc:2064
    }
    else if ( self.zb_mv_stage == 1 && gettime() - self.zb_mv_anct > 6000 )
    {
        self.zb_mv_stage = 2;
        self.zb_mv_goal = function_df9f501a2a0cbf4( self.origin + function_44e25da2d51a2988( ( 0, function_de284a0228a3400e( 360 ), 0 ) ) * function_e6b922a34162edc2( 150, 200 ) );
        if ( isdefined( self.zb_mv_goal ) )
        {
            level.zb_status = "move unstuck strafe " + self.name;
            self.zb_busy = "unstuck";
            self function_75794c5ddff5c061( self.zb_mv_goal, 32, "critical" );
            wait 2;
            if ( self.zb_busy === "unstuck" )
            {
                self function_cb0d368fa87a2b78();
                self.zb_busy = undefined;
            }
        }
    }
    else if ( self.zb_mv_stage == 2 && gettime() - self.zb_mv_anct > 10000 )
    {
        self.zb_mv_stage = 0;
        self.zb_mv_anct = gettime();
        level.zb_status = "move unstuck new goal " + self.name;
        self function_cb0d368fa87a2b78();
        self.zb_mv_wgoal = undefined; // wander picks a new spot; follow: core re-sets the host goal next tick
    }
    if ( !istrue( level.zb_cfg_auto_teleport ) || self.zb_mode == "wander_further" || distance( self.origin, self.zb_mv_host.origin ) < 1500 || !isalive( self.zb_mv_host ) )
    {
        self.zb_mv_fart = undefined;
        return;
    }
    if ( !isdefined( self.zb_mv_fart ) )
        self.zb_mv_fart = gettime();
    if ( gettime() - self.zb_mv_fart < 20000 )
        return;
    level.zb_status = "move teleport to host " + self.name;
    self function_a544338816001600( self.zb_mv_host.origin + ( 40, 0, 0 ) ); // setorigin, as core bot_start
    stuck_reset();
}
