do -- Drain Time
    DRAIN_PAUSE_BUFFER_SECONDS = 3
    DRAIN_PREV_OBJ = 0
    DRAIN_LEN = 0
    DRAIN_TOTAL = 0
    DRAIN_GAPS_STR = ""

    drain = {
        title = "Drain Time"
    }

    function drain.draw()
        if #map.HitObjects == 0 then
            imgui.Text("No objects")
            return
        end

        changed, DRAIN_PAUSE_BUFFER_SECONDS = imgui.InputFloat("input timeout", DRAIN_PAUSE_BUFFER_SECONDS, 0.5, 1.0)

        if changed or #map.HitObjects ~= DRAIN_PREV_OBJ then
            drain.compute()
            DRAIN_PREV_OBJ = #map.HitObjects
        end

        local percent = DRAIN_LEN / DRAIN_TOTAL * 100.0
        local full_percent = DRAIN_LEN / map.TrackLength * 100.0

        imgui.Columns(4)
        imgui.Separator()
        imgui.NextColumn()
        imgui.Text("Time"); imgui.NextColumn()
        imgui.Text("Missing"); imgui.NextColumn()
        imgui.Text("%%"); imgui.NextColumn()
        imgui.Separator()

        imgui.Text("Current"); imgui.NextColumn()
        imgui.Text(osu_ts.timeString(DRAIN_LEN)); imgui.NextColumn()
        imgui.NextColumn()
        imgui.NextColumn()

        imgui.Text("Drain"); imgui.NextColumn()
        imgui.Text(osu_ts.timeString(DRAIN_TOTAL)); imgui.NextColumn()
        imgui.Text(osu_ts.timeString(DRAIN_TOTAL - DRAIN_LEN)); imgui.NextColumn()
        imgui.Text(string.format("%.2f", percent) .. "%%"); imgui.NextColumn()

        imgui.Text("Total"); imgui.NextColumn()
        imgui.Text(osu_ts.timeString(map.TrackLength)); imgui.NextColumn()
        imgui.Text(osu_ts.timeString(map.TrackLength - DRAIN_LEN)); imgui.NextColumn()
        imgui.Text(string.format("%.2f", full_percent) .. "%%"); imgui.NextColumn()


        imgui.Columns(1)
        imgui.Separator()

        drain.draw_table()
    end

    function drain.draw_table()
        if DRAIN_GAPS_STR == "" then
            imgui.Separator()
            imgui.Text("No gaps :)")
            return
        end

        imgui.Columns(2)
        imgui.Separator()

        -- header
        imgui.Text("Timestamp")
        imgui.NextColumn()
        imgui.Text("Gap")
        imgui.NextColumn()

        imgui.Separator()
        for line in string.gmatch(DRAIN_GAPS_STR, "([^;]+)") do
            local tuple = {}
            for cell in string.gmatch(line, "([^,]+)") do
                table.insert(tuple, cell)
            end
            local time = tonumber(tuple[1])
            local gap = tonumber(tuple[2])
            if imgui.Button(osu_ts.timeString(tuple[1])) then
                actions.GoToObjects(time)
            end
            imgui.NextColumn()
            imgui.Text(string.format("%.1fs", gap / 1000.0))
            imgui.NextColumn()
        end
        imgui.Columns(1)
        imgui.Separator()
    end

    function drain.compute()
        DRAIN_LEN = 0

        local drain_gaps = {}

        if #map.HitObjects == 0 then
            return
        end

        local t = map.HitObjects[1].StartTime
        for _, v in ipairs(map.HitObjects) do
            local diff = v.StartTime - t
            if diff >= DRAIN_PAUSE_BUFFER_SECONDS * 1000 then
                table.insert(drain_gaps, string.format("%s,%s", t, diff))
            else
                DRAIN_LEN = DRAIN_LEN + diff
            end

            t = v.StartTime
        end

        local intro_time = map.HitObjects[1].StartTime
        local outro_time = map.TrackLength - map.HitObjects[#map.HitObjects].StartTime
        DRAIN_TOTAL = map.TrackLength - intro_time - outro_time

        DRAIN_GAPS_STR = table.concat(drain_gaps, ";")
    end
end
