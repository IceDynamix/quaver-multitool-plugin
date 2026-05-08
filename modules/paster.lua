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
