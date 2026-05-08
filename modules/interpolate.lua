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
