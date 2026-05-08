do
    SUBDIVIDE_NUM = 4
    SUBDIVIDE_DOWNSCROLL = true

    subdivide = {
        title = "Subdivide (Ctrl+D)",
    }

    function subdivide.actions()
        if isKeybindPressed("Ctrl+D") then
            if #state.SelectedHitObjects < 2 then
                print("select at least 2 objects to subdivide stair")
                return
            end

            local min = state.SelectedHitObjects[1]
            local max = state.SelectedHitObjects[2]

            for _, note in pairs(state.SelectedHitObjects) do
                if note.StartTime < min.StartTime then
                    min = note
                end

                if note.StartTime > max.StartTime then
                    max = note
                end
            end
            subdivide.subdiv_stair(min, max)
        end
    end

    function subdivide.draw()
        _, SUBDIVIDE_NUM = imgui.InputInt("Divisor", SUBDIVIDE_NUM)
        _, SUBDIVIDE_DOWNSCROLL = imgui.Checkbox("Downscroll", SUBDIVIDE_DOWNSCROLL)

        if #state.SelectedHitObjects < 2 then
            imgui.Separator()
            imgui.Text("Select two notes")
        else
            local min = state.SelectedHitObjects[1]
            local max = state.SelectedHitObjects[2]

            for _, note in pairs(state.SelectedHitObjects) do
                if note.StartTime < min.StartTime then
                    min = note
                end

                if note.StartTime > max.StartTime then
                    max = note
                end
            end

            if min.StartTime == max.StartTime then
                imgui.Separator()
                imgui.Text("Must select objects with different times")
            else
                imgui.Separator()
                subdivide.drawSnapDiv(min, max)
                subdivide.drawTable(min, max)
            end
        end
    end

    function subdivide.drawSnapDiv(startNote, endNote)
        local bpm = map.GetTimingPointAt(startNote.StartTime).Bpm
        local ms_per_beat = 60000.0 / bpm

        local duration = 1.0 * (endNote.StartTime - startNote.StartTime)

        local denom = 1

        for i = 1, 192, 1 do
            local beats = duration / ms_per_beat
            local _, rem = math.modf(i * beats)
            local true_rem = math.min(math.abs(rem - 1), math.abs(rem))
            local time_diff = true_rem / i * ms_per_beat
            if time_diff < 5 then
                denom = i
                break
            end
        end

        local num = duration / (ms_per_beat / denom)

        local div = gcd(num, denom * SUBDIVIDE_NUM)

        imgui.Text(string.format("Snap duration: %.2f/%d", num, denom))
        imgui.Text(string.format("Snap division: %.2f/%.2f", num / div, denom * SUBDIVIDE_NUM / div))
    end

    function subdivide.drawTable(startNote, endNote)
        local keyCount = map.GetKeyCount(false)

        imgui.Columns(keyCount + 1)
        imgui.Separator()

        -- header

        imgui.Text("Snap")
        imgui.NextColumn()
        for lane = 1, keyCount do
            imgui.Text(lane)
            imgui.NextColumn()
        end

        imgui.Separator()

        -- rows

        local fromNum = 0
        local toNum = SUBDIVIDE_NUM
        local step = 1

        if SUBDIVIDE_DOWNSCROLL then
            fromNum, toNum = toNum, fromNum
            step = -1
        end

        for num = fromNum, toNum, step do
            -- row label
            imgui.Text(num)
            imgui.NextColumn()

            if num == 0 then
                for lane = 1, keyCount do
                    if startNote.Lane == lane then
                        imgui.Text("[x]")
                    end
                    imgui.NextColumn()
                end
            elseif num == SUBDIVIDE_NUM then
                for lane = 1, keyCount do
                    if endNote.Lane == lane then
                        imgui.Text("[x]")
                    end
                    imgui.NextColumn()
                end
            else
                -- lanes
                for lane = 1, keyCount do
                    local even = (num + lane) % 2 == 0

                    if even then
                        imgui.PushStyleColor(imgui_col.Button, { 0.57, 0.79, 0.84, 0.40 })
                    end
                    if imgui.Button("      ##" .. num .. "." .. lane) then
                        subdivide.subdivide(startNote, endNote, num / SUBDIVIDE_NUM, lane)
                    end
                    if even then
                        imgui.PopStyleColor()
                    end

                    imgui.NextColumn()
                end
            end
        end
        imgui.Columns(1)

        if math.abs(endNote.Lane - startNote.Lane) > 0 then
            imgui.Separator()
            if imgui.Button("Stair Pattern") then
                subdivide.subdiv_stair(startNote, endNote)
            end
        end
    end

    function subdivide.subdiv_stair(startNote, endNote)
        local lane_diff = endNote.Lane - startNote.Lane
        local abs_diff = math.abs(lane_diff)

        if abs_diff == 1 then
            print("lane diff cannot equal 1")
            return
        end

        if abs_diff > 1 then
            local sgn = lane_diff / abs_diff -- sign of lane_diff
            for i = 1, (abs_diff - 1) do
                subdivide.subdivide(startNote, endNote, i / abs_diff, startNote.Lane + i * sgn)
            end
        elseif abs_diff == 1 then
            print("lane diff cannot equal 1")
            return
        else
            subdivide.subdivide(startNote, endNote, 0.5, startNote.Lane)
        end
    end

    function gcd(a, b)
        if a < b then return gcd(b, a) end
        if b == 0 then return a end
        return gcd(b, b % a)
    end

    function subdivide.subdivide(startNote, endNote, x, lane)
        local time = subdivide.calcDivision(startNote.StartTime, endNote.StartTime, x)
        actions.PlaceHitObject(utils.CreateHitObject(time, lane, 0, startNote.HitSound, startNote.EditorLayer))
        print("Inserted note at " .. time .. "|" .. lane)
    end

    function subdivide.calcDivision(startTime, endTime, x)
        return math.floor(x * (endTime - startTime) + startTime + 0.5)
    end
end
