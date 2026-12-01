library MeteorStrike requires RandomShit, TimerUtils

    globals
        // ===================== CONFIG =====================
        // --- Timing ---
        private constant real    IMPACT_DELAY       = 3.00   // seconds from cast until the meteor starts falling
        private constant real    FALL_TIME          = 0.28   // seconds the meteor takes to fall

        // --- Damage (same for every enemy in the AoE, no falloff) ---
        private constant real    AOE_RADIUS         = 600.   // damage and knockback radius
        private constant real    FLAT_DMG_PER_LEVEL = 200.   // flat damage per ability level
        private constant real    HP_PCT_PER_LEVEL   = 0.02   // 2% of enemy HP per ability level (level 30 = 60%)
        private constant boolean USE_MAX_HP         = true   // true = % of max HP, false = % of current HP

        // --- Knockback ---
        private constant real    KNOCK_MAX_DIST     = 2000.  // push distance at the very center
        private constant real    KNOCK_MIN_DIST     = 550.   // push distance at the edge of the AoE
        private constant real    KNOCK_SPEED        = 1350.  // travel speed, units per second
        private constant real    KNOCK_MIN_DURATION = 0.15   // shortest allowed knockback time
        private constant real    KNOCK_HEIGHT_BASE  = 40.    // arc height of a short knockback (lower = flatter)
        private constant real    KNOCK_HEIGHT_EXTRA = 160.   // extra arc height at max distance
        private constant real    KNOCK_TICK         = 0.03   // timer period of the knockback

        // --- Cliff / terrain stopping ---
        private constant real    PATH_STEP          = 25.    // how finely the path is checked (smaller = more precise)
        private constant boolean STOP_AT_CLIFF_LEVEL = true  // stop when the cliff level changes (also stops at ramps)

        // --- Impact flash ---
        private constant real    FLASH_DURATION     = 1.0    // seconds for the white flash to fade out
        private constant real    FILTER_RANGE       = 3000.  // only players whose camera is within this range see the flash

        // --- Meteor fall trail ---
        private constant real    FALL_HEIGHT        = 1500.  // height the meteor starts from
        private constant real    FALL_TICK          = 0.02   // trail spawn period
        private constant integer TRAIL_PER_TICK     = 3      // trail pieces per tick (more = denser/brighter)
        private constant real    TRAIL_SCALE        = 2.0

        // --- Impact explosion ---
        private constant real    EXPLOSION_SCALE    = 2.5
        private constant real    STOMP_SCALE        = 2.5

        // --- Expanding dust shockwave ring ---
        private constant real    SHOCK_RADIUS       = 700.
        private constant real    SHOCK_DURATION     = 0.5
        private constant real    SHOCK_TICK         = 0.04
        private constant integer SHOCK_POINTS       = 24
        private constant real    SHOCK_DUST_SCALE   = 1.6

        // --- Scorched ground ---
        private constant real    SCORCH_RADIUS      = 350.
        private constant integer SCORCH_TERRAIN     = 'Ldro' // tile raw code, must exist in your map's tileset
        private constant integer SCORCH_VARIATION   = -1
        private constant real    SCORCH_STEP        = 64.

        // --- Flames left on the ground ---
        private constant integer FLAME_COUNT        = 12
        private constant real    FLAME_DURATION     = 6.
        private constant real    FLAME_SCALE        = 1.5

        // --- Models ---
        private constant string  SFX_TRAIL          = "Abilities\\Weapons\\FireBallMissile\\FireBallMissile.mdl"
        private constant string  SFX_TRAIL_CORE     = "Abilities\\Weapons\\LavaSpawnMissile\\LavaSpawnBallMissile.mdl"
        private constant string  SFX_EXPLOSION_A    = "Abilities\\Spells\\Other\\Incinerate\\FireLordDeathExplode.mdl"
        private constant string  SFX_EXPLOSION_B    = "Objects\\Spawnmodels\\Other\\NeutralBuildingExplosion\\NeutralBuildingExplosion.mdl"
        private constant string  SFX_STOMP          = "Abilities\\Spells\\Orc\\WarStomp\\WarStompCaster.mdl"
        private constant string  SFX_CLAP           = "Abilities\\Spells\\Human\\Thunderclap\\ThunderClapCaster.mdl"
        private constant string  SFX_SHOCK_DUST     = "Objects\\Spawnmodels\\Undead\\ImpaleTargetDust\\ImpaleTargetDust.mdl"
        private constant string  SFX_FLAME          = "Environment\\SmallBuildingFire\\SmallBuildingFire1.mdl"
        private constant string  TEX_WHITE          = "ReplaceableTextures\\CameraMasks\\White_mask.blp"
        // ====================================================

        private location ZLoc = Location(0., 0.)
    endglobals

    //============================================================
    // Helpers
    //============================================================
    private function GetZ takes real x, real y returns real
        call MoveLocation(ZLoc, x, y)
        return GetLocationZ(ZLoc)
    endfunction

    private function SpawnFx takes string model, real x, real y, real height, real scale returns nothing
        local effect fx = AddSpecialEffect(model, x, y)
        call BlzSetSpecialEffectScale(fx, scale)
        if height > 0. then
            call BlzSetSpecialEffectZ(fx, GetZ(x, y) + height)
        endif
        call DestroyEffect(fx)
        set fx = null
    endfunction

    // White flash, only for players whose camera is near (x, y)
    private function ShowFlash takes real x, real y returns nothing
        local real dx = GetCameraTargetPositionX() - x
        local real dy = GetCameraTargetPositionY() - y

        if dx * dx + dy * dy <= FILTER_RANGE * FILTER_RANGE then
            call SetCineFilterTexture(TEX_WHITE)
            call SetCineFilterBlendMode(BLEND_MODE_BLEND)
            call SetCineFilterTexMapFlags(TEXMAP_FLAG_NONE)
            call SetCineFilterStartUV(0, 0, 1, 1)
            call SetCineFilterEndUV(0, 0, 1, 1)
            call SetCineFilterStartColor(255, 255, 255, 255)
            call SetCineFilterEndColor(255, 255, 255, 0)
            call SetCineFilterDuration(FLASH_DURATION)
            call DisplayCineFilter(true)
        endif
    endfunction

    private function FilterOff takes nothing returns nothing
        call DisplayCineFilter(false)
        call ReleaseTimer(GetExpiredTimer())
    endfunction

    //============================================================
    // Scorched ground (permanent)
    //============================================================
    private function ScorchGround takes real x, real y returns nothing
        local real dx = -SCORCH_RADIUS
        local real dy

        loop
            exitwhen dx > SCORCH_RADIUS
            set dy = -SCORCH_RADIUS
            loop
                exitwhen dy > SCORCH_RADIUS
                if dx * dx + dy * dy <= SCORCH_RADIUS * SCORCH_RADIUS then
                    call SetTerrainType(x + dx, y + dy, SCORCH_TERRAIN, SCORCH_VARIATION, 1, 0)
                endif
                set dy = dy + SCORCH_STEP
            endloop
            set dx = dx + SCORCH_STEP
        endloop
    endfunction

    //============================================================
    // Flames on the ground for a while
    //============================================================
    private function Flames_End takes nothing returns nothing
        local timer t = GetExpiredTimer()
        local integer id = GetHandleId(t)
        local integer n = LoadInteger(udg_Hash, id, 0)
        local integer i = 1

        loop
            exitwhen i > n
            call DestroyEffect(LoadEffectHandle(udg_Hash, id, i))
            set i = i + 1
        endloop

        call FlushChildHashtable(udg_Hash, id)
        call ReleaseTimer(t)
        set t = null
    endfunction

    private function StartFlames takes real x, real y returns nothing
        local timer t = NewTimer()
        local integer id = GetHandleId(t)
        local integer i = 1
        local real a
        local real r
        local effect fx

        loop
            exitwhen i > FLAME_COUNT
            set a = GetRandomReal(0., 2. * bj_PI)
            set r = SquareRoot(GetRandomReal(0., 1.)) * SCORCH_RADIUS * 0.9
            set fx = AddSpecialEffect(SFX_FLAME, x + Cos(a) * r, y + Sin(a) * r)
            call BlzSetSpecialEffectScale(fx, FLAME_SCALE)
            call SaveEffectHandle(udg_Hash, id, i, fx)
            set i = i + 1
        endloop

        call SaveInteger(udg_Hash, id, 0, FLAME_COUNT)
        call TimerStart(t, FLAME_DURATION, false, function Flames_End)

        set fx = null
        set t = null
    endfunction

    //============================================================
    // Expanding dust shockwave ring
    //============================================================
    private function Shock_Tick takes nothing returns nothing
        local timer t = GetExpiredTimer()
        local integer id = GetHandleId(t)
        local real x = LoadReal(udg_Hash, id, 1)
        local real y = LoadReal(udg_Hash, id, 2)
        local real elapsed = LoadReal(udg_Hash, id, 3) + SHOCK_TICK
        local real p = elapsed / SHOCK_DURATION
        local real r
        local real a
        local integer i = 0

        if p >= 1. then
            call FlushChildHashtable(udg_Hash, id)
            call ReleaseTimer(t)
            set t = null
            return
        endif

        set r = SHOCK_RADIUS * p
        loop
            exitwhen i >= SHOCK_POINTS
            set a = 2. * bj_PI * I2R(i) / I2R(SHOCK_POINTS) + p * 0.5
            call SpawnFx(SFX_SHOCK_DUST, x + Cos(a) * r, y + Sin(a) * r, 0., SHOCK_DUST_SCALE)
            set i = i + 1
        endloop

        call SaveReal(udg_Hash, id, 3, elapsed)
        set t = null
    endfunction

    private function StartShockwave takes real x, real y returns nothing
        local timer t = NewTimer()
        local integer id = GetHandleId(t)

        call SaveReal(udg_Hash, id, 1, x)
        call SaveReal(udg_Hash, id, 2, y)
        call SaveReal(udg_Hash, id, 3, 0.)
        call TimerStart(t, SHOCK_TICK, true, function Shock_Tick)
        set t = null
    endfunction

    //============================================================
    // Knockback data
    //============================================================
    private struct KnockData
        unit u
        real startX
        real startY
        real destX
        real destY
        real totalDist
        real speed
        real duration
        real elapsed
        real maxHeight
        timer t
    endstruct

    private function Knockback_Periodic takes nothing returns nothing
        local timer t = GetExpiredTimer()
        local KnockData d = LoadInteger(udg_Hash, GetHandleId(t), 0)
        local real progress
        local real currentDist
        local real x
        local real y
        local real height
        local real angle

        set d.elapsed = d.elapsed + KNOCK_TICK
        set progress = d.elapsed / d.duration

        if progress >= 1.0 then
            call SetUnitPosition(d.u, d.destX, d.destY)
            call SetUnitFlyHeight(d.u, 0, 0)
            call PauseUnit(d.u, false)
            call FlushChildHashtable(udg_Hash, GetHandleId(t))
            call d.destroy()
            call ReleaseTimer(t)
            set t = null
            return
        endif

        set currentDist = d.totalDist * progress
        set angle = Atan2(d.destY - d.startY, d.destX - d.startX)
        set x = d.startX + Cos(angle) * currentDist
        set y = d.startY + Sin(angle) * currentDist

        call SetUnitX(d.u, x)
        call SetUnitY(d.u, y)

        set height = d.maxHeight * 4.0 * progress * (1.0 - progress)
        call SetUnitFlyHeight(d.u, height, 0)

        set t = null
    endfunction

    // How far the unit can go before unwalkable terrain, a cliff, or the map edge
    private function GetSafeKnockbackDist takes real startX, real startY, real angle, real desiredDist returns real
        local real dist = 0.
        local real nextDist
        local real x
        local real y
        local integer startLevel = GetTerrainCliffLevel(startX, startY)

        loop
            set nextDist = dist + PATH_STEP
            if nextDist > desiredDist then
                set nextDist = desiredDist
            endif
            exitwhen nextDist <= dist

            set x = startX + Cos(angle) * nextDist
            set y = startY + Sin(angle) * nextDist

            exitwhen x < GetRectMinX(bj_mapInitialPlayableArea) or x > GetRectMaxX(bj_mapInitialPlayableArea)
            exitwhen y < GetRectMinY(bj_mapInitialPlayableArea) or y > GetRectMaxY(bj_mapInitialPlayableArea)
            exitwhen IsTerrainPathable(x, y, PATHING_TYPE_WALKABILITY)
            exitwhen STOP_AT_CLIFF_LEVEL and GetTerrainCliffLevel(x, y) != startLevel

            set dist = nextDist
        endloop

        return dist
    endfunction

    function MeteorStrike_Knockback takes unit u, real centerX, real centerY returns nothing
        local real ux = GetUnitX(u)
        local real uy = GetUnitY(u)
        local real dx = ux - centerX
        local real dy = uy - centerY
        local real dist = SquareRoot(dx*dx + dy*dy)
        local real angle
        local real pushDist
        local real safeDist
        local KnockData d
        local timer t

        if IsUnitType(u, UNIT_TYPE_STRUCTURE) or IsUnitType(u, UNIT_TYPE_MAGIC_IMMUNE) then
            return
        endif

        if dist < 1.0 then
            set angle = GetRandomReal(0, 360) * bj_DEGTORAD
            set pushDist = KNOCK_MAX_DIST
        else
            set angle = Atan2(dy, dx)
            set pushDist = KNOCK_MAX_DIST - (dist / AOE_RADIUS) * (KNOCK_MAX_DIST - KNOCK_MIN_DIST)
            if pushDist < KNOCK_MIN_DIST then
                set pushDist = KNOCK_MIN_DIST
            endif
        endif

        set safeDist = GetSafeKnockbackDist(ux, uy, angle, pushDist)
        if safeDist < 1.0 then
            return
        endif

        set d = KnockData.create()
        set d.u = u
        set d.startX = ux
        set d.startY = uy
        set d.destX = ux + Cos(angle) * safeDist
        set d.destY = uy + Sin(angle) * safeDist
        set d.totalDist = safeDist
        set d.speed = KNOCK_SPEED
        set d.duration = d.totalDist / d.speed
        if d.duration < KNOCK_MIN_DURATION then
            set d.duration = KNOCK_MIN_DURATION
        endif
        set d.elapsed = 0.0
        set d.maxHeight = KNOCK_HEIGHT_BASE + (d.totalDist / KNOCK_MAX_DIST) * KNOCK_HEIGHT_EXTRA

        call UnitAddAbility(u, 'Amrf')
        call UnitRemoveAbility(u, 'Amrf')
        call SetUnitFlyHeight(u, 0, 0)
        call PauseUnit(u, true)

        set t = NewTimer()
        set d.t = t
        call SaveInteger(udg_Hash, GetHandleId(t), 0, d)
        call TimerStart(t, KNOCK_TICK, true, function Knockback_Periodic)
        set t = null
    endfunction

    //============================================================
    // The landing: flash, explosion, scorch, flames, shockwave,
    // then damage + knockback (enemies only)
    //============================================================
    private function Explode takes real x, real y, integer level, unit caster returns nothing
        local group g = CreateGroup()
        local unit u
        local real hp
        local real damage

        call ShowFlash(x, y)
        call TimerStart(NewTimer(), FLASH_DURATION + 0.05, false, function FilterOff)

        call SpawnFx(SFX_EXPLOSION_A, x, y, 0., EXPLOSION_SCALE)
        call SpawnFx(SFX_EXPLOSION_B, x, y, 0., EXPLOSION_SCALE)
        call SpawnFx(SFX_STOMP, x, y, 0., STOMP_SCALE)
        call SpawnFx(SFX_CLAP, x, y, 0., STOMP_SCALE)

        call StartShockwave(x, y)
        call ScorchGround(x, y)
        call StartFlames(x, y)

        call GroupEnumUnitsInRange(g, x, y, AOE_RADIUS, null)
        loop
            set u = FirstOfGroup(g)
            exitwhen u == null
            call GroupRemoveUnit(g, u)

            // Enemies only: allies are never damaged or knocked back
            if UnitAlive(u) and IsUnitEnemy(u, GetOwningPlayer(caster)) then
                if USE_MAX_HP then
                    set hp = BlzGetUnitMaxHP(u)
                else
                    set hp = GetWidgetLife(u)
                endif

                // flat part + % of HP part, the same everywhere in the AoE
                set damage = I2R(level) * (FLAT_DMG_PER_LEVEL + HP_PCT_PER_LEVEL * hp)

                call UnitDamageTarget(caster, u, damage, true, false, ATTACK_TYPE_NORMAL, DAMAGE_TYPE_FIRE, WEAPON_TYPE_WHOKNOWS)
                call MeteorStrike_Knockback(u, x, y)
            endif
        endloop

        call DestroyGroup(g)
        set g = null
        set u = null
    endfunction

    //============================================================
    // Meteor falling: bright trail, then Explode when it lands
    //============================================================
    private function Fall_Tick takes nothing returns nothing
        local timer t = GetExpiredTimer()
        local integer id = GetHandleId(t)
        local real x = LoadReal(udg_Hash, id, 1)
        local real y = LoadReal(udg_Hash, id, 2)
        local integer level = LoadInteger(udg_Hash, id, 3)
        local unit caster = LoadUnitHandle(udg_Hash, id, 4)
        local real elapsed = LoadReal(udg_Hash, id, 5) + FALL_TICK
        local real p = elapsed / FALL_TIME
        local real stepH = FALL_HEIGHT * FALL_TICK / FALL_TIME
        local real h
        local integer i = 0

        if p >= 1. then
            call Explode(x, y, level, caster)
            call FlushChildHashtable(udg_Hash, id)
            call ReleaseTimer(t)
            set t = null
            set caster = null
            return
        endif

        set h = FALL_HEIGHT * (1. - p)
        loop
            exitwhen i >= TRAIL_PER_TICK
            call SpawnFx(SFX_TRAIL, x, y, h + stepH * I2R(i) / I2R(TRAIL_PER_TICK), TRAIL_SCALE)
            call SpawnFx(SFX_TRAIL_CORE, x, y, h + stepH * I2R(i) / I2R(TRAIL_PER_TICK), TRAIL_SCALE * 0.6)
            set i = i + 1
        endloop

        call SaveReal(udg_Hash, id, 5, elapsed)
        set t = null
        set caster = null
    endfunction

    //============================================================
    // Meteor starts falling
    //============================================================
    function MeteorStrike_Impact takes nothing returns nothing
        local timer t = GetExpiredTimer()
        local integer id = GetHandleId(t)
        local timer fallTimer = NewTimer()
        local integer fid = GetHandleId(fallTimer)

        call SaveReal(udg_Hash, fid, 1, LoadReal(udg_Hash, id, 1))
        call SaveReal(udg_Hash, fid, 2, LoadReal(udg_Hash, id, 2))
        call SaveInteger(udg_Hash, fid, 3, LoadInteger(udg_Hash, id, 3))
        call SaveUnitHandle(udg_Hash, fid, 4, LoadUnitHandle(udg_Hash, id, 4))
        call SaveReal(udg_Hash, fid, 5, 0.)
        call TimerStart(fallTimer, FALL_TICK, true, function Fall_Tick)

        call FlushChildHashtable(udg_Hash, id)
        call ReleaseTimer(t)

        set t = null
        set fallTimer = null
    endfunction

    //============================================================
    // Cast
    //============================================================
    function CastMeteorStrike takes unit caster, real x, real y, integer lvl returns nothing
        local timer t = NewTimer()
        local integer id = GetHandleId(t)

        call SaveReal(udg_Hash, id, 1, x)
        call SaveReal(udg_Hash, id, 2, y)
        call SaveInteger(udg_Hash, id, 3, lvl)
        call SaveUnitHandle(udg_Hash, id, 4, caster)

        call TimerStart(t, IMPACT_DELAY, false, function MeteorStrike_Impact)

        set t = null
    endfunction

endlibrary