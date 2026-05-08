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
