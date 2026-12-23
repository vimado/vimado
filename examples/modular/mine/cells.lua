-- User cells (#655): polled, no shell, drawn in vimado's look. Placed by name in wibar.*.
return {
  { name = "load", command = { "cat", "/proc/loadavg" }, interval = 2,
    parse = function(ctx)
      local l = tonumber(ctx.output:match("^(%S+)")) or 0
      return { text = ("%.2f"):format(l), level = math.min(100, l * 25), alert = l > 4 }
    end },
}
