// perk_descriptions.gsc  -  by DodoJosh
// Shows a small panel with the perk's name and what it does when a player
// walks up to a perk machine and looks at it. Sits just under the game's own
// "Hold F for ..." prompt, with a dark background and the perk's colour.
//
// Works with machines placed as prefabs/structs (spawned at runtime) and
// with random perk locations, because it finds the machines while playing.
//
// Put this file in:  usermaps\<your_map>\scripts\zm\perk_descriptions.gsc
// Zone file:         scriptparsetree,scripts/zm/perk_descriptions.gsc
// Main GSC:          #using scripts\zm\perk_descriptions;
//                    perk_descriptions::init();   (after zm_usermap::main();)
//
// To change a description or colour, edit the add_desc() lines in init().

#using scripts\shared\callbacks_shared;
#using scripts\shared\flag_shared;
#using scripts\shared\util_shared;
#using scripts\zm\_zm_utility;

#insert scripts\shared\shared.gsh;

#namespace perk_descriptions;

// ---------------------------------------------------------------------------
// SETTINGS
// ---------------------------------------------------------------------------
#define PERK_DESC_RANGE   110    // how close you need to be to the machine
#define PERK_DESC_LOOK    0.6    // how directly you need to look at it (1 = dead centre)
#define PANEL_Y           160    // panel height on screen (0 = crosshair, bigger = lower). The game's prompt is ~115.
#define PANEL_W           400    // panel width
#define PANEL_H           52     // panel height
#define PANEL_ALPHA       0.6    // background darkness (0 - 1)

function init()
{
    level.perk_desc = [];

    // add_desc( part of the perk's specialty name, display name, colour (r g b 0-1), description )
    add_desc( "armorvest",         "JUGGERNOG",       ( 1.0, 0.3, 0.3 ),  "More health. Take more hits before going down." );
    add_desc( "quickrevive",       "QUICK REVIVE",    ( 0.4, 0.8, 1.0 ),  "Revive teammates faster. Solo: revive yourself when downed." );
    add_desc( "fastreload",        "SPEED COLA",      ( 0.4, 1.0, 0.4 ),  "Reload faster and rebuild barriers faster." );
    add_desc( "doubletap",         "DOUBLE TAP",      ( 1.0, 0.8, 0.3 ),  "Shoot faster, and every bullet hits twice." );
    add_desc( "staminup",          "STAMIN-UP",       ( 1.0, 0.85, 0.4 ), "Run faster and sprint for longer." );
    add_desc( "additionalprimary", "MULE KICK",       ( 0.5, 0.9, 0.5 ),  "Carry a third weapon." );
    add_desc( "deadshot",          "DEADSHOT",        ( 0.8, 0.8, 0.8 ),  "Aim snaps to heads, with less recoil." );
    add_desc( "electriccherry",    "ELECTRIC CHERRY", ( 0.4, 0.7, 1.0 ),  "Reloading releases an electric shock around you." );
    add_desc( "widowswine",        "WIDOW'S WINE",    ( 0.8, 0.4, 1.0 ),  "Webbing grenades. Getting hit traps nearby zombies in webs." );
    add_desc( "phdflopper",        "PHD FLOPPER",     ( 0.9, 0.5, 1.0 ),  "No fall or explosive damage. Dive to cause an explosion." );
    add_desc( "phd",               "PHD FLOPPER",     ( 0.9, 0.5, 1.0 ),  "No fall or explosive damage. Dive to cause an explosion." );
    add_desc( "vulture",           "VULTURE AID",     ( 0.9, 0.9, 0.4 ),  "See items through walls. Zombies drop extra loot." );
    add_desc( "whoswho",           "WHO'S WHO",       ( 0.5, 0.9, 1.0 ),  "When downed, a clone spawns so you can revive yourself." );
    add_desc( "tombstone",         "TOMBSTONE",       ( 0.7, 0.7, 0.7 ),  "Keep your weapons and perks when you bleed out." );
    add_desc( "elemental",         "ELEMENTAL POP",   ( 1.0, 0.5, 0.9 ),  "Bullets can trigger a random elemental effect." );
    add_desc( "random",            "WUNDERFIZZ",      ( 0.6, 0.8, 1.0 ),  "Pay to get a random perk." );

    callback::on_spawned( &on_player_spawned );
    level thread find_machines_loop();
}

function add_desc( key, title, colour, text )
{
    d = SpawnStruct();
    d.key = key;
    d.title = title;
    d.colour = colour;
    d.text = text;
    level.perk_desc[ level.perk_desc.size ] = d;
}

// Machines can spawn late (struct prefabs) and move (random locations),
// so keep the list fresh.
function find_machines_loop()
{
    level endon( "end_game" );

    level.perk_desc_machines = [];

    if ( level flag::exists( "initial_blackscreen_passed" ) )
    {
        level flag::wait_till( "initial_blackscreen_passed" );
    }

    while ( true )
    {
        level.perk_desc_machines = GetEntArray( "zombie_vending", "targetname" );
        wait 2;
    }
}

function get_desc( trig )
{
    if ( !isdefined( trig.script_noteworthy ) )
        return undefined;

    name = ToLower( trig.script_noteworthy );
    foreach ( d in level.perk_desc )
    {
        if ( IsSubStr( name, d.key ) )
            return d;
    }
    return undefined;
}

// ---------------------------------------------------------------------------
// per-player panel
// ---------------------------------------------------------------------------
function on_player_spawned()
{
    self thread desc_hud_think();
}

function desc_hud_think()
{
    self endon( "disconnect" );

    if ( isdefined( self.perk_desc_hud ) )
        return; // already running (on_spawned runs again after a respawn)

    self create_panel();

    current = undefined;
    current_owned = false;

    while ( true )
    {
        wait 0.1;

        found = undefined;
        found_trig = undefined;

        if ( zm_utility::is_player_valid( self ) && isdefined( level.perk_desc_machines ) )
        {
            eye = self GetEye();
            fwd = AnglesToForward( self GetPlayerAngles() );

            foreach ( trig in level.perk_desc_machines )
            {
                if ( !isdefined( trig ) )
                    continue;
                if ( DistanceSquared( self.origin, trig.origin ) > PERK_DESC_RANGE * PERK_DESC_RANGE )
                    continue;

                to_machine = VectorNormalize( ( trig.origin + ( 0, 0, 40 ) ) - eye );
                if ( VectorDot( fwd, to_machine ) < PERK_DESC_LOOK )
                    continue;

                found = get_desc( trig );
                if ( isdefined( found ) )
                {
                    found_trig = trig;
                    break;
                }
            }
        }

        if ( isdefined( found ) )
        {
            owned = self HasPerk( found_trig.script_noteworthy );

            // only touch the HUD when what we're looking at changes
            if ( !isdefined( current ) || current != found || owned != current_owned )
            {
                self show_panel( found, owned );
                current = found;
                current_owned = owned;
            }
        }
        else if ( isdefined( current ) )
        {
            self hide_panel();
            current = undefined;
            current_owned = false;
        }
    }
}

function create_panel()
{
    h = SpawnStruct();

    // dark background
    h.bg = NewClientHudElem( self );
    set_pos( h.bg, PANEL_Y, 1 );
    h.bg SetShader( "white", PANEL_W, PANEL_H );
    h.bg.color = ( 0, 0, 0 );
    h.bg.sort = 1;

    // coloured accent line along the top
    h.bar = NewClientHudElem( self );
    set_pos( h.bar, PANEL_Y - ( PANEL_H / 2 ) + 1, 1 );
    h.bar SetShader( "white", PANEL_W, 3 );
    h.bar.sort = 2;

    // perk name
    h.title = NewClientHudElem( self );
    set_pos( h.title, PANEL_Y - 11, 1.5 );
    h.title.sort = 3;

    // "OWNED" tag, right side of the title line
    h.owned = NewClientHudElem( self );
    set_pos( h.owned, PANEL_Y - 11, 1.1 );
    h.owned.alignX = "right";
    h.owned.x = ( PANEL_W / 2 ) - 10;
    h.owned.color = ( 0.4, 1, 0.4 );
    h.owned SetText( "OWNED" );
    h.owned.sort = 3;

    // description
    h.text = NewClientHudElem( self );
    set_pos( h.text, PANEL_Y + 11, 1.15 );
    h.text.color = ( 0.9, 0.9, 0.9 );
    h.text.sort = 3;

    self.perk_desc_hud = h;
}

function set_pos( hud, y, scale )
{
    hud.horzAlign = "center";
    hud.vertAlign = "middle";
    hud.alignX = "center";
    hud.alignY = "middle";
    hud.x = 0;
    hud.y = y;
    hud.fontScale = scale;
    hud.alpha = 0;
    hud.hidewheninmenu = true;
    hud.foreground = true;
}

function show_panel( d, owned )
{
    h = self.perk_desc_hud;

    h.title SetText( d.title );
    h.title.color = d.colour;
    h.bar.color = d.colour;
    h.text SetText( d.text );

    fade( h.bg, PANEL_ALPHA );
    fade( h.bar, 1 );
    fade( h.title, 1 );
    fade( h.text, 1 );

    if ( owned )
    {
        fade( h.owned, 1 );
    }
    else
    {
        fade( h.owned, 0 );
    }
}

function hide_panel()
{
    h = self.perk_desc_hud;
    fade( h.bg, 0 );
    fade( h.bar, 0 );
    fade( h.title, 0 );
    fade( h.text, 0 );
    fade( h.owned, 0 );
}

function fade( hud, alpha )
{
    hud FadeOverTime( 0.2 );
    hud.alpha = alpha;
}
