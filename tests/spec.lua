-- BeastXP - tests/spec.lua
-- Behaviour tests for the addon, run on top of tests/wow_stub.lua. Every test
-- boots a fresh session with __boot, so no test depends on another.

local passed, failed = 0, 0

local function test(name, body)
    local ok, err = pcall(body)
    if ok then
        passed = passed + 1
        __print("ok   " .. name)
    else
        failed = failed + 1
        __print("FAIL " .. name .. "\n     " .. tostring(err))
    end
end

local function assert_eq(actual, expected, label)
    if actual ~= expected then
        error((label and (label .. ": ") or "") .. "expected " .. tostring(expected)
            .. ", got " .. tostring(actual), 2)
    end
end

local function assert_true(value, label)
    if not value then error(label or "expected a true value", 2) end
end

local function assert_false(value, label)
    if value then error(label or "expected a false value", 2) end
end

local function has_line(lines, wanted)
    for _, line in ipairs(lines) do
        if line == wanted then return true end
    end
    return false
end

-- A hunter pet at level 14, 340 of 2150 into the level.
local function hunterPet(overrides)
    local pet = { current = 340, max = 2150, level = 14, name = "Grimtooth" }
    for key, value in pairs(overrides or {}) do pet[key] = value end
    return pet
end

--------------------------------------------------------------------------------
-- Showing the pet's experience
--------------------------------------------------------------------------------

test("a hunter with a pet out sees its level and experience", function()
    __boot({ pet = hunterPet() })
    local bar = BeastXPBar
    assert_true(bar, "no bar was built")
    assert_true(bar:IsShown(), "bar hidden")
    assert_eq(bar.text:GetText(), "Level 14   340 / 2150  (15%)")
    local minimum, maximum = bar.status:GetMinMaxValues()
    assert_eq(minimum, 0)
    assert_eq(maximum, 2150)
    assert_eq(bar.status:GetValue(), 340)
end)

test("the bar has no border, only a dark backing behind the stock texture", function()
    __boot({ pet = hunterPet() })
    local bar = BeastXPBar
    assert_eq(bar.__template, nil, "built from a template")
    assert_eq(bar.status.__barTexture, "Interface\\TargetingFrame\\UI-StatusBar")
    assert_eq(bar.track.__texture, "Interface\\TargetingFrame\\UI-StatusBar")
    assert_eq(bar.status.__barColor[1], 0.58)
    local topLeft, bottomRight = bar.status.__points[1], bar.status.__points[2]
    assert_eq(topLeft[2], 1, "the bar is not one pixel inside the backing")
    assert_eq(topLeft[3], -1, "the bar is not one pixel inside the backing")
    assert_eq(bottomRight[2], -1, "the bar is not one pixel inside the backing")
    assert_eq(bottomRight[3], 1, "the bar is not one pixel inside the backing")
    assert_eq(bar.grip.__normal, "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    assert_true(#bar.__points > 0, "the bar has no anchor and would never be drawn")
end)

test("a first install starts unlocked, so the bar can be placed straight away", function()
    __boot({ pet = hunterPet() })
    assert_eq(BeastXPDB.locked, false)
    assert_true(BeastXPBar.grip:IsShown(), "no resize grip on a first install")
    __script(BeastXPBar, "OnDragStart")
    assert_true(BeastXPBar.__moving, "a first install cannot be dragged")
    __script(BeastXPBar, "OnDragStop")

    -- Without a pet too: the bar shows so it can be put where it belongs.
    __boot({})
    assert_true(BeastXPBar and BeastXPBar:IsShown(), "no bar to place before a pet is out")
end)

test("UNIT_PET_EXPERIENCE moves the bar", function()
    __boot({ pet = hunterPet() })
    __pet.current = 2000
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   2000 / 2150  (93%)")
    assert_eq(BeastXPBar.status:GetValue(), 2000)
end)

test("UNIT_LEVEL refreshes for the pet and ignores other units", function()
    __boot({ pet = hunterPet() })
    __pet.level = 15
    __fire("UNIT_LEVEL", "target")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)")
    __fire("UNIT_LEVEL", "pet")
    assert_eq(BeastXPBar.text:GetText(), "Level 15   340 / 2150  (15%)")
end)

test("a pet with no experience to report shows its level alone", function()
    __boot({ pet = hunterPet({ current = 0, max = 0, level = 60 }) })
    assert_eq(BeastXPBar.text:GetText(), "Level 60")
    local _, maximum = BeastXPBar.status:GetMinMaxValues()
    assert_eq(maximum, 1)
    assert_eq(BeastXPBar.status:GetValue(), 0)
end)

test("the tooltip names the pet and the experience to the next level", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnEnter")
    local lines = GameTooltip.__lines
    assert_true(has_line(lines, "Grimtooth"), "no pet name")
    assert_true(has_line(lines, "Level 14"), "no level")
    assert_true(has_line(lines, "Experience | 340 / 2150"), "no experience line")
    assert_true(has_line(lines, "To next level | 1810"), "no remaining line")

    -- A change while the tooltip is up redraws it.
    __pet.current = 400
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(GameTooltip.__lines, "To next level | 1750"), "tooltip not refreshed")

    __script(BeastXPBar, "OnLeave")
    assert_false(GameTooltip:IsShown(), "tooltip still up")
end)

test("the tooltip shows the pet's loyalty and unspent training points", function()
    __boot({ pet = hunterPet({ loyalty = "Faithful", loyaltyRate = 1, training = { 120, 95 } }) })
    __script(BeastXPBar, "OnEnter")
    local lines = GameTooltip.__lines
    assert_true(has_line(lines, "Loyalty | Faithful"), "no loyalty line")
    assert_true(has_line(lines, "Gaining loyalty"), "no gaining line")
    assert_true(has_line(lines, "Training points | 25"), "no training points line")

    -- The open tooltip follows the pet's happiness and its training points.
    __pet.loyaltyRate = -1
    __fire("UNIT_HAPPINESS", "pet")
    assert_true(has_line(GameTooltip.__lines, "Losing loyalty"), "loyalty loss not shown")
    assert_false(has_line(GameTooltip.__lines, "Gaining loyalty"), "stale gaining line")

    __pet.loyaltyRate = 0
    __pet.training = { 120, 130 }
    __fire("UNIT_PET_TRAINING_POINTS", "player")
    assert_true(has_line(GameTooltip.__lines, "Training points | 0"), "training points below zero")
    assert_false(has_line(GameTooltip.__lines, "Losing loyalty"), "a steady pet shows a trend")

    -- A rank the game does not report is left out.
    __pet.loyalty = ""
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_false(has_line(GameTooltip.__lines, "Loyalty | "), "an empty loyalty line")
end)

test("the tooltip shows the pet's happiness as the pet panel words it", function()
    __boot({ pet = hunterPet({ loyalty = "Faithful" }) })
    __script(BeastXPBar, "OnEnter")
    local lines = GameTooltip.__lines
    assert_true(has_line(lines, "Happiness | Happy"), "no happiness line")
    local loyaltyAt, happinessAt
    for index, line in ipairs(lines) do
        if line == "Loyalty | Faithful" then loyaltyAt = index end
        if line == "Happiness | Happy" then happinessAt = index end
    end
    assert_true(loyaltyAt and happinessAt > loyaltyAt, "happiness not after loyalty")

    -- The open tooltip follows the pet's mood, but only the pet's.
    __pet.happiness = 1
    __fire("UNIT_HAPPINESS", "target")
    assert_true(has_line(GameTooltip.__lines, "Happiness | Happy"), "another unit's mood was read")
    __fire("UNIT_HAPPINESS", "pet")
    assert_true(has_line(GameTooltip.__lines, "Happiness | Unhappy"), "unhappy not shown")
    __pet.happiness = 2
    __fire("UNIT_HAPPINESS", "pet")
    assert_true(has_line(GameTooltip.__lines, "Happiness | Content"), "content not shown")

    -- A mood the client does not name is left out.
    for _, mood in ipairs({ 0, 4, 0 / 0, "Happy" }) do
        __pet.happiness = mood
        __fire("UNIT_HAPPINESS", "pet")
        for _, line in ipairs(GameTooltip.__lines) do
            assert_false(line:find("Happiness", 1, true), "unknown mood " .. tostring(mood) .. " shown")
        end
    end
end)

test("a client without pet info leaves loyalty and training points out", function()
    local saved = C_PetInfo
    C_PetInfo = nil
    local ok, err = pcall(function()
        __boot({ pet = hunterPet({ loyalty = "Faithful", training = { 120, 95 } }) })
        __script(BeastXPBar, "OnEnter")
    end)
    C_PetInfo = saved
    assert_true(ok, tostring(err))
    assert_true(has_line(GameTooltip.__lines, "Experience | 340 / 2150"), "tooltip lost its experience")
    for _, line in ipairs(GameTooltip.__lines) do
        assert_false(line:find("Loyalty", 1, true) or line:find("Happiness", 1, true)
            or line:find("Training", 1, true), "unexpected " .. line)
    end
end)

test("with the tooltip off, hovering the bar or its grip shows nothing", function()
    __boot({ pet = hunterPet() })
    assert_eq(BeastXPDB.showTooltip, true, "a fresh install has no tooltip")

    -- Turning it off while the tooltip is up puts it away.
    __script(BeastXPBar, "OnEnter")
    assert_true(GameTooltip:IsShown(), "no tooltip while on")
    SlashCmdList.BEASTXP("tooltip off")
    assert_eq(BeastXPDB.showTooltip, false)
    assert_false(GameTooltip:IsShown(), "tooltip left up after turning it off")
    assert_true(__printed("tooltip off"), "no confirmation")

    __script(BeastXPBar, "OnEnter")
    assert_false(GameTooltip:IsShown(), "bar tooltip shown while off")
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_false(GameTooltip:IsShown(), "a refresh brought the tooltip back")
    __script(BeastXPBar.grip, "OnEnter")
    assert_false(GameTooltip:IsShown(), "grip tooltip shown while off")

    SlashCmdList.BEASTXP("tooltip maybe")
    assert_eq(BeastXPDB.showTooltip, false, "a bad word changed the setting")
    assert_true(__printed("use /petxp tooltip on"), "no usage for a bad word")

    SlashCmdList.BEASTXP("tooltip on")
    __script(BeastXPBar, "OnEnter")
    assert_true(has_line(GameTooltip.__lines, "Grimtooth"), "tooltip not back after turning it on")

    -- The choice is saved.
    __boot({ pet = hunterPet(), db = { showTooltip = false } })
    __script(BeastXPBar, "OnEnter")
    assert_false(GameTooltip:IsShown(), "saved choice not kept")
end)

--------------------------------------------------------------------------------
-- When the bar shows at all
--------------------------------------------------------------------------------

test("a character that is not a hunter builds nothing and listens to nothing", function()
    __boot({ class = "MAGE", pet = hunterPet() })
    assert_eq(BeastXPBar, nil, "a bar was built")
    assert_false(__registered("PLAYER_LOGIN"), "still listening for login")
    assert_false(__registered("UNIT_PET_EXPERIENCE"), "listening for pet experience")
end)

test("a hunter without a pet sees a placeholder while unlocked, nothing once locked", function()
    __boot({})
    assert_true(BeastXPBar and BeastXPBar:IsShown(), "unlocked bar not shown for placing")
    assert_eq(BeastXPBar.text:GetText(), "No pet")

    SlashCmdList.BEASTXP("lock")
    assert_false(BeastXPBar:IsShown(), "locked bar shown with no pet")

    __pet = hunterPet()
    __fire("UNIT_PET", "player")
    assert_true(BeastXPBar:IsShown(), "bar not shown when the pet came out")

    __pet = nil
    __fire("UNIT_PET", "player")
    assert_false(BeastXPBar:IsShown(), "bar still shown after the pet left")
end)

test("a locked hunter with no pet out builds nothing at login", function()
    __boot({ db = { locked = true } })
    assert_eq(BeastXPBar, nil, "a bar was built with nothing to show")
end)

test("a pet that is not a hunter pet counts as no pet", function()
    __boot({ pet = hunterPet({ hunter = false }), db = { locked = true } })
    assert_eq(BeastXPBar, nil, "a bar was built for a non-hunter pet")
end)

test("UNIT_PET for another unit is ignored", function()
    __boot({ db = { locked = true } })
    __pet = hunterPet()
    __fire("UNIT_PET", "party1")
    assert_eq(BeastXPBar, nil, "refreshed on a party member's pet")
end)

--------------------------------------------------------------------------------
-- Moving and resizing
--------------------------------------------------------------------------------

test("dragging moves the bar and saves where it went", function()
    __boot({ pet = hunterPet() })
    local bar = BeastXPBar
    __script(bar, "OnDragStart")
    assert_true(bar.__moving, "drag did not start moving")
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 100, 200)
    __script(bar, "OnDragStop")
    assert_eq(bar.__moving, nil, "still moving")
    assert_eq(BeastXPDB.point, "BOTTOMLEFT")
    assert_eq(BeastXPDB.relativePoint, "BOTTOMLEFT")
    assert_eq(BeastXPDB.x, 100)
    assert_eq(BeastXPDB.y, 200)
end)

test("the corner grip resizes the bar and saves the size", function()
    __boot({ pet = hunterPet() })
    local bar, grip = BeastXPBar, BeastXPBar.grip
    assert_true(bar.__resizable, "bar not resizable")
    assert_eq(bar.__bounds[1], 80)
    assert_eq(bar.__bounds[2], 6)
    assert_eq(bar.__bounds[3], 1880, "max width not taken from the screen")
    assert_eq(bar.__bounds[4], 64)

    __script(grip, "OnMouseDown", "LeftButton")
    assert_eq(bar.__sizing, "BOTTOMRIGHT")
    bar:SetSize(400.4, 30.6)
    __script(grip, "OnMouseUp", "LeftButton")
    assert_eq(bar.__sizing, nil, "still sizing")
    assert_eq(BeastXPDB.width, 400)
    assert_eq(BeastXPDB.height, 31)
end)

test("the grip ignores the right mouse button", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar.grip, "OnMouseDown", "RightButton")
    assert_eq(BeastXPBar.__sizing, nil)
end)

test("a locked bar cannot be dragged or resized, and hides its grip", function()
    __boot({ pet = hunterPet() })
    local bar = BeastXPBar
    SlashCmdList.BEASTXP("lock")
    assert_false(bar.grip:IsShown(), "grip shown while locked")
    __script(bar, "OnDragStart")
    assert_eq(bar.__moving, nil, "locked bar moved")
    __script(bar.grip, "OnMouseDown", "LeftButton")
    assert_eq(bar.__sizing, nil, "locked bar resized")

    SlashCmdList.BEASTXP("unlock")
    assert_true(bar.grip:IsShown(), "grip not back after unlocking")

    -- A locked bar at login, or built when the pet is summoned later, starts
    -- with its grip hidden.
    __boot({ pet = hunterPet(), db = { locked = true } })
    assert_false(BeastXPBar.grip:IsShown(), "grip shown on a locked bar at login")

    __boot({ db = { locked = true } })
    __pet = hunterPet()
    __fire("UNIT_PET", "player")
    assert_false(BeastXPBar.grip:IsShown(), "grip shown when a locked bar is built on summon")
end)

test("the game's Edit Mode shows a locked bar, lets it move, and locks it again", function()
    __boot({ db = { locked = true } })
    assert_eq(BeastXPBar, nil, "a locked bar with no pet was built")

    __editMode(true)
    local bar = BeastXPBar
    assert_true(bar and bar:IsShown(), "no bar in Edit Mode")
    assert_true(bar.highlight:IsShown(), "bar not highlighted")
    assert_true(bar.grip:IsShown(), "no grip in Edit Mode")
    assert_eq(bar.text:GetText(), "No pet")
    -- The tooltip says how to move the bar instead of reading the pet.
    __script(bar, "OnEnter")
    assert_true(has_line(GameTooltip.__lines, "Arrow keys move it 1, or 10 with Shift."), "no Edit Mode hint")
    assert_false(has_line(GameTooltip.__lines, "No hunter pet is out."), "pet details in Edit Mode")

    __script(bar, "OnDragStart")
    assert_true(bar.__moving, "a locked bar could not be moved in Edit Mode")
    bar:ClearAllPoints()
    bar:SetPoint("TOP", UIParent, "TOP", 0, -50)
    __script(bar, "OnDragStop")
    assert_eq(BeastXPDB.point, "TOP", "the Edit Mode position was not saved")
    __script(bar.grip, "OnMouseDown", "LeftButton")
    assert_eq(bar.__sizing, "BOTTOMRIGHT", "could not resize in Edit Mode")
    __script(bar.grip, "OnMouseUp", "LeftButton")

    __editMode(false)
    assert_true(BeastXPDB.locked, "Edit Mode changed the lock")
    assert_false(bar.highlight:IsShown(), "still highlighted")
    assert_false(bar.grip:IsShown(), "grip left on a locked bar")
    assert_false(bar:IsShown(), "a locked bar with no pet stayed up")
    __script(bar, "OnDragStart")
    assert_eq(bar.__moving, nil, "a locked bar moved after Edit Mode")
end)

test("Edit Mode shows the bar's X and Y, following a drag as it happens", function()
    __boot({ pet = hunterPet() })
    __editMode(true)
    local bar = BeastXPBar
    assert_eq(bar.readout:GetText(), "X 0   Y -180")

    -- During a drag the numbers follow the bar each frame, before it is saved.
    __script(bar, "OnDragStart")
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 100, 200)
    __script(bar.highlight, "OnUpdate", 0.016)
    assert_eq(bar.readout:GetText(), "X -740   Y -331", "readout not following the drag")
    assert_eq(BeastXPDB.point, nil, "saved before the drag ended")
    __script(bar, "OnDragStop")
    assert_eq(bar.highlight:GetScript("OnUpdate"), nil, "still updating after the drag")
    assert_eq(bar.readout:GetText(), "X -740   Y -331")

    -- A change from anywhere else shows too.
    SlashCmdList.BEASTXP("position 10 20")
    assert_eq(bar.readout:GetText(), "X 10   Y 20")

    -- Outside Edit Mode a drag runs nothing every frame.
    __editMode(false)
    __script(bar, "OnDragStart")
    assert_eq(bar.highlight:GetScript("OnUpdate"), nil, "per-frame updates outside Edit Mode")
    __script(bar, "OnDragStop")
end)

test("in Edit Mode the arrow keys move the bar under the mouse, other keys pass on", function()
    __boot({ pet = hunterPet() })
    __editMode(true)
    local bar, nudger = BeastXPBar, BeastXPBar.nudger
    assert_true(nudger:IsVisible(), "arrow keys not listening in Edit Mode")
    assert_eq(nudger.__keyboard, true)

    -- Away from the bar every key goes on to the game, arrows included.
    __script(nudger, "OnKeyDown", "RIGHT")
    assert_eq(nudger.__propagate, true, "an arrow kept with the mouse elsewhere")
    assert_eq(BeastXPDB.point, nil, "moved with the mouse elsewhere")

    bar.__mouseOver = true
    __script(nudger, "OnKeyDown", "RIGHT")
    assert_eq(nudger.__propagate, false, "the arrow went on to the game too")
    assert_eq(BeastXPDB.x, 1)
    assert_eq(BeastXPDB.y, -180)
    __shift = true
    __script(nudger, "OnKeyDown", "DOWN")
    assert_eq(BeastXPDB.y, -190, "Shift did not move it 10")
    assert_eq(bar.readout:GetText(), "X 1   Y -190")
    __shift = false
    __script(nudger, "OnKeyDown", "A")
    assert_eq(nudger.__propagate, true, "a letter key was kept")
    __script(nudger, "OnKeyDown", "ESCAPE")
    assert_eq(nudger.__propagate, true, "Escape was kept from Edit Mode")

    -- Combat puts the keys back with the game, until it ends.
    __inCombat = true
    __fire("PLAYER_REGEN_DISABLED")
    assert_false(nudger:IsShown(), "listening for keys in combat")
    __inCombat = false
    __fire("PLAYER_REGEN_ENABLED")
    assert_true(nudger:IsShown(), "not listening again after combat")

    -- Closing Edit Mode stops the listening, and leaves no events behind.
    __editMode(false)
    assert_false(nudger:IsVisible(), "listening for keys after Edit Mode")
    assert_false(__registered("PLAYER_REGEN_DISABLED"), "still watching combat after Edit Mode")
end)

test("Edit Mode leaves an unlocked bar as it was, and passes a non-hunter by", function()
    __boot({ pet = hunterPet() })
    __editMode(true)
    __editMode(false)
    assert_true(BeastXPBar:IsShown())
    assert_true(BeastXPBar.grip:IsShown(), "unlocked bar lost its grip")
    assert_false(BeastXPBar.highlight:IsShown())
    __script(BeastXPBar, "OnEnter")
    assert_true(GameTooltip:IsShown(), "tooltip gone after Edit Mode")

    __boot({ class = "MAGE" })
    __editMode(true)
    assert_eq(BeastXPBar, nil, "a non-hunter got a bar in Edit Mode")

    local ok, err = pcall(__boot, { pet = hunterPet(), noEventRegistry = true })
    assert_true(ok, tostring(err))
    assert_true(BeastXPBar:IsShown(), "no bar without the EventRegistry")
end)

test("hiding the bar mid-drag lets go of it", function()
    __boot({ pet = hunterPet() })
    local bar = BeastXPBar
    __script(bar, "OnDragStart")
    bar:Hide()
    assert_eq(bar.__moving, nil, "bar still stuck to the cursor")
    assert_eq(bar.__stopped, 1)
end)

test("the saved position and size come back next session", function()
    __boot({
        pet = hunterPet(),
        db = { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 50, y = -60, width = 300, height = 30 },
    })
    local point, relativeTo, relativePoint, x, y = BeastXPBar:GetPoint()
    assert_eq(point, "TOPLEFT")
    assert_eq(relativeTo, UIParent)
    assert_eq(relativePoint, "TOPLEFT")
    assert_eq(x, 50)
    assert_eq(y, -60)
    assert_eq(BeastXPBar:GetWidth(), 300)
    assert_eq(BeastXPBar:GetHeight(), 30)
end)

test("a saved size larger than the screen is pulled back in", function()
    __boot({ pet = hunterPet(), db = { width = 5000, height = 500 } })
    assert_eq(BeastXPBar:GetWidth(), 1880)
    assert_eq(BeastXPBar:GetHeight(), 64)
end)

test("reset puts the bar back in its first spot at its first size", function()
    __boot({
        pet = hunterPet(),
        db = { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 50, y = -60, width = 300, height = 30 },
    })
    SlashCmdList.BEASTXP("reset")
    assert_eq(BeastXPDB.point, nil)
    local point, _, _, x, y = BeastXPBar:GetPoint()
    assert_eq(point, "CENTER")
    assert_eq(x, 0)
    assert_eq(y, -180)
    assert_eq(BeastXPBar:GetWidth(), 240)
    assert_eq(BeastXPBar:GetHeight(), 18)
end)

--------------------------------------------------------------------------------
-- The right-click menu and fonts
--------------------------------------------------------------------------------

test("right-click opens the client's menu with lock, font, size and outline", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "LeftButton")
    assert_eq(__menu, nil, "left click opened the menu")
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_true(__menu, "no menu")
    assert_eq(__menu.children[1].kind, "title")
    assert_true(__menu_item("Lock bar"), "no lock entry")
    assert_true(__menu_item("Font", "Friz Quadrata"), "no Friz Quadrata")
    assert_true(__menu_item("Font", "Morpheus"), "no Morpheus")
    assert_true(__menu_item("Font size", "12"), "no size 12")
    assert_true(__menu_item("Outline", "Thick outline"), "no thick outline")
    assert_true(__menu_item("Reset position and size"), "no reset")
end)

test("picking a font, a size and an outline restyles the text at once", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")

    local arial = __menu_item("Font", "Arial Narrow")
    assert_false(__menu_selected(arial), "Arial selected before the click")
    assert_true(__menu_selected(__menu_item("Font", "Friz Quadrata")), "default font not selected")
    __menu_click(arial)
    assert_true(__menu_selected(arial), "Arial not selected after the click")

    __menu_click(__menu_item("Font size", "16"))
    __menu_click(__menu_item("Outline", "Thick outline"))

    local path, size, flags = BeastXPBar.text:GetFont()
    assert_eq(path, "Fonts\\ARIALN.TTF")
    assert_eq(size, 16)
    assert_eq(flags, "THICKOUTLINE")
    assert_eq(BeastXPDB.fontPath, "Fonts\\ARIALN.TTF")
    assert_eq(BeastXPDB.fontSize, 16)
    assert_eq(BeastXPDB.outline, "THICKOUTLINE")
end)

test("the menu's lock entry and reset entry work", function()
    __boot({ pet = hunterPet(), db = { width = 300 } })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local lock = __menu_item("Lock bar")
    assert_false(__menu_selected(lock))
    __menu_click(lock)
    assert_true(BeastXPDB.locked, "not locked")
    assert_true(__menu_selected(lock))
    assert_false(BeastXPBar.grip:IsShown(), "grip still shown")

    __menu_click(__menu_item("Reset position and size"))
    assert_eq(BeastXPBar:GetWidth(), 240)
end)

test("the menu's Show tooltip entry turns the tooltip off and on", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local item = __menu_item("Show tooltip")
    assert_true(item, "no tooltip entry")
    assert_true(__menu_selected(item), "not ticked on a fresh install")
    __menu_click(item)
    assert_false(BeastXPDB.showTooltip, "not turned off")
    assert_false(__menu_selected(item))
    __menu_click(item)
    assert_true(BeastXPDB.showTooltip, "not turned back on")
end)

test("text in a font file that arrives late is drawn again once it is in", function()
    -- An addon's font, the first time it is used after the game starts. As
    -- at a real login the pet shows up after the loading screen, and the bar
    -- is built then.
    local font = "Interface\\AddOns\\FlorenziMedia\\fonts\\IBMPlexSans-Medium.ttf"
    __boot({ db = { fontPath = font, locked = true }, loadingFonts = { font } })
    __fire("PLAYER_ENTERING_WORLD")
    assert_eq(BeastXPBar, nil, "a locked bar built before the pet was out")
    __pet = hunterPet()
    __fire("UNIT_PET", "player")
    local text = BeastXPBar.text
    assert_eq(select(1, text:GetFont()), "Fonts\\FRIZQT__.TTF", "no fallback while the file loads")
    assert_eq(__drawn_text(text), "Level 14   340 / 2150  (15%)", "nothing drawn in the fallback")

    -- The file arrives and the game switches the string to it, drawing
    -- nothing. The same text set again does not help.
    __fonts_loaded()
    assert_eq(select(1, text:GetFont()), font)
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(__drawn_text(text), nil, "the stub does not blank the text")

    -- The bar looks again a moment later and draws its text afresh.
    __advance(0.25)
    assert_eq(__drawn_text(text), "Level 14   340 / 2150  (15%)", "the text stayed blank")
    assert_eq(select(1, text:GetFont()), font, "the chosen font was not kept")
    assert_eq(__pending_timers(), 0, "still looking after the font arrived")
end)

test("a font file that never loads is waited for ten seconds, then left", function()
    local font = "Interface\\AddOns\\Gone\\font.ttf"
    __boot({ pet = hunterPet(), db = { fontPath = font }, loadingFonts = { font } })
    __advance(9.5)
    assert_eq(__pending_timers(), 1, "stopped waiting too soon")
    __advance(0.5)
    assert_eq(__pending_timers(), 0, "still waiting after ten seconds")
    assert_eq(select(1, BeastXPBar.text:GetFont()), "Fonts\\FRIZQT__.TTF")
    assert_eq(__drawn_text(BeastXPBar.text), "Level 14   340 / 2150  (15%)")

    -- A font that is already in needs no waiting at all, and picking one
    -- stops the wait for the last.
    __boot({ pet = hunterPet(), db = { fontPath = font }, loadingFonts = { font } })
    SlashCmdList.BEASTXP("font arial")
    assert_eq(__pending_timers(), 0, "a loaded font is waited for")
    assert_eq(select(1, BeastXPBar.text:GetFont()), "Fonts\\ARIALN.TTF")
end)

test("a font file that fails to load falls back to the default font", function()
    __boot({ pet = hunterPet() })
    __badFonts["fonts\\skurri.ttf"] = true
    SlashCmdList.BEASTXP("font skurri")
    local path, size = BeastXPBar.text:GetFont()
    assert_eq(path, "Fonts\\FRIZQT__.TTF")
    assert_eq(size, 11)

    -- Even with no file loading at all the text keeps a font, so it can be set.
    __badFonts["fonts\\frizqt__.ttf"] = true
    SlashCmdList.BEASTXP("size 13")
    __pet.current = 500
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   500 / 2150  (23%)")
end)

-- LibSharedMedia, as another addon loaded it.
local function LSM()
    return LibStub("LibSharedMedia-3.0")
end

local function count_named(items, name)
    local count = 0
    for _, item in ipairs(items) do
        if item.text == name then count = count + 1 end
    end
    return count
end

test("LibSharedMedia loaded by an addon after BeastXP is still found", function()
    __boot({ pet = hunterPet() })
    assert_eq(LibStub, nil, "BeastXP brought a library of its own")

    __load_libsharedmedia():Register("font", "Expressway", "Interface\\AddOns\\Media\\Expressway.ttf")
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_true(__menu_item("Font", "Expressway"), "late LibSharedMedia not found")
end)

test("LibSharedMedia fonts join the font menu without duplicates", function()
    __boot({ pet = hunterPet(), libSharedMedia = true })
    LSM():Register("font", "Expressway", "Interface\\AddOns\\Media\\Expressway.ttf")

    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local fonts = __menu_item("Font").children
    assert_eq(fonts[1].text, "Friz Quadrata", "built-in fonts not first")
    assert_true(__menu_item("Font", "Expressway"), "registered font missing")
    assert_true(__menu_item("Font", "Nimrod MT"), "LibSharedMedia's own fonts missing")
    assert_eq(__menu_item("Font", "Friz Quadrata TT"), nil, "same file listed twice")
    assert_eq(count_named(fonts, "Arial Narrow"), 1, "same name listed twice")
    assert_eq(count_named(fonts, "Morpheus"), 1, "same name listed twice")

    __menu_click(__menu_item("Font", "Expressway"))
    assert_eq(BeastXPDB.fontPath, "Interface\\AddOns\\Media\\Expressway.ttf")
    assert_eq((BeastXPBar.text:GetFont()), "Interface\\AddOns\\Media\\Expressway.ttf")
end)

test("a long font list scrolls instead of running off the screen", function()
    __boot({ pet = hunterPet(), libSharedMedia = true })
    for i = 1, 30 do
        LSM():Register("font", ("Font %02d"):format(i), ("Interface\\AddOns\\Media\\Font%02d.ttf"):format(i))
    end
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_eq(__menu_item("Font").scroll, 400)
end)

--------------------------------------------------------------------------------
-- Textures
--------------------------------------------------------------------------------

test("picking a texture retextures the fill and the track at once", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_true(__menu_selected(__menu_item("Texture", "Blizzard")), "default texture not selected")

    local solid = __menu_item("Texture", "Solid")
    __menu_click(solid)
    assert_true(__menu_selected(solid), "Solid not selected after the click")
    assert_eq(BeastXPDB.texturePath, "Interface\\Buttons\\WHITE8X8")
    assert_eq(BeastXPBar.status.__barTexture, "Interface\\Buttons\\WHITE8X8")
    assert_eq(BeastXPBar.track.__texture, "Interface\\Buttons\\WHITE8X8")
    assert_eq(BeastXPBar.status.__barColor[1], 0.58, "colour lost with the texture")
    assert_eq(BeastXPBar.track.__vertexColor[4], 0.25, "track no longer dim")
end)

test("textures another addon registers, even after login, are listed", function()
    __boot({ pet = hunterPet(), libSharedMedia = true })
    LSM():Register("statusbar", "Skullflower", "Interface\\AddOns\\FlorenziMedia\\textures\\Skullflower.tga")

    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local textures = __menu_item("Texture").children
    assert_true(__menu_item("Texture", "Skullflower"), "late texture missing")
    assert_true(__menu_item("Texture", "Blizzard Raid Bar"), "LibSharedMedia's own textures missing")
    assert_eq(count_named(textures, "Blizzard"), 1, "Blizzard listed twice")
    assert_eq(count_named(textures, "Solid"), 1, "Solid listed twice")

    __menu_click(__menu_item("Texture", "Skullflower"))
    assert_eq(BeastXPBar.status.__barTexture, "Interface\\AddOns\\FlorenziMedia\\textures\\Skullflower.tga")
end)

test("a saved texture that no longer loads falls back to Blizzard", function()
    local gone = "Interface\\AddOns\\Removed\\Bar.tga"
    __boot({ pet = hunterPet(), db = { texturePath = gone }, badTextures = { gone } })
    assert_eq(BeastXPBar.status.__barTexture, "Interface\\TargetingFrame\\UI-StatusBar")
    assert_eq(BeastXPBar.track.__texture, "Interface\\TargetingFrame\\UI-StatusBar")
    assert_eq(BeastXPDB.texturePath, gone, "the saved choice was rewritten")
end)

test("the menu still works without LibSharedMedia", function()
    __boot({ pet = hunterPet() })
    assert_eq(LibStub, nil)
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_eq(#__menu_item("Texture").children, 3)
    assert_eq(#__menu_item("Font").children, 4)
    SlashCmdList.BEASTXP("texture solid")
    assert_eq(BeastXPDB.texturePath, "Interface\\Buttons\\WHITE8X8")
end)

--------------------------------------------------------------------------------
-- Slash commands and saved settings
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- Colour
--------------------------------------------------------------------------------

local function assert_color(widget, r, g, b, label)
    local color = widget.__barColor or widget.__vertexColor
    assert_true(math.abs(color[1] - r) < 0.001 and math.abs(color[2] - g) < 0.001
        and math.abs(color[3] - b) < 0.001,
        (label or "colour") .. (": expected %.3f %.3f %.3f, got %.3f %.3f %.3f"):format(
            r, g, b, color[1], color[2], color[3]))
end

test("a fresh bar is experience purple, with a dim track", function()
    __boot({ pet = hunterPet() })
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "fill")
    assert_color(BeastXPBar.track, 0.58, 0.0, 0.55, "track")
    assert_eq(BeastXPBar.track.__vertexColor[4], 0.25)
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_true(__menu_selected(__menu_item("Bar color", "Experience purple")), "purple not selected")
end)

test("a preset colour recolours the fill and the track", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local blue = __menu_item("Bar color", "Rested blue")
    __menu_click(blue)
    assert_true(__menu_selected(blue), "blue not selected")
    assert_false(__menu_selected(__menu_item("Bar color", "Experience purple")), "purple still selected")
    assert_color(BeastXPBar.status, 0.0, 0.39, 0.88, "fill")
    assert_color(BeastXPBar.track, 0.0, 0.39, 0.88, "track")
    assert_eq(BeastXPBar.track.__vertexColor[4], 0.25, "track no longer dim")
end)

test("the colour picker previews on the bar and cancel puts the old colour back", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    __menu_click(__menu_item("Bar color", "Custom color..."))
    assert_true(__picker, "picker not opened")
    assert_eq(__picker.r, 0.58, "picker not opened on the current colour")
    assert_false(__picker.hasOpacity)

    __picker_drag(1, 0.5, 0)
    assert_color(BeastXPBar.status, 1, 0.5, 0, "preview")
    assert_eq(BeastXPDB.barColor[1], 1)

    __picker_cancel()
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "after cancel")
    assert_eq(BeastXPDB.barColor[1], 0.58)
end)

test("changing the texture keeps the chosen colour", function()
    __boot({ pet = hunterPet() })
    SlashCmdList.BEASTXP("color green")
    SlashCmdList.BEASTXP("texture solid")
    assert_color(BeastXPBar.status, 0.0, 0.6, 0.1, "fill")
    assert_color(BeastXPBar.track, 0.0, 0.6, 0.1, "track")
end)

test("/petxp color takes a preset, a hex code, reset, or opens the picker", function()
    __boot({ pet = hunterPet() })
    SlashCmdList.BEASTXP("color #33AAFF")
    assert_color(BeastXPBar.status, 0x33 / 255, 0xaa / 255, 1, "hex with #")
    SlashCmdList.BEASTXP("color ff0000")
    assert_color(BeastXPBar.status, 1, 0, 0, "hex")
    SlashCmdList.BEASTXP("color blue")
    assert_color(BeastXPBar.status, 0.0, 0.39, 0.88, "preset")
    SlashCmdList.BEASTXP("color reset")
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "reset")
    SlashCmdList.BEASTXP("color mauve")
    assert_true(__printed("use purple, blue, green or a hex code"), "no message for a bad colour")
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "bad input changed the colour")

    assert_eq(__picker, nil)
    SlashCmdList.BEASTXP("colour")
    assert_true(__picker, "/petxp colour did not open the picker")
end)

test("a colour change never touches the default", function()
    __boot({ pet = hunterPet() })
    SlashCmdList.BEASTXP("color ff0000")
    __boot({ pet = hunterPet() })
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "fresh session")
end)

test("a saved colour comes back, a broken one falls back to purple", function()
    __boot({ pet = hunterPet(), db = { barColor = { 0.1, 0.2, 0.3 } } })
    assert_color(BeastXPBar.status, 0.1, 0.2, 0.3, "saved")

    __boot({ pet = hunterPet(), db = { barColor = { 2, "x" } } })
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "broken")
    __boot({ pet = hunterPet(), db = { barColor = { 0 / 0, 0, 0 } } })
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "NaN")
end)

test("without the colour picker the player is told to use a hex code", function()
    __boot({ pet = hunterPet() })
    ColorPickerFrame = nil
    SlashCmdList.BEASTXP("color")
    assert_true(__printed("give a hex code instead"), "no explanation")
end)

--------------------------------------------------------------------------------
-- Text styles
--------------------------------------------------------------------------------

test("each text style says less", function()
    __boot({ pet = hunterPet() })
    local expected = {
        full    = "Level 14   340 / 2150  (15%)",
        short   = "14  340/2150  15%",
        level   = "14  15%",
        percent = "15%",
        none    = "",
    }
    for _, key in ipairs({ "full", "short", "level", "percent", "none" }) do
        SlashCmdList.BEASTXP("text " .. key)
        assert_eq(BeastXPDB.textStyle, key)
        assert_eq(BeastXPBar.text:GetText(), expected[key], key)
    end
end)

test("the short style shortens large numbers", function()
    __boot({ pet = hunterPet({ current = 12345, max = 98000, level = 52 }), db = { textStyle = "short" } })
    assert_eq(BeastXPBar.text:GetText(), "52  12.3k/98.0k  12%")
end)

test("a text style leaves out what the game did not report", function()
    __boot({ pet = hunterPet({ current = 0, max = 0, level = 60 }), db = { textStyle = "short" } })
    assert_eq(BeastXPBar.text:GetText(), "60")
    SlashCmdList.BEASTXP("text percent")
    assert_eq(BeastXPBar.text:GetText(), "")
    SlashCmdList.BEASTXP("text level")
    assert_eq(BeastXPBar.text:GetText(), "60")
end)

test("the menu's text entries show an example and switch the style", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_true(__menu_selected(__menu_item("Text", "Level 14   1290 / 2150  (60%)")), "full not selected")
    __menu_click(__menu_item("Text", "60%"))
    assert_eq(BeastXPBar.text:GetText(), "15%", "the bar shows the real pet, not the example")
    assert_eq(BeastXPDB.textStyle, "percent")
end)

test("loyalty and training points can follow any text style", function()
    __boot({ pet = hunterPet({ loyalty = "Faithful", training = { 120, 95 } }) })
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)", "added without being asked")

    SlashCmdList.BEASTXP("loyalty on")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)   Faithful")
    SlashCmdList.BEASTXP("tp on")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)   Faithful   25 TP")
    SlashCmdList.BEASTXP("text short")
    assert_eq(BeastXPBar.text:GetText(), "14  340/2150  15%  Faithful  25 TP")
    SlashCmdList.BEASTXP("text percent")
    assert_eq(BeastXPBar.text:GetText(), "15%  Faithful  25 TP")
    SlashCmdList.BEASTXP("text none")
    assert_eq(BeastXPBar.text:GetText(), "", "no text showed loyalty or training points")

    -- The text follows the pet's training points.
    SlashCmdList.BEASTXP("text level")
    __pet.training = { 120, 100 }
    __fire("UNIT_PET_TRAINING_POINTS", "player")
    assert_eq(BeastXPBar.text:GetText(), "14  15%  Faithful  20 TP")

    SlashCmdList.BEASTXP("loyalty off")
    assert_eq(BeastXPBar.text:GetText(), "14  15%  20 TP")
    SlashCmdList.BEASTXP("training maybe")
    assert_true(__printed("use /petxp training on"), "no usage for a bad word")
    assert_true(BeastXPDB.textTraining, "a bad word changed the setting")

    -- A rank the game does not report is left out, and a bar with no pet
    -- says only that.
    __pet.loyalty = nil
    SlashCmdList.BEASTXP("loyalty on")
    assert_eq(BeastXPBar.text:GetText(), "14  15%  20 TP")
    __pet = nil
    __fire("UNIT_PET", "player")
    assert_eq(BeastXPBar.text:GetText(), "No pet")
end)

test("happiness follows loyalty in the text, and follows the pet's mood", function()
    __boot({ pet = hunterPet({ loyalty = "Faithful", training = { 120, 95 } }) })
    assert_eq(BeastXPDB.textHappiness, false, "happiness on for a fresh install")

    SlashCmdList.BEASTXP("happiness on")
    assert_true(__printed("the bar's text shows your pet's happiness"), "no confirmation")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)   Happy")
    SlashCmdList.BEASTXP("loyalty on")
    SlashCmdList.BEASTXP("training on")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)   Faithful   Happy   25 TP")
    SlashCmdList.BEASTXP("text percent")
    assert_eq(BeastXPBar.text:GetText(), "15%  Faithful  Happy  25 TP")
    SlashCmdList.BEASTXP("text none")
    assert_eq(BeastXPBar.text:GetText(), "", "no text showed happiness")

    -- The text follows the pet's mood, and leaves out one the client does not
    -- name.
    SlashCmdList.BEASTXP("text percent")
    __pet.happiness = 1
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(BeastXPBar.text:GetText(), "15%  Faithful  Unhappy  25 TP")
    __pet.happiness = 7
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(BeastXPBar.text:GetText(), "15%  Faithful  25 TP")

    __pet.happiness = 2
    SlashCmdList.BEASTXP("happy off")
    assert_true(__printed("the bar's text leaves happiness out"), "no confirmation")
    assert_eq(BeastXPBar.text:GetText(), "15%  Faithful  25 TP")
    SlashCmdList.BEASTXP("happy on")
    assert_eq(BeastXPBar.text:GetText(), "15%  Faithful  Content  25 TP")
    SlashCmdList.BEASTXP("happiness sometimes")
    assert_true(__printed("use /petxp happiness on"), "no usage for a bad word")
    assert_true(BeastXPDB.textHappiness, "a bad word changed the setting")

    -- The setting is saved, and a broken saved one is off.
    __boot({ pet = hunterPet(), db = { textHappiness = true, textStyle = "percent" } })
    assert_eq(BeastXPBar.text:GetText(), "15%  Happy", "saved setting lost")
    __boot({ pet = hunterPet(), db = { textHappiness = "yes" } })
    assert_eq(BeastXPDB.textHappiness, false)
end)

test("the Text menu turns loyalty and training points on and off", function()
    __boot({ pet = hunterPet({ loyalty = "Faithful", training = { 120, 95 } }) })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local loyalty = __menu_item("Text", "Loyalty")
    local points = __menu_item("Text", "Training points")
    assert_true(loyalty and points, "no loyalty or training points in the Text menu")
    assert_false(__menu_selected(loyalty), "loyalty on for a fresh install")
    assert_false(__menu_selected(points), "training points on for a fresh install")

    __menu_click(loyalty)
    __menu_click(points)
    assert_true(__menu_selected(loyalty))
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)   Faithful   25 TP")
    __menu_click(points)
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)   Faithful")

    local happiness = __menu_item("Text", "Happiness")
    assert_true(happiness, "no happiness in the Text menu")
    assert_false(__menu_selected(happiness), "happiness on for a fresh install")
    __menu_click(happiness)
    assert_true(__menu_selected(happiness))
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)   Faithful   Happy")
    __menu_click(happiness)
    assert_false(BeastXPDB.textHappiness, "a second click left happiness on")
end)

test("an unknown text style is refused, and a broken saved one falls back to full", function()
    __boot({ pet = hunterPet() })
    SlashCmdList.BEASTXP("text tiny")
    assert_true(__printed("use full, short, level, percent or none"), "no message")
    assert_eq(BeastXPDB.textStyle, "full")

    __boot({ pet = hunterPet(), db = { textStyle = "huge" } })
    assert_eq(BeastXPDB.textStyle, "full")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)")
end)

test("text position places the text inside, above or below the bar", function()
    __boot({ pet = hunterPet() })
    local bar = BeastXPBar
    assert_eq(BeastXPDB.textPosition, "inside")
    assert_eq(#bar.text.__points, 2, "inside text not anchored on both sides")
    assert_eq(bar.text.__points[1][1], "LEFT")
    assert_eq(bar.text.__points[1][2], bar.status)
    assert_eq(bar.text.__points[2][1], "RIGHT")
    assert_eq(bar.text.__points[2][2], bar.status)

    SlashCmdList.BEASTXP("textpos below")
    assert_eq(BeastXPDB.textPosition, "below")
    assert_true(__printed("text position set to below"), "no confirmation")
    assert_eq(#bar.text.__points, 1, "below text clamped to bar width")
    local point, relTo, relPoint, x, y = bar.text:GetPoint()
    assert_eq(point, "TOP")
    assert_eq(relTo, bar)
    assert_eq(relPoint, "BOTTOM")
    assert_eq(x, 0)
    assert_eq(y, -3)

    SlashCmdList.BEASTXP("textposition above")
    assert_eq(BeastXPDB.textPosition, "above")
    point, relTo, relPoint, x, y = bar.text:GetPoint()
    assert_eq(point, "BOTTOM")
    assert_eq(relTo, bar)
    assert_eq(relPoint, "TOP")
    assert_eq(x, 0)
    assert_eq(y, 3)

    -- In Edit Mode the label lifts above the bar's text when the text is above,
    -- and follows font size changes.
    local _, _, _, _, editY = bar.editName:GetPoint()
    assert_true(editY > 3, "Edit Mode label overlaps text above the bar")
    SlashCmdList.BEASTXP("size 20")
    local _, _, _, _, tallerY = bar.editName:GetPoint()
    assert_true(tallerY > editY, "Edit Mode label did not clear a larger font")

    -- /petxp text inside|above|below also works, and moves the Edit Mode label back.
    SlashCmdList.BEASTXP("text inside")
    assert_eq(BeastXPDB.textPosition, "inside")
    assert_eq(#bar.text.__points, 2)
    assert_eq(select(5, bar.editName:GetPoint()), 3, "Edit Mode label stayed lifted")

    -- An unknown position is refused, and a broken saved one falls back to inside.
    SlashCmdList.BEASTXP("textpos sideways")
    assert_true(__printed("use inside, above or below"), "no usage for a bad position")
    assert_eq(BeastXPDB.textPosition, "inside")

    __boot({ pet = hunterPet(), db = { textPosition = "below" } })
    assert_eq(BeastXPDB.textPosition, "below")
    assert_eq(select(1, BeastXPBar.text:GetPoint()), "TOP")
    assert_eq(select(3, BeastXPBar.text:GetPoint()), "BOTTOM")

    __boot({ pet = hunterPet(), db = { textPosition = "sideways" } })
    assert_eq(BeastXPDB.textPosition, "inside")
    assert_eq(#BeastXPBar.text.__points, 2)
end)

--------------------------------------------------------------------------------
-- Settings page
--------------------------------------------------------------------------------

local function open_page()
    SlashCmdList.BEASTXP("")
    assert_true(__settings_page():IsVisible(), "settings page not open")
end

test("the right-click menu and settings page change text position, and Defaults resets it", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local inside = __menu_item("Text position", "Inside")
    local above = __menu_item("Text position", "Above")
    local below = __menu_item("Text position", "Below")
    assert_true(inside and above and below, "Text position menu entries missing")
    assert_true(__menu_selected(inside), "Inside not selected on a fresh install")

    __menu_click(below)
    assert_eq(BeastXPDB.textPosition, "below")
    assert_true(__menu_selected(below))
    assert_eq(select(1, BeastXPBar.text:GetPoint()), "TOP")

    open_page()
    local dropdown = __control("Text position", "WowStyle1DropdownTemplate")
    local preview = __control("Preview", nil, "Frame")
    assert_eq(__dropdown_text(dropdown), "Below")
    assert_eq(select(1, preview.text:GetPoint()), "TOP")
    assert_eq(select(3, preview.text:GetPoint()), "BOTTOM")

    __dropdown_pick(dropdown, "Above")
    assert_eq(BeastXPDB.textPosition, "above")
    assert_eq(select(1, BeastXPBar.text:GetPoint()), "BOTTOM")
    assert_eq(select(1, preview.text:GetPoint()), "BOTTOM")
    assert_eq(select(3, preview.text:GetPoint()), "TOP")

    -- Defaults puts text position back inside.
    __script(__page_button("Defaults"), "OnClick")
    __script(__page_button("Click again"), "OnClick")
    assert_eq(BeastXPDB.textPosition, "inside")
    assert_eq(__dropdown_text(dropdown), "Inside")
    assert_eq(#BeastXPBar.text.__points, 2)
    assert_eq(#preview.text.__points, 2)
end)

test("the optional border draws around the bar, takes a colour and resets with Defaults", function()
    __boot({ pet = hunterPet() })
    local bar = BeastXPBar
    assert_eq(BeastXPDB.borderSize, 0)
    assert_false(bar.border.top:IsShown(), "border shown on a fresh install")

    -- Slash commands turn it on, set thickness and colour, and turn it off.
    SlashCmdList.BEASTXP("border on")
    assert_eq(BeastXPDB.borderSize, 1)
    assert_true(bar.border.top:IsShown() and bar.border.bottom:IsShown()
        and bar.border.left:IsShown() and bar.border.right:IsShown(), "border edges not shown")
    assert_eq(bar.border.top:GetHeight(), 1)
    assert_eq(bar.border.left:GetWidth(), 1)
    assert_eq(bar.border.top.__color[1], 0)
    assert_eq(bar.border.top.__color[4], 1)

    SlashCmdList.BEASTXP("border 3")
    assert_eq(BeastXPDB.borderSize, 3)
    assert_eq(bar.border.top:GetHeight(), 3)
    assert_eq(bar.border.right:GetWidth(), 3)

    -- A thicker border pushes outside text out so it clears the border.
    SlashCmdList.BEASTXP("textpos below")
    assert_eq(select(5, bar.text:GetPoint()), -5, "below text did not clear a 3 px border")
    SlashCmdList.BEASTXP("border 1")
    assert_eq(select(5, bar.text:GetPoint()), -3, "below text did not return for a 1 px border")

    SlashCmdList.BEASTXP("border color white")
    assert_eq(bar.border.top.__color[1], 1)
    assert_eq(bar.border.top.__color[2], 1)
    assert_eq(bar.border.top.__color[3], 1)
    SlashCmdList.BEASTXP("border #33aaff")
    assert_true(math.abs(bar.border.bottom.__color[1] - 0x33 / 255) < 0.001)
    SlashCmdList.BEASTXP("border color reset")
    assert_eq(bar.border.top.__color[1], 0)
    SlashCmdList.BEASTXP("border off")
    assert_eq(BeastXPDB.borderSize, 0)
    assert_false(bar.border.top:IsShown(), "border still shown after off")

    -- Right-click menu and settings page control border size and colour.
    __script(bar, "OnMouseUp", "RightButton")
    local onePx = __menu_item("Border", "1 px")
    local white = __menu_item("Border", "Color", "White")
    assert_true(onePx and white, "Border menu entries missing")
    __menu_click(onePx)
    __menu_click(white)
    assert_eq(BeastXPDB.borderSize, 1)
    assert_eq(bar.border.top.__color[1], 1)

    open_page()
    local borderDrop = __control("Border", "WowStyle1DropdownTemplate")
    local borderColorDrop = __control("Border color", "WowStyle1DropdownTemplate")
    local borderSwatch = __control("Border color", "ColorSwatchTemplate")
    local preview = __control("Preview", nil, "Frame")
    assert_eq(__dropdown_text(borderDrop), "1 px")
    assert_eq(__dropdown_text(borderColorDrop), "White")
    assert_eq(borderSwatch.__swatch[1], 1)
    assert_true(preview.border.top:IsShown(), "preview border not shown")
    assert_eq(preview.border.top.__color[1], 1)

    __dropdown_pick(borderDrop, "2 px")
    assert_eq(BeastXPDB.borderSize, 2)
    assert_eq(bar.border.top:GetHeight(), 2)
    assert_eq(preview.border.top:GetHeight(), 2)

    __script(borderSwatch, "OnClick")
    assert_true(__picker, "border swatch did not open the picker")
    __picker_drag(0.2, 0.4, 0.6)
    assert_eq(__dropdown_text(borderColorDrop), "Custom...")
    assert_true(math.abs(bar.border.top.__color[2] - 0.4) < 0.001)
    __picker_cancel()
    assert_eq(bar.border.top.__color[1], 1, "cancel did not put the border colour back")

    -- Defaults turns the border off and puts its colour back to black.
    __script(__page_button("Defaults"), "OnClick")
    __script(__page_button("Click again"), "OnClick")
    assert_eq(BeastXPDB.borderSize, 0)
    assert_false(bar.border.top:IsShown())
    assert_false(preview.border.top:IsShown())
    assert_eq(BeastXPDB.borderColor[1], 0)

    -- Broken saved border settings fall back to defaults.
    __boot({ pet = hunterPet(), db = { borderSize = 99, borderColor = { 2, "x", 0 } } })
    assert_eq(BeastXPDB.borderSize, 3, "saved borderSize not clamped")
    assert_eq(BeastXPDB.borderColor[1], 0, "broken borderColor kept")
end)

test("the settings page is registered under AddOns at login, for every class", function()
    __boot({ pet = hunterPet() })
    assert_eq(__settingsCategory.name, "BeastXP")
    assert_eq(__settingsAddOn, __settingsCategory, "not listed under AddOns")
    assert_false(__settings_page():IsShown(), "page built visible")

    __boot({ class = "MAGE" })
    assert_eq(__settingsCategory and __settingsCategory.name, "BeastXP", "no page for a non-hunter")
end)

test("/petxp opens the settings page, as does the right-click menu", function()
    __boot({ pet = hunterPet() })
    SlashCmdList.BEASTXP("")
    assert_eq(__settingsOpened, "BeastXP")
    assert_true(__settings_page():IsShown(), "page not shown")
    assert_false(__printed("only hunter pets"), "a hunter was told off")

    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    __menu_click(__menu_item("Settings..."))
    assert_eq(__settingsOpened, "BeastXP")

    __boot({ class = "WARRIOR" })
    SlashCmdList.BEASTXP("options")
    assert_eq(__settingsOpened, "BeastXP", "a non-hunter cannot open the page")
    assert_false(__printed("only hunter pets"), "opening the page warned about the class")
end)

test("in combat the settings page waits for combat to end", function()
    __boot({ pet = hunterPet() })
    __inCombat = true
    SlashCmdList.BEASTXP("")
    assert_eq(__settingsOpened, nil, "opened in combat")
    assert_true(__printed("opens when combat ends"), "no word about combat")

    __inCombat = false
    __fire("PLAYER_REGEN_ENABLED")
    assert_eq(__settingsOpened, "BeastXP", "not opened after combat")
    assert_false(__registered("PLAYER_REGEN_ENABLED"), "still waiting for combat to end")
end)

test("the page shows the current settings when it opens", function()
    __boot({
        pet = hunterPet(),
        db = {
            locked = true, width = 300, height = 20, fontSize = 14, outline = "OUTLINE",
            texturePath = "Interface\\Buttons\\WHITE8X8", barColor = { 0.0, 0.39, 0.88 }, textStyle = "short",
            showTooltip = false, textLoyalty = true, textHappiness = true,
        },
    })
    open_page()
    assert_true(__control("Lock bar", "UICheckButtonTemplate"):GetChecked(), "lock not ticked")
    assert_false(__control("Show tooltip", "UICheckButtonTemplate"):GetChecked(), "tooltip ticked")
    assert_true(__control("Loyalty", "UICheckButtonTemplate"):GetChecked(), "loyalty not ticked")
    assert_true(__control("Happiness", "UICheckButtonTemplate"):GetChecked(), "happiness not ticked")
    assert_false(__control("Training points", "UICheckButtonTemplate"):GetChecked(), "training points ticked")
    assert_eq(__control("Width", "MinimalSliderWithSteppersTemplate"):GetValue(), 300)
    assert_eq(__control("Height", "MinimalSliderWithSteppersTemplate"):GetValue(), 20)
    assert_eq(__control("Width", "InputBoxTemplate"):GetText(), "300")
    assert_eq(__control("Height", "InputBoxTemplate"):GetText(), "20")
    assert_eq(__control("Font size", "MinimalSliderWithSteppersTemplate"):GetValue(), 14)
    assert_eq(__dropdown_text(__control("Texture", "WowStyle1DropdownTemplate")), "Solid")
    assert_eq(__dropdown_text(__control("Color", "WowStyle1DropdownTemplate")), "Rested blue")
    assert_eq(__control("Color", "ColorSwatchTemplate").__swatch[3], 0.88)
    assert_eq(__dropdown_text(__control("Text", "WowStyle1DropdownTemplate")), "14  1290/2150  60%")
    assert_eq(__dropdown_text(__control("Font", "WowStyle1DropdownTemplate")), "Friz Quadrata")
    assert_eq(__dropdown_text(__control("Outline", "WowStyle1DropdownTemplate")), "Outline")
end)

test("every control on the page changes the bar at once", function()
    __boot({ pet = hunterPet() })
    open_page()

    -- A click ticks the box before OnClick runs.
    local lock = __control("Lock bar", "UICheckButtonTemplate")
    lock:SetChecked(true)
    __script(lock, "OnClick")
    assert_true(BeastXPDB.locked, "lock box did not lock")
    assert_false(BeastXPBar.grip:IsShown(), "grip still shown")

    local tooltip = __control("Show tooltip", "UICheckButtonTemplate")
    assert_true(tooltip:GetChecked(), "tooltip box not ticked on a fresh install")
    tooltip:SetChecked(false)
    __script(tooltip, "OnClick")
    assert_false(BeastXPDB.showTooltip, "tooltip box did not turn it off")
    __script(BeastXPBar, "OnEnter")
    assert_false(GameTooltip:IsShown(), "tooltip shown after the box turned it off")

    __control("Width", "MinimalSliderWithSteppersTemplate"):SetValue(320)
    assert_eq(BeastXPDB.width, 320)
    assert_eq(BeastXPBar:GetWidth(), 320)
    __control("Height", "MinimalSliderWithSteppersTemplate"):SetValue(24)
    assert_eq(BeastXPBar:GetHeight(), 24)
    assert_eq(BeastXPBar:GetWidth(), 320, "height slider changed the width")

    __dropdown_pick(__control("Texture", "WowStyle1DropdownTemplate"), "Solid")
    assert_eq(BeastXPBar.status.__barTexture, "Interface\\Buttons\\WHITE8X8")

    __dropdown_pick(__control("Color", "WowStyle1DropdownTemplate"), "Reputation green")
    assert_color(BeastXPBar.status, 0.0, 0.6, 0.1, "preset from the page")
    assert_eq(__control("Color", "ColorSwatchTemplate").__swatch[2], 0.6, "swatch not updated")
    __script(__control("Color", "ColorSwatchTemplate"), "OnClick")
    assert_true(__picker, "swatch did not open the picker")
    __picker_drag(1, 1, 0)
    assert_eq(__dropdown_text(__control("Color", "WowStyle1DropdownTemplate")), "Custom...")

    __dropdown_pick(__control("Text", "WowStyle1DropdownTemplate"), "60%")
    assert_eq(BeastXPBar.text:GetText(), "15%")
    local training = __control("Training points", "UICheckButtonTemplate")
    training:SetChecked(true)
    __script(training, "OnClick")
    assert_eq(BeastXPBar.text:GetText(), "15%  0 TP", "training points box did not add them")
    local loyalty = __control("Loyalty", "UICheckButtonTemplate")
    loyalty:SetChecked(true)
    __script(loyalty, "OnClick")
    assert_true(BeastXPDB.textLoyalty, "loyalty box did not turn it on")
    local happiness = __control("Happiness", "UICheckButtonTemplate")
    happiness:SetChecked(true)
    __script(happiness, "OnClick")
    assert_eq(BeastXPBar.text:GetText(), "15%  Happy  0 TP", "happiness box did not add it")

    __dropdown_pick(__control("Font", "WowStyle1DropdownTemplate"), "Arial Narrow")
    __control("Font size", "MinimalSliderWithSteppersTemplate"):SetValue(16)
    __dropdown_pick(__control("Outline", "WowStyle1DropdownTemplate"), "Thick outline")
    local path, size, flags = BeastXPBar.text:GetFont()
    assert_eq(path, "Fonts\\ARIALN.TTF")
    assert_eq(size, 16)
    assert_eq(flags, "THICKOUTLINE")
end)

test("the page's rows scroll under its header, so none spill out of the window", function()
    __boot({ pet = hunterPet() })
    open_page()
    -- The last row sits in the scroll child, which is tall enough to hold it.
    local lastRow = __control("Outline", "WowStyle1DropdownTemplate").__parent
    local content = lastRow.__parent
    local scroll = content.__parent
    assert_eq(scroll.__template, "ScrollFrameTemplate", "rows are not in a scroll frame")
    assert_eq(scroll.__parent, __settings_page(), "scroll frame not on the page")
    assert_eq(scroll.__scrollChild, content, "rows are not the scroll child")
    assert_true(scroll.ScrollBar.__hideIfUnscrollable, "scroll bar shown when nothing scrolls")
    local top = lastRow.__points[1][5]
    assert_true(content:GetHeight() >= -top + lastRow:GetHeight(), "scroll child too short for its rows")

    -- The header stays put: Defaults is on the page, not in the scroll child.
    assert_eq(__page_button("Defaults").__parent, __settings_page())
end)

test("the page's width and height boxes take an exact size", function()
    __boot({ pet = hunterPet() })
    open_page()
    local width = __control("Width", "InputBoxTemplate")
    local height = __control("Height", "InputBoxTemplate")
    assert_eq(width:GetText(), "240")
    assert_eq(height:GetText(), "18")

    width:SetFocus()
    width:SetText("312")
    __script(width, "OnEnterPressed")
    assert_false(width:HasFocus(), "Enter kept the focus")
    assert_eq(BeastXPDB.width, 312)
    assert_eq(BeastXPBar:GetWidth(), 312)
    assert_eq(__control("Width", "MinimalSliderWithSteppersTemplate"):GetValue(), 312, "slider not moved")

    -- Clicking away applies it too, and a size out of range is pulled in.
    height:SetFocus()
    height:SetText("99")
    height:ClearFocus()
    assert_eq(BeastXPDB.height, 64)
    assert_eq(BeastXPBar:GetHeight(), 64)
    assert_eq(height:GetText(), "64", "box not showing the size in use")

    -- Escape, or an empty box, puts the size in use back.
    width:SetFocus()
    width:SetText("500")
    __script(width, "OnEscapePressed")
    assert_eq(BeastXPDB.width, 312, "Escape applied the size")
    assert_eq(width:GetText(), "312")
    width:SetFocus()
    width:SetText("")
    width:ClearFocus()
    assert_eq(BeastXPDB.width, 312, "an empty box changed the size")
    assert_eq(width:GetText(), "312")

    -- The slider keeps the box current, but a number being typed is left be.
    __control("Width", "MinimalSliderWithSteppersTemplate"):SetValue(400)
    assert_eq(width:GetText(), "400", "box not following the slider")
    height:SetFocus()
    height:SetText("2")
    SlashCmdList.BEASTXP("size 14")
    assert_eq(height:GetText(), "2", "the page overwrote a number being typed")
end)

test("the page's X and Y move the bar, measured from the center of the screen", function()
    __boot({ pet = hunterPet() })
    open_page()
    local xBox = __control("X position", "InputBoxTemplate")
    local yBox = __control("Y position", "InputBoxTemplate")
    assert_eq(xBox:GetText(), "0")
    assert_eq(yBox:GetText(), "-180")

    xBox:SetFocus()
    xBox:SetText("250")
    __script(xBox, "OnEnterPressed")
    local point, relativeTo, relativePoint, x, y = BeastXPBar:GetPoint()
    assert_eq(point, "CENTER")
    assert_eq(relativeTo, UIParent)
    assert_eq(relativePoint, "CENTER")
    assert_eq(x, 250)
    assert_eq(y, -180, "X moved the bar up or down")
    assert_eq(__control("X position", "MinimalSliderWithSteppersTemplate"):GetValue(), 250, "slider not moved")

    -- A minus sign works, and the whole bar is kept on the screen: 1920 by
    -- 1080, with a 240 by 18 bar.
    yBox:SetFocus()
    yBox:SetText("-40")
    yBox:ClearFocus()
    assert_eq(BeastXPDB.y, -40)
    xBox:SetFocus()
    xBox:SetText("5000")
    xBox:ClearFocus()
    assert_eq(BeastXPDB.x, 840, "bar pushed off the right of the screen")
    assert_eq(xBox:GetText(), "840")
    __control("Y position", "MinimalSliderWithSteppersTemplate"):SetValue(-540)
    assert_eq(BeastXPDB.y, -531, "bar pushed off the bottom of the screen")
    assert_eq(yBox:GetText(), "-531")
    xBox:SetFocus()
    xBox:SetText("left")
    xBox:ClearFocus()
    assert_eq(BeastXPDB.x, 840, "a word moved the bar")
    assert_eq(xBox:GetText(), "840")

    -- A drag shows as X and Y too, whichever point the client left the bar on.
    __script(BeastXPBar, "OnDragStart")
    BeastXPBar:ClearAllPoints()
    BeastXPBar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 100, 200)
    __script(BeastXPBar, "OnDragStop")
    assert_eq(xBox:GetText(), "-740", "dragged X")
    assert_eq(yBox:GetText(), "-331", "dragged Y")

    __script(__page_button("Reset position"), "OnClick")
    assert_eq(xBox:GetText(), "0")
    assert_eq(yBox:GetText(), "-180")
end)

test("a change made elsewhere shows on the open page, without calling back", function()
    local ns = __boot({ pet = hunterPet() })
    open_page()
    local notified = 0
    local original = ns.OnSettingsChanged
    ns.OnSettingsChanged = function() notified = notified + 1; original() end

    SlashCmdList.BEASTXP("size 18")
    assert_eq(__control("Font size", "MinimalSliderWithSteppersTemplate"):GetValue(), 18)
    assert_eq(notified, 1, "refreshing the page changed a setting again")

    SlashCmdList.BEASTXP("texture solid")
    assert_eq(__dropdown_text(__control("Texture", "WowStyle1DropdownTemplate")), "Solid")

    SlashCmdList.BEASTXP("tooltip off")
    assert_false(__control("Show tooltip", "UICheckButtonTemplate"):GetChecked(), "tooltip box still ticked")
    assert_eq(BeastXPDB.showTooltip, false, "the box's refresh turned the tooltip back on")

    -- Dragging the bar's corner moves the sliders too.
    __script(BeastXPBar.grip, "OnMouseDown", "LeftButton")
    BeastXPBar:SetSize(410, 30)
    __script(BeastXPBar.grip, "OnMouseUp", "LeftButton")
    assert_eq(__control("Width", "MinimalSliderWithSteppersTemplate"):GetValue(), 410)
    assert_eq(__control("Height", "MinimalSliderWithSteppersTemplate"):GetValue(), 30)
end)

test("the preview copies the bar, with a sample pet when none is out", function()
    __boot({ db = { texturePath = "Interface\\Buttons\\WHITE8X8", width = 500, height = 40 } })
    open_page()
    local preview = __control("Preview", nil, "Frame")
    assert_eq(preview.text:GetText(), "Level 14   1290 / 2150  (60%)")
    assert_eq(preview.status:GetValue(), 1290)
    assert_eq(preview.status.__barTexture, "Interface\\Buttons\\WHITE8X8")
    assert_eq(preview:GetWidth(), 300, "preview not capped to its row")
    assert_eq(preview:GetHeight(), 30, "preview not capped to its row")

    SlashCmdList.BEASTXP("color ff0000")
    assert_color(preview.status, 1, 0, 0, "preview colour")
    SlashCmdList.BEASTXP("text percent")
    assert_eq(preview.text:GetText(), "60%")
    SlashCmdList.BEASTXP("loyalty on")
    SlashCmdList.BEASTXP("training on")
    assert_eq(preview.text:GetText(), "60%  Faithful  25 TP", "sample loyalty or training points missing")
    SlashCmdList.BEASTXP("happiness on")
    assert_eq(preview.text:GetText(), "60%  Faithful  Happy  25 TP", "sample happiness missing")

    __boot({ pet = hunterPet() })
    open_page()
    assert_eq(__control("Preview", nil, "Frame").text:GetText(), "Level 14   340 / 2150  (15%)", "real pet not shown")

    -- With a pet out, the preview shows that pet's mood.
    __boot({ pet = hunterPet({ happiness = 2 }), db = { textStyle = "percent", textHappiness = true } })
    open_page()
    assert_eq(__control("Preview", nil, "Frame").text:GetText(), "15%  Content", "real pet's mood not shown")
end)

test("Defaults takes two clicks and leaves the bar where it is", function()
    __boot({
        pet = hunterPet(),
        db = { point = "TOP", relativePoint = "TOP", x = 10, y = -50, width = 400, fontSize = 20,
            textStyle = "percent", barColor = { 1, 0, 0 }, locked = true, showTooltip = false },
    })
    open_page()
    local defaults = __page_button("Defaults")
    __script(defaults, "OnClick")
    assert_eq(defaults:GetText(), "Click again")
    assert_eq(BeastXPDB.fontSize, 20, "reset on the first click")

    -- Leaving the page puts the question away.
    __settings_page():Hide()
    assert_eq(defaults:GetText(), "Defaults")
    open_page()
    __script(defaults, "OnClick")
    assert_eq(BeastXPDB.fontSize, 20, "a click after leaving the page reset at once")

    __script(defaults, "OnClick")
    assert_eq(defaults:GetText(), "Defaults")
    assert_eq(BeastXPDB.fontSize, 11)
    assert_eq(BeastXPDB.width, 240)
    assert_eq(BeastXPDB.textStyle, "full")
    assert_eq(BeastXPDB.locked, false)
    assert_eq(BeastXPDB.showTooltip, true)
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "colour")
    assert_eq(BeastXPDB.point, "TOP", "Defaults moved the bar")
    assert_eq(BeastXPDB.y, -50)
end)

test("the page's Reset position puts the bar back", function()
    __boot({ pet = hunterPet(), db = { point = "TOP", relativePoint = "TOP", x = 10, y = -50, width = 400 } })
    open_page()
    __script(__page_button("Reset position"), "OnClick")
    assert_eq(BeastXPDB.point, nil)
    assert_eq(BeastXPBar:GetWidth(), 240)
    assert_eq(__control("Width", "MinimalSliderWithSteppersTemplate"):GetValue(), 240)
end)

test("the menu and the settings page show the version the toc names", function()
    __boot({ pet = hunterPet(), version = "v1.3.0" })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local title = __menu.children[1]
    assert_eq(title.kind, "title")
    assert_eq(title.text, "BeastXP v1.3.0", "menu title without the version")
    open_page()
    assert_true(__page_text("BeastXP"), "page title gone")
    assert_true(__page_text("v1.3.0"), "no version on the settings page")

    -- Straight from the repository the toc holds the packager's placeholder,
    -- which is not shown.
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    assert_eq(__menu.children[1].text, "BeastXP", "placeholder shown in the menu")
    open_page()
    assert_false(__page_text("@project-version@"), "placeholder shown on the page")
end)

test("without the client's settings window, /petxp says so", function()
    __boot({ pet = hunterPet(), noSettings = true })
    SlashCmdList.BEASTXP("")
    assert_true(__printed("settings page is not available"), "no explanation")
end)

--------------------------------------------------------------------------------
-- No pet, dead pet
--------------------------------------------------------------------------------

test("a bar with no pet says so even with no text, and a dead pet says it is dead", function()
    __boot({ db = { textStyle = "none" } })
    assert_eq(BeastXPBar.text:GetText(), "No pet", "an empty bar with no pet")
    __editMode(true)
    assert_eq(BeastXPBar.text:GetText(), "No pet", "an empty bar in Edit Mode")
    __editMode(false)

    __boot({ pet = hunterPet() })
    __pet.dead = true
    __fire("UNIT_HEALTH", "target")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)", "another unit's death was read")
    __fire("UNIT_HEALTH", "pet")
    assert_eq(BeastXPBar.text:GetText(), "Pet dead")
    assert_eq(BeastXPBar.status:GetValue(), 340, "the fill lost the pet's experience")
    __script(BeastXPBar, "OnEnter")
    assert_true(has_line(GameTooltip.__lines, "Dead"), "the tooltip does not say the pet is dead")

    __pet.dead = false
    __fire("UNIT_HEALTH", "pet")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   340 / 2150  (15%)", "revival not shown")
end)

test("health changes refresh nothing until the pet dies, and the rate stops while it is dead", function()
    __boot({ pet = hunterPet() })
    __advance(60)
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    -- A health tick that is not a death does not redraw the bar.
    __pet.current = 900
    __fire("UNIT_HEALTH", "pet")
    assert_eq(BeastXPBar.status:GetValue(), 840, "a health tick refreshed the bar")

    __pet.dead = true
    __fire("UNIT_HEALTH", "pet")
    __advance(3600)
    __pet.dead = false
    __fire("UNIT_HEALTH", "pet")
    __script(BeastXPBar, "OnEnter")
    assert_true(has_line(GameTooltip.__lines, "Per hour | 30,000"), "time dead counted, or the revival counted")
end)

--------------------------------------------------------------------------------
-- Color by happiness
--------------------------------------------------------------------------------

test("color by happiness is off until it is turned on, then follows the mood", function()
    __boot({ pet = hunterPet() })
    assert_eq(BeastXPDB.happyColor, false, "on for a fresh install")
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "bar colour with it off")

    SlashCmdList.BEASTXP("happycolor on")
    assert_true(__printed("colored by your pet's happiness"), "no confirmation")
    assert_color(BeastXPBar.status, 0.1, 0.7, 0.1, "happy")
    assert_color(BeastXPBar.track, 0.1, 0.7, 0.1, "happy track")

    __pet.happiness = 2
    __fire("UNIT_HAPPINESS", "pet")
    assert_color(BeastXPBar.status, 0.9, 0.75, 0.0, "content")
    __pet.happiness = 1
    __fire("UNIT_HAPPINESS", "target")
    assert_color(BeastXPBar.status, 0.9, 0.75, 0.0, "another unit's mood was read")
    __fire("UNIT_HAPPINESS", "pet")
    assert_color(BeastXPBar.status, 0.8, 0.1, 0.1, "unhappy")

    -- A mood the client does not name, or no pet, falls back to the bar colour.
    __pet.happiness = 7
    __fire("UNIT_HAPPINESS", "pet")
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "unknown mood")
    __pet = nil
    __fire("UNIT_PET", "player")
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "no pet")

    __pet = hunterPet({ happiness = 1 })
    __fire("UNIT_PET", "player")
    assert_color(BeastXPBar.status, 0.8, 0.1, 0.1, "summoned pet")
    SlashCmdList.BEASTXP("happycolor off")
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55, "turning it off kept the mood colour")
    SlashCmdList.BEASTXP("happycolor maybe")
    assert_true(__printed("use /petxp happycolor on"), "no usage for a bad word")
end)

test("a bar colour picked with color by happiness on waits until it is off", function()
    __boot({ pet = hunterPet(), db = { happyColor = true } })
    SlashCmdList.BEASTXP("color blue")
    assert_color(BeastXPBar.status, 0.1, 0.7, 0.1, "the pick replaced the mood colour")
    SlashCmdList.BEASTXP("happycolor off")
    assert_color(BeastXPBar.status, 0.0, 0.39, 0.88, "the pick was lost")
end)

test("the menu and the settings page turn color by happiness on, and the preview shows each mood", function()
    __boot({ pet = hunterPet() })
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local item = __menu_item("Bar color", "Color by happiness")
    assert_true(item, "no Color by happiness in the Bar color menu")
    __menu_click(item)
    assert_true(BeastXPDB.happyColor, "menu did not turn it on")

    open_page()
    local check = __control("Color by happiness", "UICheckButtonTemplate")
    assert_true(check:GetChecked(), "box not ticked")
    local preview = __control("Preview", nil, "Frame")
    assert_color(preview.status, 0.1, 0.7, 0.1, "preview of a happy pet")

    local moods = __control("Preview mood", "WowStyle1DropdownTemplate")
    __dropdown_pick(moods, "Unhappy")
    assert_color(preview.status, 0.8, 0.1, 0.1, "preview mood")
    assert_color(BeastXPBar.status, 0.1, 0.7, 0.1, "the preview mood reached the bar")
    SlashCmdList.BEASTXP("happiness on")
    assert_eq(preview.text:GetText(), "Level 14   340 / 2150  (15%)   Unhappy", "preview text not in the preview mood")
    __dropdown_pick(moods, "Your pet's")
    assert_color(preview.status, 0.1, 0.7, 0.1, "preview back to the pet's mood")

    check:SetChecked(false)
    __script(check, "OnClick")
    assert_false(BeastXPDB.happyColor, "box did not turn it off")
    assert_color(BeastXPBar.status, 0.58, 0.0, 0.55)
end)

--------------------------------------------------------------------------------
-- Level-up alert
--------------------------------------------------------------------------------

test("a level up plays the sound, flashes the bar and names the training points", function()
    __boot({ pet = hunterPet({ training = { 10, 5 } }) })
    assert_eq(#__sounds, 0, "an alert at login")
    __pet.level, __pet.current, __pet.max = 15, 100, 2500
    __fire("UNIT_LEVEL", "pet")
    assert_eq(__sounds[1], 888, "no level up sound")
    assert_true(BeastXPBar.flasher:IsShown(), "no flash")
    assert_false(__printed("reached level"), "the chat line did not wait for the training points")
    __pet.training = { 15, 5 }
    __advance(0.5)
    assert_true(__printed("Grimtooth has reached level 15!"), "no chat line")
    assert_true(__printed("Grimtooth has 10 training points to spend."), "no points line, or stale points")
    assert_eq(__chatColor["Grimtooth has reached level 15!"][2], 1, "not in the system message colour")
    assert_false(__printed("BeastXP: Grimtooth"), "labelled as BeastXP's")
end)

test("the flash fades in and out over a second, then stops", function()
    __boot({ pet = hunterPet() })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    local flasher, flash = BeastXPBar.flasher, BeastXPBar.flash
    assert_eq(flash.__blend, "ADD")
    __script(flasher, "OnUpdate", 0.125)
    assert_true(math.abs(flash:GetAlpha() - 0.3) < 0.001, "not fading in")
    __script(flasher, "OnUpdate", 0.125)
    assert_true(math.abs(flash:GetAlpha() - 0.6) < 0.001, "not at its peak")
    __script(flasher, "OnUpdate", 0.375)
    assert_true(math.abs(flash:GetAlpha() - 0.3) < 0.001, "not fading out")
    __script(flasher, "OnUpdate", 0.5)
    assert_eq(flash:GetAlpha(), 0)
    assert_false(flasher:IsShown(), "the flash kept running")
end)

test("the chat line leaves out training points when there are none", function()
    __boot({ pet = hunterPet({ training = { 5, 5 } }) })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __advance(1)
    assert_true(__printed("Grimtooth has reached level 15!"), "no chat line")
    assert_false(__printed("training point"), "zero training points named")
end)

test("a summon, a swap, a resummon or a login never raise a level up alert", function()
    __boot({ pet = hunterPet({ level = 20 }) })
    __pet = nil
    __fire("UNIT_PET", "player")
    __pet = hunterPet({ level = 30, name = "Claw" })
    __fire("UNIT_PET", "player")
    -- Straight from one pet to another, with no dismissal between.
    __pet = hunterPet({ level = 40, name = "Fang" })
    __fire("UNIT_PET", "player")
    -- The first pet back, a level higher than when it left.
    __pet = nil
    __fire("UNIT_PET", "player")
    __pet = hunterPet({ level = 21 })
    __fire("UNIT_PET", "player")
    __advance(1)
    assert_eq(#__sounds, 0, "a sound for a pet change")
    assert_false(__printed("reached level"), "a chat line for a pet change")
    assert_false(BeastXPBar.flasher:IsShown(), "a flash for a pet change")

    -- Pets told apart by GUID even when they share a name.
    __boot({ pet = hunterPet({ guid = "Pet-1" }) })
    __pet = hunterPet({ guid = "Pet-2", level = 30 })
    __fire("UNIT_PET", "player")
    assert_eq(#__sounds, 0, "a same-named pet swap read as a level up")
end)

test("without a GUID, a swap to a pet with the same name is not a level up", function()
    __boot({ pet = hunterPet({ level = 20 }) })
    __pet = hunterPet({ level = 25 })
    __fire("UNIT_PET", "player")
    __advance(1)
    assert_eq(#__sounds, 0, "a same-named swap read as a level up")
    assert_false(__printed("reached level"), "a chat line for the swap")

    -- The new pet's own level up is still heard.
    __advance(3)
    __pet.level = 26
    __fire("UNIT_LEVEL", "pet")
    assert_eq(#__sounds, 1, "the swapped-in pet's level up was missed")
end)

test("a GUID the client gives only some of the time does not split the pet in two", function()
    __boot({ pet = hunterPet({ guid = "Pet-1" }) })
    __pet.guid = nil
    __pet.current = 500
    __fire("UNIT_PET_EXPERIENCE", "pet")
    __pet.guid, __pet.level = "Pet-1", 15
    __fire("UNIT_LEVEL", "pet")
    assert_eq(#__sounds, 1, "a level up lost when the GUID came and went")
    -- Unreadable when the chat line is printed: the name decides.
    __pet.guid = nil
    __advance(1)
    assert_true(__printed("Grimtooth has reached level 15!"), "the line lost with the GUID")
end)

test("the level up chat line is for the pet that leveled, at the level it reached", function()
    -- Dismissed before the line is printed: no line.
    __boot({ pet = hunterPet() })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __pet = nil
    __fire("UNIT_PET", "player")
    __advance(1)
    assert_false(__printed("reached level"), "a line for a pet that is gone")

    -- Swapped for another: no line naming the new pet's points.
    __boot({ pet = hunterPet() })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __pet = hunterPet({ name = "Claw" })
    __fire("UNIT_PET", "player")
    __advance(1)
    assert_false(__printed("reached level"), "a line after a swap")

    -- Two levels inside the cooldown: one line, naming the second.
    __boot({ pet = hunterPet() })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __pet.level = 16
    __fire("UNIT_LEVEL", "pet")
    __advance(1)
    assert_true(__printed("Grimtooth has reached level 16!"), "the second level was not named")
    assert_false(__printed("reached level 15"), "a stale level named")
end)

test("level up events close together raise one alert", function()
    __boot({ pet = hunterPet() })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __pet.level = 16
    __fire("UNIT_LEVEL", "pet")
    assert_eq(#__sounds, 1, "alerts stacked")
    __advance(3)
    __pet.level = 17
    __fire("UNIT_LEVEL", "pet")
    assert_eq(#__sounds, 2, "the cooldown never ended")
end)

test("each part of the alert turns off on its own", function()
    __boot({ pet = hunterPet() })
    SlashCmdList.BEASTXP("levelalert sound off")
    assert_true(__printed("level-up sound off"), "no confirmation")
    SlashCmdList.BEASTXP("levelalert flash off")
    SlashCmdList.BEASTXP("alert chat off")
    SlashCmdList.BEASTXP("levelalert banner off")
    assert_false(BeastXPDB.alertSound or BeastXPDB.alertFlash or BeastXPDB.alertChat or BeastXPDB.alertBanner,
        "a part stayed on")
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __advance(1)
    assert_eq(#__sounds, 0, "sound played")
    assert_false(BeastXPBar.flasher:IsShown(), "flashed")
    assert_false(__printed("reached level"), "chat line printed")
    assert_false(__banner(), "banner shown")

    SlashCmdList.BEASTXP("levelalert loud on")
    assert_true(__printed("use /petxp levelalert sound, flash, chat or banner"), "no usage for a bad part")
    SlashCmdList.BEASTXP("feedalert banner on")
    assert_true(__printed("use /petxp feedalert sound, flash or chat with"), "the feed reminder took a banner")
end)

test("a locked bar still flashes, and a test alert plays every part that is on", function()
    __boot({ pet = hunterPet({ training = { 3, 0 } }), db = { locked = true } })
    SlashCmdList.BEASTXP("levelalert test")
    assert_eq(#__sounds, 1, "no test sound")
    assert_true(BeastXPBar.flasher:IsShown(), "a locked bar did not flash")
    __advance(1)
    assert_true(__printed("Grimtooth has reached level 15!"), "no test chat line")
    assert_true(__printed("Grimtooth has 3 training points to spend."), "no test points line")

    -- No pet and a locked bar: nothing to flash, and a sample pet in chat.
    __boot({ db = { locked = true } })
    SlashCmdList.BEASTXP("levelalert test")
    __advance(1)
    assert_true(__printed("Your pet has reached level 15!"), "no sample line")
    assert_true(__printed("Your pet has 5 training points to spend."), "no sample points line")
end)

test("the settings page and the menu set up the alert", function()
    __boot({ pet = hunterPet() })
    open_page()
    local sound = __control("Level-up sound", "UICheckButtonTemplate")
    assert_true(sound:GetChecked(), "sound off for a fresh install")
    sound:SetChecked(false)
    __script(sound, "OnClick")
    assert_false(BeastXPDB.alertSound, "the box did not turn the sound off")
    assert_true(__control("Level-up flash", "UICheckButtonTemplate"):GetChecked())
    assert_true(__control("Level-up message", "UICheckButtonTemplate"):GetChecked())

    __script(__page_button("Test alert"), "OnClick")
    assert_eq(#__sounds, 0, "the test played a sound that is off")
    assert_true(__control("Preview", nil, "Frame").flasher:IsShown(), "the preview did not flash")

    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local chat = __menu_item("Level-up alert", "Chat message")
    assert_true(chat, "no Level-up alert menu")
    __menu_click(chat)
    assert_false(BeastXPDB.alertChat, "the menu did not turn the chat line off")
    assert_false(__control("Level-up message", "UICheckButtonTemplate"):GetChecked(), "page not in step")
end)

test("a level up shows a banner with the pet's name, its new level and its training points", function()
    __boot({ pet = hunterPet({ training = { 12, 5 } }) })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    assert_false(__banner(), "the banner did not wait for the training points")
    __advance(0.5)
    local banner = __banner()
    assert_true(banner, "no banner")
    assert_eq(banner.name:GetText(), "Grimtooth has reached")
    assert_eq(banner.level:GetText(), "Level 15")
    assert_eq(banner.points:GetText(), "7 training points to spend")
    assert_eq(banner.lines[1].__atlas, "levelup-bar-gold", "not the game's level-up art")
    assert_false(banner:IsMouseEnabled(), "the banner blocks clicks")

    -- The lines grow out over half a second, the text follows, and the whole
    -- fades over the last second.
    assert_eq(banner.level:GetAlpha(), 0, "text shown before the lines")
    __script(banner, "OnUpdate", 0.25)
    assert_true(math.abs(banner.lines[1]:GetWidth() - 209) < 0.001, "the lines are not growing")
    __script(banner, "OnUpdate", 0.75)
    assert_eq(banner.lines[2]:GetWidth(), 418)
    assert_eq(banner.level:GetAlpha(), 1, "the text did not come in")
    assert_eq(banner:GetAlpha(), 1)
    __script(banner, "OnUpdate", 3)
    assert_true(math.abs(banner:GetAlpha() - 0.5) < 0.001, "not fading out")
    __script(banner, "OnUpdate", 0.5)
    assert_false(banner:IsShown(), "the banner stayed")
end)

test("the banner leaves out training points when there are none, and can be turned off", function()
    __boot({ pet = hunterPet({ training = { 5, 5 } }) })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __advance(1)
    assert_eq(__banner().points:GetText(), "", "zero training points named")

    __boot({ pet = hunterPet(), db = { alertBanner = false } })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __advance(1)
    assert_false(__banner(), "a banner that is off")
    assert_true(__printed("Grimtooth has reached level 15!"), "the chat line went with the banner")

    -- The banner alone still waits and shows, with the chat line off.
    __boot({ pet = hunterPet(), db = { alertChat = false } })
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __advance(1)
    assert_true(__banner(), "no banner without the chat line")
    assert_false(__printed("reached level"), "a chat line that is off")
end)

test("the banner is drawn in plain colours on a client without the level-up art", function()
    __boot({ pet = hunterPet() })
    __atlases = {}
    SlashCmdList.BEASTXP("levelalert test")
    __advance(1)
    local banner = __banner()
    assert_true(banner, "no banner")
    assert_eq(banner.lines[1].__atlas, nil, "art the client does not have")
    assert_true(banner.lines[1].__color, "no plain line")
end)

test("the banner has its own switch on the settings page, in the menu and as a command", function()
    __boot({ pet = hunterPet() })
    open_page()
    local box = __control("Level-up banner", "UICheckButtonTemplate")
    assert_true(box:GetChecked(), "banner off for a fresh install")
    box:SetChecked(false)
    __script(box, "OnClick")
    assert_false(BeastXPDB.alertBanner, "the box did not turn the banner off")

    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local item = __menu_item("Level-up alert", "Banner")
    assert_true(item, "no Banner in the Level-up alert menu")
    assert_false(__menu_item("Feed reminder", "Banner"), "a Banner in the Feed reminder menu")
    __menu_click(item)
    assert_true(BeastXPDB.alertBanner, "the menu did not turn the banner on")
    assert_true(box:GetChecked(), "page not in step with the menu")

    SlashCmdList.BEASTXP("levelalert banner off")
    assert_true(__printed("level-up banner off"), "no confirmation")
    assert_false(box:GetChecked(), "page not in step with the command")

    -- Settings saved before the banner existed turn it on.
    __boot({ pet = hunterPet(), db = { alertChat = false } })
    assert_eq(BeastXPDB.alertBanner, true, "an upgrade left the banner unset")
end)

--------------------------------------------------------------------------------
-- Feed reminder
--------------------------------------------------------------------------------

-- The feed reminder is off for a fresh install; these tests turn it on.
local function FEED_ON()
    return { feedSound = true, feedFlash = true, feedChat = true }
end

test("the feed reminder is off for a fresh install", function()
    __boot({ pet = hunterPet() })
    assert_false(BeastXPDB.feedSound or BeastXPDB.feedFlash or BeastXPDB.feedChat, "a part on")
    __pet.happiness = 2
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(#__sounds, 0, "a sound")
    assert_false(BeastXPBar.flasher:IsShown(), "a flash")
    assert_false(__printed("is now"), "a chat line")
    open_page()
    assert_false(__control("Feed sound", "UICheckButtonTemplate"):GetChecked(), "page shows it on")
    SlashCmdList.BEASTXP("feedalert sound on")
    assert_true(BeastXPDB.feedSound, "the command did not turn it on")
end)

test("a drop in happiness plays the feed reminder, in the new mood's colour", function()
    __boot({ pet = hunterPet(), db = FEED_ON() })
    __pet.happiness = 2
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(__sounds[1], 3081, "no feed sound")
    assert_true(BeastXPBar.flasher:IsShown(), "no flash")
    assert_color(BeastXPBar.flash, 0.9, 0.75, 0.0, "flash not in the content colour")
    assert_true(__printed("Grimtooth is now Content. Feed it to keep it Happy."), "no chat line")

    __advance(3)
    __pet.happiness = 1
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(#__sounds, 2, "no reminder for unhappy")
    assert_color(BeastXPBar.flash, 0.8, 0.1, 0.1, "flash not in the unhappy colour")
    assert_true(__printed("Grimtooth is now Unhappy. Feed it soon, or it will lose loyalty."), "no unhappy line")

    -- Feeding it back up says nothing.
    __advance(3)
    __pet.happiness = 3
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(#__sounds, 2, "a reminder for a happier pet")

    -- The level up flash is white again after a coloured one.
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    assert_color(BeastXPBar.flash, 1, 1, 1, "level up flash kept the mood colour")
end)

test("a summon, a swap, a login, a revival or an unknown mood never raise a feed reminder", function()
    __boot({ pet = hunterPet({ happiness = 1 }), db = FEED_ON() })
    __pet = nil
    __fire("UNIT_PET", "player")
    __pet = hunterPet({ name = "Claw", happiness = 3 })
    __fire("UNIT_PET", "player")
    __pet = hunterPet({ name = "Fang", happiness = 1 })
    __fire("UNIT_PET", "player")

    -- Dying and coming back unhappy.
    __pet.happiness = 3
    __fire("UNIT_HAPPINESS", "pet")
    __pet.dead = true
    __fire("UNIT_HEALTH", "pet")
    __pet.dead, __pet.happiness = false, 1
    __fire("UNIT_HEALTH", "pet")

    assert_eq(#__sounds, 0, "a reminder without a drop")
    assert_false(__printed("is now"), "a chat line without a drop")
end)

test("a mood the client does not report keeps the last one, so a drop across it still reminds", function()
    __boot({ pet = hunterPet({ happiness = 3 }), db = FEED_ON() })
    __pet.happiness = __secret()
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(#__sounds, 0, "a reminder for an unknown mood")
    __pet.happiness = 2
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(#__sounds, 1, "the unknown mood replaced the last one")

    -- A summon with an unknown mood, then a known one: only a baseline.
    __boot({ pet = hunterPet({ happiness = __secret() }), db = FEED_ON() })
    __pet.happiness = 1
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(#__sounds, 0, "the first known mood after a summon was taken for a drop")
end)

test("each part of the feed reminder turns off, and tests come from the menu, the page and the command", function()
    __boot({ pet = hunterPet(), db = FEED_ON() })
    SlashCmdList.BEASTXP("feedalert sound off")
    assert_true(__printed("feed reminder sound off"), "no confirmation")
    SlashCmdList.BEASTXP("feed chat off")
    __pet.happiness = 2
    __fire("UNIT_HAPPINESS", "pet")
    assert_eq(#__sounds, 0, "sound played while off")
    assert_true(BeastXPBar.flasher:IsShown(), "flash off too")
    assert_false(__printed("is now"), "chat line while off")
    SlashCmdList.BEASTXP("feedalert loud on")
    assert_true(__printed("use /petxp feedalert sound"), "no usage for a bad part")

    __boot({ pet = hunterPet({ happiness = 1 }), db = FEED_ON() })
    SlashCmdList.BEASTXP("feedalert test")
    assert_true(__printed("Grimtooth is now Unhappy."), "the test did not use the pet's mood")
    __script(BeastXPBar, "OnMouseUp", "RightButton")
    local item = __menu_item("Feed reminder", "Flash")
    assert_true(item, "no Feed reminder menu")
    __menu_click(item)
    assert_false(BeastXPDB.feedFlash, "the menu did not turn the flash off")
    __menu_click(__menu_item("Feed reminder", "Test reminder"))
    assert_eq(#__sounds, 2, "the menu's test did not play")

    __boot({ db = FEED_ON() })
    open_page()
    assert_true(__control("Feed sound", "UICheckButtonTemplate"):GetChecked(), "the saved feed sound not shown")
    __script(__page_button("Test reminder"), "OnClick")
    assert_true(__printed("Your pet is now Content."), "no sample reminder")
    local preview = __control("Preview", nil, "Frame")
    assert_true(preview.flasher:IsShown(), "the preview did not flash")
    assert_color(preview.flash, 0.9, 0.75, 0.0, "the preview flash not in the content colour")
end)

--------------------------------------------------------------------------------
-- Fade
--------------------------------------------------------------------------------

test("the bar fades out of combat, and comes back in combat, under the mouse, for a flash and in Edit Mode", function()
    __boot({ pet = hunterPet() })
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded for a fresh install")
    assert_false(__registered("PLAYER_REGEN_DISABLED"), "watching combat with fading off")

    SlashCmdList.BEASTXP("fade on")
    assert_true(__printed("the bar fades to 40% out of combat"), "no confirmation")
    assert_eq(BeastXPBar:GetAlpha(), 0.4)

    __inCombat = true
    __fire("PLAYER_REGEN_DISABLED")
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded in combat")
    __inCombat = false
    __fire("PLAYER_REGEN_ENABLED")
    assert_eq(BeastXPBar:GetAlpha(), 0.4, "not faded after combat")

    __script(BeastXPBar, "OnEnter")
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded under the mouse")
    __script(BeastXPBar, "OnLeave")
    __script(BeastXPBar.grip, "OnEnter")
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded under the mouse on the grip")
    __script(BeastXPBar.grip, "OnLeave")
    assert_eq(BeastXPBar:GetAlpha(), 0.4)

    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    assert_eq(BeastXPBar:GetAlpha(), 1, "the flash played faded")
    __script(BeastXPBar.flasher, "OnUpdate", 1.5)
    assert_eq(BeastXPBar:GetAlpha(), 0.4, "not faded again after the flash")

    __editMode(true)
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded in Edit Mode")
    __editMode(false)
    assert_eq(BeastXPBar:GetAlpha(), 0.4)

    SlashCmdList.BEASTXP("fade 15")
    assert_eq(BeastXPBar:GetAlpha(), 0.15)
    SlashCmdList.BEASTXP("fade 250")
    assert_eq(BeastXPDB.fadeOpacity, 100, "opacity not capped")
    SlashCmdList.BEASTXP("fade dim")
    assert_true(__printed("use /petxp fade on or off"), "no usage for a bad word")

    SlashCmdList.BEASTXP("fade off")
    assert_eq(BeastXPBar:GetAlpha(), 1)
    assert_false(__registered("PLAYER_REGEN_DISABLED"), "still watching combat with fading off")
end)

test("a login in combat starts unfaded, and the settings page sets the fade", function()
    __boot({ pet = hunterPet(), db = { fadeOutOfCombat = true, fadeOpacity = "dim" }, login = false })
    __inCombat = true
    __fire("PLAYER_LOGIN")
    assert_eq(BeastXPDB.fadeOpacity, 40, "a broken opacity kept")
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded in combat at login")
    __inCombat = false
    __fire("PLAYER_REGEN_ENABLED")
    assert_eq(BeastXPBar:GetAlpha(), 0.4, "not faded once combat ended")

    __boot({ pet = hunterPet() })
    open_page()
    local fade = __control("Fade out of combat", "UICheckButtonTemplate")
    fade:SetChecked(true)
    __script(fade, "OnClick")
    assert_true(BeastXPDB.fadeOutOfCombat, "the box did not turn fading on")
    __control("Faded opacity", "MinimalSliderWithSteppersTemplate"):SetValue(25)
    assert_eq(BeastXPDB.fadeOpacity, 25)
    assert_eq(BeastXPBar:GetAlpha(), 0.25)

    __script(__page_button("Defaults"), "OnClick")
    __script(__page_button("Click again"), "OnClick")
    assert_eq(BeastXPBar:GetAlpha(), 1, "Defaults left the bar faded")
    assert_false(__registered("PLAYER_REGEN_DISABLED"), "Defaults left combat watched")
end)

test("a bar hidden under the mouse or mid-flash comes back faded, with no flash", function()
    __boot({ pet = hunterPet(), db = { locked = true, fadeOutOfCombat = true } })
    __script(BeastXPBar, "OnEnter")
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __script(BeastXPBar.flasher, "OnUpdate", 0.2)
    -- Dismissed with the mouse on it, mid-flash; the bar hides and hears no
    -- OnLeave.
    __pet = nil
    __fire("UNIT_PET", "player")
    assert_false(BeastXPBar:IsShown(), "a locked bar shown with no pet")
    __pet = hunterPet({ level = 15 })
    __fire("UNIT_PET", "player")
    assert_false(BeastXPBar.flasher:IsShown(), "the old flash played on at the summon")
    assert_eq(BeastXPBar.flash:GetAlpha(), 0)
    assert_eq(BeastXPBar:GetAlpha(), 0.4, "the bar came back unfaded")
end)

test("a bar being dragged or resized is not faded", function()
    __boot({ pet = hunterPet(), db = { fadeOutOfCombat = true } })
    assert_eq(BeastXPBar:GetAlpha(), 0.4)
    __script(BeastXPBar, "OnDragStart")
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded while dragged")
    __script(BeastXPBar, "OnDragStop")
    assert_eq(BeastXPBar:GetAlpha(), 0.4, "not faded after the drag")
    __script(BeastXPBar.grip, "OnMouseDown", "LeftButton")
    assert_eq(BeastXPBar:GetAlpha(), 1, "faded while resized")
    __script(BeastXPBar.grip, "OnMouseUp", "LeftButton")
    assert_eq(BeastXPBar:GetAlpha(), 0.4)
end)

test("UNIT_HEALTH is asked for the pet alone", function()
    __boot({ pet = hunterPet() })
    local units = __registeredUnits("UNIT_HEALTH")
    assert_true(units and units.pet, "UNIT_HEALTH registered for every unit")
    __pet.dead = true
    __fire("UNIT_HEALTH", "pet")
    assert_eq(BeastXPBar.text:GetText(), "Pet dead", "the pet's own health no longer heard")
end)

--------------------------------------------------------------------------------
-- Experience rate
--------------------------------------------------------------------------------

local function tooltip()
    __script(BeastXPBar, "OnEnter")
    return GameTooltip.__lines
end

test("the tooltip gathers for a minute, then shows the rate and the time to level", function()
    __boot({ pet = hunterPet() })
    assert_true(has_line(tooltip(), "Gathering experience rate..."), "no gathering line")

    -- Half a minute and a gain: still gathering.
    __advance(30)
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(tooltip(), "Gathering experience rate..."), "guessed after 30 seconds")

    -- A minute and 500 gained: 30,000 an hour, 1310 left takes 2.6 minutes.
    __advance(30)
    local lines = tooltip()
    assert_true(has_line(lines, "Per hour | 30,000"), "no rate")
    assert_true(has_line(lines, "Time to level | 3m"), "no time to level")

    -- Across a level: the 1310 left of level 14, then 190 into level 15.
    __advance(60)
    __pet.level, __pet.current, __pet.max = 15, 190, 2500
    __fire("UNIT_LEVEL", "pet")
    lines = tooltip()
    assert_true(has_line(lines, "Per hour | 60,000"), "a level up was not counted right")
    assert_true(has_line(lines, "Time to level | 3m"), "time to level not from the new level")
end)

test("a level up counts the same whichever the game reports first, the level or the experience", function()
    -- The level first, while the experience still reads as the old level's.
    __boot({ pet = hunterPet({ current = 2000 }) })
    __advance(60)
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __pet.current, __pet.max = 100, 2500
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(tooltip(), "Per hour | 15,000"), "level first: not 250 gained")

    -- The experience first, dropping on the old level.
    __boot({ pet = hunterPet({ current = 2000 }) })
    __advance(60)
    __pet.current, __pet.max = 100, 2500
    __fire("UNIT_PET_EXPERIENCE", "pet")
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    assert_true(has_line(tooltip(), "Per hour | 15,000"), "experience first: not 250 gained")
    assert_eq(#__sounds, 1, "one alert for the level")
end)

test("the old level's experience read again after the level up is not counted twice", function()
    __boot({ pet = hunterPet({ current = 2000 }) })
    __advance(60)
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    -- Other events read the stale 2000 / 2150 again before the new
    -- experience arrives.
    __fire("UNIT_PET_TRAINING_POINTS", "pet")
    __fire("PLAYER_XP_UPDATE")
    __pet.current, __pet.max = 100, 2500
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(tooltip(), "Per hour | 15,000"), "the stale reading counted again")
end)

test("an old level's reading that moves after the level up is not counted, nor stops the count", function()
    __boot({ pet = hunterPet({ current = 2000 }) })
    __advance(60)
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    -- The old level's experience, read again having moved.
    __pet.current = 2100
    __fire("UNIT_HAPPINESS", "pet")
    __pet.current, __pet.max = 100, 2500
    __fire("UNIT_PET_EXPERIENCE", "pet")
    __pet.current = 400
    __fire("UNIT_PET_EXPERIENCE", "pet")
    -- 150 to finish level 14, 100 into level 15, then 300 more.
    assert_true(has_line(tooltip(), "Per hour | 33,000"), "not 550 gained")
end)

test("UNIT_PET between an experience-first reading and its level counts no extra", function()
    __boot({ pet = hunterPet() })
    __advance(60)
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    __pet.current, __pet.max = 100, 2500
    __fire("UNIT_PET_EXPERIENCE", "pet")
    -- The game says the pet changed, though it has not.
    __fire("UNIT_PET", "player")
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    __pet.current = 400
    __fire("UNIT_PET_EXPERIENCE", "pet")
    -- 500 before, 300 after; the level between them is unknown, and is not
    -- counted as the 2400 left of a level 15 read as level 14.
    assert_true(has_line(tooltip(), "Per hour | 48,000"), "not 800 gained")
end)

test("an experience-first level up with more experience than before still counts in full", function()
    -- 100 / 1000, then 150 / 1100 on the new level before the level arrives:
    -- 900 to finish the old level and 150 into the new.
    __boot({ pet = hunterPet({ current = 100, max = 1000 }) })
    __advance(60)
    __pet.current, __pet.max = 150, 1100
    __fire("UNIT_PET_EXPERIENCE", "pet")
    __pet.level = 15
    __fire("UNIT_LEVEL", "pet")
    assert_true(has_line(tooltip(), "Per hour | 63,000"), "not 1050 gained")
end)

test("experience the client cannot read yet is no baseline", function()
    __boot({ pet = hunterPet({ current = 0, max = 0 }) })
    __advance(60)
    __pet.current, __pet.max = 340, 2150
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(tooltip(), "Gathering experience rate..."), "the first readable experience counted as gained")
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(tooltip(), "Per hour | 30,000"), "gains after the baseline not counted")
end)

test("a pet back under a new GUID keeps its rate, and one that died mid-fight levels as usual", function()
    __boot({ pet = hunterPet({ guid = "Pet-1" }) })
    __advance(60)
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    __pet = nil
    __fire("UNIT_PET", "player")
    __pet = hunterPet({ guid = "Pet-2", current = 840 })
    __fire("UNIT_PET", "player")
    assert_true(has_line(tooltip(), "Per hour | 30,000"), "a resummon under a new GUID started over")

    __pet.dead = true
    __fire("UNIT_HEALTH", "pet")
    __advance(60)
    __pet.dead = false
    __fire("UNIT_HEALTH", "pet")
    __advance(60)
    __pet.level, __pet.current, __pet.max = 15, 190, 2500
    __fire("UNIT_LEVEL", "pet")
    assert_eq(#__sounds, 1, "no alert for the revived pet's level up")
    -- 500 gained, then 1310 and 190 across the level, in two minutes out;
    -- the minute dead does not count.
    assert_true(has_line(tooltip(), "Per hour | 60,000"), "the death's time or the level not counted right")
end)

test("a drop, a resummon or a dismissal never count, and a different pet starts over", function()
    __boot({ pet = hunterPet() })
    __advance(60)
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(tooltip(), "Per hour | 30,000"))

    -- Away for an hour: the clock stops, and nothing counts on the way back.
    __pet = nil
    __fire("UNIT_PET", "player")
    __advance(3600)
    __pet = hunterPet({ current = 900 })
    __fire("UNIT_PET", "player")
    assert_true(has_line(tooltip(), "Per hour | 30,000"), "time away or the resummon counted")

    -- A drop in experience on the same level counts nothing.
    __pet.current = 100
    __fire("UNIT_PET_EXPERIENCE", "pet")
    assert_true(has_line(tooltip(), "Per hour | 30,000"), "a drop counted")

    __pet = hunterPet({ name = "Claw", current = 1000 })
    __fire("UNIT_PET", "player")
    assert_true(has_line(tooltip(), "Gathering experience rate..."), "another pet kept the rate")
end)

test("the rate can be turned off and started over, and is left out at the level cap", function()
    __boot({ pet = hunterPet() })
    __advance(60)
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    SlashCmdList.BEASTXP("session")
    assert_true(__printed("30,000 experience per hour, level in 3m."), "no session report")

    SlashCmdList.BEASTXP("session reset")
    assert_true(__printed("experience rate started over"), "no confirmation")
    assert_true(has_line(tooltip(), "Gathering experience rate..."), "the reset kept the rate")
    SlashCmdList.BEASTXP("session")
    assert_true(__printed("still gathering"), "no gathering report")

    SlashCmdList.BEASTXP("rate off")
    for _, line in ipairs(tooltip()) do
        assert_false(line:find("Per hour", 1, true) or line:find("Gathering", 1, true), "rate shown while off: " .. line)
    end

    SlashCmdList.BEASTXP("rate on")
    __pet.level, __pet.current, __pet.max = 60, 0, 0
    __fire("UNIT_LEVEL", "pet")
    for _, line in ipairs(tooltip()) do
        assert_false(line:find("Per hour", 1, true) or line:find("Gathering", 1, true), "rate shown at the cap: " .. line)
    end
end)

test("the settings page turns the rate off and starts the session over", function()
    __boot({ pet = hunterPet() })
    __advance(60)
    __pet.current = 840
    __fire("UNIT_PET_EXPERIENCE", "pet")
    open_page()
    local rate = __control("Experience rate", "UICheckButtonTemplate")
    assert_true(rate:GetChecked(), "rate off for a fresh install")
    __script(__page_button("Reset session"), "OnClick")
    assert_true(has_line(tooltip(), "Gathering experience rate..."), "the button kept the rate")
    rate:SetChecked(false)
    __script(rate, "OnClick")
    assert_false(BeastXPDB.tooltipRate, "the box did not turn the rate off")
end)

test("an upgrade from 1.3.0 keeps its settings and takes the new defaults", function()
    __boot({ pet = hunterPet(), db = { locked = true, textHappiness = true, fontSize = 14, alertChat = "yes" } })
    assert_eq(BeastXPDB.locked, true)
    assert_eq(BeastXPDB.fontSize, 14)
    assert_eq(BeastXPDB.tooltipRate, true)
    assert_eq(BeastXPDB.happyColor, false)
    assert_eq(BeastXPDB.alertSound, true)
    assert_eq(BeastXPDB.alertChat, true, "a broken value kept")
end)

--------------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------------

test("slash commands change the same settings", function()
    __boot({ pet = hunterPet(), libSharedMedia = true })
    SlashCmdList.BEASTXP("size 14")
    assert_eq(BeastXPDB.fontSize, 14)
    SlashCmdList.BEASTXP("size 99")
    assert_eq(BeastXPDB.fontSize, 32, "size not capped")
    SlashCmdList.BEASTXP("size big")
    assert_eq(BeastXPDB.fontSize, 32)
    assert_true(__printed("give a size from 6 to 32"), "no usage for a bad size")

    SlashCmdList.BEASTXP("font arial")
    assert_eq(BeastXPDB.fontPath, "Fonts\\ARIALN.TTF")
    SlashCmdList.BEASTXP("font comic")
    assert_eq(BeastXPDB.fontPath, "Fonts\\ARIALN.TTF")
    assert_true(__printed("no font by that name"), "no message for a bad font")
    SlashCmdList.BEASTXP("font nimrod")
    assert_eq(BeastXPDB.fontPath, "Fonts\\NIM_____.ttf", "LibSharedMedia font not found by name")

    SlashCmdList.BEASTXP("texture solid")
    assert_eq(BeastXPDB.texturePath, "Interface\\Buttons\\WHITE8X8")
    SlashCmdList.BEASTXP("texture skills")
    assert_eq(BeastXPDB.texturePath, "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
    SlashCmdList.BEASTXP("texture blizzard")
    assert_eq(BeastXPDB.texturePath, "Interface\\TargetingFrame\\UI-StatusBar", "exact name did not win")
    SlashCmdList.BEASTXP("texture plaid")
    assert_true(__printed("no texture by that name"), "no message for a bad texture")

    SlashCmdList.BEASTXP("outline thick")
    assert_eq(BeastXPDB.outline, "THICKOUTLINE")
    SlashCmdList.BEASTXP("outline none")
    assert_eq(BeastXPDB.outline, "")
    SlashCmdList.BEASTXP("outline glow")
    assert_true(__printed("use none, outline or thick"), "no usage for a bad outline")

    SlashCmdList.BEASTXP("position 120 -60")
    assert_eq(BeastXPDB.point, "CENTER")
    assert_eq(BeastXPDB.x, 120)
    assert_eq(BeastXPDB.y, -60)
    assert_true(__printed("bar moved to 120, -60"), "no confirmation")
    SlashCmdList.BEASTXP("position here")
    assert_true(__printed("the bar is at 120, -60"), "no usage for a bad position")

    SlashCmdList.BEASTXP("width 300")
    assert_eq(BeastXPBar:GetWidth(), 300)
    SlashCmdList.BEASTXP("height 24")
    assert_eq(BeastXPBar:GetHeight(), 24)
    assert_eq(BeastXPBar:GetWidth(), 300, "height changed the width")
    assert_true(__printed("bar size set to 300 x 24"), "no confirmation")
    SlashCmdList.BEASTXP("height 200")
    assert_eq(BeastXPDB.height, 64, "height not capped")
    SlashCmdList.BEASTXP("width 5000")
    assert_eq(BeastXPDB.width, 1880, "width not kept on screen")
    SlashCmdList.BEASTXP("width wide")
    assert_eq(BeastXPDB.width, 1880)
    assert_true(__printed("give a width from 80 to 1880"), "no usage for a bad width")
    SlashCmdList.BEASTXP("height")
    assert_true(__printed("give a height from 6 to 64"), "no usage for a missing height")

    SlashCmdList.BEASTXP("  LOCK  ")
    assert_true(BeastXPDB.locked, "mixed case lock ignored")

    SlashCmdList.BEASTXP("help")
    assert_true(__printed("/petxp unlock"), "no help")
    assert_true(__printed("open the settings page"), "help does not mention the settings page")
    assert_true(__printed("/petxp happiness on | off"), "help does not mention happiness")
end)

test("the slash command answers to /beastxp and /petxp", function()
    __boot({ pet = hunterPet() })
    assert_eq(SLASH_BEASTXP1, "/beastxp")
    assert_eq(SLASH_BEASTXP2, "/petxp")
    assert_eq(type(SlashCmdList.BEASTXP), "function")
end)

test("broken saved settings fall back to the defaults", function()
    __boot({
        pet = hunterPet(),
        db = { point = 5, x = "a", width = "wide", fontSize = 500, outline = "GLOW", locked = "yes", fontPath = 7,
            texturePath = false, showTooltip = "no" },
    })
    assert_eq(BeastXPDB.showTooltip, true)
    assert_eq(BeastXPDB.texturePath, "Interface\\TargetingFrame\\UI-StatusBar")
    assert_eq(BeastXPDB.point, nil)
    assert_eq(BeastXPDB.width, 240)
    assert_eq(BeastXPDB.fontSize, 32)
    assert_eq(BeastXPDB.outline, "")
    assert_eq(BeastXPDB.locked, false)
    assert_eq(BeastXPDB.fontPath, "Fonts\\FRIZQT__.TTF")
    local point, _, _, x, y = BeastXPBar:GetPoint()
    assert_eq(point, "CENTER")
    assert_eq(y, -180)
end)

test("a saved point without a relative point anchors to the same point", function()
    __boot({ pet = hunterPet(), db = { point = "TOP", x = 0, y = -100 } })
    local point, _, relativePoint = BeastXPBar:GetPoint()
    assert_eq(point, "TOP")
    assert_eq(relativePoint, "TOP")

    -- An anchor the client has no such point for is not passed on to it.
    __boot({ pet = hunterPet(), db = { point = "TOP", relativePoint = "NOWHERE", x = 0, y = -100 } })
    assert_eq(select(3, BeastXPBar:GetPoint()), "TOP", "an unknown relative point kept")
    __boot({ pet = hunterPet(), db = { point = "MIDDLE", x = 0, y = -100 } })
    assert_eq(BeastXPDB.point, nil, "an unknown point kept")
    assert_eq(BeastXPBar:GetPoint(), "CENTER")
end)

test("a slash command before login does nothing", function()
    __boot({ login = false })
    SlashCmdList.BEASTXP("lock")
    assert_eq(BeastXPDB, nil)
end)

test("a non-hunter is told why there is no bar", function()
    __boot({ class = "WARRIOR" })
    SlashCmdList.BEASTXP("unlock")
    assert_true(__printed("only hunter pets earn experience"), "no explanation")
    assert_eq(BeastXPBar, nil)
end)

--------------------------------------------------------------------------------
-- Safety
--------------------------------------------------------------------------------

test("secret values from the game never raise an error", function()
    __boot({ pet = { current = __secret(), max = __secret(), level = __secret(), name = __secret(),
        loyalty = __secret(), loyaltyRate = __secret(), happiness = __secret(),
        training = { __secret(), __secret() } },
        db = { textLoyalty = true, textHappiness = true, textTraining = true } })
    assert_eq(BeastXPBar.text:GetText(), "Pet")
    __script(BeastXPBar, "OnEnter")
    assert_true(has_line(GameTooltip.__lines, "Your pet"), "secret name shown")
    for _, line in ipairs(GameTooltip.__lines) do
        assert_false(line:find("Loyalty", 1, true) or line:find("Happiness", 1, true)
            or line:find("Training", 1, true), "secret shown: " .. line)
    end
    __fire("UNIT_PET", __secret())
    __fire("UNIT_LEVEL", __secret())

    __boot({ class = __secret(), pet = hunterPet() })
    assert_eq(BeastXPBar, nil, "a secret class was read as a hunter")
end)

test("a pet event the client does not have does not stop the others", function()
    __boot({ pet = hunterPet(), missingEvents = { "UNIT_PET_EXPERIENCE" } })
    assert_true(BeastXPBar:IsShown(), "bar not shown")
    assert_true(__registered("UNIT_PET"), "UNIT_PET not registered")
    assert_true(__registered("PLAYER_XP_UPDATE"), "PLAYER_XP_UPDATE not registered")
    __pet.current = 500
    __fire("PLAYER_XP_UPDATE")
    assert_eq(BeastXPBar.text:GetText(), "Level 14   500 / 2150  (23%)")
end)

test("a client without the pet experience API stays off", function()
    local saved = GetPetExperience
    GetPetExperience = nil
    local ok, err = pcall(__boot, { pet = hunterPet() })
    GetPetExperience = saved
    assert_true(ok, tostring(err))
    assert_eq(BeastXPBar, nil)
    assert_true(__printed("reports no pet experience"), "no explanation")
end)

test("the gate leaves the addon inert on another client", function()
    local saved = { locked = true, fontSize = 99 }
    local ns = __boot({ interface = 11507, db = saved, pet = hunterPet() })
    assert_eq(ns.Allowed, false)
    assert_eq(BeastXPDB, saved, "saved table replaced")
    assert_eq(saved.fontSize, 99, "saved settings rewritten")
    assert_eq(BeastXPBar, nil)
    assert_eq(SlashCmdList.BEASTXP, nil, "slash command registered")
    assert_eq(__frame_count(), 2, "frames created beyond UIParent and GameTooltip")
    assert_true(__printed("disabled on this client"), "no message")
end)

test("the gate fails open when the interface cannot be read", function()
    local ns = __boot({ interface = "unknown", pet = hunterPet() })
    assert_eq(ns.Allowed, true)
    assert_true(BeastXPBar and BeastXPBar:IsShown(), "bar not shown")
end)

--------------------------------------------------------------------------------

__print(("\n%d passed, %d failed"):format(passed, failed))
__exit_code = failed == 0 and 0 or 1
