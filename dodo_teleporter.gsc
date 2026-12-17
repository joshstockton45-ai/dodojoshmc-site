// dodo_teleporter.gsc  -  by DodoJosh
// Buyable teleporters. Hold USE on the trigger, pay, and you get sent to the
// spot it points at. Same script as my YouTube teleporter guide.
//
// RADIANT (place as many as you like):
//   trigger_use
//       targetname    dodo_teleporter
//       target        -> a script_struct = where the player lands
//       zombie_cost   1500        (optional, default is TP_DEFAULT_COST)
//   script_struct     put it where players land, rotate it the way they should face
//
// Want it to go both ways? Make a second trigger at the other end that
// targets a struct back at the first one.
//
// Zone file:  scriptparsetree,scripts/zm/dodo_teleporter.gsc
// Main GSC:   #using scripts\zm\dodo_teleporter;
//             dodo_teleporter::init();   (after zm_usermap::main();)

#using scripts\codescripts\struct;
#using scripts\shared\array_shared;
#using scripts\zm\_zm_score;
#using scripts\zm\_zm_utility;

#insert scripts\shared\shared.gsh;

#namespace dodo_teleporter;

#define TP_DEFAULT_COST   750     // used when the trigger has no zombie_cost
#define TP_COOLDOWN       1       // seconds before the same trigger works again

function init()
{
    trigs = GetEntArray( "dodo_teleporter", "targetname" );
    array::thread_all( trigs, &teleporter_think );
}

function private teleporter_think()
{
    cost = TP_DEFAULT_COST;
    if ( isdefined( self.zombie_cost ) )
        cost = int( self.zombie_cost );

    if ( !isdefined( self.target ) )
    {
        IPrintLnBold( "^1dodo_teleporter: a trigger at " + self.origin + " has no target" );
        return;
    }

    spot = struct::get( self.target, "targetname" );
    if ( !isdefined( spot ) )
    {
        IPrintLnBold( "^1dodo_teleporter: can't find a struct called " + self.target );
        return;
    }

    self SetCursorHint( "HINT_NOICON" );
    self SetHintString( "Hold ^3[{+activate}]^7 to Teleport [Cost: " + cost + "]" );

    while ( true )
    {
        self waittill( "trigger", player );

        if ( !zm_utility::is_player_valid( player ) )
            continue;

        if ( player.score < cost )
        {
            player PlayLocalSound( "zmb_no_cha_ching" );
            continue;
        }

        player zm_score::minus_to_player_score( cost );
        player PlayLocalSound( "zmb_cha_ching" );

        player SetOrigin( spot.origin );
        player SetPlayerAngles( spot.angles );

        wait TP_COOLDOWN;
    }
}
