library SetupPlayerArenas initializer init requires RandomShit

    private function SetupPlayerArenasActions takes nothing returns nothing
        set PlayerArenaRects[0] = Rect(-4544, 2240.0, -2656.0, 4128.0)
        set PlayerArenaRects[1] = Rect(-960.0, 2240.0, 928.0, 4128.0)
        set PlayerArenaRects[2] = Rect(2656.0, 2240.0, 4544.0, 4128.0)
        set PlayerArenaRects[3] = Rect(2656.0, -1216.0, 4544.0, 672.0)
        set PlayerArenaRects[4] = Rect(2656.0, -4672.0, 4544.0, -2784.0)
        set PlayerArenaRects[5] = Rect(-960.0, -4672.0, 928.0, -2784.0)
        set PlayerArenaRects[6] = Rect(-4512.0, -4672.0, -2624.0, -2784.0)
        set PlayerArenaRects[7] = Rect(-4512.0, -1216.0, -2624.0, 672.0)

        set PlayerArenaRectCenters[0] = GetRectCenter(PlayerArenaRects[0])
        set PlayerArenaRectCenters[1] = GetRectCenter(PlayerArenaRects[1])
        set PlayerArenaRectCenters[2] = GetRectCenter(PlayerArenaRects[2])
        set PlayerArenaRectCenters[3] = GetRectCenter(PlayerArenaRects[3])
        set PlayerArenaRectCenters[4] = GetRectCenter(PlayerArenaRects[4])
        set PlayerArenaRectCenters[5] = GetRectCenter(PlayerArenaRects[5])
        set PlayerArenaRectCenters[6] = GetRectCenter(PlayerArenaRects[6])
        set PlayerArenaRectCenters[7] = GetRectCenter(PlayerArenaRects[7])
    endfunction

    private function init takes nothing returns nothing
        call TimerStart(CreateTimer(), 1, false, function SetupPlayerArenasActions)
    endfunction

endlibrary
