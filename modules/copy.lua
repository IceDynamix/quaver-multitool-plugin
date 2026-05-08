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
