library BoulderStampede initializer Init requires GetObjectElement

    globals
        // ===================== CONFIG =====================
        // Every rock uses this model (it already rotates by itself, so no spin logic is needed)
        private constant string  BOULDER_MODEL          = "Abilities\\Weapons\\AncientProtectorMissile\\AncientProtectorMissile.mdx"

        // Visual size of each rock (1.0 = native model size). Each rock gets a random factor
        // between MIN and MAX applied on top. This is visual only - it never changes the hit radius.
        private constant real    BOULDER_SCALE          = 0.8
        private constant real    BOULDER_SCALE_MIN      = 0.8
        private constant real    BOULDER_SCALE_MAX      = 1.6

        // Very subtle per-rock colour variation: each colour channel is darkened by a random
        // amount between 0 and this value (out of 255). Keep it low.
        private constant integer BOULDER_COLOR_VARIATION = 25

        // Rock-slide height: rocks hug the ground and tumble along in small hops
        private constant real    BOULDER_BASE_HEIGHT    = 10.    // lowest point of a hop
        private constant real    BOULDER_HEIGHT_RANDOM  = 40.    // extra random height per rock
        private constant real    BOULDER_HOP_HEIGHT     = 30.    // how high each hop goes
        private constant real    BOULDER_HOP_LENGTH     = 130.   // distance travelled per hop

        // Field layout
        private constant real    SPAWN_BEHIND_DIST      = 400.   // rocks spawn this far BEHIND the hero
        private constant real    MAX_TRAVEL_DIST        = 6000.  // rocks travel until they hit a cliff, or this far at most
        private constant real    LANE_WIDTH             = 600.   // total perpendicular spread (field width)

        // Going around the hero: rocks whose lane would pass within AVOID_RADIUS of the hero
        // curve out around him and rejoin their lane once past him.
        private constant boolean AVOID_HERO             = true
        private constant real    AVOID_RADIUS           = 150.   // how far to the side of the hero they swing
        private constant real    AVOID_WINDOW           = 250.   // curve starts this far before the hero and ends this far after

        private constant real    WAVE_INTERVAL          = 0.02    // seconds between each line of rocks
        private constant integer BASE_BOULDERS_PER_WAVE = 1
        private constant integer EARTH_PER_EXTRA_BOULDER = 3     // +1 rock per wave for every this many Earth elements (0 = off)
        private constant real    CAST_DURATION          = 1.0    // waves keep spawning for this long

        private constant real    BOULDER_SPEED          = 1000.  // units/second
        private constant real    BOULDER_AOE            = 70.    // per-rock hit radius (fixed)
        private constant real    BOULDER_PUSH_DIST      = 120.   // total slide distance, along travel direction
        private constant real    BOULDER_STUN           = 1.0    // also doubles as the slide duration
        private constant real    BOULDER_DMG_PER_LVL    = 200.
        private constant real    BOULDER_REHIT_DELAY    = 0.25   // a single rock can hit the same unit again after this long
                                                                   // (different rocks can always hit the same unit)

        // ---- Cliff behaviour ----
        private constant boolean DESTROY_ROCK_ON_CLIFF  = true   // rock shatters when it hits a cliff (keep true so rocks stop at cliffs;
                                                                   // false = it keeps going until MAX_TRAVEL_DIST)
        private constant string  SFX_CLIFF_HIT          = "Abilities\\Spells\\Orc\\WarStomp\\WarStompCaster.mdl"
        private constant real    SFX_CLIFF_HIT_SCALE    = 0.6
        private constant string  SND_CLIFF_HIT          = "Abilities\\Spells\\Orc\\WarStomp\\WarStomp.wav"
        private constant integer SND_CLIFF_VOLUME       = 127
        private constant real    CLIFF_FX_COOLDOWN      = 0.12   // min seconds between cliff hit effects/sounds (stops spam)

        private constant string  SFX_BLEED              = "Objects\\Spawnmodels\\Human\\HumanBlood\\HumanBloodFootman.mdl"
        private constant real    BLEED_COOLDOWN         = 0.3    // min seconds between bleeds on the same unit

        private constant real    INTERVAL               = 0.03125

        private constant boolean DEBUG_MODE = false
        // ====================================================

        private hashtable ControllerHash = InitHashtable() // timer -> BoulderController
        private hashtable BoulderHash    = InitHashtable() // timer -> BoulderInstance
        private hashtable ImpactHash     = InitHashtable() // timer -> BoulderImpactInstance
        private hashtable StunCountHash  = InitHashtable() // unit  -> active stun count (key 0) / last bleed time (key 1)

        private location ZLoc = Location(0., 0.)           // reused to read terrain height
        private timer    Clock = CreateTimer()             // game clock for effect cooldowns
        private real     LastCliffFx = -10.
    endglobals

    //==================================================================
    private function DebugMsg takes string s returns nothing
        if DEBUG_MODE then
            call BJDebugMsg(s)
        endif
    endfunction

    private function IsValidEnemy takes unit u, player owner returns boolean
        return GetWidgetLife(u) > 0.405 and IsUnitEnemy(u, owner) and (not IsUnitType(u, UNIT_TYPE_DEAD)) and GetUnitAbilityLevel(u, 'Aloc') == 0
    endfunction

    private function GetZ takes real x, real y returns real
        call MoveLocation(ZLoc, x, y)
        return GetLocationZ(ZLoc)
    endfunction

    // Solid ground that can't be walked or floated on (cliff walls etc). Deep water is floatable, so it doesn't count.
    private function IsSolidBlocked takes real x, real y returns boolean
        return IsTerrainPathable(x, y, PATHING_TYPE_WALKABILITY) and IsTerrainPathable(x, y, PATHING_TYPE_FLOATABILITY)
    endfunction

    // Outside the playable map area?
    private function IsOutOfBounds takes real x, real y returns boolean
        return x < GetRectMinX(bj_mapInitialPlayableArea) or x > GetRectMaxX(bj_mapInitialPlayableArea) or y < GetRectMinY(bj_mapInitialPlayableArea) or y > GetRectMaxY(bj_mapInitialPlayableArea)
    endfunction

    private function PlaySoundAt takes string path, real x, real y returns nothing
        local sound snd = CreateSound(path, false, true, false, 10, 10, "DefaultEAXON")
        call SetSoundPosition(snd, x, y, 0.)
        call SetSoundVolume(snd, SND_CLIFF_VOLUME)
        call SetSoundDistanceCutoff(snd, 4000.)
        call StartSound(snd)
        call KillSoundWhenDone(snd)
        set snd = null
    endfunction

    // Noisy rock-on-cliff hit: sound + small burst (throttled so many rocks don't spam it)
    private function CliffHitFx takes real x, real y returns nothing
        local real now = TimerGetElapsed(Clock)
        local effect e

        if now - LastCliffFx < CLIFF_FX_COOLDOWN then
            return
        endif
        set LastCliffFx = now

        set e = AddSpecialEffect(SFX_CLIFF_HIT, x, y)
        call BlzSetSpecialEffectScale(e, SFX_CLIFF_HIT_SCALE)
        call DestroyEffect(e)
        set e = null

        call PlaySoundAt(SND_CLIFF_HIT, x, y)
    endfunction

    //==================================================================
    // Handles a single hit's aftermath: the unit is stunned AND slides
    // along the ground (gradually, not an instant teleport) for the
    // same duration as the stun. It stops dead at cliffs instead of
    // being pushed up them. Stacking-safe if hit by multiple rocks -
    // stays stunned until the LAST instance expires.
    //==================================================================
    private struct BoulderImpactInstance
        unit u
        real angle
        real speed      // units/second, computed so the full push distance completes exactly as the stun ends
        real t
        boolean hitWall
        timer tmr

        static method create takes unit whichUnit, real angle, real pushDist, real duration returns thistype
            local thistype this = thistype.allocate()
            local integer uid = GetHandleId(whichUnit)
            local integer count = LoadInteger(StunCountHash, uid, 0)

            set .u       = whichUnit
            set .angle   = angle
            set .speed   = pushDist / duration
            set .t       = 0.
            set .hitWall = false
            set .tmr     = CreateTimer()

            if count == 0 then
                call PauseUnit(whichUnit, true)
                call UnitAddType(whichUnit, UNIT_TYPE_STUNNED)
            endif
            call SaveInteger(StunCountHash, uid, 0, count + 1)

            call SaveInteger(ImpactHash, GetHandleId(.tmr), 0, this)
            call TimerStart(.tmr, INTERVAL, true, function BoulderImpactInstance.onTickCallback)
            return this
        endmethod

        // Small bleed effect when the unit is slammed into a cliff (rate-limited per unit)
        method bleed takes nothing returns nothing
            local integer uid = GetHandleId(.u)
            local real now = TimerGetElapsed(Clock)

            if HaveSavedReal(StunCountHash, uid, 1) then
                if now - LoadReal(StunCountHash, uid, 1) < BLEED_COOLDOWN then
                    return
                endif
            endif
            call SaveReal(StunCountHash, uid, 1, now)
            call DestroyEffect(AddSpecialEffectTarget(SFX_BLEED, .u, "chest"))
        endmethod

        method onTick takes nothing returns nothing
            local real nx
            local real ny

            set .t = .t + INTERVAL

            if (GetWidgetLife(.u) > 0.405) and (.t <= BOULDER_STUN) then
                set nx = GetUnitX(.u) + .speed * INTERVAL * Cos(.angle)
                set ny = GetUnitY(.u) + .speed * INTERVAL * Sin(.angle)

                if (not IsUnitType(.u, UNIT_TYPE_FLYING)) and IsSolidBlocked(nx, ny) then
                    // Hit a cliff: stop sliding (the stun continues), bleed once per impact
                    if not .hitWall then
                        set .hitWall = true
                        call .bleed()
                    endif
                else
                    call SetUnitX(.u, nx)
                    call SetUnitY(.u, ny)
                endif
            endif

            if .t >= BOULDER_STUN then
                call .onFinish()
            endif
        endmethod

        method onFinish takes nothing returns nothing
            local integer uid = GetHandleId(.u)
            local integer count = LoadInteger(StunCountHash, uid, 0) - 1

            if count <= 0 then
                set count = 0
                call RemoveSavedInteger(StunCountHash, uid, 0)
                call RemoveSavedReal(StunCountHash, uid, 1)
                if GetWidgetLife(.u) > 0.405 then
                    call UnitRemoveType(.u, UNIT_TYPE_STUNNED)
                    call PauseUnit(.u, false)
                endif
            else
                call SaveInteger(StunCountHash, uid, 0, count)
            endif

            call FlushChildHashtable(ImpactHash, GetHandleId(.tmr))
            call PauseTimer(.tmr)
            call DestroyTimer(.tmr)
            set .u = null
            call .destroy()
        endmethod

        static method onTickCallback takes nothing returns nothing
            local timer tmr = GetExpiredTimer()
            local thistype this = LoadInteger(ImpactHash, GetHandleId(tmr), 0)
            call this.onTick()
            set tmr = null
        endmethod
    endstruct

    //==================================================================
    // A single rock. It follows its own lane (a fixed sideways offset
    // from the field's centre line) forward. If that lane would pass
    // through the hero, the lane smoothly bends out around him as the
    // rock approaches and bends back once it is past, then runs straight
    // until the rock hits a cliff (or reaches MAX_TRAVEL_DIST).
    // Hit radius is fixed; size/colour/height variation is visual only.
    //==================================================================
    private struct BoulderInstance
        effect fx
        unit caster
        player ownerPlayer
        integer level
        real x
        real y
        real angle        // forward direction of the field
        real baseX        // centre of the spawn line (400 behind the hero)
        real baseY
        real lat0         // this rock's original sideways offset
        real latTarget    // sideways offset at the hero (only if it has to go around him)
        boolean deflects
        real traveled     // forward distance along the lane
        real maxTravel
        real heightOffset // per-rock extra height
        real hopPhase     // per-rock hop offset so rocks don't bounce in sync
        real rehitTimer
        boolean hitCliff
        group hitUnits
        timer tmr

        // Sideways offset of the lane at forward distance d
        method lateralAt takes real d returns real
            local real u
            local real f

            if not .deflects then
                return .lat0
            endif

            set u = d - SPAWN_BEHIND_DIST // 0 right at the hero
            if u < 0. then
                set u = -u
            endif
            if u >= AVOID_WINDOW then
                return .lat0
            endif

            set f = (1. + Cos(bj_PI * u / AVOID_WINDOW)) * 0.5 // 1 at the hero, 0 at the edges of the window
            return .lat0 + (.latTarget - .lat0) * f
        endmethod

        // How fast the lane bends sideways per unit of forward distance (used to keep rock speed constant)
        method slopeAt takes real d returns real
            local real u

            if not .deflects then
                return 0.
            endif

            set u = d - SPAWN_BEHIND_DIST
            if u <= -AVOID_WINDOW or u >= AVOID_WINDOW then
                return 0.
            endif

            return (.latTarget - .lat0) * (-bj_PI / (2. * AVOID_WINDOW)) * Sin(bj_PI * u / AVOID_WINDOW)
        endmethod

        method updatePosition takes nothing returns nothing
            local real lat = .lateralAt(.traveled)
            local real perp = .angle + bj_PI * 0.5

            set .x = .baseX + .traveled * Cos(.angle) + lat * Cos(perp)
            set .y = .baseY + .traveled * Sin(.angle) + lat * Sin(perp)
        endmethod

        method place takes nothing returns nothing
            local real s = Sin((.traveled / BOULDER_HOP_LENGTH) * bj_PI + .hopPhase)
            if s < 0. then
                set s = -s
            endif
            call BlzSetSpecialEffectPosition(.fx, .x, .y, GetZ(.x, .y) + BOULDER_BASE_HEIGHT + .heightOffset + BOULDER_HOP_HEIGHT * s)
        endmethod

        static method create takes unit caster, real baseX, real baseY, real angle, real lateral, integer lvl, real maxTravel returns thistype
            local thistype this = thistype.allocate()

            set .caster       = caster
            set .ownerPlayer  = GetOwningPlayer(caster)
            set .level        = lvl
            set .angle        = angle
            set .baseX        = baseX
            set .baseY        = baseY
            set .lat0         = lateral
            set .traveled     = 0.
            set .maxTravel    = maxTravel
            set .heightOffset = GetRandomReal(0., BOULDER_HEIGHT_RANDOM)
            set .hopPhase     = GetRandomReal(0., bj_PI)
            set .rehitTimer   = 0.
            set .hitCliff     = false
            set .hitUnits     = CreateGroup()

            // Does this rock's lane pass through the hero? If so, pick the side it already sits on.
            set .deflects = AVOID_HERO and lateral > -AVOID_RADIUS and lateral < AVOID_RADIUS
            if lateral >= 0. then
                set .latTarget = AVOID_RADIUS
            else
                set .latTarget = -AVOID_RADIUS
            endif

            call .updatePosition()

            set .fx = AddSpecialEffect(BOULDER_MODEL, .x, .y)
            call BlzSetSpecialEffectScale(.fx, BOULDER_SCALE * GetRandomReal(BOULDER_SCALE_MIN, BOULDER_SCALE_MAX))
            call BlzSetSpecialEffectColor(.fx, 255 - GetRandomInt(0, BOULDER_COLOR_VARIATION), 255 - GetRandomInt(0, BOULDER_COLOR_VARIATION), 255 - GetRandomInt(0, BOULDER_COLOR_VARIATION))
            call BlzSetSpecialEffectYaw(.fx, angle)
            call .place()

            set .tmr = CreateTimer()
            call SaveInteger(BoulderHash, GetHandleId(.tmr), 0, this)
            call TimerStart(.tmr, INTERVAL, true, function BoulderInstance.onTickCallback)
            return this
        endmethod

        method onTick takes nothing returns nothing
            local unit u
            local group g
            local real dmg
            local real oldX = .x
            local real oldY = .y
            local real slope = .slopeAt(.traveled)

            // Advance along the (possibly curved) lane at constant speed
            set .traveled = .traveled + BOULDER_SPEED * INTERVAL / SquareRoot(1. + slope * slope)
            call .updatePosition()

            // Left the map: nothing more to do for this rock
            if IsOutOfBounds(.x, .y) then
                call .destroy()
                return
            endif

            // Face the direction of travel (matters while curving around the hero)
            if .x != oldX or .y != oldY then
                call BlzSetSpecialEffectYaw(.fx, Atan2(.y - oldY, .x - oldX))
            endif
            call .place()

            // ---- Cliff hit: noisy impact, and the rock stops here ----
            if (not .hitCliff) and IsSolidBlocked(.x, .y) then
                set .hitCliff = true
                call CliffHitFx(.x, .y)
                if DESTROY_ROCK_ON_CLIFF then
                    call .destroy()
                    return
                endif
            endif

            // ---- Allow this rock to hit the same unit again after a short delay ----
            set .rehitTimer = .rehitTimer + INTERVAL
            if .rehitTimer >= BOULDER_REHIT_DELAY then
                set .rehitTimer = 0.
                call GroupClear(.hitUnits)
            endif

            // ---- Check for hits ----
            set g = CreateGroup()
            call GroupEnumUnitsInRange(g, .x, .y, BOULDER_AOE, null)
            loop
                set u = FirstOfGroup(g)
                exitwhen u == null
                call GroupRemoveUnit(g, u)

                if IsValidEnemy(u, .ownerPlayer) and (not IsUnitInGroup(u, .hitUnits)) then
                    call GroupAddUnit(.hitUnits, u)

                    // Damage (applied the instant the rock connects)
                    set dmg = BOULDER_DMG_PER_LVL * I2R(.level)
                    call UnitDamageTarget(.caster, u, dmg, false, true, ATTACK_TYPE_NORMAL, DAMAGE_TYPE_MAGIC, WEAPON_TYPE_WHOKNOWS)

                    // Stun + gradual slide along the ground (stops at cliffs)
                    call BoulderImpactInstance.create(u, .angle, BOULDER_PUSH_DIST, BOULDER_STUN)
                endif
            endloop
            call DestroyGroup(g)
            set g = null

            // ---- Despawn at max range ----
            if .traveled >= .maxTravel then
                call .destroy()
            endif
        endmethod

        method onDestroy takes nothing returns nothing
            call FlushChildHashtable(BoulderHash, GetHandleId(.tmr))
            call PauseTimer(.tmr)
            call DestroyTimer(.tmr)
            call DestroyGroup(.hitUnits)

            call DestroyEffect(.fx)
            set .fx     = null
            set .caster = null
        endmethod

        static method onTickCallback takes nothing returns nothing
            local timer tmr = GetExpiredTimer()
            local thistype this = LoadInteger(BoulderHash, GetHandleId(tmr), 0)
            call this.onTick()
            set tmr = null
        endmethod
    endstruct

    //==================================================================
    // Controller: spawns a wave of rocks every WAVE_INTERVAL seconds,
    // for CAST_DURATION seconds total. The lane direction is taken from
    // the HERO'S FACING at cast time - no point-target needed. Rocks
    // spawn SPAWN_BEHIND_DIST behind the hero's cast-time position and
    // travel forward until they hit a cliff (max MAX_TRAVEL_DIST),
    // curving around the hero if their lane would pass through him.
    //
    // The field size is fixed. Only the number of rocks per wave scales
    // with the hero's Earth elements.
    //==================================================================
    private struct BoulderController
        unit caster
        integer level
        real baseX
        real baseY
        real angle
        real age
        real waveTimer
        integer perWave
        timer tmr

        static method create takes unit caster, integer lvl returns thistype
            local thistype this = thistype.allocate()
            local integer earth = GetUnitElementCount(caster, Element_Earth)

            set .caster    = caster
            set .level     = lvl
            set .angle     = GetUnitFacing(caster) * bj_DEGTORAD // direction hero is facing at cast time
            set .baseX     = GetUnitX(caster) - SPAWN_BEHIND_DIST * Cos(.angle)
            set .baseY     = GetUnitY(caster) - SPAWN_BEHIND_DIST * Sin(.angle)
            set .age       = 0.
            set .waveTimer = 0. // forces an immediate first wave

            set .perWave = BASE_BOULDERS_PER_WAVE
            if EARTH_PER_EXTRA_BOULDER > 0 then
                set .perWave = .perWave + earth / EARTH_PER_EXTRA_BOULDER
            endif

            set .tmr = CreateTimer()
            call SaveInteger(ControllerHash, GetHandleId(.tmr), 0, this)
            call TimerStart(.tmr, INTERVAL, true, function BoulderController.onTickCallback)
            return this
        endmethod

        method SpawnWave takes nothing returns nothing
            local integer i = 0
            local real offset

            loop
                exitwhen i >= .perWave
                set offset = GetRandomReal(-LANE_WIDTH * 0.5, LANE_WIDTH * 0.5)
                call BoulderInstance.create(.caster, .baseX, .baseY, .angle, offset, .level, MAX_TRAVEL_DIST)
                set i = i + 1
            endloop

            call DebugMsg("Spawned rock wave at age=" + R2S(.age))
        endmethod

        method onTick takes nothing returns nothing
            set .age       = .age + INTERVAL
            set .waveTimer = .waveTimer + INTERVAL

            if .waveTimer >= WAVE_INTERVAL then
                set .waveTimer = .waveTimer - WAVE_INTERVAL
                call .SpawnWave()
            endif

            if .age >= CAST_DURATION then
                call .destroy()
            endif
        endmethod

        method onDestroy takes nothing returns nothing
            call FlushChildHashtable(ControllerHash, GetHandleId(.tmr))
            call PauseTimer(.tmr)
            call DestroyTimer(.tmr)
            set .caster = null
        endmethod

        static method onTickCallback takes nothing returns nothing
            local timer tmr = GetExpiredTimer()
            local thistype this = LoadInteger(ControllerHash, GetHandleId(tmr), 0)
            call this.onTick()
            set tmr = null
        endmethod
    endstruct

    //==================================================================
    // Public entry point — no target point needed. Fires in whatever
    // direction the hero is currently facing.
    //==================================================================
    function CastRockslide takes unit hero, integer lvl returns nothing
        call BoulderController.create(hero, lvl)
    endfunction

    private function Init takes nothing returns nothing
        call TimerStart(Clock, 1000000., false, null)
    endfunction

endlibrary