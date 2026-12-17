// powerup_station.gsc  -  by DodoJosh
// A machine players pay to spawn a random power-up, then it recharges.
//
// RADIANT (place as many as you like):
//   trigger_use
//       targetname   powerup_station
//       target       -> a script_struct where the power-up appears (optional -
//                       without one it appears at the trigger)
//   script_struct    put it on the floor in front of the machine
//
// Change STATION_COST, STATION_COOLDOWN and the power-up list below.
//
// Zone file:  scriptparsetree,scripts/zm/powerup_station.gsc
// Main GSC:   #using scripts\zm\powerup_station;
//             powerup_station::init();   (after zm_usermap::main();)

#using scripts\codescripts\struct;
#using scripts\shared\array_shared;
#using scripts\shared\flag_shared;
#using scripts\shared\laststand_shared;
#using scripts\zm\_zm_powerups;
#using scripts\zm\_zm_score;

#insert scripts\shared\shared.gsh;

#namespace powerup_station;

#define STATION_COST       3000   // points per use
#define STATION_COOLDOWN   30     // seconds before it can be used again

function init()
{
    level thread setup();
}

function private setup()
{
    level flag::wait_till( "initial_blackscreen_passed" );

    foreach ( trig in GetEntArray( "powerup_station", "targetname" ) )
        trig thread station_think();
}

function private station_think()
{
    level endon( "end_game" );

    // which power-ups it can give (stock names)
    list = array( "full_ammo", "double_points", "insta_kill", "nuke", "carpenter" );

    drop_origin = self.origin;
    if ( isdefined( self.target ) )
    {
        spot = struct::get( self.target, "targetname" );
        if ( isdefined( spot ) )
            drop_origin = spot.origin;
    }

    self SetCursorHint( "HINT_NOICON" );

    while ( true )
    {
        // fixed text - doesn't use up string slots
        self SetHintString( "Hold ^3&&1^7 for a random power-up ^3[" + STATION_COST + "]" );
        self waittill( "trigger", player );

        if ( !isdefined( player ) || !IsPlayer( player ) || player laststand::player_is_in_laststand() )
            continue;

        if ( player.score < STATION_COST )
        {
            player PlayLocalSound( "zmb_no_cha_ching" );
            player IPrintLnBold( "^1Not enough points" );
            wait 1;
            continue;
        }

        player zm_score::minus_to_player_score( STATION_COST );
        player PlayLocalSound( "zmb_cha_ching" );

        zm_powerups::specific_powerup_drop( array::random( list ), drop_origin );

        self SetHintString( "^7Recharging..." );
        wait STATION_COOLDOWN;
    }
}
