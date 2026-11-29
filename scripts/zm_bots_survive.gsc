#using scripts\common\callbacks;
#using script_8c8e132af264960;
#using script_25a8fa2ac8997425;

#namespace zm_bots_survive;

// Port of the original bot_max_health / bot_infinite_ammo: bots get 500 health (1000 with Juggernog), +15% per round
// after round 10 (not in the original), and their
// reserve ammo is refilled. Same calls FuzMenu uses on players (zm_mod_menu.gsc:5481 self.health = self.maxhealth,
// :3126 givemaxammo over player.primaryinventory). Owned perks: var_298fe7dcdb17fe4f, as zm_bots_buy.gsc has_perk.
// Damage cut (not in the original): victim damage callback #"hash_652eb614ba902b3d", same registration as the cne mod
// (zm_cne.gsc:161). srvbase reads params.var_a87b62c261a8d114 back right after it and before armor
// (script_4c9f3a24feabde1f.gsc:4018-4037); srvbase edits it the same way (script_735b08cf01d9642a.gsc:71-78).
// Faster regen (not in the original): playerHealth multipliers, set the same way as script_2b7a4e867f583b30.gsc:508-509.
// Self revive (not in the original): lastStand::exit( "last_stand_self_revive" ), public in SB script_8c8e132af264960.gsc:678,
// called the same way by SB script_1bf41126054f4e1d.gsc:127 (bots cannot hold the self-revive button).
// Grace: victim.var_ea8cc98553537542 = the spawn protection the damage pipeline checks before any damage
// (SB script_4c9f3a24feabde1f.gsc:343), set/cleared the same way by SB script_1c11c2bfe421dedc.gsc:137/153.

autoexec init()
{
    if ( !isdefined( level.zb_mods ) )
        level.zb_mods = [];
    level.zb_mods[ level.zb_mods.size ] = &think;
    level callback::add( #"hash_652eb614ba902b3d", &on_damaged );
}

// self = victim. No wait: the damage is read back as soon as the callback returns.
on_damaged( params )
{
    if ( !isdefined( self ) || !isplayer( self ) || !isbot( self ) || !isdefined( self.zmbots ) || !isdefined( params ) || !isdefined( params.var_a87b62c261a8d114 ) )
        return;
    if ( isdefined( params.var_917e21c98d80255e ) && isplayer( params.var_917e21c98d80255e ) )
        return;
    self.zb_dmg_in = params.var_a87b62c261a8d114;
    // ground zones (Z-Rex toxic gas SB script_d6d19e875fd7d86.gsc:326, frost aoe SB script_6b7b57fa7cab7915.gsc:277) hit with
    // the zone centre as the damage point (params.var_3652debfa8ff37f2, SB script_4c9f3a24feabde1f.gsc:4021): zm_bots_move.gsc runs out
    if ( isdefined( params.var_3652debfa8ff37f2 ) && ( params.var_f5a880abf0b199dc === "MOD_ELEMENTAL_TOXIC" || params.var_f5a880abf0b199dc === "MOD_ELEMENTAL_COLD" ) )
    {
        self.zb_gas_org = params.var_3652debfa8ff37f2;
        self.zb_gas_t = gettime();
    }
    // trigger_hurt = lava, gas, out of map (precedent script_6d5ed2f75337b699.gsc:564)
    if ( isdefined( params.var_917e21c98d80255e ) && ( params.var_917e21c98d80255e.classname ?? "" ) == "trigger_hurt" )
        params.var_a87b62c261a8d114 = int( params.var_a87b62c261a8d114 * ( level.zb_cfg_hazard_pct ?? 10 ) / 100.0 );
    else
    {
        params.var_a87b62c261a8d114 = int( params.var_a87b62c261a8d114 * ( level.zb_cfg_damage_pct ?? 60 ) / 100.0 );
        // late-round hits took 1/3 of a bot's health in game (376 at round 12): cap one hit at N% of max health
        if ( ( level.zb_cfg_hit_cap ?? 15 ) > 0 && ( self.maxhealth ?? 0 ) > 0 && params.var_a87b62c261a8d114 > int( self.maxhealth * ( level.zb_cfg_hit_cap ?? 15 ) / 100.0 ) )
            params.var_a87b62c261a8d114 = int( self.maxhealth * ( level.zb_cfg_hit_cap ?? 15 ) / 100.0 );
        // a hit that leaves the bot low: a short window with no damage so it can run (callback must not wait: thread)
        if ( ( level.zb_cfg_grace ?? 1000 ) > 0 && ( self.maxhealth ?? 0 ) > 0 && self.health - params.var_a87b62c261a8d114 < self.maxhealth * 0.35 && gettime() >= ( self.zb_grace_cd ?? 0 ) )
        {
            self.zb_grace_cd = gettime() + 5000;
            self thread grace( level.zb_cfg_grace ?? 1000 );
        }
    }
    // zb_debug 1 proof that the cut runs, at most every 5 s per bot
    if ( gettime() >= ( self.zb_dmg_say ?? 0 ) )
    {
        self.zb_dmg_say = gettime() + 5000;
        level.zb_status = "damage " + self.zb_dmg_in + " -> " + params.var_a87b62c261a8d114 + " hp " + self.health + "/" + self.maxhealth + " " + ( params.var_f5a880abf0b199dc ?? "?" ) + " " + self.name;
    }
}

grace( ms )
{
    self endon( #"disconnect" );
    self.var_ea8cc98553537542 = 1;
    wait ms / 1000.0;
    self.var_ea8cc98553537542 = 0;
}

// downed for zb_self_revive s and still down: get up, at most zb_self_revive_round times per round
self_revive()
{
    if ( !isdefined( self.zb_down_t ) )
        self.zb_down_t = gettime();
    if ( ( self.zb_sr_round ?? -1 ) != ( level.round_number ?? 0 ) )
    {
        self.zb_sr_round = level.round_number ?? 0;
        self.zb_sr_n = 0;
    }
    if ( ( level.zb_cfg_self_revive ?? 10 ) <= 0 || self.zb_sr_n >= ( level.zb_cfg_self_revive_round ?? 1 ) || gettime() - self.zb_down_t < ( level.zb_cfg_self_revive ?? 10 ) * 1000 )
        return;
    self.zb_sr_n = self.zb_sr_n + 1;
    level.zb_status = "self revive " + self.name;
    self lastStand::exit( "last_stand_self_revive" );
    if ( ( level.zb_cfg_grace ?? 1000 ) > 0 )
        self thread grace( ( level.zb_cfg_grace ?? 1000 ) * 3 );
}

// The game takes perks on revive (SB script_25a8fa2ac8997425.gsc:1416-1426). Up again: wait 2 s for its revive code to end,
// then give back the missing ones with the call FuzMenu uses (menu_grant_perk, zm_mod_menu.gsc:8743). Snapshot while up.
keep_perks()
{
    if ( istrue( self.zb_pk_down ) )
    {
        self.zb_pk_down = undefined;
        self.zb_pk_back = gettime() + 2000;
    }
    if ( isdefined( self.zb_pk_back ) )
    {
        if ( gettime() < self.zb_pk_back )
            return;
        self.zb_pk_back = undefined;
        if ( ( level.zb_cfg_keep_perks ?? 1 ) == 1 && isdefined( self.zb_pk_keep ) )
            foreach ( p in self.zb_pk_keep )
                if ( !self namespace_377106c4017f7cda::function_e183e1e4f906ec3b( p ) )
                    self namespace_377106c4017f7cda::function_a969ec70f9242aa4( p, 0 );
    }
    self.zb_pk_keep = self namespace_377106c4017f7cda::function_dd0c371138c3ae0d();
}

think()
{
    self endon( #"disconnect" );
    for ( ;; )
    {
        wait 1;
        if ( isalive( self ) && istrue( self.var_d0697a2251283e17 ) )
        {
            self_revive();
            self.zb_pk_down = 1;
        }
        else
            self.zb_down_t = undefined;
        if ( !isalive( self ) ) // bled out: a respawn starts with no perks, as for players
        {
            self.zb_pk_keep = undefined;
            self.zb_pk_down = undefined;
        }
        if ( !isalive( self ) || istrue( self.var_d0697a2251283e17 ) )
            continue;
        keep_perks();
        if ( ( level.zb_cfg_max_health ?? 500 ) > 0 )
        {
            self.zb_hp_want = level.zb_cfg_max_health ?? 500;
            if ( isdefined( self.var_298fe7dcdb17fe4f ) && isdefined( self.var_298fe7dcdb17fe4f[ "specialty_juggernog" ] ) )
                self.zb_hp_want = self.zb_hp_want * 2;
            // zombie melee damage grows with the round (srvbase script_17aac58f7828f476.gsc:52-77, "damagescalinground"); the bot health follows it
            if ( ( level.round_number ?? 0 ) > 10 )
                self.zb_hp_want = int( self.zb_hp_want * ( 1 + ( level.round_number - 10 ) * ( level.zb_cfg_health_round ?? 15 ) / 100.0 ) );
            // the game resets maxhealth on spawn, revive and perk changes: re-apply and fill up once each time
            if ( !isdefined( self.maxhealth ) || self.maxhealth != self.zb_hp_want )
            {
                self.maxhealth = self.zb_hp_want;
                self.health = self.zb_hp_want;
            }
        }
        // heal rate x1.5 and regen delay x0.6, unless another effect already gives more (script_65a96ea484cf876d.gsc:369-440 / :810-905)
        if ( ( level.zb_cfg_fast_regen ?? 1 ) == 1 )
        {
            if ( ( self.var_e6a8138052022574 ?? 1 ) < 1.5 )
                self.var_e6a8138052022574 = 1.5;
            if ( ( self.var_6e8d4ecf936120c ?? 1 ) > 0.6 )
                self.var_6e8d4ecf936120c = 0.6;
        }
        self.zb_ammo_t = ( self.zb_ammo_t ?? 0 ) + 1;
        if ( istrue( level.zb_cfg_infinite_ammo ?? 1 ) && self.zb_ammo_t % 5 == 0 && isdefined( self.primaryinventory ) )
            foreach ( w in self.primaryinventory )
                self givemaxammo( w );
    }
}
