// =============================================================================
//  QUICK RESTART - DodoJosh
//  restart the map without the console:
//    - crouch + KNIFE = instant restart (any time, host only)
//    - on the game over screen, press USE to go straight back in (host only)
//  also lets players type fast_restart in the console on the workshop version.
//
//  SETUP
//    file:   usermaps\<map>\scripts\zm\zm_quick_restart.gsc
//    zone:   scriptparsetree,scripts/zm/zm_quick_restart.gsc
//    zm_<map>.gsc:
//    #using scripts\zm\zm_quick_restart;
//    ModVar( "fast_restart", 0 );        <- ABOVE zm_usermap::main();
//    zm_quick_restart::init();           <- BELOW zm_usermap::main();
//
//  BO3 only shows the pause menu "Restart Level" button in offline play, and the
//  community fix replaces the game's whole menu file, so this does it in script instead.
// =============================================================================

#using scripts\codescripts\struct;
#using scripts\shared\callbacks_shared;
#using scripts\shared\laststand_shared;
#using scripts\shared\util_shared;

#insert scripts\shared\shared.gsh;

#namespace zm_quick_restart;


function init()
{
    level.qr_restarting = false;
    callback::on_spawned( &qr_on_spawned );
    level thread qr_game_over_watch();
}

// ---- hold USE + KNIFE ----
function qr_on_spawned()
{
    self endon( "disconnect" );
    if ( IS_TRUE( self.qr_init ) )
        return;
    self.qr_init = true;

    if ( !self IsHost() )
        return;

    self thread qr_hold_watch();

    wait 10;
    self IPrintLn( "^5Quick restart:^7 crouch + [{+melee}]" );
}

// crouched + knife = instant restart
function qr_hold_watch()
{
    self endon( "disconnect" );
    while ( true )
    {
        if ( self GetStance() == "crouch" && self MeleeButtonPressed() )
        {
            qr_restart();
            return;
        }
        wait 0.05;
    }
}

// ---- game over: press USE to go again ----
function qr_game_over_watch()
{
    level waittill( "end_game" );
    wait 1;

    e_host = undefined;
    foreach ( p in GetPlayers() )
    {
        if ( p IsHost() )
            e_host = p;
        else
            p IPrintLnBold( "^7The host can press [{+activate}] to restart" );
    }
    if ( !isDefined( e_host ) )
        return;

    msg = e_host qr_text( 120, 1.6, "Press [{+activate}] to restart" );

    // wait for them to let go first, so a USE held from before doesn't count
    while ( isDefined( e_host ) && e_host UseButtonPressed() )
        wait 0.05;
    while ( isDefined( e_host ) )
    {
        if ( e_host UseButtonPressed() )
        {
            qr_restart();
            return;
        }
        wait 0.05;
    }
}

function qr_restart()
{
    if ( IS_TRUE( level.qr_restarting ) )
        return;
    level.qr_restarting = true;

    // turn the scoreboard OFF first or it stays stuck on screen after the restart
    // (same as Treyarch's own restart in _zm.gsc end_game)
    LUINotifyEvent( &"force_scoreboard", 1, 0 );
    WAIT_SERVER_FRAME;

    map_restart( true );
}

// ---- hud bits ----
function qr_text( y, n_scale, str )
{
    h = NewClientHudElem( self );
    h.alignX = "center";
    h.alignY = "middle";
    h.horzAlign = "center";
    h.vertAlign = "middle";
    h.y = y;
    h.fontScale = n_scale;
    h.foreground = true;
    h.sort = 20;
    h SetText( str );
    return h;
}
