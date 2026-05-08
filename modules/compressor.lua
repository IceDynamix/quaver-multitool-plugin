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
