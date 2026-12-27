-- Cat Cursor: transparent click-through overlay (leaves dashboard window normal).
o.window({ class = "^Cat-cursor$", float = true }, {
  decorate = false,
  no_blur = true,
  no_shadow = true,
  no_anim = true,
  no_focus = true,
  no_initial_focus = true,
  no_dim = true,
  border_size = 0,
  rounding = 0,
  pin = true,
})

-- Cat Cursor: non-consuming mouse button & scroll observer for Wayland reactions.
do
  local runtime = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
  local state_path = runtime .. "/cat-cursor-input.state"
  local buttons = 0
  local wheel_seq = 0
  local wheel_dx = 0
  local wheel_dy = 0

  local function flush_cat_input()
    local f = io.open(state_path, "w")
    if f then
      f:write(string.format("%d %d %d %d\n", buttons, wheel_seq, wheel_dx, wheel_dy))
      f:close()
    end
  end

  local pass = { non_consuming = true, ignore_mods = true, transparent = true }
  local pass_rel = { release = true, non_consuming = true, ignore_mods = true, transparent = true }

  local function bind_btn(code, bit)
    hl.bind(code, function()
      if (buttons % (bit * 2)) < bit then
        buttons = buttons + bit
      end
      flush_cat_input()
    end, pass)
    hl.bind(code, function()
      if (buttons % (bit * 2)) >= bit then
        buttons = buttons - bit
      end
      flush_cat_input()
    end, pass_rel)
  end

  bind_btn("mouse:272", 1) -- left
  bind_btn("mouse:274", 2) -- middle
  bind_btn("mouse:273", 4) -- right

  local function bind_wheel(name, dx, dy)
    hl.bind(name, function()
      wheel_seq = wheel_seq + 1
      wheel_dx = dx
      wheel_dy = dy
      flush_cat_input()
    end, pass)
  end

  bind_wheel("mouse_up", 0, -100)
  bind_wheel("mouse_down", 0, 100)
  bind_wheel("mouse_left", -100, 0)
  bind_wheel("mouse_right", 100, 0)
end
