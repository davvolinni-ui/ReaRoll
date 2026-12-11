-- @noindex
local Preview=require 'src.progression_preview'
local A={}; A.__index=A
function A.new(settings) return setmetatable({pitches=nil,channel=0,settings=settings},A) end
function A:play(pitch,velocity,channel)
  self:stop(); self.pitches={pitch}; self.channel=channel or 0
  if self.settings and self.settings.midi_preview_enabled==false then self.pitches=nil; return false end
  reaper.StuffMIDIMessage(0,0x90|(self.channel&0x0F),pitch,velocity or 100)
  return true
end
function A:play_many(pitches,velocity,channel)
  self:stop(); self.pitches={}; self.channel=channel or 0
  if self.settings and self.settings.midi_preview_enabled==false then self.pitches=nil; return false end
  for _,pitch in ipairs(pitches) do self.pitches[#self.pitches+1]=pitch; reaper.StuffMIDIMessage(0,0x90|(self.channel&0x0F),pitch,velocity or 100) end
  return true
end
local function release_sequence(sequence)
  if sequence.native then
    Preview.stop(sequence.native)
    return
  end
  for key in pairs(sequence.active) do
    reaper.StuffMIDIMessage(0,0x80|(key//128),key%128,0)
  end
end

function A:highlight_pitches(pitches)
  for _,pitch in ipairs(self.pitches or {}) do pitches[pitch]=true end
  for _,voice in ipairs(self.voices or {}) do pitches[voice.pitch]=true end
  if self.sequence then
    for key in pairs(self.sequence.active) do pitches[key%128]=true end
  end
end

function A:stop()
  self.pending_voices=nil
  self.voice_end=nil
  if self.sequence then
    release_sequence(self.sequence)
    self.sequence=nil
  end
  if self.voices then for _,voice in ipairs(self.voices)do reaper.StuffMIDIMessage(0,0x80|(voice.channel&0x0F),voice.pitch,0)end;self.voices=nil end
  if self.pitches then for _,pitch in ipairs(self.pitches) do reaper.StuffMIDIMessage(0,0x80|(self.channel&0x0F),pitch,0) end; self.pitches=nil end
end
function A:play_voices(voices,velocity,hold)
  self:stop()
  if self.settings and self.settings.midi_preview_enabled==false then return false end
  self.voices={}
  local start=hold and reaper.time_precise()
  local last_delay=0
  for _,voice in ipairs(voices)do
    if voice.delay and voice.delay>0 then
      start=start or reaper.time_precise()
      last_delay=math.max(last_delay,voice.delay)
      self.pending_voices=self.pending_voices or {}
      self.pending_voices[#self.pending_voices+1]={time=start+voice.delay,voice=voice,velocity=voice.velocity or velocity}
    else
      self.voices[#self.voices+1]={pitch=voice.pitch,channel=voice.channel}
      reaper.StuffMIDIMessage(0,0x90|(voice.channel&0x0F),voice.pitch,voice.velocity or velocity or 100)
    end
  end
  if self.pending_voices then table.sort(self.pending_voices,function(a,b)return a.time<b.time end) end
  if hold then self.voice_end=start+last_delay+hold end
  return true
end

local function consume_sequence(sequence,elapsed,send)
  local event=sequence.events[sequence.next_event]
  while event and event.time<=elapsed do
    local channel=(event.channel or sequence.channel)&0x0f
    local key=channel*128+event.pitch
    local count=sequence.active[key] or 0
    if event.vel>0 then
      if send and count==0 then reaper.StuffMIDIMessage(0,0x90|channel,event.pitch,event.vel) end
      sequence.active[key]=count+1
      if event.block then sequence.block=event.block end
    elseif count>1 then
      sequence.active[key]=count-1
    elseif count==1 then
      if send then reaper.StuffMIDIMessage(0,0x80|channel,event.pitch,0) end
      sequence.active[key]=nil
    end
    sequence.next_event=sequence.next_event+1
    event=sequence.events[sequence.next_event]
  end
end

local function advance_sequence(self,now)
  local sequence=self.sequence
  local elapsed=now-sequence.started
  if elapsed>=sequence.duration and sequence.loop then
    release_sequence(sequence)
    local cycles=math.floor(elapsed/sequence.duration)
    sequence.active={}
    sequence.next_event=1
    sequence.started=sequence.started+cycles*sequence.duration
    elapsed=now-sequence.started
  elseif elapsed>=sequence.duration then
    self:stop()
    return
  end
  consume_sequence(sequence,elapsed,true)
end

function A:play_sequence(events,duration,channel,loop,track)
  self:stop()
  if #events==0 or duration<=0 or self.settings and self.settings.midi_preview_enabled==false then return false end
  local now=reaper.time_precise()
  self.sequence={
    events=events,duration=duration,channel=(channel or 0)&0x0f,loop=loop,
    started=now,next_event=1,active={},
  }
  local native=Preview.prepare(track,events,duration,self.sequence.channel)
  if native then
    if Preview.play(native,0,loop) then
      self.sequence.native=native
      self.sequence.replace_after=now+.12
      consume_sequence(self.sequence,0,false)
      return true
    end
    Preview.stop(native)
  end
  advance_sequence(self,now)
  return true
end

local function seek_sequence(sequence,events,duration,channel,loop,now,elapsed,send)
  local active,velocities={},{}
  local block,index=nil,1
  channel=(channel or 0)&0x0f
  while events[index] and events[index].time<=elapsed do
    local event=events[index]
    local key=((event.channel or channel)&0x0f)*128+event.pitch
    local count=active[key] or 0
    if event.vel>0 then
      if count==0 then velocities[key]=event.vel end
      active[key]=count+1
      block=event.block or block
    else
      active[key]=count>1 and count-1 or nil
    end
    index=index+1
  end
  if send then
    for key in pairs(sequence.active) do
      if not active[key] then reaper.StuffMIDIMessage(0,0x80|(key//128),key%128,0) end
    end
    for key in pairs(active) do
      if not sequence.active[key] then reaper.StuffMIDIMessage(0,0x90|(key//128),key%128,velocities[key]) end
    end
  end
  sequence.events,sequence.duration,sequence.channel,sequence.loop=events,duration,channel,loop
  sequence.started,sequence.next_event,sequence.active,sequence.block=now-elapsed,index,active,block
end

local function advance_native(self,now)
  local sequence=self.sequence
  if sequence.native.loop~=sequence.loop then Preview.set_loop(sequence.native,sequence.loop) end
  local position=Preview.position(sequence.native)
  if not position then self:stop();return end

  local pending=sequence.pending
  if pending and now>=sequence.replace_after then
    sequence.pending=nil
    local native=Preview.prepare(pending.track,pending.events,pending.duration,pending.channel)
    -- Read the audio cursor after building the new source to keep the same
    -- phase. REAPER chases notes sounding at the new source's start position.
    position=Preview.position(sequence.native) or position
    if sequence.loop then position=position%pending.duration
    elseif position>=pending.duration then
      if native then Preview.stop(native) end
      self:stop()
      return
    end
    Preview.stop(sequence.native)
    sequence.native=nil
    sequence.active={}
    if native then
      if Preview.play(native,position,sequence.loop) then sequence.native=native
      else Preview.stop(native) end
    end
    now=reaper.time_precise()
    seek_sequence(sequence,pending.events,pending.duration,pending.channel,sequence.loop,now,position,not sequence.native)
    sequence.native_position=position
    -- Rate-limit swaps and apply the newest schedule while a control is dragged.
    sequence.replace_after=now+.12
    return
  end

  if sequence.native_position and position<sequence.native_position then
    sequence.next_event,sequence.active,sequence.block=1,{},nil
  end
  sequence.native_position=position
  sequence.started=now-position
  consume_sequence(sequence,position,false)
end

local function same_events(a,b)
  if #a~=#b then return false end
  for i,event in ipairs(a) do
    local other=b[i]
    if event.time~=other.time or event.pitch~=other.pitch or event.vel~=other.vel
      or event.channel~=other.channel or event.block~=other.block then return false end
  end
  return true
end

-- Keep the transport phase when replacing the audition schedule.
function A:update_sequence(events,duration,channel,loop,track)
  local sequence=self.sequence
  if not sequence then return false end
  if #events==0 or duration<=0 then self:stop();return false end
  local now=reaper.time_precise()
  if sequence.native then
    sequence.loop=loop
    channel=(channel or 0)&15
    if duration==sequence.duration and channel==sequence.channel and track==sequence.native.track
      and same_events(events,sequence.events) then
      sequence.pending=nil
    else
      sequence.pending={events=events,duration=duration,channel=channel,track=track}
    end
    advance_native(self,now)
    return self.sequence~=nil
  end
  local elapsed=math.max(0,now-sequence.started)
  if loop then elapsed=elapsed%duration
  elseif elapsed>=duration then self:stop();return false end
  seek_sequence(sequence,events,duration,channel,loop,now,elapsed,true)
  return true
end

function A:advance()
  if self.sequence then
    local now=reaper.time_precise()
    if self.sequence.native then advance_native(self,now) else advance_sequence(self,now) end
    return
  end
  local pending=self.pending_voices
  if not pending and not self.voice_end then return end
  local now=reaper.time_precise()
  if self.voice_end and now>=self.voice_end then self:stop();return end
  if not pending then return end
  while pending[1] and pending[1].time<=now do
    local entry=table.remove(pending,1)
    local voice=entry.voice
    self.voices[#self.voices+1]={pitch=voice.pitch,channel=voice.channel}
    reaper.StuffMIDIMessage(0,0x90|(voice.channel&0x0F),voice.pitch,entry.velocity or 100)
  end
  if #pending==0 then self.pending_voices=nil end
end
function A:play_note(app,note)
  self:stop()
  if self.settings and self.settings.midi_preview_enabled==false then return false end
  local stream=app.edit and app.edit.active and app.edit.active.stream or require('src.note_events').read(app.take)
  local source=stream and stream.notes[note.index+1]
  local assigned=source and require('src.note_articulations').get(source)or {}
  local groups={}
  for _,entry in ipairs(app.instrument_map and app.instrument_map.articulations or {})do local group=entry.group or 'Playing style';groups[group]=groups[group]or entry end
  for group,value in pairs(assigned)do groups[group]=value.entry end
  self.keyswitches={}
  for _,entry in pairs(groups)do
    local channel=note.chan or 0
    if entry.channel<0 or entry.channel==channel then
      if entry.bank_msb~=nil then reaper.StuffMIDIMessage(0,0xb0|channel,0,entry.bank_msb);reaper.StuffMIDIMessage(0,0xb0|channel,32,entry.bank_lsb)end
      if entry.kind=='note'then reaper.StuffMIDIMessage(0,0x90|channel,entry.number,entry.value);self.keyswitches[#self.keyswitches+1]={pitch=entry.number,channel=channel}
      elseif entry.kind=='cc'then reaper.StuffMIDIMessage(0,0xb0|channel,entry.number,entry.value)
      else reaper.StuffMIDIMessage(0,0xc0|channel,entry.number,0)end
    end
  end
  self.pitches={note.pitch};self.channel=note.chan or 0
  reaper.StuffMIDIMessage(0,0x90|self.channel,note.pitch,note.vel or 100)
  return true
end
return A
