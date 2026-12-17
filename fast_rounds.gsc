// =============================================================================
//  FAST ROUNDS  -  makes zombies rounds go by quicker (DodoJosh map kit)
// -----------------------------------------------------------------------------
//  - no wait before round 1, short break between rounds
//  - zombies spawn fast and get faster every round
//  - no more hunting the last zombie: when only a few are left and nobody has
//    killed anything for a while they SPRINT at you, and if they still aren't
//    dead a bit later they're killed so the next round starts
//  - bosses (Panzers etc) are never touched
//
//  SETUP
//   1) copy this file to   usermaps\<map>\scripts\zm\fast_rounds.gsc
//   2) <map>.zone:         scriptparsetree,scripts/zm/fast_rounds.gsc
//   3) <map>.gsc, top:     #using scripts\zm\fast_rounds;
//      <map>.gsc, in main() AFTER zm_usermap::main(); and after any other
//      spawn / round settings (this overrides them):
//                          fast_rounds::init();
//   4) Link
// =============================================================================

#using scripts\shared\flag_shared;
#using scripts\shared\math_shared;
#using scripts\shared\ai\zombie_utility;
#using scripts\zm\_zm;

#insert scripts\shared\shared.gsh;

#namespace fast_rounds;

// ---------------- SETTINGS ----------------
#define FR_ROUND_BREAK          4       // seconds between rounds          (stock 10)
#define FR_SPAWN_START          0.5     // seconds between spawns, round 1  (stock ~2)
#define FR_SPAWN_FASTEST        0.1     // fastest it ever gets
#define FR_SPAWN_SPEEDUP        0.90    // each round the delay is x this (0.90 = 10% faster)

#define FR_LAST_COUNT           4       // "last few" = this many zombies or fewer left in the round
#define FR_SPRINT_AFTER         15      // seconds with no kills -> the last few sprint at you
#define FR_KILL_AFTER           30      // seconds with no kills -> the last few die, round ends
#define FR_KILL_STRAGGLERS      true    // false = they only sprint, never get killed
// ------------------------------------------

function init()
{
    level.zombie_round_start_delay   = 0;                              // round 1 starts straight away
    level.func_get_zombie_spawn_delay = &spawn_delay;
    zombie_utility::set_zombie_var( "zombie_between_round_time", FR_ROUND_BREAK );

    level thread straggler_watch();
}

function spawn_delay( n_round )
{
    n_round = math::clamp( n_round, 1, 100 );
    n_delay = FR_SPAWN_START * pow( FR_SPAWN_SPEEDUP, n_round - 1 );

    n_players = GetPlayers().size;                                     // a bit faster in co-op
    if ( n_players > 1 )
        n_delay *= ( 1.0 - 0.1 * ( n_players - 1 ) );

    return max( n_delay, FR_SPAWN_FASTEST );
}

// zombies still alive (not bosses)
function normal_zombies()
{
    a = [];
    foreach ( ai in GetAITeamArray( level.zombie_team ) )
    {
        if ( !isDefined( ai ) || !IsAlive( ai ) )
            continue;
        if ( IS_TRUE( ai.is_mechz ) || ai.archetype !== "zombie" )
            continue;
        a[ a.size ] = ai;
    }
    return a;
}

function straggler_watch()
{
    level flag::wait_till( "initial_blackscreen_passed" );

    n_last_left = -1;
    n_quiet = 0;          // seconds since the last kill
    b_sprinting = false;

    while ( true )
    {
        wait 1;

        a_ai = normal_zombies();
        n_to_spawn = 0;
        if ( isDefined( level.zombie_total ) )
            n_to_spawn = level.zombie_total;
        n_left = a_ai.size + n_to_spawn;

        // something died (or a new round started) -> reset the timer
        if ( n_left != n_last_left )
        {
            if ( n_left > n_last_left )
                b_sprinting = false;                                   // new round
            n_last_left = n_left;
            n_quiet = 0;
            continue;
        }

        // only care when everything has spawned and just a few are left
        if ( n_to_spawn > 0 || a_ai.size == 0 || a_ai.size > FR_LAST_COUNT )
        {
            n_quiet = 0;
            continue;
        }

        n_quiet++;

        if ( n_quiet >= FR_SPRINT_AFTER && !b_sprinting )
        {
            foreach ( ai in a_ai )
                ai zombie_utility::set_zombie_run_cycle( "sprint" );
            b_sprinting = true;
        }

        if ( FR_KILL_STRAGGLERS && n_quiet >= FR_KILL_AFTER )
        {
            foreach ( ai in a_ai )
            {
                if ( isDefined( ai ) && IsAlive( ai ) )
                    ai DoDamage( ai.health + 666, ai.origin );
            }
            n_quiet = 0;
            b_sprinting = false;
        }
    }
}
