// ambient_sounds.gsc  -  by DodoJosh
// Place looping sounds anywhere (fire, birds, wind, generators) straight from
// Radiant - no extra code per sound.
//
// RADIANT (as many as you like):
//   script_struct
//       targetname     ambient_sound
//       script_sound   the sound alias name, e.g. fire_loop
//
// SOUND ALIAS: make the alias LOOPING and 3D so it gets quieter as you walk away,
// and add your alias .csv to your map's .szc file in the sound zone folder.
//
// Zone file:  scriptparsetree,scripts/zm/ambient_sounds.gsc
// Main GSC:   #using scripts\zm\ambient_sounds;
//             ambient_sounds::init();   (after zm_usermap::main();)

#using scripts\codescripts\struct;
#using scripts\shared\flag_shared;

#insert scripts\shared\shared.gsh;

#namespace ambient_sounds;

function init()
{
    level thread setup();
}

function private setup()
{
    level flag::wait_till( "initial_blackscreen_passed" );

    foreach ( spot in struct::get_array( "ambient_sound", "targetname" ) )
    {
        if ( !isdefined( spot.script_sound ) )
        {
            IPrintLnBold( "^1ambient_sounds: a struct at " + spot.origin + " has no script_sound" );
            continue;
        }

        ent = Spawn( "script_origin", spot.origin );
        ent PlayLoopSound( spot.script_sound, 1 );   // 1 second fade in
    }
}
