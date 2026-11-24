library BloodTendrils requires GetObjectElement, CastSpellOnTarget, RandomShit, optional DummyOrder

    globals
        // ===================== CONFIG =====================
        // These must already exist as global constants:
        //   BLOOD_TENDRIL_DEBUFF_ABILITY_ID   a dummy ability whose only job is to put that debuff on a unit
        //   BLOOD_TENDRIL_BUFF_ID, BLOOD_TENDRIL_ABILITY_ID

        // The tendrils
        private constant integer BASE_TENDRILS       = 7       // tendrils with no Blood elements
        private constant integer MAX_TENDRILS        = 32      // hard cap (base + Blood). If you change this, also change the array sizes in BloodCast
        private constant real    DEGREES_PER_TENDRIL = 5.      // every tendril adds this much to the arc (7 * 5 = 35 degrees base)
        private constant real    RANGE               = 1200.   // how far a tendril travels before it fades out
        private constant real    TENDRIL_SPEED       = 300.
        private constant real    HIT_RADIUS          = 60.     // how close a tendril's tip has to come to a unit to hit it

        // Multiple hits: a unit closer than this to the cast point can be hit by every tendril that passes through it.
        // Further away, a unit is only hit once per cast (by the first tendril to reach it).
        private constant real    MULTI_HIT_RANGE     = 300.

        // Damage
        private constant real    HIT_PER_LEVEL       = 125.    // physical damage per ability level
        private constant real    HIT_ATTACK_FRACTION = 0.50    // plus this share of the hero's attack damage, on every hit
        private constant real    DOT_PER_LEVEL       = 75.     // physical damage per ability level, per stack, every DOT_INTERVAL
        private constant real    DOT_INTERVAL        = 1.
        private constant real    DOT_DURATION        = 8.      // refreshed by every hit
        private constant integer MAX_DOT_STACKS      = 0       // 0 = unlimited stacks
        private constant real    DEBUFF_REAPPLY_GAP  = 0.5     // the debuff dummy is only recast this often per unit (or when the buff is missing)
        private constant string  DEBUFF_ORDER        = "slow"  // the order string of the dummy ability's base ability (Slow)

        // Look. Each tendril is a travelling bundle of blood-red forked lightning.
        private constant string  ROPE_LIGHTNING      = "CLPB"  // the forked red bolt. Alternatives: "FORK", "CHIM"
        private constant integer LAYERS              = 3       // bolts drawn side by side per tendril (more = thicker). If you change this,
                                                               // also change the rope array size in BloodCast to MAX_TENDRILS * LAYERS
        private constant real    LAYER_SPREAD        = 16.     // sideways distance between neighbouring bolts in the bundle
        private constant real    TAIL_PINCH          = 0.35    // the bundle is this fraction as wide at its tail (0 = comet, 1 = parallel)
        private constant real    TRAIL_LENGTH        = 220.    // length of the travelling bolt
        private constant real    ROPE_REFRESH_TIME   = 0.12    // bolts are rebuilt this often: fresh jagged shapes
        private constant real    ROPE_HEIGHT         = 80.
        private constant real    FADE_TIME           = 0.8     // a tendril that reaches max range fades and retracts over this long
        private constant string  BLOOD_MODEL         = "Objects\\Spawnmodels\\Human\\HumanBlood\\HumanBloodFootman.mdl"
        private constant real    BLOOD_RED_F         = 0.80    // the red, as 0-1 values for lightning
        private constant real    BLOOD_GREEN_F       = 0.03
        private constant real    BLOOD_BLUE_F        = 0.06

        // Cast effect: a corona of red bolts bursting out of the hero
        private constant integer FLARE_BOLTS         = 10      // max 16 (array size in BloodCast)
        private constant real    FLARE_TIME          = 0.5
        private constant real    FLARE_INNER         = 40.     // radius the bolts start from
        private constant real    FLARE_RADIUS        = 220.    // how far the corona reaches
        private constant real    FLARE_HEIGHT        = 70.
        private constant real    FLARE_SPIN          = 1.2     // radians the corona rotates over its lifetime

        private constant real    INTERVAL            = 0.03125
        // ====================================================

        private integer array CastActive
        private integer       CastCount = 0
        private timer         CastTick  = CreateTimer()

        private integer array DotActive
        private integer       DotCount = 0
        private timer         DotTick  = CreateTimer()
        private hashtable     DotHash  = InitHashtable()    // unit -> the bleed on it

        private group         Grp  = CreateGroup()
        private location     ZLoc = Location(0., 0.)
    endglobals

    //==================================================================
    private function GroundZ takes real x, real y returns real
        call MoveLocation(ZLoc, x, y)
        return GetLocationZ(ZLoc)
    endfunction

    private function IsValidEnemy takes unit u, unit hero, player owner returns boolean
        return u != hero /*
            */ and GetWidgetLife(u) > 0.405 /*
            */ and IsUnitEnemy(u, owner) /*
            */ and not IsUnitType(u, UNIT_TYPE_DEAD) /*
            */ and not IsUnitType(u, UNIT_TYPE_STRUCTURE) /*
            */ and GetUnitAbilityLevel(u, 'Aloc') == 0 /*
            */ and not IsUnitHidden(u) /*
            */ and not BlzIsUnitInvulnerable(u)
    endfunction

    // The hero's attack damage: base damage + average of the dice + his strongest attribute.
    // (Built from natives only. If you have your own "total attack damage" function that includes item bonuses,
    //  return it from here instead.)
    private function HeroAttackDamage takes unit u returns real
        local real dmg = I2R(BlzGetUnitBaseDamage(u, 0)) + I2R(BlzGetUnitDiceNumber(u, 0)) * (I2R(BlzGetUnitDiceSides(u, 0)) + 1.) * 0.5
        local integer s = GetHeroStr(u, true)
        local integer a = GetHeroAgi(u, true)
        local integer n = GetHeroInt(u, true)

        if a > s then
            set s = a
        endif
        if n > s then
            set s = n
        endif
        return dmg + I2R(s)
    endfunction

    // Puts the Blood Tendril debuff on a unit by having a dummy cast the debuff ability on it.
    // This is the ONLY place that touches your dummy-cast system.
    private function ApplyDebuff takes unit hero, unit target returns nothing
        call DummyOrder.create(hero, GetUnitX(target), GetUnitY(target), GetUnitFacing(hero), 2).addActiveAbility(BLOOD_TENDRIL_DEBUFF_ABILITY_ID, 1, OrderId(DEBUFF_ORDER)).target(target).activate()
    endfunction

    //==================================================================
    // The bleeding on one unit. Every hit adds a stack (each stack adds its damage to every tick)
    // and refreshes the duration. It only keeps going while the unit still has the debuff,
    // so removing the debuff ends it immediately, stacks and all.
    //==================================================================
    private struct BloodDot
        unit target
        unit source
        real dmg            // total damage per tick (sum of all stacks)
        integer stacks
        real left
        real acc
        real sinceDebuff    // time since the debuff dummy was last cast on this unit

        //--------------------------------------------------------
        static method apply takes unit source, unit target, real dmg returns nothing
            local integer id = GetHandleId(target)
            local thistype this

            if HaveSavedInteger(DotHash, id, 0) then
                // already bleeding: add a stack and refresh it
                set this = LoadInteger(DotHash, id, 0)
                set .source = source
                set .left   = DOT_DURATION
                if MAX_DOT_STACKS <= 0 or .stacks < MAX_DOT_STACKS then
                    set .stacks = .stacks + 1
                    set .dmg    = .dmg + dmg
                endif

                // refresh the debuff, but don't spam dummies when many tendrils hit in the same moment
                if .sinceDebuff >= DEBUFF_REAPPLY_GAP or GetUnitAbilityLevel(target, BLOOD_TENDRIL_BUFF_ID) == 0 then
                    set .sinceDebuff = 0.
                    call ApplyDebuff(source, target)
                endif
                return
            endif

            set this = thistype.allocate()
            set .target = target
            set .source = source
            set .dmg    = dmg
            set .stacks = 1
            set .left   = DOT_DURATION
            set .acc    = 0.
            set .sinceDebuff = 0.
            call SaveInteger(DotHash, id, 0, this)
            call ApplyDebuff(source, target)

            set DotActive[DotCount] = this
            set DotCount = DotCount + 1
            if DotCount == 1 then
                call TimerStart(DotTick, INTERVAL, true, function thistype.tickAll)
            endif
        endmethod

        //--------------------------------------------------------
        // returns true when the bleeding is over
        method step takes nothing returns boolean
            set .left = .left - INTERVAL
            set .acc  = .acc + INTERVAL
            set .sinceDebuff = .sinceDebuff + INTERVAL

            if GetWidgetLife(.target) < 0.405 then
                return true
            endif

            if .acc >= DOT_INTERVAL then
                set .acc = .acc - DOT_INTERVAL

                // debuff removed: the bleeding stops
                if GetUnitAbilityLevel(.target, BLOOD_TENDRIL_BUFF_ID) == 0 then
                    return true
                endif

                set udg_NextDamageAbilitySource = BLOOD_TENDRIL_ABILITY_ID
                call Damage.applyPhys(.source, .target, .dmg, false, false, ATTACK_TYPE_NORMAL, WEAPON_TYPE_WHOKNOWS)
                call DestroyEffect(AddSpecialEffectTarget(BLOOD_MODEL, .target, "chest"))
            endif

            return .left <= 0.
        endmethod

        //--------------------------------------------------------
        method onDestroy takes nothing returns nothing
            call RemoveSavedInteger(DotHash, GetHandleId(.target), 0)
            set .target = null
            set .source = null
        endmethod

        //--------------------------------------------------------
        static method tickAll takes nothing returns nothing
            local integer i = DotCount - 1
            local thistype this

            loop
                exitwhen i < 0
                set this = DotActive[i]
                if this.step() then
                    call this.destroy()
                    set DotCount = DotCount - 1
                    set DotActive[i] = DotActive[DotCount]
                endif
                set i = i - 1
            endloop

            if DotCount == 0 then
                call PauseTimer(DotTick)
            endif
        endmethod
    endstruct

    //==================================================================
    // One cast of the spell. It owns every tendril it spawns ("slots"):
    //   kind 0 - a tendril flying out of the hero, passing through and hitting everything on its way
    //   kind 2 - a tendril that reached max range and is fading out
    // Each tendril hits a given unit at most once (hitG). Units within MULTI_HIT_RANGE of the cast point
    // can be hit by every tendril; further out a unit is only hit once per cast (hit).
    // NOTE: vJass needs literal array sizes: 32 = MAX_TENDRILS, 96 = MAX_TENDRILS * LAYERS, 16 = max FLARE_BOLTS
    //==================================================================
    private struct BloodCast
        unit hero
        player owner
        integer level
        real dmgHit
        real dmgTick
        real hx            // the hero's last known position
        real hy
        real cx            // the cast point (where the hero stood when casting)
        real cy
        group hit          // units hit by this cast (used beyond MULTI_HIT_RANGE)
        integer active

        // cast effect
        boolean flareOn
        real flareAge
        lightning array flare[16]

        boolean array used[32]
        integer array kind[32]
        real array px[32]       // head of the tendril
        real array py[32]
        real array ang[32]
        real array trav[32]
        real array lt[32]       // fade time left
        group array hitG[32]    // units this tendril has already hit
        lightning array rope[96]   // slot * LAYERS + layer
        real array ropeAge[32]

        //--------------------------------------------------------
        method newSlot takes nothing returns integer
            local integer i = 0
            local integer l

            loop
                exitwhen i >= MAX_TENDRILS
                if not .used[i] then
                    set .used[i] = true
                    set .active = .active + 1
                    set .hitG[i] = CreateGroup()
                    set .ropeAge[i] = 0.
                    set l = 0
                    loop
                        exitwhen l >= LAYERS
                        set .rope[i * LAYERS + l] = null
                        set l = l + 1
                    endloop
                    return i
                endif
                set i = i + 1
            endloop
            return -1
        endmethod

        //--------------------------------------------------------
        method destroyRopes takes integer i returns nothing
            local integer l = 0

            loop
                exitwhen l >= LAYERS
                if .rope[i * LAYERS + l] != null then
                    call DestroyLightning(.rope[i * LAYERS + l])
                    set .rope[i * LAYERS + l] = null
                endif
                set l = l + 1
            endloop
        endmethod

        //--------------------------------------------------------
        method freeSlot takes integer i returns nothing
            call .destroyRopes(i)
            if .hitG[i] != null then
                call DestroyGroup(.hitG[i])
                set .hitG[i] = null
            endif
            set .used[i] = false
            set .active = .active - 1
        endmethod

        //--------------------------------------------------------
        // Draws one tendril as a bundle of forked bolts, from a tail (len behind the head, along the
        // tendril's own direction) to the head at (x2, y2). Rebuilt every so often so it keeps crackling.
        method drawRope takes integer i, real x2, real y2, real len, real alpha returns nothing
            local real dir = .ang[i]
            local real perp = dir + bj_PI * 0.5
            local real sx = x2 - len * Cos(dir)
            local real sy = y2 - len * Sin(dir)
            local real off
            local real hx1
            local real hy1
            local real tx1
            local real ty1
            local real z1 = GroundZ(sx, sy) + ROPE_HEIGHT
            local real z2 = GroundZ(x2, y2) + ROPE_HEIGHT
            local integer l = 0

            set .ropeAge[i] = .ropeAge[i] + INTERVAL
            if .rope[i * LAYERS] != null and .ropeAge[i] >= ROPE_REFRESH_TIME then
                call .destroyRopes(i)
            endif

            loop
                exitwhen l >= LAYERS
                // sideways offset of this bolt within the bundle (centred on 0)
                set off = (I2R(l) - I2R(LAYERS - 1) * 0.5) * LAYER_SPREAD

                set hx1 = x2 + off * Cos(perp)
                set hy1 = y2 + off * Sin(perp)
                set tx1 = sx + off * TAIL_PINCH * Cos(perp)
                set ty1 = sy + off * TAIL_PINCH * Sin(perp)

                if .rope[i * LAYERS + l] == null then
                    if l == 0 then
                        set .ropeAge[i] = 0.
                    endif
                    set .rope[i * LAYERS + l] = AddLightningEx(ROPE_LIGHTNING, false, tx1, ty1, z1, hx1, hy1, z2)
                endif

                call SetLightningColor(.rope[i * LAYERS + l], BLOOD_RED_F, BLOOD_GREEN_F, BLOOD_BLUE_F, alpha)
                call MoveLightningEx(.rope[i * LAYERS + l], false, tx1, ty1, z1, hx1, hy1, z2)

                set l = l + 1
            endloop
        endmethod

        //--------------------------------------------------------
        // The cast effect: red bolts burst outward from the hero, spinning slightly, and fade.
        method clearFlare takes nothing returns nothing
            local integer k = 0

            loop
                exitwhen k >= 16
                if .flare[k] != null then
                    call DestroyLightning(.flare[k])
                    set .flare[k] = null
                endif
                set k = k + 1
            endloop
        endmethod

        method drawFlare takes nothing returns nothing
            local real prog
            local real e
            local real a
            local real r0
            local real r1
            local real z
            local integer k = 0

            set .flareAge = .flareAge + INTERVAL
            set prog = .flareAge / FLARE_TIME

            call .clearFlare()
            if prog >= 1. then
                set .flareOn = false
                return
            endif

            set e = 1. - (1. - prog) * (1. - prog)   // fast out, slow finish
            set z = GroundZ(.hx, .hy) + FLARE_HEIGHT
            set r0 = FLARE_INNER + FLARE_RADIUS * 0.4 * e
            set r1 = FLARE_INNER + FLARE_RADIUS * e

            loop
                exitwhen k >= FLARE_BOLTS
                set a = 2. * bj_PI * I2R(k) / I2R(FLARE_BOLTS) + FLARE_SPIN * prog
                set .flare[k] = AddLightningEx(ROPE_LIGHTNING, false, .hx + r0 * Cos(a), .hy + r0 * Sin(a), z, .hx + r1 * Cos(a), .hy + r1 * Sin(a), z)
                call SetLightningColor(.flare[k], BLOOD_RED_F, BLOOD_GREEN_F, BLOOD_BLUE_F, 1. - prog)
                set k = k + 1
            endloop
        endmethod

        //--------------------------------------------------------
        // A tendril leaving the hero, along one line of the fan
        method launchTendril takes real a returns nothing
            local integer i = .newSlot()

            if i < 0 then
                return
            endif

            set .kind[i]  = 0
            set .ang[i]   = a
            set .px[i]    = .hx
            set .py[i]    = .hy
            set .trav[i]  = 0.
        endmethod

        //--------------------------------------------------------
        // A tendril reached max range: it stops where it is and fades out
        method startFade takes integer i returns nothing
            set .kind[i] = 2
            set .lt[i]   = FADE_TIME
        endmethod

        //--------------------------------------------------------
        // A tendril passes through a unit: damage and a bleed stack. The tendril keeps flying.
        method strike takes unit u, integer i returns nothing
            call GroupAddUnit(.hitG[i], u)
            call GroupAddUnit(.hit, u)

            // the hit
            set udg_NextDamageAbilitySource = BLOOD_TENDRIL_ABILITY_ID
            call Damage.applyPhys(.hero, u, .dmgHit, false, false, ATTACK_TYPE_NORMAL, WEAPON_TYPE_WHOKNOWS)
            call DestroyEffect(AddSpecialEffectTarget(BLOOD_MODEL, u, "chest"))

            // the bleed: the debuff goes on (or is refreshed), and a stack is added
            if GetWidgetLife(u) > 0.405 then
                call BloodDot.apply(.hero, u, .dmgTick)
            endif
        endmethod

        //--------------------------------------------------------
        // tx, ty are kept so the dispatcher call doesn't need to change, but they are
        // intentionally ignored: the fan always fires the way the hero is FACING.
        static method create takes unit hero, real tx, real ty, integer lvl returns thistype
            local thistype this = thistype.allocate()
            local real x = GetUnitX(hero)
            local real y = GetUnitY(hero)
            local real base = GetUnitFacing(hero) * bj_DEGTORAD
            local real step = DEGREES_PER_TENDRIL * bj_DEGTORAD
            local integer count = BASE_TENDRILS + GetUnitElementCount(hero, Element_Blood)
            local real total
            local integer i = 0
            local integer k = 0

            if count > MAX_TENDRILS then
                set count = MAX_TENDRILS
            endif

            set .hero   = hero
            set .owner  = GetOwningPlayer(hero)
            set .level  = lvl
            set .hx     = x
            set .hy     = y
            set .cx     = x
            set .cy     = y
            set .active = 0
            set .hit    = CreateGroup()

            // damage: per level, plus a share of the hero's attack damage. The bleed is per level only (per stack).
            set .dmgHit  = HIT_PER_LEVEL * I2R(lvl) + HIT_ATTACK_FRACTION * HeroAttackDamage(hero)
            set .dmgTick = DOT_PER_LEVEL * I2R(lvl)

            // the tendrils: each owns a DEGREES_PER_TENDRIL slice of the arc, and the whole arc is centred on the hero's facing
            set total = step * I2R(count)
            loop
                exitwhen i >= count
                call .launchTendril(base - total * 0.5 + step * (I2R(i) + 0.5))
                set i = i + 1
            endloop

            // the cast effect
            set .flareOn  = true
            set .flareAge = 0.
            loop
                exitwhen k >= 16
                set .flare[k] = null
                set k = k + 1
            endloop
            call DestroyEffect(AddSpecialEffectTarget(BLOOD_MODEL, hero, "chest"))
            call DestroyEffect(AddSpecialEffectTarget(BLOOD_MODEL, hero, "origin"))

            set CastActive[CastCount] = this
            set CastCount = CastCount + 1
            if CastCount == 1 then
                call TimerStart(CastTick, INTERVAL, true, function thistype.tickAll)
            endif
            return this
        endmethod

        //--------------------------------------------------------
        // returns true when every tendril and the cast effect are finished
        method step takes nothing returns boolean
            local integer i = 0
            local real stp = TENDRIL_SPEED * INTERVAL
            local real dx
            local real dy
            local real d
            local real alpha
            local real len
            local unit u

            // keep track of the hero
            if GetWidgetLife(.hero) > 0.405 then
                set .hx = GetUnitX(.hero)
                set .hy = GetUnitY(.hero)
            endif

            if .flareOn then
                call .drawFlare()
            endif

            loop
                exitwhen i >= MAX_TENDRILS

                if .used[i] then

                    if .kind[i] == 0 then
                        // ---------- a tendril flying straight out of the hero ----------
                        set .px[i] = .px[i] + stp * Cos(.ang[i])
                        set .py[i] = .py[i] + stp * Sin(.ang[i])
                        set .trav[i] = .trav[i] + stp

                        // hit EVERY valid unit the tip touches that this tendril hasn't hit yet
                        call GroupEnumUnitsInRange(Grp, .px[i], .py[i], HIT_RADIUS + 100., null)
                        loop
                            set u = FirstOfGroup(Grp)
                            exitwhen u == null
                            call GroupRemoveUnit(Grp, u)

                            if not IsUnitInGroup(u, .hitG[i]) and IsValidEnemy(u, .hero, .owner) then
                                set dx = GetUnitX(u) - .px[i]
                                set dy = GetUnitY(u) - .py[i]
                                set d = SquareRoot(dx * dx + dy * dy)
                                if d <= HIT_RADIUS + BlzGetUnitCollisionSize(u) then
                                    // close to the cast point: any tendril may hit it. Further away: once per cast.
                                    set dx = GetUnitX(u) - .cx
                                    set dy = GetUnitY(u) - .cy
                                    set d = SquareRoot(dx * dx + dy * dy)
                                    if d <= MULTI_HIT_RANGE or not IsUnitInGroup(u, .hit) then
                                        call .strike(u, i)
                                    endif
                                endif
                            endif
                        endloop

                        if .trav[i] >= RANGE then
                            // out of range: fade away instead of vanishing
                            call .startFade(i)
                        endif

                    else
                        // ---------- fading: dims and retracts toward its head ----------
                        set .lt[i] = .lt[i] - INTERVAL
                        if .lt[i] <= 0. then
                            call .freeSlot(i)
                        endif
                    endif

                    // ---------- draw whatever is still alive ----------
                    if .used[i] then
                        if .kind[i] == 2 then
                            set alpha = .lt[i] / FADE_TIME
                            set len = TRAIL_LENGTH * alpha
                        else
                            set alpha = 1.
                            set len = TRAIL_LENGTH
                        endif

                        // the bolt grows out of the hero at the start, so it is never longer than the distance travelled
                        if len > .trav[i] then
                            set len = .trav[i]
                        endif
                        if len < 1. then
                            set len = 1.
                        endif

                        call .drawRope(i, .px[i], .py[i], len, alpha)
                    endif
                endif

                set i = i + 1
            endloop

            set u = null
            return .active <= 0 and not .flareOn
        endmethod

        //--------------------------------------------------------
        method onDestroy takes nothing returns nothing
            local integer i = 0

            // (normally everything is already gone by now, but never leave anything behind)
            loop
                exitwhen i >= MAX_TENDRILS
                if .used[i] then
                    call .freeSlot(i)
                endif
                set i = i + 1
            endloop

            call .clearFlare()
            call DestroyGroup(.hit)
            set .hit = null
            set .hero = null
        endmethod

        //--------------------------------------------------------
        static method tickAll takes nothing returns nothing
            local integer i = CastCount - 1
            local thistype this

            loop
                exitwhen i < 0
                set this = CastActive[i]
                if this.step() then
                    call this.destroy()
                    set CastCount = CastCount - 1
                    set CastActive[i] = CastActive[CastCount]
                endif
                set i = i - 1
            endloop

            if CastCount == 0 then
                call PauseTimer(CastTick)
            endif
        endmethod
    endstruct

    //==================================================================
    // Public entry point, called from your ability dispatcher.
    // The fan always fires the way the hero is facing; x, y are accepted but ignored.
    function CastBloodTendrils takes unit hero, real x, real y, integer lvl returns nothing
        if hero == null then
            return
        endif
        call BloodCast.create(hero, x, y, lvl)
    endfunction

endlibrary