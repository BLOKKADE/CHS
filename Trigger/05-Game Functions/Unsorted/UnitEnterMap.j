library UnitEnterMap initializer init requires RandomShit, Functions, SummonInfo, LearnAbsolute, PackingTape, LimitedSummon

    globals
        Table SummonLevel
        integer array SkeletonDefender
        boolean array bnos_a

        integer array SummonWildDefense
        integer array SummonHitPoints
        integer array SummonDamage
        integer array SummonArmor
    endglobals

    private function AddSummonAbility takes unit u, integer abilId, integer level returns nothing
        call UnitAddAbility(u, abilId)
        call SetUnitAbilityLevel(u, abilId, level)
    endfunction

    private function SummonUnit takes unit u returns nothing
        local integer summonTypeId = GetUnitTypeId(u)
        local integer i2 = 0
        local integer totalLevel = 0
        local integer pid = GetPlayerId(GetOwningPlayer(u))
        local unit hero = PlayerHeroes[pid]
        local integer UpgradeU = 15 * GetUnitItemTypeCount(hero,'I07K')
        local real wild = 1 + GetUnitCustomState(hero, BONUS_SUMMONPOW)/ 100
        local real r1
        local integer summonlimit = 0
        local real power = GLOB_RUNE_POWER
        local real currentMS = GetUnitMoveSpeed(u)

        //Prevent super summons?
        call ResetUnitCustomState(u)

        //check packing tape
        if UnitHasItemType(hero, PACKING_TAPE_ITEM_ID) and GetSummonSpell(summonTypeId) != 0 then
            if not PackingTape_CheckSummonCount(hero, u) then
                set hero = null
                return
            endif
        endif

        //register summons
        call RegisterPlayerSummon(hero, u)

        //Wild Rune
        if GetUnitAbilityLevel(hero, 'WRBB') > 0 then
            set UpgradeU = UpgradeU + R2I(GLOB_RUNE_POWER * 4.0) // Adjust multiplier as needed
        endif

        //Beastmaster
        if GetUnitTypeId(hero) == BEAST_MASTER_UNIT_ID then
            set UpgradeU = UpgradeU + R2I(GetHeroLevel(hero) * 0.25)
        endif

        //Book of Necromancy
        if UnitHasItemType(hero, BOOK_OF_NECROMANCY_ITEM_ID) then
            set UpgradeU = UpgradeU + 10
        endif

        //Ranger critical strike summons
        if GetUnitTypeId(hero) == RANGER_UNIT_ID then
            call UnitAddAbility(u, 'A0FD')
            call SetUnitAbilityLevel(u, 'A0FD', R2I(GetHeroLevel(hero) * 1))
        endif

        //Polar Bear skin
        if summonTypeId == BEAR_1_UNIT_ID then
            call BlzSetUnitSkin(u, 'PBBB')
            call BlzSetUnitName(u, "Polar Bear")
        endif

        //Skeleton Brute summon colouring
        if GetUnitTypeId(hero) == SKELETON_BRUTE_UNIT_ID then  
            call SetUnitVertexColor(u, 100, 100, 100, 255)
            call AddSpecialEffectTarget("Abilities\\Spells\\Undead\\AnimateDead\\AnimateDeadTarget.mdl", u, "origin")
        endif

        //Mortar Team
        if GetUnitTypeId(hero) == MORTAR_TEAM_UNIT_ID then
            call AddUnitCustomState(u, BONUS_PHYSPOW, 15)
            if GetHeroLevel(hero) > 1 then
                call AddUnitCustomState(u, BONUS_PHYSPOW, 1.5 * (GetHeroLevel(hero) - 1))
            endif
        endif

        //Abomination
        if GetUnitTypeId(hero) == ABOMINATION_UNIT_ID then
            call UnitAddAbility(u, ENVENOMED_WEAPONS_ABILITY_ID)
            call SetUnitAbilityLevel(u, ENVENOMED_WEAPONS_ABILITY_ID, R2I(GetHeroLevel(hero) * 0.2))
        endif

        //Rock Golem
        if GetUnitTypeId(hero) == ROCK_GOLEM_UNIT_ID then
            call AddUnitCustomState(u, BONUS_BLOCK, GetUnitCustomState(hero, BONUS_BLOCK))
            call SetUnitVertexColor(u, 150, 120, 100, 255) // Slightly grey/brown tint
        endif

        //Seer summon buffs possibly for when summon limit is introduced
        if GetUnitTypeId(hero) == SEER_UNIT_ID then

            if GetUnitAbilityLevel(hero, DESTRUCTION_ABILITY_ID) > 0 then
            call UnitAddAbility(u, DESTRUCTION_ABILITY_ID)
            call SetUnitAbilityLevel(u, DESTRUCTION_ABILITY_ID, GetUnitAbilityLevel(hero, DESTRUCTION_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, PULVERIZE_ABILITY_ID) > 0 then
            call UnitAddAbility(u, PULVERIZE_ABILITY_ID)
            call SetUnitAbilityLevel(u, PULVERIZE_ABILITY_ID, GetUnitAbilityLevel(hero, PULVERIZE_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, ENVENOMED_WEAPONS_ABILITY_ID) > 0 then
            call UnitAddAbility(u, ENVENOMED_WEAPONS_ABILITY_ID)
            call SetUnitAbilityLevel(u, ENVENOMED_WEAPONS_ABILITY_ID, GetUnitAbilityLevel(hero, ENVENOMED_WEAPONS_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, INCINERATE_ABILITY_ID) > 0 then
            call UnitAddAbility(u, INCINERATE_ABILITY_ID)
            call SetUnitAbilityLevel(u, INCINERATE_ABILITY_ID, GetUnitAbilityLevel(hero, INCINERATE_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, BASH_ABILITY_ID) > 0 then
            call UnitAddAbility(u, BASH_ABILITY_ID)
            call SetUnitAbilityLevel(u, BASH_ABILITY_ID, GetUnitAbilityLevel(hero, BASH_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, LIQUID_FIRE_ABILITY_ID) > 0 then
            call UnitAddAbility(u, LIQUID_FIRE_ABILITY_ID)
            call SetUnitAbilityLevel(u, LIQUID_FIRE_ABILITY_ID, GetUnitAbilityLevel(hero, LIQUID_FIRE_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, MAGIC_CRITICAL_HIT_ABILITY_ID) > 0 then
            call UnitAddAbility(u, MAGIC_CRITICAL_HIT_ABILITY_ID)
            call SetUnitAbilityLevel(u, MAGIC_CRITICAL_HIT_ABILITY_ID, GetUnitAbilityLevel(hero, MAGIC_CRITICAL_HIT_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, CRITICAL_STRIKE_ABILITY_ID) > 0 then
            call UnitAddAbility(u, CRITICAL_STRIKE_ABILITY_ID)
            call SetUnitAbilityLevel(u, CRITICAL_STRIKE_ABILITY_ID, GetUnitAbilityLevel(hero, CRITICAL_STRIKE_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, DRUNKEN_MASTER_ABILITY_ID) > 0 then
            call UnitAddAbility(u, DRUNKEN_MASTER_ABILITY_ID)
            call SetUnitAbilityLevel(u, DRUNKEN_MASTER_ABILITY_ID, GetUnitAbilityLevel(hero, DRUNKEN_MASTER_ABILITY_ID))
            endif

            if GetUnitAbilityLevel(hero, CRUELTY_ABILITY_ID) > 0 then
            call UnitAddAbility(u, CRUELTY_ABILITY_ID)
            call SetUnitAbilityLevel(u, CRUELTY_ABILITY_ID, GetUnitAbilityLevel(hero, CRUELTY_ABILITY_ID))
            endif

        endif

        //Druid of the Claw
        if GetUnitTypeId(hero) == DRUID_OF_THE_CLAY_UNIT_ID and GetUnitTypeId(u) != 'hdhw' and GetUnitTypeId(u) != 'h00O' then
            set r1 = GetHeroLevel(hero) * 0.01
            call AddUnitCustomState(u, BONUS_MAGICPOW, (GetUnitCustomState(hero, BONUS_MAGICPOW) * r1))
            call AddUnitCustomState(u, BONUS_MAGICRES, (GetUnitCustomState(hero, BONUS_MAGICRES) * r1))
            call AddUnitCustomState(u, BONUS_EVASION, (GetUnitCustomState(hero, BONUS_EVASION) * r1))
            call AddUnitCustomState(u, BONUS_PHYSPOW, (GetUnitCustomState(hero, BONUS_PHYSPOW) * r1))
            call AddUnitCustomState(u, BONUS_LUCK, (GetUnitCustomState(hero, BONUS_LUCK) * r1))
            call AddUnitCustomState(u, BONUS_BLOCK, (GetUnitCustomState(hero, BONUS_BLOCK) * r1))
            call AddUnitBonus(u, BONUS_DAMAGE, R2I((GetUnitDamage(hero, 0) * r1)))
            call AddUnitBonus(u, BONUS_ARMOR, R2I((BlzGetUnitArmor(hero) * r1)))
        endif
        
        call AddUnitCustomState(u, BONUS_PVP, GetUnitCustomState(hero, BONUS_PVP))

        if SUMMONS.contains(summonTypeId) then
            set totalLevel = GetUnitAbilityLevel(hero, GetSummonSpell(summonTypeId)) + UpgradeU

            call GetSummonStatFunction(summonTypeId).evaluate(u, totalLevel)
            // Summon attack cooldown limit
            if summonTypeId == 'e001' then //faerie dragon exception
                call BlzSetUnitAttackCooldown(u, RMaxBJ(0.35, BlzGetUnitAttackCooldown(u, 0)), 0)
            else
                call BlzSetUnitAttackCooldown(u, RMaxBJ(0.4, BlzGetUnitAttackCooldown(u, 0)), 0)
            endif

            set SummonLevel[GetHandleId(u)] = totalLevel
            call BlzSetUnitName(u, GetUnitName(u) + ": level " + I2S(totalLevel))
            call SetWidgetLife(u, BlzGetUnitMaxHP(u))
        endif

        // Warlock Illusion Attack Cooldown Sync
        if (IsUnitIllusion(u)) then
            // Copy the hero’s current attack cooldown (weapon index 0 = primary attack)
            call BlzSetUnitAttackCooldown(u, BlzGetUnitAttackCooldown(hero, 0), 0)
        endif

         //Wild Defense
        set i2 = GetUnitAbilityLevel(hero, WILD_DEFENSE_ABILITY_ID)
        if i2 > 0 then
            call AddUnitCustomState(u, BONUS_MAGICRES,3 * i2)
            call AddUnitCustomState(u, BONUS_EVASION,0.5 * i2)
            call AddUnitCustomState(u, BONUS_BLOCK, 10 * i2)
            call AddSummonAbility(u, WILD_DEFENSE_SUMMON_ABILITY_ID, i2)
        endif

        if summonTypeId == TENTACLE_1_UNIT_ID then
            call UnitAddAbility(u, CLEAVING_TENTACLE_ABILITY_ID)
            call SetUnitAbilityLevel(u, CLEAVING_TENTACLE_ABILITY_ID, GetUnitAbilityLevel(hero, SUMMON_TENTACLE_ABILITY_ID))
        endif

        if summonTypeId != 'h00O' and summonTypeId != 'hdhw' then
            if SummonHitPoints[pid] > 0 then
                call BlzSetUnitMaxHP(u, BlzGetUnitMaxHP(u) + SummonHitPoints[pid] * 200)
                call SetUnitState(u, UNIT_STATE_LIFE, BlzGetUnitMaxHP(u))
            endif

            if SummonArmor[pid] > 0 then
                call BlzSetUnitArmor(u, BlzGetUnitArmor(u) + (SummonArmor[pid] * 2))
            endif

            if SummonDamage[pid] > 0 then
                call BlzSetUnitBaseDamage(u, BlzGetUnitBaseDamage(u, 0) + (20 * SummonDamage[pid]), 0)
            endif

            //wild
            if wild != 1 and not (summonTypeId == 'u006' or summonTypeId == 'u007' or summonTypeId == 'o00D' or summonTypeId == 'u005' or summonTypeId == 'n039') then
                call BlzSetUnitBaseDamage(u, R2I(I2R(BlzGetUnitBaseDamage(u, 0)) * wild), 0)
                call BlzSetUnitMaxHP(u, R2I(I2R(BlzGetUnitMaxHP(u)) * wild))
                call SetWidgetLife(u, BlzGetUnitMaxHP(u))
            endif
        endif

        //Vampirism
        //if GetUnitAbilityLevel(hero, VAMPIRIC_AURA_ABILITY_ID) > 0 then
            //call UnitAddAbility(u, VAMPIRIC_AURA_ABILITY_ID)
            //call SetUnitAbilityLevel(u, VAMPIRIC_AURA_ABILITY_ID, GetUnitAbilityLevel(hero, VAMPIRIC_AURA_ABILITY_ID))
        //endif

        //Unholy Aura
        set i2 = GetUnitAbilityLevel(hero, UNHOLY_AURA_ABILITY_ID)
        if i2 > 0 then
            call AddUnitBonusReal(u, BONUS_HEALTH_REGEN, 10.0 + 80.0 * I2R(i2 - 1))
        endif

        //Trueshot Aura
        set i2 = GetUnitAbilityLevel(hero, TRUESHOT_AURA_ABILITY_ID)
        if i2 > 0 then
            call AddUnitBonus(u, BONUS_DAMAGE, R2I(BlzGetUnitBaseDamage(u, 0) * (0.05 * i2)))
        endif

        //Command Aura
        set i2 = GetUnitAbilityLevel(hero, COMMAND_AURA_ABILITY_ID)
        if i2 > 0 then
            call AddUnitBonus(u, BONUS_DAMAGE, R2I(BlzGetUnitBaseDamage(u, 0) * (0.1 * i2)))
        endif

        //Brilliance Aura
        set i2 = GetUnitAbilityLevel(hero, BRILLIANCE_AURA_ABILITY_ID)
        if i2 > 0 then
            call AddUnitCustomState(u, BONUS_MAGICPOW, (i2))
        endif

        //Devotion Aura
        set i2 = GetUnitAbilityLevel(hero, DEVOTION_AURA_ABILITY_ID)
        if i2 > 0 then
            call AddUnitCustomState(u, BONUS_MAGICRES, (i2))
        endif

        //Banner of Many
        if UnitHasItemType(hero, BANNER_OF_MANY_ITEM_ID) then

            if GetUnitAbilityLevel(hero, ENDURANCE_AURA_ABILITY_ID) == 0 then
                call AddUnitBonusReal(u, BONUS_ATTACK_SPEED, 1.5)
                call SetUnitMoveSpeed(u, currentMS * 1.5)
            endif

            if GetUnitAbilityLevel(hero, TRUESHOT_AURA_ABILITY_ID) == 0 and GetUnitAbilityLevel(hero, COMMAND_AURA_ABILITY_ID) == 0 then
                call AddUnitBonus(u, BONUS_DAMAGE, R2I(BlzGetUnitBaseDamage(u, 0) * 1.5))
            endif

            call UnitAddAbility(u, BANNER_OF_MANY_DUMMY_BUFF_ICON_ID)
        endif

        //Summon Limit
        if GetUnitTypeId(hero) == DOOM_GUARD_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == PYROMANCER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == PIT_LORD_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == WITCH_DOCTOR_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == LICH_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == NAGA_SIREN_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == BLOOD_MAGE_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == SORCERER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == THUNDER_WITCH_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == TROLL_BERSERKER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == SATYR_TRICKSTER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == BLADE_MASTER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == OGRE_WARRIOR_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == ROCK_GOLEM_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == GNOME_MASTER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == ARENA_MASTER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == BEAST_MASTER_UNIT_ID then
            set summonlimit = 18
        elseif GetUnitTypeId(hero) == MYSTIC_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == DRUID_OF_THE_CLAY_UNIT_ID then
            set summonlimit = 18
        elseif GetUnitTypeId(hero) == SEER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == MURLOC_WARRIOR_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == SKELETON_BRUTE_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == FALLEN_RANGER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == AVATAR_SPIRIT_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == DARK_HUNTER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == ABOMINATION_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == DEADLORD_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == TROLL_HEADHUNTER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == MAULER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == LIEUTENANT_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == YETI_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == COLD_KNIGHT_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == RANGER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == WAR_GOLEM_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == WARLOCK_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == ORC_CHAMPION_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == GHOUL_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == URSA_WARRIOR_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == OGRE_MAGE_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == DEMON_HUNTER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == TIME_WARRIOR_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == BANSHEE_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == HUNTRESS_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == TAUREN_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == MEDIVH_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == CENTAUR_ARCHER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == CRYPT_LORD_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == GNOLL_WARDEN_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == MORTAR_TEAM_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == WOLF_RIDER_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == STOMP_TREE_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == GREEDY_GOBLIN_UNIT_ID then
            set summonlimit = 24
        elseif GetUnitTypeId(hero) == TINKER_UNIT_ID then
            set summonlimit = 18
        else
            // fallback (if not one of the defined heroes)
            set summonlimit = 24
        endif

        // Savage Totem
        if UnitHasItemType(hero, SAVAGE_TOTEM_ITEM_ID) then
            set summonlimit = summonlimit + 8
        endif

        //Mountain Giant
        if GetUnitAbilityLevel(hero, SUMMON_MOUNTAIN_GIANT_ABILITY_ID) > 0 then
            set summonlimit = summonlimit + 5
        endif

        //Hero Buff
        if UnitHasBuffBJ(hero, HERO_BUFF_BUFF_ID) then
            set summonlimit = summonlimit + 12
        endif

        //Storm Horn 
        if UnitHasBuffBJ(hero, STORMHORN_BUFF_ID) then
            set summonlimit = summonlimit + 4
        endif

        // WildBorne Sigil
        if UnitHasItemType(hero, WILDBORNE_SIGIL_ITEM_ID) then
            set summonlimit = R2I(summonlimit * 1.50)
            if BlzGetUnitAbilityCooldownRemaining(hero, 'A0FS') <= 0 then
                call UnitAddAbility(u, TRUE_SIGHT_ABILITY_ID)
                call SetUnitAbilityLevel(u, TRUE_SIGHT_ABILITY_ID, 1)
                // Start cooldown
                call AbilStartCD(hero, 'A0FS', 7)
            endif
        endif

        // Fear Aura
        if UnitHasBuffBJ(hero, FEAR_AURA2_BUFF_ID) then
            set summonlimit = R2I(summonlimit * 0.50)
        endif

        if summonTypeId == PHOENIX_1_UNIT_ID or summonTypeId == LAVA_SPAWN_1_UNIT_ID or summonTypeId == INFERNAL_1_UNIT_ID then
            set summonlimit = summonlimit - 3
        endif

        // Spirit Shackle buff overrides everything
        if UnitHasBuffBJ(hero, SPIRIT_SHACKLE_BUFF_ID) then
            set summonlimit = 0
        endif

        //summon limit
        if summonTypeId == FAERIE_DRAGON_UNIT_ID then //faerie dragon exception
            set summonlimit = 1888
            call LimitedSummon(hero, u, 2, summonlimit) 
        elseif summonTypeId == POCKET_FACTORY_1_UNIT_ID then //pocket factory exception
            set summonlimit = 1888
            call LimitedSummon(hero, u, 2, summonlimit) 
        elseif (IsUnitIllusion(u) and GetUnitTypeId(u) == WARLOCK_UNIT_ID) then //illusion limit Warlock
            set summonlimit = 3 + R2I(GetHeroLevel(hero) / 20)
            call LimitedSummon(hero, u, 3, summonlimit) 
        else 
            call LimitedSummon(hero, u, 1, summonlimit) //kill summons over the limit
            //call DisplayTimedTextToPlayer(GetOwningPlayer(hero), 0, 0, 5.00, "Current Summon Limit: " + I2S(summonlimit))
        endif  

        set u = null
        set hero = null
    endfunction

    function ChooseRandomAbility takes nothing returns integer
        local integer r = GetRandomInt(0, 10)
        if r == 0 then
            return ABSOLUTE_COLD_ABILITY_ID
        elseif r == 1 then
            return ABSOLUTE_FIRE_ABILITY_ID
        elseif r == 2 then
            return ABSOLUTE_EARTH_ABILITY_ID
        elseif r == 3 then
            return ABSOLUTE_WIND_ABILITY_ID
        elseif r == 4 then
            return ABSOLUTE_ARCANE_ABILITY_ID
        elseif r == 5 then
            return ABSOLUTE_BLOOD_ABILITY_ID
        elseif r == 6 then
            return ABSOLUTE_DARK_ABILITY_ID
        elseif r == 7 then
            return ABSOLUTE_LIGHT_ABILITY_ID
        elseif r == 8 then
            return ABSOLUTE_POISON_ABILITY_ID
        elseif r == 9 then
            return ABSOLUTE_WILD_ABILITY_ID
        else
            return ABSOLUTE_WATER_ABILITY_ID
        endif
    endfunction


    private function UnitEnterMapActions takes nothing returns nothing
        local unit u = GetTriggerUnit()
        local integer pid = GetPlayerId(GetOwningPlayer(u))
        local boolean realUnit = IsUnitIllusion(u) == false
        local integer hid = GetHandleId(u)
        local integer abilityId = ChooseRandomAbility()
        local integer i

        //Summons
        if (not IsUnitExcluded(u)) and GetOwningPlayer(u) != Player(PLAYER_NEUTRAL_PASSIVE) and GetOwningPlayer(u) != Player(11) then
            call SummonUnit(u)
        endif

        //Illusion
        if (not realUnit) and IsUnitType(u, UNIT_TYPE_HERO) then
            call SetHeroStr(u, GetHeroStr(PlayerHeroes[pid], false), false)
            call SetHeroAgi(u, GetHeroAgi(PlayerHeroes[pid], false), false)
            call SetHeroInt(u, GetHeroInt(PlayerHeroes[pid], false), false)
            call UnitAddAbility(u, GHOST_VISIBLE_ABILITY_ID) 
        endif

        //Deadlord
        if GetUnitTypeId(u) == DEADLORD_UNIT_ID then
            call UnitAddAbility(u, ABSOLUTE_BLOOD_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_BLOOD_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_BLOOD_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_BLOOD_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif
        endif

        //Rock Golem
        if GetUnitTypeId(u) == ROCK_GOLEM_UNIT_ID then
            call AddUnitCustomState(u, BONUS_BLOCK, 50)
            call AddUnitCustomState(u, BONUS_MAGICRES, 15)
            call UnitAddAbility(u, ABSOLUTE_EARTH_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_EARTH_ABILITY_ID,false,true)
            
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_EARTH_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_EARTH_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif
        endif

        //Abomination dark arrow cooldown ability
        if GetUnitTypeId(u) == ABOMINATION_UNIT_ID then
            call UnitAddAbility(u, 'A0FL')
            call SetUnitAbilityLevel(u, 'A0FL', 1)
        endif

        //Medivh
        if GetUnitTypeId(u) == MEDIVH_UNIT_ID then
            call AddUnitCustomState(u, BONUS_MAGICPOW, 15)
        endif

        //Mortar Team
        if GetUnitTypeId(u) == MORTAR_TEAM_UNIT_ID then
            call AddUnitCustomState(u, BONUS_PHYSPOW, 15)
        endif

        //Demon Hunter
        if GetUnitTypeId(u) == DEMON_HUNTER_UNIT_ID then
            call UnitAddAbility(u, ABSOLUTE_ARCANE_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_ARCANE_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_ARCANE_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_ARCANE_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_WIND_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_WIND_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_WIND_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_WIND_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif
        endif

        //Pit Lord
        if GetUnitTypeId(u) == PIT_LORD_UNIT_ID then
            call UnitAddAbility(u, ABSOLUTE_FIRE_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_FIRE_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_FIRE_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_FIRE_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif
        endif

        //Doom Guard
        if GetUnitTypeId(u) == DOOM_GUARD_UNIT_ID then
            call UnitAddAbility(u, ABSOLUTE_FIRE_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_FIRE_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_FIRE_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_FIRE_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif
        endif

        //Naga Siren
        if GetUnitTypeId(u) == NAGA_SIREN_UNIT_ID then
            call UnitAddAbility(u, ABSOLUTE_WATER_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_WATER_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_WATER_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_WATER_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
                set NagaSirenBonus[hid] = 1
            endif
        endif

        if GetUnitTypeId(u) == 'BBEL' then
            call UnitAddAbility(u, ABSOLUTE_ARCANE_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_ARCANE_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_ARCANE_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_ARCANE_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_WIND_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_WIND_ABILITY_ID,false,true)

            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_WIND_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_WIND_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_WATER_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_WATER_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_WATER_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_WATER_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_FIRE_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_FIRE_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_FIRE_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_FIRE_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_COLD_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_COLD_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_COLD_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_COLD_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_DARK_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_DARK_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_DARK_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_DARK_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_LIGHT_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_LIGHT_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_LIGHT_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_LIGHT_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_EARTH_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_EARTH_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_EARTH_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_EARTH_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_BLOOD_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_BLOOD_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_BLOOD_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_BLOOD_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_POISON_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_POISON_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_POISON_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_POISON_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif

            call UnitAddAbility(u, ABSOLUTE_WILD_ABILITY_ID)
            call BlzUnitDisableAbility(u,ABSOLUTE_WILD_ABILITY_ID,false,true)
            if realUnit then
                call SaveInteger(HT, hid, 941561, 1)
                call UpdateHeroSpellList(ABSOLUTE_WILD_ABILITY_ID, u, 1)
                call FuncEditParam(ABSOLUTE_WILD_ABILITY_ID, u)
                call AddHeroMaxAbsoluteAbility(u)
            endif
        endif

        //Satyr Trickster
        if GetUnitTypeId(u) == SATYR_TRICKSTER_UNIT_ID then
            call AddUnitCustomState(u, BONUS_EVASION, 10)
        endif

        //Witch Doctor
        if GetUnitTypeId(u) == WITCH_DOCTOR_UNIT_ID then
            set abilityId = ChooseRandomAbility()

            call UpdateBonus(u, 0, 1)

            call UnitAddAbility(u, abilityId)
            call BlzUnitDisableAbility(u, abilityId, false, true)

            if realUnit then
                // Consume the slot (do NOT increment beyond 1)
                call SaveInteger(HT, hid, 941561, 1)

                // Register ability in UI
                call UpdateHeroSpellList(abilityId, u, 1)
                call FuncEditParam(abilityId, u)

                // Find elementId and sync with WitchDoctorAssignedElements
                set i = 1
                loop
                    exitwhen i > 10
                    if GetElementAbsolute(i) == abilityId then
                        exitwhen true
                    endif
                    set i = i + 1
                endloop

                if i <= 10 then
                    set WitchDoctorAssignedElements[hid].boolean[i] = true
                    call DisplayTimedTextToPlayer(GetOwningPlayer(u), 0, 0, 10, GetFullElementText(i) + " absolute ability |cffffcc00acquired.|r")
                endif
            endif
        endif

        //Blademaster
        if GetUnitTypeId(u) == BLADE_MASTER_UNIT_ID and realUnit then
            set BladestormAttackLimit[hid] = 9
        endif

        //Thunder Witch
        if GetUnitTypeId(u) == THUNDER_WITCH_UNIT_ID and realUnit then
            set ThunderBoltTargets[hid] = 1
        endif

        //Troll Berserker
        if GetUnitTypeId(u) == TROLL_BERSERKER_UNIT_ID and realUnit then
            set TrollBerserkerBonus.real[hid] = 0.99
        endif

        //crypt Lord
        if GetUnitTypeId(u) == CRYPT_LORD_UNIT_ID and realUnit then
            set CryptLordLocustCount.integer[hid] = 1
        endif

        //Yeti
        if GetUnitTypeId(u) == YETI_UNIT_ID and realUnit then
            set YetiStrengthBonus.integer[hid] = 10
        endif

        //Sorcerer
        if GetUnitTypeId(u) == SORCERER_UNIT_ID and realUnit then
            call CreateSpellList(u, SORCERER_UNIT_ID, SpellListFilter.SorcerSpellListFilter)
            set SorcererAmount[hid] = 1
        endif

        //Gnoll Warden
        if GetUnitTypeId(u) == GNOLL_WARDEN_UNIT_ID and realUnit then
            call SetGnollWardenPassive(u, GNOLL_WARDEN_PASSIVE_HP, 0.01)
            call SetGnollWardenPassive(u, GNOLL_WARDEN_PASSIVE_INTERVAL, 1.0)
            call SetGnollWardenPassive(u, GNOLL_WARDEN_PASSIVE_LIMIT, 10)
        endif

        //Set base luck
        call AddUnitCustomState(u, BONUS_LUCK, 1)

        set u = null
    endfunction

    private function init takes nothing returns nothing
        local trigger unitEnterMapTrigger = CreateTrigger()
        set SummonLevel = Table.create()
        call TriggerRegisterEnterRectSimple(unitEnterMapTrigger, GetPlayableMapRect())
        call TriggerAddAction(unitEnterMapTrigger, function UnitEnterMapActions)
        set unitEnterMapTrigger = null
    endfunction

endlibrary
