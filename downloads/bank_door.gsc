// bank_door.gsc  -  by DodoJosh
// A door that everyone chips points into. When the total is paid, it opens.
// Great for expensive doors that a team should save up for together.
//
// RADIANT:
//   trigger_use
//       targetname    bank_door
//       zombie_cost   20000            (total price - optional, default below)
//       script_flag   enter_zone_2     (optional - the zone flag this door opens)
//       target        -> the door pieces
//   door pieces: script_brushmodel (the door + its clip) and/or script_model,
//       all with the same targetname that the trigger targets
//
// Zone file:  scriptparsetree,scripts/zm/bank_door.gsc
// Main GSC:   #using scripts\zm\bank_door;
//             bank_door::init();   (after zm_usermap::main();)

#using scripts\shared\flag_shared;
#using scripts\shared\laststand_shared;
#using scripts\zm\_zm_score;

#insert scripts\shared\shared.gsh;

#namespace bank_door;

#define BANK_DEFAULT_COST   20000   // used if the trigger has no zombie_cost
#define BANK_PAY_STEP       1000    // points paid per press

function init()
{
    level thread setup();
}

function private setup()
{
    level flag::wait_till( "initial_blackscreen_passed" );

    foreach ( trig in GetEntArray( "bank_door", "targetname" ) )
        trig thread bank_think();
}

function private bank_think()
{
    level endon( "end_game" );

    total = BANK_DEFAULT_COST;
    if ( isdefined( self.zombie_cost ) )
        total = Int( self.zombie_cost );
    paid = 0;

    self SetCursorHint( "HINT_NOICON" );
    self SetHintString( "Hold ^3&&1^7 to put ^3" + BANK_PAY_STEP + "^7 points into this door ^3[Total: " + total + "]" );

    while ( paid < total )
    {
        self waittill( "trigger", player );

        if ( !isdefined( player ) || !IsPlayer( player ) || player laststand::player_is_in_laststand() )
            continue;

        pay = BANK_PAY_STEP;
        if ( pay > total - paid )
            pay = total - paid;

        if ( player.score < pay )
        {
            player PlayLocalSound( "zmb_no_cha_ching" );
            player IPrintLnBold( "^1Not enough points" );
            wait 1;
            continue;
        }

        // take the points first, then count exactly what was taken
        player zm_score::minus_to_player_score( pay );
        paid += pay;

        player PlayLocalSound( "zmb_cha_ching" );
        IPrintLnBold( "^3Door bank: ^7" + paid + " / " + total );
        wait 0.3; // so one long hold doesn't pay twice instantly
    }

    open_door( self );
}

function private open_door( trig )
{
    IPrintLnBold( "^2The door is open!" );

    if ( isdefined( trig.target ) )
    {
        foreach ( piece in GetEntArray( trig.target, "targetname" ) )
        {
            if ( piece.classname == "script_brushmodel" )
                piece ConnectPaths();   // let zombies walk through
            piece Delete();
        }
    }

    // opens the zone behind the door (only if that flag really exists, or it errors)
    if ( isdefined( trig.script_flag ) && level flag::exists( trig.script_flag ) )
        level flag::set( trig.script_flag );

    trig Delete();
}
