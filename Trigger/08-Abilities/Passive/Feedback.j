library Feedback requires AbilityCooldown

    globals
        // ===================== CONFIG =====================
        private constant real    COOLDOWN_L1     = 3.      // cooldown at ability level 1
        private constant real    COOLDOWN_MAX    = 0.6     // cooldown at max level
        private constant integer MAX_LEVEL       = 30
        private constant real    MANA_PCT        = 0.08    // 8% of the target's CURRENT mana
        private constant real    DAMAGE_MULT     = 5.      // damage = burned mana * this
        private constant real    BLAST_RADIUS    = 350.

        private constant string  SFX_BURN        = "Abilities\\Spells\\Human\\ManaFlare\\ManaFlareBoltImpact.mdl"
        private constant string  SFX_COMBUST     = "Abilities\\Spells\\Orc\\WarStomp\\WarStompCaster.mdl"
        // ====================================================

        private group Grp = CreateGroup()
    endglobals

    //==================================================================
    // Step 1: cooldown check, mana removal, cooldown start.
    // Returns the mana removed, or 0 if Feedback did not trigger.
    //==================================================================
    function FeedbackPrepare takes unit source, unit target returns real
        local real mana = GetUnitState(target, UNIT_STATE_MANA)
        local real lost = mana * MANA_PCT
        local integer lvl = GetUnitAbilityLevel(source, FEEDBACK_ABILITY_ID)
        local real cd

        if lvl < 1 then
            return 0.
        endif
        if BlzGetUnitAbilityCooldownRemaining(source, FEEDBACK_ABILITY_ID) > 0. then
            return 0.
        endif
        if lost < 1. then
            return 0.
        endif

        if lvl > MAX_LEVEL then
            set lvl = MAX_LEVEL
        endif
        set cd = COOLDOWN_L1 - (COOLDOWN_L1 - COOLDOWN_MAX) * (lvl - 1) / (MAX_LEVEL - 1)

        call AbilStartCD(source, FEEDBACK_ABILITY_ID, cd)
        call SetUnitState(target, UNIT_STATE_MANA, mana - lost)
        call DestroyEffect(AddSpecialEffectTarget(SFX_BURN, target, "origin"))
        return lost
    endfunction

    //==================================================================
    // Step 2: deals 6x the burned mana once, in a 350 AoE around the target.
    //==================================================================
    function FeedbackStart takes unit source, unit target, real lost returns nothing
        local player owner = GetOwningPlayer(source)
        local real x = GetUnitX(target)
        local real y = GetUnitY(target)
        local real dmg = lost * DAMAGE_MULT
        local unit u

        call DestroyEffect(AddSpecialEffect(SFX_COMBUST, x, y))

        call GroupEnumUnitsInRange(Grp, x, y, BLAST_RADIUS, null)
        loop
            set u = FirstOfGroup(Grp)
            exitwhen u == null
            call GroupRemoveUnit(Grp, u)
            if GetWidgetLife(u) > 0.405 and IsUnitEnemy(u, owner) and not IsUnitType(u, UNIT_TYPE_STRUCTURE) and GetUnitAbilityLevel(u, 'Aloc') == 0 then
                call UnitDamageTarget(source, u, dmg, false, false, ATTACK_TYPE_NORMAL, DAMAGE_TYPE_MAGIC, WEAPON_TYPE_WHOKNOWS)
            endif
        endloop

        set owner = null
        set u = null
    endfunction

endlibrary