// intro_messages.gsc  -  by DodoJosh
// Big fading messages in the middle of the screen when the game starts.
// Edit the lines in run() to say whatever you want.
//
// Colour codes: ^1 red  ^2 green  ^3 yellow  ^4 blue  ^5 cyan  ^6 pink  ^7 white
//
// Zone file:  scriptparsetree,scripts/zm/intro_messages.gsc
// Main GSC:   #using scripts\zm\intro_messages;
//             intro_messages::init();   (after zm_usermap::main();)

#using scripts\shared\flag_shared;

#insert scripts\shared\shared.gsh;

#namespace intro_messages;

#define INTRO_START_DELAY   2      // seconds after the black screen before the first message
#define INTRO_LINE_TIME     3.5    // how long each message stays on screen

function init()
{
    level thread run();
}

function private run()
{
    level flag::wait_till( "initial_blackscreen_passed" );
    wait INTRO_START_DELAY;

    // ---- EDIT THESE ----
    msgs = [];
    msgs[ msgs.size ] = "^3Welcome to ^5MY MAP^7!";
    msgs[ msgs.size ] = "^7Made by ^6YOUR NAME";
    msgs[ msgs.size ] = "^1Survive as long as you can...";
    msgs[ msgs.size ] = "^2Good luck!";
    // --------------------

    foreach ( text in msgs )
    {
        foreach ( player in GetPlayers() )
            player thread show_line( text );

        wait INTRO_LINE_TIME + 0.8;
    }
}

function private show_line( text )
{
    self endon( "disconnect" );

    hud = NewClientHudElem( self );
    hud.alignX = "center";
    hud.alignY = "middle";
    hud.horzAlign = "center";
    hud.vertAlign = "middle";
    hud.y = -60;
    hud.fontScale = 2;
    hud.sort = 20;
    hud.foreground = true;
    hud.hidewheninmenu = true;
    hud.alpha = 0;
    hud SetText( text );

    hud FadeOverTime( 0.4 );
    hud.alpha = 1;
    wait INTRO_LINE_TIME;

    hud FadeOverTime( 0.4 );
    hud.alpha = 0;
    wait 0.4;
    hud Destroy();
}
