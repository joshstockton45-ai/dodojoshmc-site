// ammo_crate.gsc
// Buyable ammo crates. Players hold USE at a crate to refill the gun they're holding
// (clip + reserve). Pack-a-Punched guns cost more.
//
// RADIANT (place as many as you like):
//   trigger_use
//       targetname    ammo_crate
//       zombie_cost   2000        (optional - overrides AMMO_COST for this crate)
//       target        -> the script_model of the crate (optional, just for looks)
//   script_model  any crate/box model you like (search "ammo" or "crate" in the model browser)
//
// Zone file:  scriptparsetree,scripts/zm/ammo_crate.gsc
//             xmodel,<your crate model>     (only if the model isn't already in the map)
// Main GSC:   #using scripts\zm\ammo_crate;
//             ammo_crate::init();   (after zm_usermap::main();)
//
// No triggers placed = the script does nothing.

#using scripts\shared\flag_shared;
#using scripts\shared\laststand_shared;
#using scripts\shared\util_shared;
#using scripts\zm\_zm_score;
#using scripts\zm\_zm_utility;
#using scripts\zm\_zm_weapons;

#insert scripts\shared\shared.gsh;

#namespace ammo_crate;

#define AMMO_COST            2000   // normal guns
#define AMMO_COST_UPGRADED   5000   // Pack-a-Punched guns
#define AMMO_USE_COOLDOWN    1      // seconds between buys for the same player

function init()
{
    level thread crates_init();
}

function private crates_init()
{
    level flag::wait_till( "initial_blackscreen_passed" );

    crates = GetEntArray( "ammo_crate", "targetname" );
    if ( !isdefined( crates ) || crates.size == 0 )
        return;

    foreach ( crate in crates )
        crate thread crate_think();
}

function private crate_think()
{
    level endon( "end_game" );

    cost = AMMO_COST;
    if ( isdefined( self.zombie_cost ) )
        cost = Int( self.zombie_cost );
    cost_up = AMMO_COST_UPGRADED;
    if ( cost != AMMO_COST )
        cost_up = cost * 2; // custom crate price: upgraded guns pay double

    // fixed text set once (numbers never change), so it doesn't use up string slots
    self SetCursorHint( "HINT_NOICON" );
    self SetHintString( "Hold ^3&&1^7 to refill ammo ^3[" + cost + "]^7  Pack-a-Punched ^3[" + cost_up + "]" );

    while ( true )
    {
        self waittill( "trigger", player );

        if ( !can_buy( player ) )
            continue;

        weapon = player GetCurrentWeapon();
        if ( !is_refillable( weapon ) )
        {
            player IPrintLnBold( "^1You can't buy ammo for this" );
            wait 1;
            continue;
        }

        if ( is_full( player, weapon ) )
        {
            player IPrintLnBold( "^3Your ammo is already full" );
            wait 1;
            continue;
        }

        price = cost;
        if ( is_upgraded( weapon ) )
            price = cost_up;

        if ( player.score < price )
        {
            player PlayLocalSound( "zmb_no_cha_ching" );
            player IPrintLnBold( "^1Not enough points ^7- you need ^3" + price );
            wait 1;
            continue;
        }

        player zm_score::minus_to_player_score( price );
        refill( player, weapon );
        player PlayLocalSound( "zmb_cha_ching" );
        player IPrintLnBold( "^2Ammo refilled!" );

        player.ammo_crate_last_buy = GetTime();
        wait 0.1;
    }
}

function private can_buy( player )
{
    if ( !isdefined( player ) || !IsPlayer( player ) || !IsAlive( player ) )
        return false;
    if ( player laststand::player_is_in_laststand() )
        return false;
    if ( IS_TRUE( player.is_drinking ) )
        return false; // drinking a perk / switching
    if ( player zm_utility::in_revive_trigger() )
        return false;
    if ( isdefined( player.ammo_crate_last_buy ) && GetTime() - player.ammo_crate_last_buy < AMMO_USE_COOLDOWN * 1000 )
        return false;
    return true;
}

// only real guns: not fists, knives, equipment, hero weapons, etc.
// (kept loose on purpose - Pack-a-Punched and weapon-pack guns don't always set
//  every weapon field, so they used to get refused)
function private is_refillable( weapon )
{
    if ( !isdefined( weapon ) || weapon == level.weaponNone )
        return false;
    if ( IS_TRUE( weapon.isheroweapon ) || IS_TRUE( weapon.isgadget ) )
        return false;
    if ( isdefined( weapon.inventorytype ) && weapon.inventorytype != "primary" && weapon.inventorytype != "altmode" )
        return false; // grenades, mines, melee, items
    if ( zm_utility::is_melee_weapon( weapon ) || zm_utility::is_lethal_grenade( weapon ) || zm_utility::is_tactical_grenade( weapon ) || zm_utility::is_placeable_mine( weapon ) )
        return false;
    if ( max_ammo( weapon ) <= 0 && clip_size( weapon ) <= 0 )
        return false;
    return true;
}

// Pack-a-Punched? checks the stock BO3 way, the base weapon, and the weapon name
// (BOCW pack guns use names like "..._up_zm")
function private is_upgraded( weapon )
{
    if ( zm_weapons::is_weapon_upgraded( weapon ) )
        return true;
    if ( isdefined( weapon.rootweapon ) && weapon.rootweapon != weapon && zm_weapons::is_weapon_upgraded( weapon.rootweapon ) )
        return true;

    name = weapon.name;
    if ( isdefined( weapon.rootweapon ) )
        name = weapon.rootweapon.name;
    if ( !isdefined( name ) )
        return false;
    if ( IsSubStr( name, "_upgraded" ) || IsSubStr( name, "_up_zm" ) || IsSubStr( name, "_up_" ) )
        return true;
    return false;
}

function private max_ammo( weapon )
{
    if ( isdefined( weapon.maxammo ) )
        return weapon.maxammo;
    return 0;
}

function private clip_size( weapon )
{
    if ( isdefined( weapon.clipsize ) )
        return weapon.clipsize;
    return 0;
}

function private is_full( player, weapon )
{
    if ( max_ammo( weapon ) > 0 && player GetWeaponAmmoStock( weapon ) < max_ammo( weapon ) )
        return false;
    if ( clip_size( weapon ) > 0 && player GetWeaponAmmoClip( weapon ) < clip_size( weapon ) )
        return false;

    // akimbo guns: check the other hand too
    dw = weapon.dualwieldweapon;
    if ( isdefined( dw ) && dw != level.weaponNone && player GetWeaponAmmoClip( dw ) < dw.clipsize )
        return false;

    return true;
}

function private refill( player, weapon )
{
    player GiveMaxAmmo( weapon );
    if ( clip_size( weapon ) > 0 )
        player SetWeaponAmmoClip( weapon, clip_size( weapon ) );

    // some PaP'd guns hold ammo on the base weapon too - top that up as well
    if ( isdefined( weapon.rootweapon ) && weapon.rootweapon != weapon && player HasWeapon( weapon.rootweapon ) )
        player GiveMaxAmmo( weapon.rootweapon );

    dw = weapon.dualwieldweapon;
    if ( isdefined( dw ) && dw != level.weaponNone )
        player SetWeaponAmmoClip( dw, dw.clipsize );

    // underbarrel / alt-fire (grenade launchers etc.)
    alt = weapon.altweapon;
    if ( isdefined( alt ) && alt != level.weaponNone )
        player GiveMaxAmmo( alt );
}
