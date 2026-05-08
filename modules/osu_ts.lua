do
    OSU_TS_OFFSET = 0
    OSU_TS_BACKTICK = true

    osu_ts = {
        title = "osu! timestamps"
    }

    function osu_ts.draw()
        local ts = osu_ts.timestamp()
        imgui.InputText("Timestamp", ts, #ts, imgui_input_text_flags.AutoSelectAll)

        _, OSU_TS_OFFSET = imgui.InputInt("Offset", OSU_TS_OFFSET)
        _, OSU_TS_BACKTICK = imgui.Checkbox("Backtick", OSU_TS_BACKTICK)
    end

    function osu_ts.timestamp()
        local content = table.concat(
            { osu_ts.timeString(state.SongTime + OSU_TS_OFFSET), osu_ts.noteString(state.SelectedHitObjects) },
            " ")
        if OSU_TS_BACKTICK then
            return "`" .. content .. "` - "
        else
            return content .. " - "
        end
    end

    function osu_ts.timeString(ms)
        local s = ms / 1000
        local min = s / 60
        ms = ms % 1000
        s = s % 60
        return string.format("%s:%s:%s", pad(min, 2), pad(s, 2), pad(ms, 3))
    end

    function osu_ts.noteString(n)
        if #n == 0 then return end

        local strs = {}
        for _, note in pairs(n) do
            local noteStr = (note.StartTime + OSU_TS_OFFSET) .. "|" .. (note.Lane - 1)
            table.insert(strs, noteStr)
        end
        return "(" .. table.concat(strs, ",") .. ")"
    end

    function floor(n, d)
        d = d or 1
        return math.floor(n / d) * d
    end

    function trim(s)
        -- return string.gsub(s, "^%s*(.-)%s*$", "%1")
        return s
    end

    function pad(n, d)
        local str = tostring(math.floor(n))
        while #str < d do str = "0" .. str end
        return str
    end
end
