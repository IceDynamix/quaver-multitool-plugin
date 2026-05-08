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
