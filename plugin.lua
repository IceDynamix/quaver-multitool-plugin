do
    compressor = {
        title = "Compressor (Ctrl+E)"
    }

    function compressor.actions()
        if isKeybindPressed("Ctrl+E") then
            compressor.compress_selected()
        end
    end

    function compressor.draw()
        if imgui.Button("scale end to current time instead") then
            compressor.compress_selected()
        end
    end

    function compressor.compress_selected()
        local targetEndTime = state.SongTime

        local startTime = state.SelectedHitObjects[1].StartTime
        local endTime = state.SelectedHitObjects[#state.SelectedHitObjects].StartTime

        if math.abs(targetEndTime - startTime) < 20 then
            print("compressor should be more than 20ms")
            return
        end

        local factor = (endTime - startTime) / (targetEndTime - startTime)

        compressor.compress(state.SelectedHitObjects, factor)
    end

    function compressor.compress(notes, factor)
        if #notes < 2 then
            print("cannot compress less than 2 notes")
            return
        end

        local start = notes[1].StartTime
        local newNotes = {}
        for i, note in ipairs(notes) do
            newNotes[i] = utils.CreateHitObject(
                (note.StartTime - start) / factor + start,
                note.Lane,
                note.EndTime,
                note.HitSound,
                note.EditorLayer
            )
        end

        actions.PerformBatch({
            utils.CreateEditorAction(action_type.RemoveHitObjectBatch, notes),
            utils.CreateEditorAction(action_type.PlaceHitObjectBatch, newNotes)
        })
        actions.SetHitObjectSelection(newNotes)
        print(string.format("compressed %d notes", #notes))
    end
end

do -- Copy
    copy = {
        title = "Copy"
    }

    COPY_DATA = ""
    COPY_START = 0
    COPY_END = 0
    COPY_MIRROR = false
    COPY_COMPILE_SAVE = false
    COPY_QUEUE_COMPILE = false
    COPY_ACTION_QUEUE = {}

    function copy.actions()
        if isKeybindPressed("Ctrl+Alt+C") then
            local notes = state.SelectedHitObjects
            if #notes > 0 then
                COPY_START = notes[1].StartTime
                COPY_END = notes[#notes].StartTime + 1
                print(string.format("copy: %d-%d", COPY_START, COPY_END))
            end
        end
        if isKeybindPressed("Ctrl+Alt+V") then
            copy.queue_insert_bookmark(
                copy.create_bookmark(COPY_START, COPY_END, false)
            )
            copy.queue_compile()
            print("copy: pasted")
        end
        if isKeybindPressed("Ctrl+Alt+Shift+V") then
            copy.queue_insert_bookmark(
                copy.create_bookmark(COPY_START, COPY_END, true)
            )
            copy.queue_compile()
            print("copy: pasted mirrored")
        end
        if (COPY_COMPILE_SAVE and isKeybindPressed("Ctrl+S")) or isKeybindPressed("Ctrl+Alt+S") then
            copy.queue_compile()
        end

        if #COPY_ACTION_QUEUE > 0 then
            actions.PerformBatch(COPY_ACTION_QUEUE)
            COPY_ACTION_QUEUE = {}
        end
        if COPY_QUEUE_COMPILE then
            copy.compile()
            COPY_QUEUE_COMPILE = false
        end
    end

    function copy.draw()
        COPY_ACTION_QUEUE = {}
        imgui.Text("INSERT COPY BOOKMARK")
        if imgui.Button("copy start") then
            COPY_START = state.SongTime
        end
        imgui.SameLine()
        imgui.Text(string.format("%d-%d", COPY_START, COPY_END))
        imgui.SameLine()
        if imgui.Button("copy end") then
            COPY_END = state.SongTime
        end

        _, COPY_MIRROR = imgui.Checkbox("mirror", COPY_MIRROR)

        if imgui.Button("insert") then
            copy.queue_insert_bookmark(
                copy.create_bookmark(COPY_START, COPY_END, COPY_MIRROR)
            )
        end

        imgui.Separator()

        imgui.Text("COPY LIST")
        for _, bk in ipairs(map.Bookmarks) do
            local parsed = copy.parse_bookmark(bk)
            if parsed ~= nil then
                if imgui.Button(tostring(bk.StartTime) .. "##" .. bk.Note) then
                    actions.GoToObjects(parsed.InsertTime)
                end
                imgui.SameLine()
                imgui.Text(bk.Note)
                if math.abs(state.SongTime - parsed.InsertTime) < 5 then
                    imgui.SameLine()
                    if imgui.Button("Remove##" .. bk.Note) then
                        copy.queue_remove_bookmark(bk)
                    end
                end
                local sectionLen = parsed.SectionEndTime - parsed.SectionStartTime
                if parsed.InsertTime <= state.SongTime and state.SongTime <= (parsed.InsertTime + sectionLen) then
                    imgui.SameLine()
                    if imgui.Button("Split##" .. bk.Note) then
                        copy.queue_split_bookmark(bk)
                    end
                end
            end
        end

        imgui.Separator()
        imgui.Text("COMPILE")
        _, COPY_COMPILE_SAVE = imgui.Checkbox("compile on save", COPY_COMPILE_SAVE)
        if imgui.Button("compile") then
            copy.queue_compile()
        end
    end

    function copy.queue_compile()
        COPY_QUEUE_COMPILE = true
    end

    function copy.compile()
        local newHitObjects = {}
        local removeHitObjects = {}
        for _, value in ipairs(map.Bookmarks) do
            local parsed = copy.parse_bookmark(value)
            if parsed ~= nil then
                local insertEnd = parsed.InsertTime + (parsed.SectionEndTime - parsed.SectionStartTime)
                for _, notes in ipairs({ map.HitObjects }) do -- nested copies
                    for _, note in ipairs(notes) do
                        if note.StartTime >= parsed.SectionStartTime and note.StartTime <= parsed.SectionEndTime then
                            local newNoteTime = note.StartTime - parsed.SectionStartTime + parsed.InsertTime
                            local newNoteEnd = note.EndTime > 0 and
                                note.EndTime - parsed.SectionStartTime + parsed.InsertTime or 0

                            local newLane = note.Lane
                            if parsed.Mirror then
                                newLane = 5 - newLane
                            end

                            table.insert(newHitObjects, utils.CreateHitObject(
                                newNoteTime,
                                newLane,
                                newNoteEnd,
                                note.HitSound,
                                note.EditorLayer
                            ))
                        elseif note.StartTime >= parsed.InsertTime and note.StartTime <= insertEnd then
                            table.insert(removeHitObjects, note)
                        end
                    end
                end
            end
        end
        local ACTION_QUEUE = {}
        if #removeHitObjects > 0 then
            table.insert(
                ACTION_QUEUE,
                utils.CreateEditorAction(action_type.RemoveHitObjectBatch, removeHitObjects)
            )
        end
        if #newHitObjects > 0 then
            table.insert(
                ACTION_QUEUE,
                utils.CreateEditorAction(action_type.PlaceHitObjectBatch, newHitObjects)
            )
        end

        if #removeHitObjects > 0 or #newHitObjects > 0 then
            actions.PerformBatch(ACTION_QUEUE)
            print(string.format("+%d -%d objects", #newHitObjects, #removeHitObjects))
        end
    end

    function copy.create_bookmark(timeStart, timeEnd, mirror)
        local data_str = string.format("copy:%d-%d:mirror=%s", timeStart, timeEnd, (mirror and "true" or "false"))
        return utils.CreateBookmark(state.SongTime, data_str)
    end

    function copy.queue_insert_bookmark(bookmark)
        table.insert(
            COPY_ACTION_QUEUE,
            utils.CreateEditorAction(action_type.AddBookmark, bookmark)
        )
    end

    function copy.queue_remove_bookmark(bookmark)
        table.insert(
            COPY_ACTION_QUEUE,
            utils.CreateEditorAction(action_type.RemoveBookmark, bookmark)
        )
    end

    function copy.queue_split_bookmark(bookmark)
        local parsed = copy.parse_bookmark(bookmark)
        if parsed ~= nil then
            local sectionLen = parsed.SectionEndTime - parsed.SectionStartTime
            if parsed.InsertTime <= state.SongTime and state.SongTime <= (parsed.InsertTime + sectionLen) then
                local newLen = state.SongTime - parsed.InsertTime
                table.insert(
                    COPY_ACTION_QUEUE,
                    utils.CreateEditorAction(action_type.EditBookmark,
                        bookmark,
                        copy.create_bookmark(
                            parsed.SectionStartTime,
                            parsed.SectionStartTime + newLen - 1,
                            parsed.Mirror
                        ).Note
                    )
                )
                table.insert(
                    COPY_ACTION_QUEUE,
                    utils.CreateEditorAction(action_type.AddBookmark,
                        copy.create_bookmark(
                            parsed.SectionStartTime + newLen,
                            parsed.SectionEndTime,
                            parsed.Mirror
                        )
                    )
                )
                print("split")
            end
        end
    end

    function copy.parse_bookmark(bookmark)
        if bookmark.Note == "" then return nil end

        local splits = copy.split_str(bookmark.Note, ":")
        if #splits == 0 then return nil end

        if splits[1] ~= "copy" then return nil end

        local times = copy.split_str(splits[2], "-")
        if #times ~= 2 then
            print(string.format("times in %s formatted incorrectly", bookmark.Note))
            return nil
        end

        local mirror = false

        if #splits >= 2 then
            mirror = splits[3] == "mirror=true"
        end

        return {
            InsertTime = bookmark.StartTime,
            SectionStartTime = tonumber(times[1]),
            SectionEndTime = tonumber(times[2]),
            Mirror = mirror,
        }
    end

    function copy.split_str(s, sep)
        if sep == nil then
            sep = "%s"
        end
        local t = {}
        for str in string.gmatch(s, "([^" .. sep .. "]+)") do
            table.insert(t, str)
        end
        return t
    end
end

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

do -- flip
    flip = {
        title = "Flip (Ctrl+G)"
    }
    function flip.draw()
        if #state.SelectedHitObjects < 2 then
            imgui.Text("select notes")
            return
        end
        if imgui.Button("flip") then
            flip.flip(state.SelectedHitObjects)
        end
    end

    function flip.actions()
        if isKeybindPressed("Ctrl+G") then
            flip.flip(state.SelectedHitObjects)
        end
    end

    function flip.flip(notes)
        if #notes < 2 then
            print("cannot flip less than 2 notes")
            return
        end

        local startTime = notes[1].StartTime
        local endTime = notes[#notes].StartTime

        local start = notes[1].StartTime
        local newNotes = {}
        for i, note in ipairs(notes) do
            newNotes[i] = utils.CreateHitObject(
                (endTime - note.StartTime) + start,
                note.Lane,
                note.EndTime,
                note.HitSound,
                note.EditorLayer
            )
        end

        actions.PerformBatch({
            utils.CreateEditorAction(action_type.RemoveHitObjectBatch, notes),
            utils.CreateEditorAction(action_type.PlaceHitObjectBatch, newNotes)
        })
        actions.SetHitObjectSelection(newNotes)
    end
end

do
    interpolate_fnIndex = 0
    interpolate_value = 1.5

    interpolate = {
        title = "Interpolate"
    }

    function interpolate.draw()
        fnLabels = {
            -- "Polynomial (n^x)",
            "Exponential (x^n)"
        }

        fns = {
            -- function(x, n) return n ^ x end,
            function(x, n) return x ^ n end,
        }

        _, interpolate_fnIndex = imgui.Combo("Function mode", interpolate_fnIndex, fnLabels, #fnLabels)
        _, interpolate_value = imgui.InputFloat("x", interpolate_value)

        if #state.SelectedHitObjects == 0 then
            imgui.Text("Select a few notes!")
        elseif imgui.Button("Apply interpolation") then
            local newNotes = interpolate.applyInterpolation(state.SelectedHitObjects, fns[interpolate_fnIndex + 1])
            print("Interpolated " .. #newNotes .. " notes")
        end
    end

    function interpolate.applyInterpolation(notes, fn)
        local startTimes = tableMap(notes, function(note) return note.StartTime end)

        local startTime = startTimes[1]
        local endTime = startTimes[#startTimes]
        local duration = endTime - startTime

        local indexedValues = tableMap(startTimes,
            function(time) return (time - startTime) / duration * #startTimes end)

        local interpolatedValues = tableMap(indexedValues, function(time) return fn(time, interpolate_value) end)


        local newEndValue = interpolatedValues[#interpolatedValues]
        local normalizedTimes = tableMap(interpolatedValues,
            function(value) return value / newEndValue * duration + startTime end)

        local newHitObjects = {}

        for i, note in ipairs(notes) do
            newHitObjects[i] = utils.CreateHitObject(
                normalizedTimes[i],
                note.Lane,
                note.EndTime,
                note.HitSound,
                note.EditorLayer
            )
        end

        local editorActions = {
            utils.CreateEditorAction(action_type.RemoveHitObjectBatch, notes),
            utils.CreateEditorAction(action_type.PlaceHitObjectBatch, newHitObjects)
        }

        actions.PerformBatch(editorActions)
        actions.SetHitObjectSelection(newHitObjects)

        return newHitObjects
    end

    function tableMap(t, fun)
        local result = {}
        for i, v in pairs(t) do result[i] = fun(v) end
        return result
    end
end

do
    INV_SNAP = 4
    TRUE_INVERSE = false
    INV_MIN_LN_GAP = 18    -- ! Default value is 36
    INV_MIN_LN_LENGTH = 18 -- ! Default value is 36
    INV_EXTEND_FULL = false

    inverse = {
        title = "Inverse"
    }

    function inverse.draw()
        _, INV_SNAP = imgui.InputInt("Gap size (snap divisor)", INV_SNAP)
        _, INV_MIN_LN_GAP = imgui.InputInt("Min. LN gap (ms)", INV_MIN_LN_GAP)
        _, INV_MIN_LN_LENGTH = imgui.InputInt("Min. LN length (ms)", INV_MIN_LN_LENGTH)
        _, TRUE_INVERSE = imgui.Checkbox("Turn LNs into gaps (INV mod)", TRUE_INVERSE)
        _, INV_EXTEND_FULL = imgui.Checkbox("Extend to notes outside of selection",
            INV_EXTEND_FULL)

        if #state.SelectedHitObjects == 0 then
            imgui.TextWrapped("Select hitobjects to turn into inverse!")
        else
            imgui.TextWrapped("Selected hitobjects: " .. #state.SelectedHitObjects)
            if imgui.Button("Turn into inverse") then inverse.extendNotes() end
        end
    end

    function inverse.extendNotes()
        local newHitObjects = inverse.generateInverse()

        -- Groups the actions so they can be undone with a single undo action
        local editorActions = {
            utils.CreateEditorAction(action_type.RemoveHitObjectBatch,
                state.SelectedHitObjects),
            utils.CreateEditorAction(action_type.PlaceHitObjectBatch, newHitObjects)
        }

        actions.PerformBatch(editorActions)
        actions.SetHitObjectSelection(newHitObjects)
    end

    function inverse.generateInverse()
        local firstInLane = { true, true, true, true, true, true, true, true }

        local newHitObjects = {}
        for i, hitObject in ipairs(state.SelectedHitObjects) do
            local nextHitObject, secondNextHitObject = inverse.findNextHitObjects(hitObject)

            local isFirstInLane = firstInLane[hitObject.Lane]
            firstInLane[hitObject.Lane] = false

            if nextHitObject == nil and isFirstInLane then
                table.insert(newHitObjects, hitObject)
            else
                local newStartTime, newEndTime =
                    inverse.computeNewTimes(hitObject, nextHitObject, secondNextHitObject)

                if newStartTime ~= nil then
                    -- ! Plugin's can't really deal with keysounding, so they're ignored
                    local newHitObject = utils.CreateHitObject(newStartTime,
                        hitObject.Lane,
                        newEndTime,
                        hitObject.HitSound,
                        hitObject.EditorLayer)
                    table.insert(newHitObjects, newHitObject)
                end
            end
        end

        return newHitObjects
    end

    function inverse.findNextHitObjects(hitObject)
        local nextHitObject = nil
        local secondNextHitObject = nil

        local notes = INV_EXTEND_FULL and map.HitObjects or state.SelectedHitObjects

        -- ! The plugin can't use indices to compute find the next hit objects in the lane,
        -- ! so it has to iterate through the entire list, which is inefficient when
        -- ! performed on a large map
        for _, next in ipairs(notes) do
            if next.StartTime > hitObject.StartTime and next.Lane == hitObject.Lane then
                if nextHitObject == nil then
                    nextHitObject = next
                else
                    secondNextHitObject = next
                    break
                end
            end
        end

        return nextHitObject, secondNextHitObject
    end

    function inverse.computeNewTimes(current, next, secondNext)
        local newStartTime = current.StartTime
        local newEndTime = current.EndTime

        -- ! There are some complex BPM shenanigans in the original algorithm
        -- ! that I don't see the point in so im skipping them
        local timingPoint = map.GetTimingPointAt(current.StartTime)
        local gapSize = 60000 / (timingPoint.Bpm * INV_SNAP)

        if gapSize < INV_MIN_LN_GAP then gapSize = INV_MIN_LN_GAP end

        -- ! The original algorithm keeps these long notes as is, but
        -- ! it creates problems when converting partial sections so
        -- ! they're converted to a regular notes instead
        if next == nil then return newStartTime, 0 end

        if TRUE_INVERSE == true and current.EndTime ~= 0 then
            newStartTime = current.EndTime
            newEndTime = next.StartTime - gapSize

            if ((secondNext == nil) ~= (next.EndTime ~= 0)) then
                newEndTime = next.StartTime
            end

            if newEndTime - newStartTime < INV_MIN_LN_LENGTH then return nil, nil end
        else
            newEndTime = next.StartTime - gapSize
            if TRUE_INVERSE and ((secondNext == nil) ~= (next.EndTime == 0)) then
                newEndTime = next.StartTime
            end

            if newEndTime - newStartTime < INV_MIN_LN_LENGTH then newEndTime = 0 end
        end

        return newStartTime, newEndTime
    end
end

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

do
    PASTER_INPUT = ""
    PASTER_MAX_LENGTH = 99999

    paster = {
        title = "Paster"
    }

    function paster.draw()
        _, PASTER_INPUT = imgui.InputText("Timestamp", PASTER_INPUT, PASTER_MAX_LENGTH)

        if imgui.Button("Paste") then
            if PASTER_INPUT ~= "" then
                notes = paster.parseNotes()
                actions.PlaceHitObjectBatch(notes)
            end
        end
    end

    function paster.parseNotes()
        notes = {}
        for offset, lane in string.gmatch(PASTER_INPUT, "(%d+)|(%d)") do
            local num_offset = tonumber(offset)
            local num_lane = tonumber(lane)
            local note = utils.CreateHitObject(num_offset, num_lane)
            table.insert(notes, note)
        end
        return notes
    end
end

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

do -- keybinds
    PREV_KEYSTATE = {}
    KEYSTATE = {}

    function set_keystate()
        KEYSTATE = {}
        for k, _ in pairs(PREV_KEYSTATE) do
            KEYSTATE[k] = utils.IsKeyDown(k)
        end
    end

    function finalize_keystate()
        PREV_KEYSTATE = KEYSTATE
    end

    ---Returns true if the given key combo is pressed (e.g. "Ctrl+Shift+L")
    ---@param keyCombo string
    ---@return boolean
    function isKeybindPressed(keyCombo)
        keyCombo = keyCombo:upper()
        local comboList = {}
        for v in keyCombo:gmatch("%u+") do
            comboList[#comboList + 1] = v
        end
        local keyReq = comboList[#comboList]
        local ctrlHeld = utils.IsKeyDown(keys.LeftControl) or utils.IsKeyDown(keys.RightControl)
        local shiftHeld = utils.IsKeyDown(keys.LeftShift) or utils.IsKeyDown(keys.RightShift)
        local altHeld = utils.IsKeyDown(keys.LeftAlt) or utils.IsKeyDown(keys.RightAlt)
        if (table.contains(comboList, "CTRL") ~= ctrlHeld) then
            return false
        end
        if (table.contains(comboList, "SHIFT") ~= shiftHeld) then
            return false
        end
        if (table.contains(comboList, "ALT") ~= altHeld) then
            return false
        end

        if PREV_KEYSTATE[keys[keyReq]] == nil then
            KEYSTATE[keys[keyReq]] = false
        end

        return KEYSTATE[keys[keyReq]] and not PREV_KEYSTATE[keys[keyReq]]
    end
end

function draw()
    local modules = {
        subdivide,
        flip,
        compressor,
        inverse,
        paster,
        osu_ts,
        interpolate,
        drain,
        copy
    }

    imgui.Begin("Multitool")
    state.IsWindowHovered = imgui.IsWindowHovered()

    set_keystate()
    for _, module in pairs(modules) do
        if module.draw then
            if imgui.CollapsingHeader(module.title or "ababa") then
                module.draw()
            end
        end
        if module.actions then
            module.actions()
        end
    end

    finalize_keystate()

    imgui.End()
end

---Returns a boolean value corresponding to whether or not an element exists within a table.
---@param tbl any[] The table to search in.
---@param item any The item to search for.
---@return boolean contains Whether or not the item given is within the table.
function table.contains(tbl, item)
    for k3 = 1, #tbl do
        local v = tbl[k3]
        if v == item then return true end
    end
    return false
end
