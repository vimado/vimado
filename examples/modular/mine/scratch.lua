-- Scratchpads: ` t toggles a terminal, ` h htop (docs/CUSTOMIZING.md#scratchpads).
return {
  term = { key = "t", class = "vimado-term", width = 0.66,
           cmd = "kitty --class vimado-term" },
  htop = { key = "h", class = "vimado-htop", placement = "center", width = 1, height = 0.6,
           cmd = "kitty --class vimado-htop -e htop" },
}
