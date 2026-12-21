-- @noindex
local M = {}
function M.clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
function M.snap(v,step) return math.floor(v/step+.5)*step end
function M.snap_mode(settings)
  if settings.snap_mode then return settings.snap_mode end
  return settings.snap_enabled==false and 'off' or 'absolute'
end
function M.snap_time(settings,value,origin)
  local mode=M.snap_mode(settings); if mode=='off' then return value end
  if mode=='relative' and origin~=nil then return origin+M.snap(value-origin,settings.grid_qn) end
  return M.snap(value,settings.grid_qn)
end
function M.contains(x,y,x1,y1,x2,y2) return x>=x1 and x<=x2 and y>=y1 and y<=y2 end
function M.is_black(p) local n=p%12 return n==1 or n==3 or n==6 or n==8 or n==10 end
function M.pitch_name(p)
  local names={'C','C#','D','D#','E','F','F#','G','G#','A','A#','B'}
  return names[p%12+1]..tostring(math.floor(p/12)-1)
end
function M.color_scale(c,factor)
  local r=(c>>24)&0xFF; local g=(c>>16)&0xFF; local b=(c>>8)&0xFF; local a=c&0xFF
  r=M.clamp(math.floor(r*factor+.5),0,255); g=M.clamp(math.floor(g*factor+.5),0,255); b=M.clamp(math.floor(b*factor+.5),0,255)
  return (r<<24)|(g<<16)|(b<<8)|a
end
function M.track_color(track,fallback)
  local native=track and reaper.GetTrackColor and reaper.GetTrackColor(track) or 0
  local rgb=native and (native&0xFFFFFF) or 0
  if not native or native==0 or rgb==0 or not reaper.ColorFromNative then return fallback end
  local r,g,b=reaper.ColorFromNative(rgb)
  if r==nil then return fallback end
  return (r<<24)|(g<<16)|(b<<8)|0xFF
end
function M.mods(ImGui,ctx)
  local b=ImGui.GetKeyMods(ctx)
  -- Keep modifiers in the same input stream as ReaImGui mouse/key events.
  return {ctrl=(b&ImGui.Mod_Ctrl)~=0,shift=(b&ImGui.Mod_Shift)~=0,alt=(b&ImGui.Mod_Alt)~=0}
end
-- Call only while handling a wheel event over ReaRoll. Do not change focus
-- or replace the modifier state used by clicks, gestures or shortcuts.
function M.wheel_mods(ImGui,ctx)
  local os=reaper.GetOS and reaper.GetOS() or ''
  local mac=os:match('^OSX') or os:match('^macOS')
  local mods=M.mods(ImGui,ctx)
  if mac and ImGui.GetConfigVar and ImGui.ConfigVar_MacOSXBehaviors and ImGui.Mod_Super then
    -- ReaImGui 0.10 reports Command as Mod_Ctrl only when MacOSXBehaviors
    -- is enabled. With it disabled Command is Mod_Super (physical Ctrl
    -- remains Mod_Ctrl). Select one flag, never merge the two keys.
    local behavior=ImGui.GetConfigVar(ctx,ImGui.ConfigVar_MacOSXBehaviors)
    if behavior==0 or behavior==false then
      mods.ctrl=(ImGui.GetKeyMods(ctx)&ImGui.Mod_Super)~=0
    end
  end
  if not (os:match('^Win') or mac) or not reaper.JS_Mouse_GetState then return mods end
  if not ImGui.IsWindowHovered(ctx) then return mods end
  -- Focus does not guarantee complete native key state. For wheel events,
  -- use the current physical state (including releases), never OR the two.
  local physical=reaper.JS_Mouse_GetState(28)
  -- JS uses gfx.mouse_cap masks: 4 is Ctrl on Windows, Command on macOS;
  -- 8 is Shift and 16 is Alt/Option on both platforms.
  return {ctrl=(physical&4)~=0,shift=(physical&8)~=0,alt=(physical&16)~=0}
end

-- Keep source order (including unsorted takes and interleaved ghost items).
-- A block can be skipped only when even its longest note misses the window.
local block_size=64
function M.note_ranges(owner,notes,first,last,start_key,end_key)
  local bounds=owner.time_bounds
  if not bounds or bounds.notes~=notes or bounds.count~=#notes then
    bounds={notes=notes,count=#notes}
    for i=1,#notes,block_size do
      local low,high=math.huge,-math.huge
      for j=i,math.min(i+block_size-1,#notes) do
        local n=notes[j]
        if n[start_key]<low then low=n[start_key] end
        if n[end_key]>high then high=n[end_key] end
      end
      bounds[#bounds+1]=low
      bounds[#bounds+1]=high
    end
    owner.time_bounds=bounds
  end
  local i=1
  return function()
    while i<=#bounds do
      local k=i
      i=i+2
      if bounds[k]<=last and bounds[k+1]>=first then
        local from=1+((k-1)//2)*block_size
        return from,math.min(from+block_size-1,#notes)
      end
    end
  end
end

return M
