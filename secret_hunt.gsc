// secret_hunt.gsc  -  by DodoJosh
// Hide objects around your map. Shooting one gives the shooter points; finding
// them all gives every player a big reward.
//
// RADIANT (as many as you like):
//   script_model  (a model WITH collision, e.g. a skull or teddy bear)
//                 or a script_brushmodel
//       targetname   hunt_item
//
// Change the rewards below. When the hunt is done the script sends
//   level notify( "hunt_complete" );
// so you can hook your own reward onto it (open a door, give a weapon...).
//
// Zone file:  scriptparsetree,scripts/zm/secret_hunt.gsc
//             xmodel,<your model>     (only if the model isn't already in the map)
// Main GSC:   #using scripts\zm\secret_hunt;
//             secret_hunt::init();   (after zm_usermap::main();)

#using scripts\shared\flag_shared;
#using scripts\zm\_zm_score;

#insert scripts\shared\shared.gsh;

#namespace secret_hunt;

#define HUNT_POINTS_EACH     250    // points for the player who shoots one
#define HUNT_REWARD_POINTS   5000   // points for EVERY player when all are found

function init()
{
    level thread setup();
}

function private setup()
{
    level flag::wait_till( "initial_blackscreen_passed" );

    items = GetEntArray( "hunt_item", "targetname" );
    if ( items.size == 0 )
        return;

    level.hunt_total = items.size;
    level.hunt_found = 0;

    foreach ( item in items )
        item thread item_think();
}

function private item_think()
{
    self SetCanDamage( true );

    // wait until a player (not a zombie or explosion) shoots it
    while ( true )
    {
        self waittill( "damage", amount, attacker );
        if ( isdefined( attacker ) && IsPlayer( attacker ) )
            break;
    }

    attacker zm_score::add_to_player_score( HUNT_POINTS_EACH );
    attacker PlayLocalSound( "zmb_cha_ching" );

    level.hunt_found++;
    IPrintLnBold( "^3Secret found! ^7" + level.hunt_found + " / " + level.hunt_total );

    if ( level.hunt_found >= level.hunt_total )
        level thread hunt_complete();

    self Delete(); // last line - nothing on self can run after this
}

function private hunt_complete()
{
    wait 1.5;
    IPrintLnBold( "^2All secrets found! ^7Everyone gets ^3" + HUNT_REWARD_POINTS + " ^7points!" );

    foreach ( player in GetPlayers() )
    {
        player zm_score::add_to_player_score( HUNT_REWARD_POINTS );
        player PlayLocalSound( "zmb_cha_ching" );
    }

    level notify( "hunt_complete" );
}
