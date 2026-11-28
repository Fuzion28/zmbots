#using scripts\common\weapon;

#namespace zm_bots_loadout;

// Spawn gun (not in the original): each spawn, bots get a plain VST (sat_sm_bear: 1st SMG in the game's name order, the
// same order as the FuzMenu SMG list) with full ammo. Same build + load + give as FuzMenu (menu_give_wonder). zb_spawn_vst 0 = off.
// No int locals (they read back undefined in game): all state is in self.zb_lo_* fields. Unverified in game.

autoexec init()
{
    if ( !isdefined( level.zb_mods ) )
        level.zb_mods = [];
    level.zb_mods[ level.zb_mods.size ] = &think;
}

think()
{
    self endon( #"disconnect" );
    for ( ;; ) // module threads start once per bot: re-arm after every respawn
    {
        while ( !isalive( self ) )
            wait 0.5;
        wait 1.5; // after the game's spawn loadout
        if ( ( level.zb_cfg_spawn_vst ?? 1 ) == 1 && isalive( self ) )
            give_vst();
        while ( isalive( self ) )
            wait 0.5;
    }
}

give_vst()
{
    if ( !isdefined( level.weaponmapdata ) || ( !isdefined( level.weaponmapdata[ "sat_sm_bear" ] ) && !weaponexists( "sat_sm_bear" ) ) )
        return;
    self.zb_lo_w = weapon::buildweapon( "sat_sm_bear", getweapondefaultattachments( "sat_sm_bear" ) );
    if ( !isdefined( self.zb_lo_w ) || isnullweapon( self.zb_lo_w ) )
        return;
    self loadweaponsforplayer( [ self.zb_lo_w ], 1 );
    for ( self.zb_lo_i = 0; self.zb_lo_i < 100 && !self hasloadedviewweapons( [ self.zb_lo_w ] ); self.zb_lo_i++ )
        wait 0.1;
    self giveweapon( self.zb_lo_w, undefined, 0, -1, 0 );
    self assignweaponprimaryslot( self.zb_lo_w );
    self switchtoweapon( self.zb_lo_w );
    self givemaxammo( self.zb_lo_w );
    if ( ( weaponclipsize( self.zb_lo_w ) ?? 0 ) > 0 )
        self setweaponammoclip( self.zb_lo_w, weaponclipsize( self.zb_lo_w ) );
    level.zb_status = "loadout: VST given to " + self.name;
}

