library FrozenBurst initializer Init requires Cooldown, GetObjectElement

    globals
        // ===================== CONFIG =====================
        private constant real    COOLDOWN          = 10.
        private constant real    BURST_RADIUS      = 450.
        private constant real    BASE_DMG_PER_LVL  = 400.
        private constant real    COLD_BONUS        = 0.33   // +33% damage per Element_Cold (additive)
        private constant real    SLOW_DURATION     = 3.5    // buff duration, 100% slow = movement speed 0
        private constant real    SLOW_CHECK_PERIOD = 0.1    // how often slowed units are checked for the buff

        // Dummy ability that applies the slow buff, and the buff it applies.
        // TODO: replace with your real raw codes.
        private constant integer SLOW_SPELL_ID     = 'FBsl'
        private constant integer SLOW_BUFF_ID      = 'BFbs'
        private constant string  SLOW_ORDER        = "slow"

        // Frost Nova ground burst. Its native radius is roughly 200, so 450 / 200 = ~2.25 scale.
        private constant string  SFX_BURST         = "Abilities\\Spells\\Undead\\FrostNova\\FrostNovaTarget.mdl"
        private constant real    FX_SCALE          = 2.25

        // Small frost hit effect on every unit caught
        private constant string  SFX_HIT           = "Abilities\\Spells\\Undead\\FrostArmor\\FrostArmorDamage.mdl"

        private constant boolean DEBUG_MODE = false
        // ====================================================

        private hashtable SlowHash    = InitHashtable()  // unit handle id -> original move speed (real, key 0)
        private group     SlowedGrp   = CreateGroup()    // units currently slowed by this ability
        private group     TempGrp     = CreateGroup()    // scratch group for the check loop
    endglobals

    //==================================================================
    private function DebugMsg takes string s returns nothing
        if DEBUG_MODE then
            call BJDebugMsg(s)
        endif
    endfunction

    private function IsValidEnemy takes unit u, player owner returns boolean
        return GetWidgetLife(u) > 0.405 and IsUnitEnemy(u, owner) and (not IsUnitType(u, UNIT_TYPE_DEAD))
    endfunction

    //==================================================================
    // Slow handling. A unit is slowed only while it has SLOW_BUFF_ID.
    // When the buff is gone (expiry, dispel, death) the speed is restored.
    //==================================================================
    private function ApplySlow takes unit u returns nothing
        local integer hid = GetHandleId(u)

        if IsUnitInGroup(u, SlowedGrp) then
            return // already slowed, the buff was just refreshed
        endif
        if GetUnitAbilityLevel(u, SLOW_BUFF_ID) == 0 then
            return // the dummy cast did not land, so no slow
        endif

        call SaveReal(SlowHash, hid, 0, GetUnitMoveSpeed(u))
        call SetUnitMoveSpeed(u, 0.)
        call GroupAddUnit(SlowedGrp, u)
    endfunction

    private function SlowCheck takes nothing returns nothing
        local unit u
        local integer hid

        loop
            set u = FirstOfGroup(SlowedGrp)
            exitwhen u == null
            call GroupRemoveUnit(SlowedGrp, u)

            if GetUnitAbilityLevel(u, SLOW_BUFF_ID) > 0 and GetWidgetLife(u) > 0.405 then
                call GroupAddUnit(TempGrp, u) // still slowed, keep it
            else
                set hid = GetHandleId(u)
                call SetUnitMoveSpeed(u, LoadReal(SlowHash, hid, 0))
                call FlushChildHashtable(SlowHash, hid)
            endif
        endloop

        // move the survivors back
        loop
            set u = FirstOfGroup(TempGrp)
            exitwhen u == null
            call GroupRemoveUnit(TempGrp, u)
            call GroupAddUnit(SlowedGrp, u)
        endloop

        set u = null
    endfunction

    //==================================================================
    // Public entry point - no target needed, bursts from the hero.
    //==================================================================
    function CastFrozenBlast takes unit caster, integer lvl returns nothing
        local player owner = GetOwningPlayer(caster)
        local real cx = GetUnitX(caster)
        local real cy = GetUnitY(caster)
        local integer cold = GetUnitElementCount(caster, Element_Cold)
        local real dmg = BASE_DMG_PER_LVL * I2R(lvl) * (1. + COLD_BONUS * I2R(cold))
        local group g = CreateGroup()
        local unit u
        local effect fx

        call AbilStartCD(caster, FROZEN_BLAST_ABILITY_ID, COOLDOWN)

        call DebugMsg("Frozen Blast: cold=" + I2S(cold) + " dmg=" + R2S(dmg))

        set fx = AddSpecialEffect(SFX_BURST, cx, cy)
        call BlzSetSpecialEffectScale(fx, FX_SCALE)
        call DestroyEffect(fx)
        set fx = null

        call GroupEnumUnitsInRange(g, cx, cy, BURST_RADIUS, null)
        loop
            set u = FirstOfGroup(g)
            exitwhen u == null
            call GroupRemoveUnit(g, u)

            if IsValidEnemy(u, owner) then
                call UnitDamageTarget(caster, u, dmg, false, true, ATTACK_TYPE_NORMAL, DAMAGE_TYPE_MAGIC, WEAPON_TYPE_WHOKNOWS)
                call DestroyEffect(AddSpecialEffectTarget(SFX_HIT, u, "chest"))
                // Applies (or refreshes) the buff, then the slow is applied if the buff landed
                call DummyTargetCast1(caster, u, GetUnitX(u), GetUnitY(u), SLOW_SPELL_ID, SLOW_ORDER, SLOW_DURATION, ABILITY_RLF_DURATION_NORMAL)
                call ApplySlow(u)
            endif
        endloop

        call DestroyGroup(g)
        set g = null
        set owner = null
    endfunction

    private function Init takes nothing returns nothing
        call TimerStart(CreateTimer(), SLOW_CHECK_PERIOD, true, function SlowCheck)
    endfunction

endlibrary