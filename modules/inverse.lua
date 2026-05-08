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
