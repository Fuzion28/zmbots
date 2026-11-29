#using script_1f6b7243f8d72fef;
#using scripts\mp\zm\systems\zm_armor;

#namespace zm_bots_armor;

// Bots never insert their armor plates. When a bot has armor room, a plate in its stash and took no armor
// damage for 2 s, put one plate in, one per second like a quick player would.
// What the game does on a plate insert (armor, script_1f6b7243f8d72fef.gsc:1999-2017): armor health + plate
// value (function_cb22658f54166b6b), then plate count - 1. Public calls only: function_6a2b9bcb602048f sets armor
// health and refreshes it (:606), function_164c824617d7e8d7( -1 ) removes a plate (:693, the game does the same
// in script_6452c708dfd9cdbb.gsc:108). Fields: armor health .var_f0c9e2c7c2b57263, max .var_208247d6c5edea95.
// Own file: if Kronos refuses to link the armor:: calls, only this module is lost.
// Armor absorb (not in the original): the ZM vest code asks self.var_bba1e16138d312c8 for the absorbed part of a hit
// when it is set (script_315d0ecfeb067b1c.gsc:593-596; default 45/58/65% by vest tier, :561-591). A map script swaps it
// for a while and puts the old one back (zm script_58ee1ed454d66da8.gsc:702-789), so it is only set when empty.
// unverified in game

autoexec init()
{
    if ( !isdefined( level.zb_mods ) )
        level.zb_mods = [];
    level.zb_mods[ level.zb_mods.size ] = &think;
}

think()
{
    self endon( #"disconnect" );
    self thread spawn_vest();
    for ( ;; )
    {
        wait 1;
        if ( !isalive( self ) || istrue( self.var_d0697a2251283e17 ) )
            continue;
        if ( ( level.zb_cfg_armor_absorb ?? 80 ) > 0 && !isdefined( self.var_bba1e16138d312c8 ) )
            self.var_bba1e16138d312c8 = &absorb;
        self.zb_ar_now = self.var_f0c9e2c7c2b57263 ?? 0;
        if ( self.zb_ar_now < ( self.zb_ar_last ?? 0 ) )
            self.zb_ar_hit = gettime();
        self.zb_ar_last = self.zb_ar_now;
        if ( ( self.var_208247d6c5edea95 ?? 0 ) <= 0 || self.zb_ar_now >= self.var_208247d6c5edea95 )
            continue;
        // testers: the 2 s without an armor hit almost never came in the horde, so bots ran with empty armor
        if ( ( level.zb_cfg_armor_refill ?? 1 ) != 1 && gettime() - ( self.zb_ar_hit ?? 0 ) < 2000 )
            continue;
        if ( ( level.zb_cfg_armor_refill ?? 1 ) != 1 && self armor::function_22290101992e4874() <= 0 )
            continue;
        self armor::function_6a2b9bcb602048f( min( self.var_208247d6c5edea95, self.zb_ar_now + max( 1, self armor::function_cb22658f54166b6b() ) ) );
        if ( self armor::function_22290101992e4874() > 0 ) // refill mode with an empty stash: the plate comes from nowhere
            self armor::function_164c824617d7e8d7( -1 );
        self.zb_ar_last = self.var_f0c9e2c7c2b57263 ?? 0;
    }
}

// Spawn vest (not in the original): each spawn, vest level zb_spawn_vest, full armor and a full plate stash. Same calls as
// the FuzMenu coop armor option (zm_armor::give_armor, then what the Full Armor power-up does, script_2c6f3a7de62eb35b.gsc:73-80).
spawn_vest()
{
    self endon( #"disconnect" );
    for ( ;; ) // module threads start once per bot: re-arm after every respawn
    {
        while ( !isalive( self ) )
            wait 0.5;
        wait 1; // let the game's own spawn armor setup run first
        if ( ( level.zb_cfg_spawn_vest ?? 3 ) > 0 && isalive( self ) )
        {
            if ( ( self.platecarrierlevel ?? 0 ) < level.zb_cfg_spawn_vest )
                self zm_armor::give_armor( level.zb_cfg_spawn_vest );
            if ( ( self.var_208247d6c5edea95 ?? 0 ) > 0 )
            {
                self armor::function_6a2b9bcb602048f( self.var_208247d6c5edea95 );
                self armor::function_164c824617d7e8d7( self armor::function_db9ebf086f67fe92() );
            }
        }
        while ( isalive( self ) )
            wait 0.5;
    }
}

// absorbed part of a hit while the bot has armor (params as the vest code passes them)
absorb( damage, attacker, inflictor, mod )
{
    return damage * ( level.zb_cfg_armor_absorb ?? 80 ) / 100.0;
}
