// =============================================================================
//  ZM DEV COMMANDS  (by DodoJosh)  -  testing commands for any zombies map
// -----------------------------------------------------------------------------
//  Type in the console (~):     /modvar dev god
//                               /modvar dev points:50000
//                               /modvar dev round:20
//  or bind keys:                /bind F1 "modvar dev god"
//  (BO3 retail blocks /set for custom dvars - mods + custom maps use /modvar)
//  Use : instead of spaces (points:50000), or quotes:  /modvar dev "points 50000"
//
//  Commands only work for the HOST, and only while DEV_ENABLED is true.
//  ** Set DEV_ENABLED to false (or remove the init line) before you publish! **
//
//  Type  /modvar dev help  in game for the full list
//
//  SETUP
//    1) copy this file to  usermaps\<map>\scripts\zm\zm_dev_commands.gsc
//    2) <map>.zone:        scriptparsetree,scripts/zm/zm_dev_commands.gsc
//    3) <map>.gsc:         #using scripts\zm\zm_dev_commands;
//                          zm_dev_commands::init();      (in main, after zm_usermap::main())
// =============================================================================

#using scripts\codescripts\struct;
#using scripts\shared\array_shared;
#using scripts\shared\flag_shared;
#using scripts\shared\laststand_shared;
#using scripts\shared\util_shared;
#using scripts\shared\ai\zombie_utility;

#insert scripts\shared\shared.gsh;

#using scripts\zm\_zm_laststand;
#using scripts\zm\_zm_perks;
#using scripts\zm\_zm_powerups;
#using scripts\zm\_zm_score;
#using scripts\zm\_zm_utility;
#using scripts\zm\_zm_weapons;

#namespace zm_dev_commands;

// ---- SETTINGS ---------------------------------------------------------------
#define DEV_ENABLED     true        // false = every command is switched off (do this before publishing!)
#define DEV_DVAR        "dev"       // the console variable you type commands into
// -----------------------------------------------------------------------------

function init()
{
    if ( !DEV_ENABLED )
        return;
    ModVar( DEV_DVAR, "" );          // register it as a modvar so the console can change it
    level.dev_freeze = false;
    level.dev_nospawn = false;
    level.dev_onehit = false;
    level thread dev_listen();
    level thread dev_welcome();
}

function dev_welcome()
{
    level flag::wait_till( "initial_blackscreen_passed" );
    wait 2;
    e = dev_host();
    if ( isDefined( e ) )
        e IPrintLn( "^3DEV COMMANDS ON^7 - type ^5/modvar dev help^7 in the console" );
}

function dev_host()
{
    foreach ( p in GetPlayers() )
    {
        if ( p IsHost() )
            return p;
    }
    a = GetPlayers();
    if ( a.size )
        return a[ 0 ];
    return undefined;
}

// =============================================================================
//  COMMAND LISTENER
// =============================================================================
function dev_listen()
{
    while ( true )
    {
        str = GetDvarString( DEV_DVAR );
        if ( isDefined( str ) && str != "" )
        {
            ModVar( DEV_DVAR, "" );          // register it as a modvar so the console can change it
            e = dev_host();
            if ( isDefined( e ) )
                e dev_run( str );
        }
        wait 0.1;
    }
}

// splits "points 50000" and "points:50000" the same way (binds can't easily use spaces)
function dev_split( str )
{
    a_out = [];
    foreach ( str_word in StrTok( str, " " ) )
    {
        foreach ( str_part in StrTok( str_word, ":" ) )
            a_out[ a_out.size ] = str_part;
    }
    return a_out;
}

function arg_int( a, n, n_default )
{
    if ( a.size > n )
        return Int( a[ n ] );
    return n_default;
}

function msg( str )   { self IPrintLn( "^3[DEV]^7 " + str ); }

// self = host player
function dev_run( str_line )
{
    a = dev_split( ToLower( str_line ) );
    if ( !a.size )
        return;
    cmd = a[ 0 ];

    switch ( cmd )
    {
        // ---------------------------------------------------------- help
        case "help":
            self thread dev_help();
            break;

        // ---------------------------------------------------------- player
        case "god":
            self.dev_god = !IS_TRUE( self.dev_god );
            if ( self.dev_god ) self EnableInvulnerability(); else self DisableInvulnerability();
            self msg( "God mode " + on_off( self.dev_god ) );
            self thread dev_god_keep();
            break;
        case "ammo":
            self.dev_ammo = !IS_TRUE( self.dev_ammo );
            self msg( "Infinite ammo " + on_off( self.dev_ammo ) );
            if ( self.dev_ammo ) self thread dev_ammo_loop();
            break;
        case "ufo":
            self.dev_ufo = !IS_TRUE( self.dev_ufo );
            self msg( "UFO (hold Jump to fly) " + on_off( self.dev_ufo ) );
            if ( self.dev_ufo ) self thread dev_ufo_loop();
            break;
        case "notarget":
            self.ignoreme = !IS_TRUE( self.ignoreme );
            self msg( "Zombies ignore you " + on_off( self.ignoreme ) );
            break;
        case "speed":
            n = 1.0;
            if ( a.size > 1 ) n = Float( a[ 1 ] );
            self SetMoveSpeedScale( n );
            self msg( "Move speed x" + n );
            break;
        case "heal":
            self.health = self.maxhealth;
            self msg( "Full health" );
            break;
        case "down":
            if ( IS_TRUE( self.dev_god ) ) { self.dev_god = false; self DisableInvulnerability(); }
            self DoDamage( self.health + 100, self.origin );
            break;
        case "revive":
            foreach ( p in GetPlayers() )
            {
                if ( p laststand::player_is_in_laststand() )
                    p zm_laststand::auto_revive( p );
            }
            self msg( "Revived everyone" );
            break;
        case "points":
            n = arg_int( a, 1, 10000 );
            self zm_score::add_to_player_score( n );
            self msg( "+" + n + " points" );
            break;
        case "maxpoints":
            n = 4000000 - self.score;
            if ( n > 0 ) self zm_score::add_to_player_score( n );
            break;
        case "nopoints":
            if ( self.score > 0 ) self zm_score::minus_to_player_score( self.score );
            break;
        case "perks":
            self thread dev_all_perks();
            self msg( "All perks" );
            break;
        case "perk":
            if ( a.size > 1 ) self dev_give_perk( a[ 1 ] );
            break;
        case "noperks":
            self thread dev_lose_perks();
            break;
        case "listperks":
            self thread dev_list( "perks" );
            break;

        // ---------------------------------------------------------- weapons
        case "give":
            if ( a.size > 1 )
            {
                w = GetWeapon( a[ 1 ] );
                if ( !isDefined( w ) || w == level.weaponnone ) self msg( "^1No weapon called " + a[ 1 ] );
                else { self zm_weapons::weapon_give( w ); self msg( "Gave " + a[ 1 ] ); }
            }
            break;
        case "pap":
            self dev_pap_current();
            break;
        case "unpap":
            w = self GetCurrentWeapon();
            if ( zm_weapons::is_weapon_upgraded( w ) )
            {
                w_base = zm_weapons::get_base_weapon( w );
                self TakeWeapon( w ); self GiveWeapon( w_base ); self GiveStartAmmo( w_base ); self SwitchToWeapon( w_base );
            }
            break;
        case "maxammo":
            foreach ( w in self GetWeaponsList( true ) )
                self GiveMaxAmmo( w );
            self msg( "All ammo refilled" );
            break;
        case "weapon":
            w = self GetCurrentWeapon();
            self msg( "Holding: " + w.name );
            break;
        case "listweapons":
            self thread dev_list( "weapons" );
            break;

        // ---------------------------------------------------------- zombies / rounds
        case "round":
            n = arg_int( a, 1, level.round_number + 1 );
            dev_set_round( n );
            self msg( "Going to round " + n );
            break;
        case "next":
            dev_set_round( level.round_number + 1 );
            break;
        case "killall":
            dev_kill_all();
            self msg( "Killed every zombie" );
            break;
        case "nospawn":
            level.dev_nospawn = !IS_TRUE( level.dev_nospawn );
            if ( level flag::exists( "spawn_zombies" ) )
            {
                if ( level.dev_nospawn ) level flag::clear( "spawn_zombies" ); else level flag::set( "spawn_zombies" );
            }
            self msg( "Zombie spawning " + on_off( !level.dev_nospawn ) );
            break;
        case "freeze":
            level.dev_freeze = !IS_TRUE( level.dev_freeze );
            if ( level.dev_freeze ) level thread dev_freeze_loop();
            self msg( "Zombies frozen " + on_off( level.dev_freeze ) );
            break;
        case "onehit":
            level.dev_onehit = !IS_TRUE( level.dev_onehit );
            if ( level.dev_onehit ) level thread dev_onehit_loop();
            self msg( "One-hit zombies " + on_off( level.dev_onehit ) );
            break;
        case "zspeed":
            str_speed = "sprint";
            if ( a.size > 1 ) str_speed = a[ 1 ];
            foreach ( ai in GetAITeamArray( level.zombie_team ) )
            {
                if ( isDefined( ai ) && IsAlive( ai ) && !IS_TRUE( ai.is_mechz ) && ai.archetype !== "mechz" )
                    ai zombie_utility::set_zombie_run_cycle( str_speed );
            }
            self msg( "Zombies now " + str_speed );
            break;
        case "spawnmore":
            n = arg_int( a, 1, 24 );
            level.zombie_total += n;
            self msg( "+" + n + " zombies this round" );
            break;
        case "zombies":
            a_ai = GetAITeamArray( level.zombie_team );
            n_left = 0;
            if ( isDefined( level.zombie_total ) ) n_left = level.zombie_total;
            self msg( "Alive: " + a_ai.size + "   still to spawn: " + n_left + "   round: " + level.round_number );
            break;
        case "bring":
            v_pos = self dev_crosshair();
            foreach ( ai in GetAITeamArray( level.zombie_team ) )
            {
                if ( isDefined( ai ) && IsAlive( ai ) )
                    ai ForceTeleport( v_pos, ai.angles );
            }
            break;

        // ---------------------------------------------------------- power-ups
        case "powerup":
            if ( a.size > 1 )
            {
                if ( !isDefined( level.zombie_powerups ) || !isDefined( level.zombie_powerups[ a[ 1 ] ] ) ) self msg( "^1No power-up called " + a[ 1 ] + "^7 - try listpowerups" );
                else zm_powerups::specific_powerup_drop( a[ 1 ], self.origin + AnglesToForward( ( 0, self.angles[ 1 ], 0 ) ) * 70 );
            }
            break;
        case "listpowerups":
            self thread dev_list( "powerups" );
            break;

        // ---------------------------------------------------------- map
        case "power":
            if ( level flag::exists( "power_on" ) ) level flag::set( "power_on" );
            level notify( "power_on" );
            self msg( "Power on" );
            break;
        case "doors":
            foreach ( str_tn in array( "zombie_door", "zombie_debris", "zombie_airlock_buy" ) )
            {
                foreach ( trig in GetEntArray( str_tn, "targetname" ) )
                    trig notify( "trigger", self, true );
            }
            self msg( "Opening every door / debris" );
            break;
        case "zone":
            if ( a.size > 1 ) self dev_goto_zone( a[ 1 ] );
            break;
        case "tp":
            if ( a.size > 3 ) self SetOrigin( ( Float( a[ 1 ] ), Float( a[ 2 ] ), Float( a[ 3 ] ) ) );
            else self SetOrigin( self dev_crosshair() + ( 0, 0, 8 ) );
            break;
        case "pos":
            o = self.origin; ang = self GetPlayerAngles();
            self msg( "Pos ^3" + Int( o[ 0 ] ) + " " + Int( o[ 1 ] ) + " " + Int( o[ 2 ] ) + "^7   yaw ^3" + Int( ang[ 1 ] ) + "^7   zone ^3" + self dev_zone_name() );
            break;
        case "poshud":
            self.dev_poshud = !IS_TRUE( self.dev_poshud );
            if ( self.dev_poshud ) self thread dev_poshud_loop();
            break;
        case "save":
            self.dev_save_pos = self.origin; self.dev_save_ang = self GetPlayerAngles();
            self msg( "Position saved" );
            break;
        case "load":
            if ( isDefined( self.dev_save_pos ) ) { self SetOrigin( self.dev_save_pos ); self SetPlayerAngles( self.dev_save_ang ); }
            break;

        // ---------------------------------------------------------- map-specific hooks
        case "dice":
            // zm_decagon: roll the dice now, or force one outcome:  dice  /  dice god mode  /  dice cursed dice
            if ( isDefined( level.dev_dice_roll ) )
            {
                str_name = "";
                for ( i = 1; i < a.size; i++ ) { if ( i > 1 ) str_name += " "; str_name += a[ i ]; }
                [[ level.dev_dice_roll ]]( str_name );
            }
            else
                self msg( "^1This map has no dice" );
            break;

        default:
            self msg( "^1Unknown command: " + cmd + "^7 - type ^5/modvar dev help" );
            break;
    }
}

function on_off( b )
{
    if ( IS_TRUE( b ) )
        return "^2ON";
    return "^1OFF";
}

// =============================================================================
//  HELPERS
// =============================================================================
function dev_help()
{
    a = array(
        "^5PLAYER:^7 god  ammo  ufo  notarget  speed <x>  heal  down  revive",
        "^5POINTS/PERKS:^7 points <n>  maxpoints  nopoints  perks  perk <name>  noperks  listperks",
        "^5WEAPONS:^7 give <name>  pap  unpap  maxammo  weapon  listweapons",
        "^5ZOMBIES:^7 round <n>  next  killall  nospawn  freeze  onehit  zspeed <walk/run/sprint>  spawnmore <n>  zombies  bring",
        "^5POWER-UPS:^7 powerup <name>  listpowerups",
        "^5MAP:^7 power  doors  zone <name/number>  tp [x y z]  pos  poshud  save  load  dice [name]" );
    foreach ( str in a )
    {
        self IPrintLn( str );
        wait 0.6;
    }
}

function dev_list( str_what )
{
    a = [];
    if ( str_what == "perks" && isDefined( level._custom_perks ) )
        a = GetArrayKeys( level._custom_perks );
    else if ( str_what == "powerups" && isDefined( level.zombie_powerups ) )
        a = GetArrayKeys( level.zombie_powerups );
    else if ( str_what == "weapons" && isDefined( level.zombie_weapons ) )
    {
        foreach ( w in GetArrayKeys( level.zombie_weapons ) )
            a[ a.size ] = w.name;
    }
    str = "";
    n = 0;
    foreach ( s in a )
    {
        str = str + s + "  ";
        n++;
        if ( n >= 6 )
        {
            self IPrintLn( str );
            str = ""; n = 0;
            wait 0.5;
        }
    }
    if ( str != "" )
        self IPrintLn( str );
}

function dev_god_keep()
{
    self endon( "disconnect" );
    self notify( "dev_god_keep" );
    self endon( "dev_god_keep" );
    while ( IS_TRUE( self.dev_god ) )
    {
        self EnableInvulnerability();
        wait 0.5;
    }
}

function dev_ammo_loop()
{
    self endon( "disconnect" );
    while ( IS_TRUE( self.dev_ammo ) )
    {
        w = self GetCurrentWeapon();
        if ( isDefined( w ) && w != level.weaponnone && w.clipsize > 0 )
        {
            self SetWeaponAmmoClip( w, w.clipsize );
            self GiveMaxAmmo( w );
        }
        wait 0.1;
    }
}

function dev_ufo_loop()
{
    self endon( "disconnect" );
    while ( IS_TRUE( self.dev_ufo ) )
    {
        if ( self JumpButtonPressed() )
            self SetVelocity( AnglesToForward( self GetPlayerAngles() ) * 700 );
        wait 0.05;
    }
}

function dev_all_perks()
{
    self endon( "disconnect" );
    if ( !isDefined( level._custom_perks ) )
        return;
    foreach ( str_perk in GetArrayKeys( level._custom_perks ) )
    {
        if ( self HasPerk( str_perk ) || !zm_utility::is_player_valid( self ) )
            continue;
        self zm_perks::give_perk( str_perk, false );
        wait 0.15;
    }
}

function dev_give_perk( str )
{
    if ( !isDefined( level._custom_perks ) )
        return;
    foreach ( str_perk in GetArrayKeys( level._custom_perks ) )
    {
        if ( str_perk == str || str_perk == "specialty_" + str || IsSubStr( str_perk, str ) )
        {
            if ( !self HasPerk( str_perk ) )
                self zm_perks::give_perk( str_perk, false );
            self msg( "Gave " + str_perk );
            return;
        }
    }
    self msg( "^1No perk matching " + str + "^7 - try listperks" );
}

function dev_lose_perks()
{
    self endon( "disconnect" );
    for ( i = 0; i < 20; i++ )
    {
        self zm_perks::lose_random_perk();
        wait 0.1;
    }
}

function dev_pap_current()
{
    w = self GetCurrentWeapon();
    if ( !isDefined( w ) || w == level.weaponnone || zm_weapons::is_weapon_upgraded( w ) || !zm_weapons::can_upgrade_weapon( w ) )
    {
        self msg( "^1Can't Pack-a-Punch that" );
        return;
    }
    w_up = zm_weapons::get_upgrade_weapon( w );
    self TakeWeapon( w );
    self GiveWeapon( w_up, self zm_weapons::get_pack_a_punch_weapon_options( w_up ) );
    self GiveStartAmmo( w_up );
    self SwitchToWeapon( w_up );
}

function dev_kill_all()
{
    foreach ( ai in GetAITeamArray( level.zombie_team ) )
    {
        if ( isDefined( ai ) && IsAlive( ai ) )
            ai Kill();
    }
}

function dev_set_round( n )
{
    if ( n < 1 )
        n = 1;
    level.round_number = n - 1;
    level.zombie_total = 0;
    dev_kill_all();
}

function dev_freeze_loop()
{
    while ( IS_TRUE( level.dev_freeze ) )
    {
        foreach ( ai in GetAITeamArray( level.zombie_team ) )
        {
            if ( isDefined( ai ) && IsAlive( ai ) && !isDefined( ai.dev_anchor ) )
            {
                ai.dev_anchor = Spawn( "script_origin", ai.origin );
                ai LinkTo( ai.dev_anchor );
            }
        }
        wait 0.25;
    }
    foreach ( ai in GetAITeamArray( level.zombie_team ) )
    {
        if ( isDefined( ai ) && isDefined( ai.dev_anchor ) )
        {
            ai Unlink();
            ai.dev_anchor Delete();
            ai.dev_anchor = undefined;
        }
    }
}

function dev_onehit_loop()
{
    while ( IS_TRUE( level.dev_onehit ) )
    {
        foreach ( ai in GetAITeamArray( level.zombie_team ) )
        {
            if ( isDefined( ai ) && IsAlive( ai ) && ai.health > 1 && !IS_TRUE( ai.is_mechz ) && ai.archetype !== "mechz" )
                ai.health = 1;
        }
        wait 0.25;
    }
}

// zone <name> or zone <number>  ->  teleports to that zone's first spawn point
function dev_goto_zone( str )
{
    str_zone = str;
    if ( Int( str ) > 0 || str == "0" )
        str_zone = "zone_" + str;
    else if ( str == "start" )
        str_zone = "start_zone";
    a_spots = struct::get_array( str_zone + "_spawners", "targetname" );
    if ( !isDefined( a_spots ) || !a_spots.size )
    {
        self msg( "^1No zone called " + str_zone );
        return;
    }
    self SetOrigin( a_spots[ 0 ].origin + ( 0, 0, 8 ) );
    self msg( "Teleported to " + str_zone );
}

function dev_zone_name()
{
    if ( !isDefined( level.zones ) )
        return "?";
    foreach ( str_name in GetArrayKeys( level.zones ) )
    {
        if ( self zm_zonemgr_is_in( str_name ) )
            return str_name;
    }
    return "none";
}

function zm_zonemgr_is_in( str_name )
{
    z = level.zones[ str_name ];
    if ( !isDefined( z ) || !isDefined( z.volumes ) )
        return false;
    foreach ( v in z.volumes )
    {
        if ( self IsTouching( v ) )
            return true;
    }
    return false;
}

function dev_poshud_loop()
{
    self endon( "disconnect" );
    a_h = [];
    for ( i = 0; i < 4; i++ )
    {
        h = NewClientHudElem( self );
        h.alignX = "right"; h.alignY = "top"; h.horzAlign = "right"; h.vertAlign = "top";
        h.x = -12; h.y = 160 + i * 16; h.fontScale = 1.2; h.hidewheninmenu = true; h.color = ( 1, 0.85, 0.3 );
        a_h[ i ] = h;
    }
    a_h[ 0 ] SetText( "POSITION  X / Y / Z" );
    while ( IS_TRUE( self.dev_poshud ) )
    {
        a_h[ 1 ] SetValue( Int( self.origin[ 0 ] ) );
        a_h[ 2 ] SetValue( Int( self.origin[ 1 ] ) );
        a_h[ 3 ] SetValue( Int( self.origin[ 2 ] ) );
        wait 0.2;
    }
    foreach ( h in a_h )
        h Destroy();
}

function dev_crosshair()
{
    v_eye = self GetEye();
    a_trace = BulletTrace( v_eye, v_eye + AnglesToForward( self GetPlayerAngles() ) * 8000, false, self );
    return a_trace[ "position" ];
}
