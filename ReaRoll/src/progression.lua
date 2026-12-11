-- @noindex
local Music=require 'src.music'
local Take=require 'src.take'
local U=require 'src.util'
local Tonality=require 'src.progression_harmony'
local VoiceLeading=require 'src.voice_leading'
local M={}
M.layers=Music.layers
M.extensions={'As written','7th','9th','11th','13th'}
local extension_numbers={['7th']=7,['9th']=9,['11th']=11,['13th']=13}

local function extended_kind(kind,extension)
  if not extension then return end
  local family=kind:match('^(Major)%d*$') or kind:match('^(Minor)%d*$') or kind:match('^(Dominant)%d+$')
  if kind=='Add9' or kind=='6/9' then family='Major' end
  if kind=='Minor add9' then family='Minor' end
  if family then return family..extension end
  if extension==7 then
    if kind=='Diminished' then return 'Diminished7' end
    if kind=='Sus4' then return 'Dominant7 sus4' end
  end
end

local function effective_settings(block,performance,velocity)
  local root=Tonality.transpose(block.root,12*(performance and performance.register or 0))
  local kind=Music.chords[block.chord_name] and block.chord_name or 'Major'
  local extension=performance and extension_numbers[performance.extension]
  local intervals,expanded
  if extension then
    intervals,expanded=Tonality.extend(root,kind,performance.scale_root,performance.scale_name,extension)
    expanded=expanded or extended_kind(kind,extension)
  end
  intervals=intervals or Music.chords[expanded or kind]
  local settings=setmetatable({velocity=velocity,root=root,chord_name=expanded or kind,
    stamp_velocity_variation=0,stamp_compound=expanded~=nil,stamp_intervals=intervals},{__index=block})
  if expanded then
    local written=Music.chords[kind]
    local inversion=U.clamp(math.floor(block.stamp_inversion or 0),0,#written-1)
    local bass=written[inversion+1]%12
    settings.stamp_inversion=0
    for i,interval in ipairs(intervals) do
      if interval%12==bass then settings.stamp_inversion=i-1;break end
    end
  end
  if performance and performance.strum and performance.strum~='Per chord' then
    settings.stamp_strum=performance.strum
    settings.stamp_strum_qn=performance.strum_qn or .03
  end
  local voicing=performance and performance.voicing
  if voicing and voicing~='Per chord' then
    local count=#intervals
    settings.stamp_voicing=Music.supports_voicing(voicing,count) and voicing or (count>=3 and 'Open' or 'Spread')
  end
  return settings
end

function M.preview_pitches(block,performance)
  local settings=effective_settings(block,performance)
  return Music.stamp_pitches(settings,settings.root),settings.chord_name
end

function M.block(settings,root,chord_type)
  return {
    root=root,
    duration=2,
    chord_name=chord_type or settings.chord_name or 'Major',
    stamp_inversion=settings.stamp_inversion or 0,
    stamp_voicing=settings.stamp_voicing or 'Close',
    stamp_strum=settings.stamp_strum or 'Off',
    stamp_strum_qn=settings.stamp_strum_qn or .03,
    stamp_velocity_variation=settings.stamp_velocity_variation or 0,
  }
end

function M.supports_strum(mode)
  return mode=='Sustain' or mode=='Chop'
end

local function perform(settings,pitches,first,last,options,mode)
  local velocity=U.clamp(settings.velocity or 100,1,127)
  local notes={}
  if mode=='Sustain' then
    for _,pitch in ipairs(pitches) do
      notes[#notes+1]={pitch=pitch,vel=velocity,qn=first,e=last}
    end
    return notes
  end
  local rate,gate=options.rate or .5,options.gate or .72
  if mode=='Arpeggio' then
    local source={}
    for i,pitch in ipairs(pitches) do source[i]={s=first,e=last,pitch=pitch,vel=velocity} end
    local pattern=require('src.arpeggiator').generate(source,{rate=rate,gate=gate,pattern=options.pattern or 'up'})
    for _,note in ipairs(pattern) do note.qn=note.s end
    return pattern
  end
  if mode=='Bassline' then pitches={settings.root>=12 and settings.root-12 or settings.root} end
  for step=0,math.ceil((last-first)/rate)-1 do
    local qn=first+step*rate
    local ending=math.min(last,qn+rate*gate)
    if ending>qn then
      for _,pitch in ipairs(pitches) do
        notes[#notes+1]={pitch=pitch,vel=velocity,qn=qn,e=ending,group_qn=qn}
      end
    end
  end
  return notes
end

local function add_octaves(chord,layer)
  local pitches,notes=chord.pitches,chord.notes
  local added=Music.add_octaves(pitches,layer)
  local layered={}
  for _,note in ipairs(notes) do
    layered[#layered+1]=note
    local octave=added[note.pitch]
    if octave then
      local velocity_pitch=(note.velocity_pitch or note.pitch)+(octave-note.pitch)
      layered[#layered+1]={pitch=octave,vel=math.max(1,math.floor(note.vel*.82+.5)),velocity_pitch=velocity_pitch,
        qn=note.qn,e=note.e,group_qn=note.group_qn}
    end
  end
  chord.notes=layered
end

function M.plan(blocks,velocity,performance)
  local plan={}
  local effective={}
  local mode=performance and performance.mode or 'Sustain'
  local legacy_timing=mode=='Humanize'
  if legacy_timing then mode='Sustain' end
  local position=0
  for i,block in ipairs(blocks) do
    local settings=effective_settings(block,performance,velocity)
    local ending=position+block.duration
    local pitches=Music.stamp_pitches(settings,settings.root)
    -- Keep the chord label tied to its configured voicing before voice leading.
    plan[i]={s=position,e=ending,chord_name=settings.chord_name,label_bass=pitches[1],pitches=pitches,
      notes=perform(settings,pitches,position,ending,performance,mode)}
    effective[i]=settings
    position=ending
  end
  if performance and performance.voice_leading and mode~='Bassline' and #plan>1 then
    local original={}
    for i,block in ipairs(plan) do original[i]=block.pitches end
    local voiced=VoiceLeading.choose(effective,original)
    for i,block in ipairs(plan) do
      if voiced[i]~=original[i] then
        -- Keep the voice's hit and identity while changing its pitch.
        local pitches={}
        for voice,pitch in ipairs(block.pitches) do pitches[pitch]=voiced[i][voice] end
        for _,note in ipairs(block.notes) do
          note.velocity_pitch=note.pitch
          note.pitch=pitches[note.pitch] or note.pitch
        end
        block.pitches={table.unpack(voiced[i])}
      end
    end
  end
  local amount=performance and performance.velocity_humanize
  local timing=performance and performance.timing or (legacy_timing and .04 or 0)
  local layer=performance and mode~='Bassline' and performance.layer
  for i,chord in ipairs(plan) do
    if layer and layer~='As written' then add_octaves(chord,layer) end
    local variation=U.clamp(math.floor(amount or blocks[i].stamp_velocity_variation or 0),0,63)
    local direction=effective[i].stamp_strum
    local strummed=not legacy_timing and M.supports_strum(mode) and (direction=='Up' or direction=='Down')
    local rank={}
    if strummed then
      -- Order the final notes, including octave layers, by sounding pitch.
      for n,pitch in ipairs(chord.pitches) do rank[pitch]=direction=='Up' and n-1 or #chord.pitches-n end
    end
    for _,note in ipairs(chord.notes) do
      local hit=note.group_qn or note.qn
      local voice=note.velocity_pitch or note.pitch
      if variation>0 then note.vel=Music.humanized_velocity(note.vel,variation,voice,hit) end
      if strummed and #chord.pitches>1 then
        local spacing=math.min(effective[i].stamp_strum_qn or .03,(note.e-hit)/(2*(#chord.pitches-1)))
        note.qn=hit+rank[note.pitch]*spacing
      elseif not strummed and timing>0 then
        -- Delay each attack by a stable amount without passing the end of its hit.
        local seed=(math.floor(hit*960+.5)*48271+voice*24593)&0xffffffff
        local fraction=((seed~(seed>>16))%1021)/1021
        note.group_qn=hit
        note.qn=hit+fraction*math.min(timing,(note.e-hit)*.4)
      end
    end
  end
  return plan,position
end

local function drawing_take(app)
  return app.multi_edit_mode and (app.multi_creation_take or app.take) or app.take
end

function M.context_notes(app,first,last)
  local take=drawing_take(app)
  if not Take.valid(take) then return {} end
  local stream=require('src.note_events').read(take)
  if not stream then return {} end
  first=math.max(first,Take.item_start_qn(take))
  last=math.min(last,Take.item_end_qn(take))
  local notes={}
  for _,note in ipairs(stream.notes) do
    if not note.muted then
      local start=math.max(first,reaper.MIDI_GetProjQNFromPPQPos(take,note.s))
      local ending=math.min(last,reaper.MIDI_GetProjQNFromPPQPos(take,note.e))
      if ending>start then
        notes[#notes+1]={s=start,e=ending,pitch=note.pitch,vel=note.vel,channel=note.chan}
      end
    end
  end
  return notes
end

function M.selected_melody(app)
  local notes={}
  local first,last=math.huge,-math.huge
  local function add(note,start,ending)
    if not note.muted and ending>start then
      notes[#notes+1]={s=start,e=ending,pitch=note.pitch,vel=note.vel,channel=note.chan}
      first,last=math.min(first,start),math.max(last,ending)
    end
  end
  if app.multi_edit_mode then
    for _,note in ipairs(require('src.multi_notes').chosen(app)) do
      add(note,math.max(note.s,note.source.start_qn),math.min(note.e,note.source.end_qn))
    end
  elseif Take.valid(app.take) then
    local take=app.take
    local start,ending=Take.item_start_qn(take),Take.item_end_qn(take)
    if not start or not ending then return nil,'Select an available MIDI item.' end
    local selected=require('src.selection').list(app.selection,app.cache:get(false))
    for _,note in ipairs(selected) do
      add(note,math.max(start,reaper.MIDI_GetProjQNFromPPQPos(take,note.s)),
        math.min(ending,reaper.MIDI_GetProjQNFromPPQPos(take,note.e)))
    end
  end
  if #notes==0 then return nil,'Select unmuted melody notes in the piano roll.' end
  return {notes=notes,start=first,ending=last}
end

function M.audition(app,blocks,first,last,loop,at_qn,options)
  local plan=M.plan(blocks,app.settings.velocity,options and options.performance)
  if not plan[first] or not plan[last] then return false end
  local origin=plan[first].s
  local start=reaper.TimeMap2_QNToTime(0,at_qn+origin)
  local function time(qn)
    return reaper.TimeMap2_QNToTime(0,at_qn+qn)-start
  end
  local events={}
  for i=first,last do
    for _,note in ipairs(plan[i].notes) do
      events[#events+1]={time=time(note.qn),pitch=note.pitch,vel=note.vel,block=i}
      events[#events+1]={time=time(note.e),pitch=note.pitch,vel=0,block=i}
    end
  end
  if options and options.with_midi then
    local first_qn,last_qn=at_qn+origin,at_qn+plan[last].e
    for _,note in ipairs(options.melody or M.context_notes(app,first_qn,last_qn)) do
      local from,to=math.max(note.s,first_qn),math.min(note.e,last_qn)
      if from<to then
        events[#events+1]={time=time(from-at_qn),pitch=note.pitch,vel=note.vel,channel=note.channel}
        events[#events+1]={time=time(to-at_qn),pitch=note.pitch,vel=0,channel=note.channel}
      end
    end
  end
  table.sort(events,function(a,b)
    if a.time~=b.time then return a.time<b.time end
    if (a.vel==0)~=(b.vel==0) then return a.vel==0 end
    return a.pitch<b.pitch
  end)
  local track
  if reaper.CF_Preview_GetOutputTrack then track=Take.track(drawing_take(app)) or app.empty_track end
  if options and options.update then
    return app.audition:update_sequence(events,time(plan[last].e),app.settings.channel,loop,track)
  end
  return app.audition:play_sequence(events,time(plan[last].e),app.settings.channel,loop,track)
end

function M.insert(app,blocks,at_qn,performance)
  if #blocks==0 then return false,'Add at least one chord.' end
  if app.gesture or app.edit.active or app.transform_preview or app.lane_tool_preview
    or app.expression_direct_gesture or app.property_wheel then
    return false,'Finish the current MIDI edit first.'
  end
  local take=drawing_take(app)
  local item=Take.item(take)
  if not item or reaper.GetMediaItemInfo_Value(item,'C_LOCK')~=0 then
    return false,'Select an unlocked MIDI item.'
  end
  local first,last=Take.item_start_qn(take),Take.item_end_qn(take)
  local plan,duration=M.plan(blocks,app.settings.velocity,performance)
  if at_qn<first-1e-9 or at_qn+duration>last+1e-9 then
    return false,'Choose a MIDI item that contains the full progression from its start position.'
  end

  local target=app.multi_edit_mode and require('src.phrase_scope').child_app(app,take) or app
  local function ppq(qn) return reaper.MIDI_GetPPQPosFromProjQN(take,math.min(last,at_qn+qn)) end
  local edit=target.edit
  local wanted={}
  edit:begin('ReaRoll: insert chord progression',take)
  local function write_group(first,last,notes)
    local start,ending=ppq(first),ppq(last)
    if math.floor(ending+.5)<=math.floor(start+.5) then return false end
    local pitches={}
    for i,note in ipairs(notes) do
      note.start=math.min(ending-1,ppq(note.qn))
      pitches[i]=note.pitch
    end
    local ok,inserted=edit:insert_draw_chord(take,start,ending,pitches,
      app.settings.velocity,app.settings.channel,true,false,notes)
    if not ok then return false end
    for _,note in ipairs(inserted) do
      note.e=ending
      wanted[#wanted+1]=note
    end
    return true
  end
  for _,block in ipairs(plan) do
    local ok=true
    local mode=performance and performance.mode or 'Sustain'
    if mode=='Sustain' or mode=='Humanize' then
      ok=write_group(block.s,block.e,block.notes)
    else
      local group={}
      for i,note in ipairs(block.notes) do
        group[#group+1]=note
        local next_note=block.notes[i+1]
        local start=note.group_qn or note.qn
        if not next_note or (next_note.group_qn or next_note.qn)~=start then
          if not write_group(start,note.e,group) then ok=false;break end
          group={}
        end
      end
    end
    if not ok then
      edit:cancel()
      return false,target.expression_notice or 'The performance contains a note shorter than one MIDI tick.'
    end
  end
  if edit:finish()==false then return false,target.expression_notice or 'Could not insert the progression.' end
  app.cache:invalidate()
  if app.multi_edit_mode then
    for _,note in ipairs(wanted) do
      note.take=take
      note.s=reaper.MIDI_GetProjQNFromPPQPos(take,note.s)
    end
    require('src.multi_notes').select_wanted(app,wanted)
  else
    app.cache:rebuild()
    app:reselect_notes(wanted)
  end
  return true
end

return M
