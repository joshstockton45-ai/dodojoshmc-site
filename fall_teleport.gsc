// fall_teleport.gsc  -  by DodoJosh
// Catches players who fall off the map and puts them back on it safely,
// with a few seconds of invulnerability so zombies can't kill them on landing.
//
// RADIANT:
//   trigger_multiple   (big box under the map where players fall into)
//       targetname   fall_trigger
//       target       -> one or more script_origins (or script_structs) = where players land
//   script_origin      put it where players should land, and rotate it the way they should face
//                      (several landing spots = players cycle through them)
//
// Zone file:  scriptparsetree,scripts/zm/fall_teleport.gsc
// Main GSC:   #using scripts\zm\fall_teleport;
//             fall_teleport::init();   (after zm_usermap::main();)

#using scripts\codescripts\struct;
#using scripts\shared\flag_shared;
#using scripts\shared\util_shared;

#insert scripts\shared\shared.gsh;

#namespace fall_teleport;

#define FALL_SAFE_TIME   3      // seconds of invulnerability after landing

function init()
{
    level thread setup();
}

function private setup()
{
    level flag::wait_till( "initial_blackscreen_passed" );

    foreach ( trig in GetEntArray( "fall_trigger", "targetname" ) )
        trig thread trigger_think();
}

function private trigger_think()
{
    level endon( "end_game" );

    if ( !isdefined( self.target ) )
    {
        IPrintLnBold( "^1fall_teleport: a fall_trigger has no target" );
        return;
    }

    spots = GetEntArray( self.target, "targetname" );
    spots = ArrayCombine( spots, struct::get_array( self.target, "targetname" ), true, false );
    if ( spots.size == 0 )
    {
        IPrintLnBold( "^1fall_teleport: no landing spots found" );
        return;
    }

    next = 0;
    while ( true )
    {
        self waittill( "trigger", player );

        if ( !isdefined( player ) || !IsPlayer( player ) || IS_TRUE( player.fall_teleporting ) )
            continue;

        player thread teleport_back( spots[ next ] );
        next = ( next + 1 ) % spots.size;
    }
}

function private teleport_back( spot )
{
    self endon( "disconnect" );
    self.fall_teleporting = true;

    self EnableInvulnerability();
    self SetVelocity( ( 0, 0, 0 ) );
    self SetOrigin( spot.origin );
    if ( isdefined( spot.angles ) )
        self SetPlayerAngles( spot.angles );

    self IPrintLnBold( "^3Careful! ^7You fell off the map." );

    wait FALL_SAFE_TIME;

    self DisableInvulnerability();
    self.fall_teleporting = false;
}
