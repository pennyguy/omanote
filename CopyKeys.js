.pragma library

// Physical keys stay the same when switching between Persian and English.
const codes = {E:26, R:27, Y:29, U:30}
const keys = Object.keys(codes)

function conflicts(bindings) {
  return keys.filter(k => bindings.some(b =>
    b.modmask === 64 && !b.submap && !b.mouse && b.description !== "OmaNote copy " + k &&
    (b.keycode === codes[k] || String(b.key).toUpperCase() === k)))
}

// Only keys from the fixed map and our generated instance id enter Lua.
// Keep handles across bar recreations. A late cleanup from the old bar
// must never remove the new bar's shortcuts, or any user's own bindings.
function command(owner, active) {
  const close = active === null
  const entries = keys.filter(k => !close && active.includes(k)).map(k => k + "=" + codes[k])
  return ["hyprctl", "eval", `
    local state = _G.masoud_omanote or {handles={}}
    local owner = "${owner}"
    local wanted = {${entries.join(",")}}
    local closing = ${close}
    if closing and state.owner ~= owner then return end
    for k,h in pairs(state.handles) do
      if tostring(h) == "HL.Keybind(expired)" then
        state.handles[k] = nil
      elseif not wanted[k] then
        h:remove()
        state.handles[k] = nil
      end
    end
    if closing then _G.masoud_omanote = nil; return end
    state.owner = owner
    _G.masoud_omanote = state
    for k,code in pairs(wanted) do
      if not state.handles[k] then
        state.handles[k] = hl.bind("SUPER + code:" .. code,
          hl.dsp.exec_cmd("omarchy-shell -q masoud.omanote copy " .. k),
          {description="OmaNote copy " .. k})
      end
    end`]
}
