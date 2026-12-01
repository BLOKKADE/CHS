library MissileStrike initializer Init

    globals
        // ===================== CONFIG =====================
        private constant integer MISSILE_DUMMY_ID         = 'uban' // large missile dummy unit-type (Locust = FALSE, needs sight radius, non-hero base)

        private constant real    MISSILE_SPAWN_DIST     = 10500.  // spawns this far away, in a random direction
        private constant real    MISSILE_SPEED          = 1500.   // units/second, fixed

        private constant real    IMPACT_RADIUS          = 300.
        private constant real    IMPACT_DMG_PER_LVL     = 3000.

        private constant real    PING_INTERVAL          = 1.0    // minimap ping every N seconds
        private constant real    PING_DURATION          = 1.0    // how long each ping stays visible

        private constant real    INTERVAL               = 0.03125

        // ---- Burning ground ----
        private constant real    BURN_DURATION          = 6.     // how long the fires last
        private constant real    BURN_SPREAD            = 0.9    // fires spawn within this fraction of IMPACT_RADIUS
        private constant string  SFX_BURN_BIG           = "Environment\\LargeBuildingFire\\LargeBuildingFire1.mdl"
        private constant string  SFX_BURN_SMALL         = "Environment\\SmallBuildingFire\\SmallBuildingFire1.mdl"

        // ---- Blight ----
        private constant boolean APPLY_BLIGHT           = true
        private constant real    BLIGHT_DURATION        = 0.     // 0 = permanent. If > 0, blight is removed after this many seconds
                                                                 // (note: removal also clears any blight that was already there)

        // Confirmed-working impact effect (same one used by the marine drop-in's landing)
        private constant string  SFX_IMPACT             = "Abilities\\Spells\\Orc\\WarStomp\\WarStompCaster.mdl"

        // ---- Launch sound ----
        // Placeholder - replace with a verified sound path from the Object Editor
        private constant string  SFX_LAUNCH_SOUND       = "Units\\Orc\\TaurenChieftain\\TaurenChieftainYesAttack1.wav"
        private constant boolean PLAY_LAUNCH_SOUND      = true

        private constant boolean DEBUG_MODE = false
        // ====================================================

        // Travel time is always identical since spawn distance and speed are both fixed constants.
        real MISSILE_TRAVEL_TIME = 0.

        private hashtable MissileHash   = InitHashtable() // timer -> MissileInstance
        private hashtable ExplosionHash = InitHashtable() // timer -> ExplosionInstance
        private hashtable BurnHash      = InitHashtable() // timer -> BurnInstance
    endglobals

    //==================================================================
    private function DebugMsg takes string s returns nothing
        if DEBUG_MODE then
            call BJDebugMsg(s)
        endif
    endfunction

    private function DistanceCoords takes real x1, real y1, real x2, real y2 returns real
        return SquareRoot((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1))
    endfunction

    private function IsValidTarget takes unit u returns boolean
        return GetWidgetLife(u) > 0.405 and (not IsUnitType(u, UNIT_TYPE_DEAD))
    endfunction

    private function PingForAllPlayers takes real x, real y, real duration returns nothing
        call PingMinimapForForce(bj_FORCE_ALL_PLAYERS, x, y, duration)
    endfunction

    private function PlaySoundAtPointRaw takes string soundPath, real x, real y returns nothing
        local sound snd = CreateSound(soundPath, false, true, false, 10, 10, "DefaultEAXON")
        call SetSoundPosition(snd, x, y, 0)
        call SetSoundDistanceCutoff(snd, 10000)
        call StartSound(snd)
        call KillSoundWhenDone(snd)
        set snd = null
    endfunction

    //==================================================================
    // Burning ground: scatters fire effects across the blast radius and
    // removes them (and optionally the blight) when the timer expires.
    //==================================================================
    private struct BurnInstance
        real x
        real y
        player ownerPlayer
        effect array fx[12]
        integer fxCount
        timer tmr

        static method create takes player p, real x, real y returns thistype
            local thistype this = thistype.allocate()
            local integer i = 0
            local real dist
            local real ang
            local real px
            local real py
            local string path

            set .x           = x
            set .y           = y
            set .ownerPlayer = p
            set .fxCount     = 12

            // Blight the ground under the blast
            if APPLY_BLIGHT then
                call SetBlight(p, x, y, IMPACT_RADIUS, true)
            endif

            // Scatter fires (uniformly distributed across the circle)
            loop
                exitwhen i >= .fxCount
                set dist = IMPACT_RADIUS * BURN_SPREAD * SquareRoot(GetRandomReal(0., 1.))
                set ang  = GetRandomReal(0., 2. * bj_PI)
                set px   = x + dist * Cos(ang)
                set py   = y + dist * Sin(ang)

                if ModuloInteger(i, 3) == 0 then
                    set path = SFX_BURN_BIG
                else
                    set path = SFX_BURN_SMALL
                endif
                set .fx[i] = AddSpecialEffect(path, px, py)
                set i = i + 1
            endloop

            set .tmr = CreateTimer()
            call SaveInteger(BurnHash, GetHandleId(.tmr), 0, this)
            if BLIGHT_DURATION > BURN_DURATION then
                call TimerStart(.tmr, BURN_DURATION, false, function BurnInstance.onFireEndCallback)
            else
                call TimerStart(.tmr, BURN_DURATION, false, function BurnInstance.onFireEndCallback)
            endif
            return this
        endmethod

        method clearFires takes nothing returns nothing
            local integer i = 0
            loop
                exitwhen i >= .fxCount
                call DestroyEffect(.fx[i])
                set .fx[i] = null
                set i = i + 1
            endloop
        endmethod

        // Called when the fires burn out
        method onFireEnd takes nothing returns nothing
            call .clearFires()

            if APPLY_BLIGHT and BLIGHT_DURATION > 0. then
                // Reuse the same timer for the remaining blight time
                if BLIGHT_DURATION > BURN_DURATION then
                    call TimerStart(.tmr, BLIGHT_DURATION - BURN_DURATION, false, function BurnInstance.onBlightEndCallback)
                    return
                else
                    call SetBlight(.ownerPlayer, .x, .y, IMPACT_RADIUS, false)
                endif
            endif

            call .cleanup()
        endmethod

        method onBlightEnd takes nothing returns nothing
            call SetBlight(.ownerPlayer, .x, .y, IMPACT_RADIUS, false)
            call .cleanup()
        endmethod

        method cleanup takes nothing returns nothing
            call FlushChildHashtable(BurnHash, GetHandleId(.tmr))
            call PauseTimer(.tmr)
            call DestroyTimer(.tmr)
            set .tmr = null
            set .ownerPlayer = null
            call .destroy()
        endmethod

        static method onFireEndCallback takes nothing returns nothing
            local timer tmr = GetExpiredTimer()
            local thistype this = LoadInteger(BurnHash, GetHandleId(tmr), 0)
            call this.onFireEnd()
            set tmr = null
        endmethod

        static method onBlightEndCallback takes nothing returns nothing
            local timer tmr = GetExpiredTimer()
            local thistype this = LoadInteger(BurnHash, GetHandleId(tmr), 0)
            call this.onBlightEnd()
            set tmr = null
        endmethod
    endstruct

    //==================================================================
    // Separate, independently-timed explosion effect. Scheduled once
    // at cast time for exactly MISSILE_TRAVEL_TIME seconds later.
    //==================================================================
    private struct ExplosionInstance
        unit caster
        player ownerPlayer
        integer level
        real targetX
        real targetY
        timer tmr

        static method create takes unit caster, real targetX, real targetY, integer lvl returns thistype
            local thistype this = thistype.allocate()

            set .caster      = caster
            set .ownerPlayer = GetOwningPlayer(caster)
            set .level       = lvl
            set .targetX     = targetX
            set .targetY     = targetY

            set .tmr = CreateTimer()
            call SaveInteger(ExplosionHash, GetHandleId(.tmr), 0, this)
            call TimerStart(.tmr, MISSILE_TRAVEL_TIME, false, function ExplosionInstance.onExpireCallback)
            return this
        endmethod

        method onExpire takes nothing returns nothing
            local group g = CreateGroup()
            local unit u
            local real dmg = IMPACT_DMG_PER_LVL * I2R(.level)

            call DebugMsg("ExplosionInstance.onExpire fired at (" + R2S(.targetX) + ", " + R2S(.targetY) + ")")

            call DestroyEffect(AddSpecialEffect(SFX_IMPACT, .targetX, .targetY))

            // Burning ground + blight
            call BurnInstance.create(.ownerPlayer, .targetX, .targetY)

            call GroupEnumUnitsInRange(g, .targetX, .targetY, IMPACT_RADIUS, null)
            loop
                set u = FirstOfGroup(g)
                exitwhen u == null
                call GroupRemoveUnit(g, u)

                if IsValidTarget(u) then
                    call UnitDamageTarget(.caster, u, dmg, false, true, ATTACK_TYPE_NORMAL, DAMAGE_TYPE_MAGIC, WEAPON_TYPE_WHOKNOWS)
                endif
            endloop
            call DestroyGroup(g)
            set g = null

            call FlushChildHashtable(ExplosionHash, GetHandleId(.tmr))
            call PauseTimer(.tmr)
            call DestroyTimer(.tmr)
            set .caster = null
            set .ownerPlayer = null
            call .destroy()
        endmethod

        static method onExpireCallback takes nothing returns nothing
            local timer tmr = GetExpiredTimer()
            local thistype this = LoadInteger(ExplosionHash, GetHandleId(tmr), 0)
            call this.onExpire()
            set tmr = null
        endmethod
    endstruct

    //==================================================================
    // The missile: purely visual/positional. Spawns MISSILE_SPAWN_DIST
    // away in a RANDOM direction, travels in a straight line toward the
    // target at a fixed speed, stays visible on everyone's minimap the
    // whole flight, and pings the minimap every PING_INTERVAL seconds.
    //==================================================================
    private struct MissileInstance
        unit dummy
        real startX
        real startY
        real targetX
        real targetY
        real totalDist
        real traveled
        real angle
        real pingTimer
        timer tmr

        static method create takes unit caster, real targetX, real targetY, integer lvl returns thistype
            local thistype this = thistype.allocate()
            local real spawnAngle = GetRandomReal(0., 2. * bj_PI)
            local real launchX = targetX + MISSILE_SPAWN_DIST * Cos(spawnAngle)
            local real launchY = targetY + MISSILE_SPAWN_DIST * Sin(spawnAngle)

            set .startX      = launchX
            set .startY      = launchY
            set .targetX     = targetX
            set .targetY     = targetY
            set .totalDist   = DistanceCoords(launchX, launchY, targetX, targetY)
            set .traveled    = 0.
            set .angle       = Atan2(targetY - launchY, targetX - launchX)
            set .pingTimer   = 0.

            set .dummy = CreateUnit(GetOwningPlayer(caster), MISSILE_DUMMY_ID, launchX, launchY, .angle * bj_RADTODEG)
            call SetUnitPathing(.dummy, false)
            call SetUnitFlyHeight(.dummy, 0., 0.)

            call PingForAllPlayers(launchX, launchY, PING_DURATION)

            if PLAY_LAUNCH_SOUND then
                call PlaySoundAtPointRaw(SFX_LAUNCH_SOUND, GetUnitX(caster), GetUnitY(caster))
            endif

            call ExplosionInstance.create(caster, targetX, targetY, lvl)

            call DebugMsg("Missile spawned at (" + R2S(launchX) + ", " + R2S(launchY) + ") -> target (" + R2S(targetX) + ", " + R2S(targetY) + "), travel time=" + R2S(MISSILE_TRAVEL_TIME))

            set .tmr = CreateTimer()
            call SaveInteger(MissileHash, GetHandleId(.tmr), 0, this)
            call TimerStart(.tmr, INTERVAL, true, function MissileInstance.onTickCallback)
            return this
        endmethod

        method onTick takes nothing returns nothing
            local real ratio
            local real curX
            local real curY

            set .traveled  = .traveled + MISSILE_SPEED * INTERVAL
            set .pingTimer = .pingTimer + INTERVAL

            if .totalDist <= 0. then
                set ratio = 1.
            else
                set ratio = .traveled / .totalDist
            endif
            if ratio > 1. then
                set ratio = 1.
            endif

            set curX = .startX + (.targetX - .startX) * ratio
            set curY = .startY + (.targetY - .startY) * ratio

            call SetUnitX(.dummy, curX)
            call SetUnitY(.dummy, curY)

            if .pingTimer >= PING_INTERVAL then
                set .pingTimer = .pingTimer - PING_INTERVAL
                call PingForAllPlayers(curX, curY, PING_DURATION)
            endif

            if ratio >= 1. then
                call .destroy()
            endif
        endmethod

        method onDestroy takes nothing returns nothing
            call FlushChildHashtable(MissileHash, GetHandleId(.tmr))
            call PauseTimer(.tmr)
            call DestroyTimer(.tmr)

            call KillUnit(.dummy)
            call RemoveUnit(.dummy)
            set .dummy = null
        endmethod

        static method onTickCallback takes nothing returns nothing
            local timer tmr = GetExpiredTimer()
            local thistype this = LoadInteger(MissileHash, GetHandleId(tmr), 0)
            call this.onTick()
            set tmr = null
        endmethod
    endstruct

    //==================================================================
    // Public entry point
    //==================================================================
    function CastMissileStrike takes unit caster, real x, real y, integer lvl returns nothing
        call MissileInstance.create(caster, x, y, lvl)
    endfunction

    private function Init takes nothing returns nothing
        set MISSILE_TRAVEL_TIME = MISSILE_SPAWN_DIST / MISSILE_SPEED
    endfunction

endlibrary