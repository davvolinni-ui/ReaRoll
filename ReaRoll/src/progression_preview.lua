-- @noindex
local MidiFile=require 'src.midi_file'
local M={}
local division=15360

local function remove_file(path)
  if os.remove(path) or not reaper.file_exists(path) then return end
  -- SWS can release a MIDI source on the next audio block after Stop.
  local deadline=reaper.time_precise()+2
  local function retry()
    if not os.remove(path) and reaper.file_exists(path) and reaper.time_precise()<deadline then
      reaper.defer(retry)
    end
  end
  reaper.defer(retry)
end

local function midi_source(events,duration,channel)
  -- SWS previews standalone MIDI at 120 BPM. Render seconds to that fixed
  -- clock so this also follows project tempo changes across the progression.
  local encoded={{q=0,msg=string.char(255,81,7,161,32)}}
  local active={}
  for _,event in ipairs(events) do
    local ch=(event.channel or channel)&15
    local key=128*ch+event.pitch
    local count=active[key] or 0
    local on=event.vel>0
    if on and count==0 or not on and count==1 then
      local q=event.time*2
      if not on then q=math.min(q,math.max(0,2*duration-1/division)) end
      encoded[#encoded+1]={q=q,msg=string.char((on and 0x90 or 0x80)|ch,event.pitch,event.vel)}
    end
    local next_count=count+(on and 1 or -1)
    active[key]=next_count>0 and next_count or nil
  end
  return MidiFile.encode(encoded,duration*2,division)
end

function M.prepare(track,events,duration,channel)
  if not track or not reaper.CF_Preview_GetOutputTrack or not reaper.CF_PCM_Source_SetSectionInfo
    or not reaper.ValidatePtr2(0,track,'MediaTrack*') then return end
  local directory=os.getenv('TMPDIR') or os.getenv('TEMP') or os.getenv('TMP')
  if not directory or directory=='' then return end
  local raw=midi_source(events,duration,channel)
  if not raw then return end
  local path=directory..'/ReaRoll-preview-'..reaper.genGuid():gsub('%W','')..'.mid'
  local file=io.open(path,'wb')
  if not file then return end
  local written=file:write(raw)
  local closed=file:close()
  local source=written and closed and reaper.PCM_Source_CreateFromFileEx(path,true)
  if not source then remove_file(path);return end

  -- A MIDI file source may pad its end to a beat. The section keeps the
  -- playback and loop length equal to the actual draft, including rests.
  local section=reaper.PCM_Source_CreateFromType('SECTION')
  local handle
  if section and reaper.CF_PCM_Source_SetSectionInfo(section,source,0,duration,false) then
    handle=reaper.CF_CreatePreview(section)
  end
  if section then reaper.PCM_Source_Destroy(section) end
  reaper.PCM_Source_Destroy(source)
  if not handle or not reaper.CF_Preview_SetOutputTrack(handle,0,track) then
    if handle then reaper.CF_Preview_Stop(handle) end
    remove_file(path)
    return
  end
  return {handle=handle,path=path,track=track}
end

function M.set_loop(preview,loop)
  if not reaper.CF_Preview_SetValue(preview.handle,'B_LOOP',loop and 1 or 0) then return false end
  preview.loop=loop
  return true
end

function M.play(preview,position,loop)
  return M.set_loop(preview,loop) and (position==0 or reaper.CF_Preview_SetValue(preview.handle,'D_POSITION',position))
    and reaper.CF_Preview_Play(preview.handle)
end

function M.position(preview)
  local ok,position=reaper.CF_Preview_GetValue(preview.handle,'D_POSITION')
  if ok then return position end
end

function M.stop(preview)
  reaper.CF_Preview_Stop(preview.handle)
  remove_file(preview.path)
end

return M
