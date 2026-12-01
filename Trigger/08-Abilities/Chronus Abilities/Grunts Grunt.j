library GruntsGrunt requires BuffLevel, RandomShit, TimeManipulation
    struct GruntsGruntStruct extends array
        implement Alloc

        unit gruntOwner
        integer gruntBonus
        integer gruntEndTick

        private method periodic takes nothing returns nothing
            if T32_Tick > this.gruntEndTick or HasPlayerFinishedLevel(this.gruntOwner, GetOwningPlayer(this.gruntOwner)) or not UnitAlive(this.gruntOwner) then
                call this.stopPeriodic()
                call this.destroy()
            endif
        endmethod

        implement T32x

        static method create takes unit source, real chronus returns thistype
            local thistype this = thistype.allocate()
            local real duration

            set this.gruntOwner = source
            set this.gruntBonus = 20 * GetHeroLevel(this.gruntOwner)
            set duration = ((9.9 + (0.1 * GetHeroLevel(this.gruntOwner))) * chronus)

            call RegisterLeveledBuff(this.gruntOwner, 'A091')
            if GetBuffLevel(this.gruntOwner, 'A091') == 1 then
                call UnitAddAbility(this.gruntOwner, 'A091')
            endif
            call ElemFuncStart(this.gruntOwner, GNOLL_WARDEN_UNIT_ID)
            call SetHeroStr(this.gruntOwner, GetHeroStr(this.gruntOwner, false) + this.gruntBonus, false)
            call BlzSetUnitBaseDamage(this.gruntOwner, BlzGetUnitBaseDamage(this.gruntOwner, 0) + this.gruntBonus, 0)
            set this.gruntEndTick = T32_Tick + R2I(duration * 32)
            call this.startPeriodic()
            return this
        endmethod

        method destroy takes nothing returns nothing
            call SetHeroStr(this.gruntOwner, GetHeroStr(this.gruntOwner, false) - this.gruntBonus, false)
            call BlzSetUnitBaseDamage(this.gruntOwner, BlzGetUnitBaseDamage(this.gruntOwner, 0) - this.gruntBonus, 0)
            call RemoveLeveledBuffs(this.gruntOwner, 'A091')
            if GetBuffLevel(this.gruntOwner, 'A091') == 0 then
                call UnitRemoveAbility(this.gruntOwner, 'B01K')
            endif
            set this.gruntOwner = null
            call this.deallocate()
        endmethod
    endstruct
endlibrary