return {
  -- Calm, smooth UI motion using snacks.nvim (already in LazyVim).
  {
    "folke/snacks.nvim",
    opts = {
      animate = {
        duration = 16,
        fps = 60,
        easing = "outQuad",
      },
      scroll = {
        enabled = true,
        animate = {
          duration = { step = 12, total = 180 },
          easing = "outQuad",
        },
      },
      indent = {
        enabled = true,
        animate = {
          enabled = true,
          style = "out",
          duration = { step = 15, total = 220 },
        },
      },
      dim = {
        enabled = true,
        animate = {
          enabled = true,
          duration = { step = 20, total = 240 },
        },
      },
    },
  },
  -- Smooth geometric cursor trail that inherits the terminal's Kiln Calm amber cursor.
  {
    "sphamba/smear-cursor.nvim",
    event = "VeryLazy",
    opts = {
      cursor_color = "none",
      stiffness = 0.72,
      trailing_stiffness = 0.45,
      damping = 0.88,
      distance_stop_animating = 0.35,
      smear_between_buffers = true,
      smear_between_neighbor_lines = true,
      smear_insert_mode = false,
    },
  },
}
