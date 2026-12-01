//library ModifyCreepAbilities initializer init requires RandomShit

    //private function ModifyCreepAbilitiesActions takes nothing returns nothing
        //local unit creep = GetLastCreatedUnit()

        // --- Add abilities
        // Bash
        //if (RoundCreepChanceBash == 1) then
           // call UnitAddAbility(creep, 'ACbh')
        //endif

        // Crit Strike
        //if (RoundCreepChanceCritStrike == 1) then
            //call UnitAddAbility(creep, CRITICAL_STRIKE_ABILITY_ID)
        //endif

        // Cleave
        //if (RoundCreepChanceCleave == 1) then
            //call UnitAddAbility(creep, CLEAVE_CREEP_ABILITY_ID)
        //endif

        // Lifesteal
        //if (RoundCreepChanceLifesteal == 1) then
            //call UnitAddAbility(creep, LIFESTEAL_CREEP_ABILITY_ID )
        //endif

        // Thorns
        //if (RoundCreepChanceThorns == 1) then
            //call UnitAddAbility(creep, THORNS_AURA_ABILITY_ID)
            //call SetUnitAbilityLevel(creep, THORNS_AURA_ABILITY_ID, IMinBJ(R2I(RoundNumber * 0.4), 30))
        //endif

        // Cleanup
        //set creep = null
    //endfunction

    //private function init takes nothing returns nothing
        //set ModifyCreepAbilitiesTrigger = CreateTrigger()
        //call TriggerAddAction(ModifyCreepAbilitiesTrigger, function ModifyCreepAbilitiesActions)
    //endfunction

//endlibrary
