-- @noindex
local ChordControls=require 'src.ui.chord_controls'
local Grid=require 'src.grid'
local Music=require 'src.music'
local Progression=require 'src.progression'
local Draft=require 'src.progression_draft'
local Presets=require 'src.progression_presets'
local Tonality=require 'src.progression_harmony'
local Melody=require 'src.progression_melody'
local Controls=require 'src.ui.controls'
local Take=require 'src.take'
local U=require 'src.util'
local M={}
local durations={.125,.25,.5,1,2,3,4,6,8,12,16}
local styles={'Sustain','Arpeggio','Chop','Bassline'}
local replacement_views={'Suggested','In key','All chords'}
local replacement_payload='REAROLL_PROGRESSION_CHORD'
local voicings={'Per chord',table.unpack(Music.voicing_order)}
local pitch_classes={0,1,2,3,4,5,6,7,8,9,10,11}
local layer_names={'Written','Bass','Top','Both','Octaves'}
local flat_roots={'C','Db','D','Eb','E','F','Gb','G','Ab','A','Bb','B'}
local flat_major={[1]=true,[3]=true,[5]=true,[6]=true,[8]=true,[10]=true}
local flat_minor={[0]=true,[2]=true,[3]=true,[5]=true,[7]=true,[8]=true,[10]=true}
local letters={'C','D','E','F','G','A','B'}
local natural={0,2,4,5,7,9,11}
local letter_index={C=1,D=2,E=3,F=4,G=5,A=6,B=7}

local function root_name(state,pitch)
  local minor=state.scale_name:find('Minor',1,true)
  local flats=minor and flat_minor or state.scale_name=='Major' and flat_major
  local names=flats and flats[state.scale_root] and flat_roots or Music.roots
  return names[pitch%12+1]
end

local function scale_notes(state)
  local scale=Music.scales[state.scale_name] or Music.scales.Major
  local names={}
  local first=letter_index[root_name(state,state.scale_root):sub(1,1)]
  for degree,offset in ipairs(scale) do
    local pc=(state.scale_root+offset)%12
    if #scale==7 then
      local letter=(first+degree-2)%7+1
      local accidental=Tonality.key_shift(natural[letter],pc)
      names[pc]=letters[letter]..(accidental<0 and string.rep('b',-accidental) or string.rep('#',accidental))
    else
      names[pc]=root_name(state,pc)
    end
  end
  return scale,names
end

local function outside_text(pitches_out)
  if #pitches_out==0 then return '' end
  local names={}
  for i,pc in ipairs(pitches_out) do names[i]=Music.roots[pc+1] end
  return 'Outside scale '..table.concat(names,' ')
end

local function blend(a,b,amount)
  local color=0xff
  for _,shift in ipairs({8,16,24}) do
    local from,to=(a>>shift)&255,(b>>shift)&255
    color=color|(math.floor(from+(to-from)*amount+.5)<<shift)
  end
  return color
end

local function section_heading(app,z,title,accent)
  local I,c,T=app.ImGui,app.ctx,app.theme
  I.PushFont(c,nil,15*z)
  I.TextColored(c,accent and T.accent or T.text,title)
  I.PopFont(c)
end

local function field(app,name,label_width,width)
  local I,c=app.ImGui,app.ctx
  local x=I.GetCursorPosX(c)
  I.AlignTextToFramePadding(c)
  I.TextDisabled(c,name)
  I.SameLine(c)
  I.SetCursorPosX(c,x+label_width)
  I.SetNextItemWidth(c,width or -1)
  return '##'..name
end

local function quarter_note_ms(qn)
  local _,_,bpm=reaper.TimeMap_GetTimeSigAtTime(0,reaper.TimeMap2_QNToTime(0,qn))
  return 60000/math.max(1,bpm or 120)
end

local function action(app,label,enabled,accent,width)
  local I,c,T=app.ImGui,app.ctx,app.theme
  if accent then
    I.PushStyleColor(c,I.Col_Button,blend(T.panel,T.accent,.38))
    I.PushStyleColor(c,I.Col_ButtonHovered,blend(T.panel,T.accent,.58))
    I.PushStyleColor(c,I.Col_ButtonActive,blend(T.panel,T.accent,.69))
  end
  I.BeginDisabled(c,not enabled)
  local clicked=I.Button(c,label,width or 0)
  I.EndDisabled(c)
  if accent then I.PopStyleColor(c,3) end
  return clicked
end

local function choice_bar(app,z,name,values,current,labels,format,caption)
  local I,c=app.ImGui,app.ctx
  local gap=3*z
  local available=I.GetContentRegionAvail(c)
  local title=caption or name
  local label_width=math.max(82*z,I.CalcTextSize(c,title)+9*z)
  local widths,total={},gap*(#values-1)
  for i,label in ipairs(labels) do
    widths[i]=I.CalcTextSize(c,label)+14*z
    total=total+widths[i]
  end
  local inline=available-label_width>=total
  local room=inline and available-label_width or available
  local extra=U.clamp((room-total)/#values,0,8*z)
  I.PushID(c,'##'..name)
  I.BeginGroup(c)
  local _,padding_y=I.GetStyleVar(c,I.StyleVar_FramePadding)
  I.PushStyleVar(c,I.StyleVar_FramePadding,6*z,padding_y)
  local x=I.GetCursorPosX(c)
  if inline then I.AlignTextToFramePadding(c) end
  I.TextDisabled(c,title)
  if inline then I.SameLine(c);I.SetCursorPosX(c,x+label_width) end
  local selected=current
  local used=0
  for i,value in ipairs(values) do
    local width=widths[i]+extra
    if used>0 and used+gap+width<=room then
      I.SameLine(c,0,gap)
      used=used+gap
    else
      used=0
    end
    if action(app,labels[i]..'##choice',true,value==current,width) then selected=value end
    used=used+width
    if format and I.IsItemHovered(c,I.HoveredFlags_AllowWhenDisabled) then I.SetTooltip(c,format(value)) end
  end
  I.PopStyleVar(c)
  I.EndGroup(c)
  I.PopID(c)
  if selected~=current then return selected,true end
  return Controls.cycle(app,values,current)
end

local function stop(app,state)
  local playback=state.playback
  state.playback,state.playback_range,state.playback_qn,state.playback_dirty=nil,nil,nil,nil
  state.solo_chord=nil
  if playback and app.audition.sequence==playback then app.audition:stop() end
end

local function edited(state)
  state.plan=nil
  state.playback_dirty=true
end

local function select_chord(state,index)
  state.selected=index
  state.chord_selection,state.chord_anchor=nil,nil
end

local function extend_selection(state,index,range)
  local blocks=state.blocks
  local chord=blocks[index]
  local selected=state.chord_selection or {[blocks[state.selected] or chord]=true}
  if range then
    local anchor=state.chord_anchor or math.max(1,state.selected)
    selected={}
    for i=math.min(index,anchor),math.max(index,anchor) do selected[blocks[i]]=true end
    state.chord_anchor=anchor
  else
    selected[chord]=not selected[chord] or nil
    state.chord_anchor=nil
  end
  local first,count=nil,0
  for i,block in ipairs(blocks) do
    if selected[block] then first=first or i;count=count+1 end
  end
  state.selected=selected[chord] and index or selected[blocks[state.selected]] and state.selected or first or index
  state.chord_selection=count>1 and selected or nil
end

local function configure_chord(block,root,kind,inversion,voicing)
  block.root,block.chord_name=root,kind
  local count=#Music.chords[kind]
  block.stamp_inversion=U.clamp(inversion or block.stamp_inversion or 0,0,count-1)
  block.stamp_voicing=voicing or block.stamp_voicing
  if not Music.supports_voicing(block.stamp_voicing,count) then
    block.stamp_voicing='Close'
  end
end

local function replace_chord(template,root,kind,inversion)
  local block={}
  for key,value in pairs(template or {}) do block[key]=value end
  configure_chord(block,root,kind,inversion)
  return block
end

local function draft_settings(app,state)
  return setmetatable({scale_root=state.scale_root,scale_name=state.scale_name},{__index=app.settings})
end

local function harmony_controls(app,state,z)
  local I,c=app.ImGui,app.ctx
  I.AlignTextToFramePadding(c)
  I.TextDisabled(c,'Key')
  I.SameLine(c,0,6*z)
  I.SetNextItemWidth(c,52*z)
  local key,key_changed=Controls.combo(app,'##progression_key',pitch_classes,state.scale_root,
    function(root) return root_name(state,root) end)
  I.SameLine(c,0,4*z)
  I.SetNextItemWidth(c,125*z)
  local scale,scale_changed=Controls.combo(app,'##progression_scale',Music.scale_order,state.scale_name)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Transpose or adapt the progression to this key and scale.') end
  if not key_changed and not scale_changed then return end

  local shift=Tonality.key_shift(state.scale_root,key)
  -- Keep each block's last manually chosen harmony as the source for scale
  -- comparisons. Switching back restores its chord and voicing.
  local sources=state.tonal_sources
  local function retune(block)
    local source=sources[block]
    if not source or source.last_root~=block.root or source.last_kind~=block.chord_name
      or source.last_inversion~=block.stamp_inversion or source.last_voicing~=block.stamp_voicing then
      source={root=block.root,kind=block.chord_name,inversion=block.stamp_inversion,
        voicing=block.stamp_voicing,scale=state.scale_name}
      sources[block]=source
    end
    source.root=Tonality.transpose(source.root,shift)
    if scale_changed then
      local root,kind=Tonality.adapt(source.root,source.kind,key,source.scale,scale)
      configure_chord(block,root,kind,source.inversion,source.voicing)
    else
      block.root=Tonality.transpose(block.root,shift)
    end
    source.last_root,source.last_kind=block.root,block.chord_name
    source.last_inversion,source.last_voicing=block.stamp_inversion,block.stamp_voicing
  end
  for _,block in ipairs(state.blocks) do retune(block) end
  if state.replacement_root then state.replacement_root=(state.replacement_root+shift)%12 end
  local panel=state.suggestion
  if panel and panel.preview then
    retune(panel.preview)
    panel.choice={root=panel.preview.root,kind=panel.preview.chord_name}
  end
  state.scale_root,state.scale_name=key,scale
  state.performance.scale_root,state.performance.scale_name=key,scale
  state.notice=nil
  edited(state)
end

local function suggestion_block(original,choice)
  local pc=choice.root%12
  local octave=U.clamp(math.floor((original.root-pc)/12+.5),0,(127-pc)//12)
  local block=replace_chord(original,octave*12+pc,choice.kind,choice.inversion)
  if choice.inversion_fixed~=nil then block.stamp_inversion_fixed=choice.inversion_fixed end
  return block
end

local function use_replacement(state,index,replacement)
  local block=state.blocks[index]
  if not block then return end
  replacement.duration,replacement.locked=block.duration,block.locked
  state.blocks[index]=replacement
  select_chord(state,index)
  state.suggestion=nil
  state.notice=nil
  edited(state)
end

local function validate_suggestion(state)
  local panel=state.suggestion
  if panel and (state.selected~=panel.index or state.blocks[panel.index]~=panel.original) then
    state.suggestion=nil
    if panel.comparing then edited(state) end
  end
end

local function audition_blocks(state)
  local panel=state.suggestion
  if not panel or not panel.comparing then return state.blocks end
  local blocks={table.unpack(state.blocks)}
  panel.preview.duration=panel.original.duration
  blocks[panel.index]=panel.preview
  return blocks
end

local function plan_for(app,state)
  validate_suggestion(state)
  local velocity=app.settings.velocity
  if not state.plan or state.plan_velocity~=velocity then
    state.plan,state.duration=Progression.plan(audition_blocks(state),velocity,state.performance)
    state.plan_velocity=velocity
  end
  return state.plan,state.duration
end

local function add(app,state,block)
  edited(state)
  local position=math.min(state.selected+1,#state.blocks+1)
  table.insert(state.blocks,position,block)
  state.count=#state.blocks
  select_chord(state,position)
  state.rhythm=nil
  state.notice=nil
end

local function label(state,block,bass,chord_name)
  bass=bass or Music.stamp_pitches(block,block.root)[1]
  local name=root_name(state,block.root)..Music.chord_suffix(chord_name or block.chord_name)
  if bass%12~=block.root%12 then name=name..'/'..root_name(state,bass) end
  return name
end

local function voiced_bass_hint(state,pitch,label_bass)
  if pitch%12==label_bass%12 then return '' end
  return '\nVoiced bass '..root_name(state,pitch)
end

local function play(app,state,first,last,loop,qn,tail)
  local options={performance=state.performance,with_midi=state.with_midi,
    melody=state.melody and state.melody.notes}
  if Progression.audition(app,audition_blocks(state),first,last,loop,qn,options) then
    state.playback=app.audition.sequence
    state.solo_chord=nil
    state.playback_range={first=first,last=last,tail=tail==true}
    state.playback_qn=qn
    state.playback_dirty=false
    state.notice=nil
  else
    state.notice='Enable MIDI preview to audition the progression.'
  end
end

local function audition_alone(app,state,blocks,index,qn)
  if Progression.audition(app,blocks,index,index,false,qn,{performance=state.performance}) then
    state.playback,state.playback_range=app.audition.sequence,nil
    local block=blocks[index]
    local pitches,kind=Progression.preview_pitches(block,state.performance)
    state.solo_chord={root=block.root,chord_name=kind,pitches=pitches,label_bass=pitches[1]}
    state.notice=nil
  else
    state.notice='Enable MIDI preview to audition the chord.'
  end
end

local function refresh_playback(app,state,qn)
  if state.playback_qn==qn and not state.playback_dirty then return end
  state.playback_dirty=false
  state.playback_qn=qn
  local range=state.playback_range
  if not range or not state.playback or app.audition.sequence~=state.playback then return end
  if #state.blocks==0 then stop(app,state);return end
  local first=math.min(range.first,#state.blocks)
  local last=range.tail and #state.blocks or math.min(range.last,#state.blocks)
  Progression.audition(app,audition_blocks(state),first,last,state.playback.loop,qn,
    {performance=state.performance,with_midi=state.with_midi,
      melody=state.melody and state.melody.notes,update=true})
end

local function harmony_snapshot(blocks)
  local result={}
  for i,block in ipairs(blocks) do
    result[i]={root=block.root,kind=block.chord_name,inversion=block.stamp_inversion,voicing=block.stamp_voicing,
      inversion_fixed=block.stamp_inversion_fixed}
  end
  return result
end

local function harmonization_shape(state)
  local values={state.scale_root,state.scale_name,tostring(state.extensions)}
  local durations={}
  for i,block in ipairs(state.blocks) do
    durations[i]=block.duration
    values[#values+1]=string.format('%.17g',block.duration)
  end
  return table.concat(values,'|'),durations
end

local function same_harmony(a,b)
  for i,chord in ipairs(a) do
    if chord.root%12~=b[i].root%12 or chord.kind~=b[i].kind then return false end
  end
  return true
end

local function harmonizations(app,state)
  if #state.blocks==0 then return end
  local signature,durations=harmonization_shape(state)
  local bank=state.harmonizations
  if bank and bank.signature==signature then return bank end
  if state.timeline_drag and bank then return bank end

  -- A new rhythm or tonal context needs a new fit. Keep the currently
  -- sounding harmony as the first option and rank others at these timings.
  local current=harmony_snapshot(state.blocks)
  local _,_,generated=Melody.harmonize(state.melody,draft_settings(app,state),state.extensions,durations)
  local options={current}
  for _,variant in ipairs(generated or {}) do
    if not same_harmony(current,variant) then
      options[#options+1]=variant
      if #options==4 then break end
    end
  end
  bank={signature=signature,options=options,active=1}
  state.harmonizations=bank
  return bank
end

local function harmonization_picker(app,state)
  local bank=harmonizations(app,state)
  if not bank or #bank.options<2 then return end
  local I,c=app.ImGui,app.ctx
  I.TextDisabled(c,'Harmonization')
  for index,option in ipairs(bank.options) do
    I.SameLine(c)
    if I.RadioButton(c,index..'##harmonization',index==bank.active) and index~=bank.active then
      bank.options[bank.active]=harmony_snapshot(state.blocks)
      for i,chord in ipairs(option) do
        local block=state.blocks[i]
        configure_chord(block,chord.root,chord.kind,chord.inversion,chord.voicing)
        block.stamp_inversion_fixed=chord.inversion_fixed
      end
      bank.active=index
      state.suggestion,state.saved_progression,state.notice=nil,nil,nil
      edited(state)
    end
  end
end

local function harmonize_selected(app,state)
  local melody,notice=Progression.selected_melody(app)
  if not melody then state.notice=notice;return end
  local settings=draft_settings(app,state)
  local plan,options
  plan,notice,options=Melody.harmonize(melody,settings,state.extensions)
  if not plan then state.notice=notice;return end

  local blocks={}
  for i,chord in ipairs(plan) do
    local block=Progression.block(settings,chord.root,chord.kind)
    block.duration=chord.duration
    block.stamp_inversion,block.stamp_voicing=0,'Close'
    blocks[i]=block
  end
  state.blocks,state.count=blocks,#blocks
  select_chord(state,1)
  state.melody,state.loop,state.with_midi=melody,true,true
  state.suggestion,state.saved_progression,state.rhythm,state.notice=nil,nil,nil,nil
  options[1]=harmony_snapshot(blocks)
  state.harmonizations={signature=harmonization_shape(state),options=options,active=1}
  edited(state)
  local range=state.playback_range
  local duration=reaper.TimeMap2_QNToTime(0,melody.ending)-reaper.TimeMap2_QNToTime(0,melody.start)
  if range and state.playback and app.audition.sequence==state.playback and range.first==1 and range.tail
    and math.abs(state.playback_qn-melody.start)<1e-8 and math.abs(state.playback.duration-duration)<1e-8 then
    state.playback.loop=true
  else
    play(app,state,1,#blocks,true,melody.start,true)
  end
  return melody.start
end

local function starter_length(app,qn)
  local take=app.multi_edit_mode and (app.multi_creation_take or app.take) or app.take
  if not Take.valid(take) then return 2 end
  local first,last=Take.item_start_qn(take),Take.item_end_qn(take)
  if qn<first or qn>=last then return 2 end
  return U.clamp(math.floor((last-qn)*4)/16,.125,2)
end

local function load_preset(app,state,index,qn,preserve,count_override)
  local settings=draft_settings(app,state)
  local preset=Draft.presets[index]
  local shape=Draft.shape(settings,preset)
  local count=count_override or (preserve and math.max(1,state.count or #state.blocks) or #shape)
  if preserve then
    for i,block in ipairs(state.blocks) do if block.locked then count=math.max(i,count) end end
  end
  local same_count=#state.blocks==count
  local blocks={}
  for i=1,count do
    local previous=state.blocks[i]
    if preserve and previous and previous.locked then
      blocks[i]=previous
    else
      local step=(i-1)%#shape+1
      local root,kind=Draft.preset_chord(settings,preset,shape[step],step,state.extensions)
      local block
      if preserve and previous then
        block=suggestion_block(previous,{root=root,kind=kind})
      else
        block=Progression.block(settings,root,kind)
        block.stamp_inversion,block.stamp_voicing=0,'Close'
      end
      block.duration=(preserve or same_count) and previous and previous.duration or state.default_duration
      blocks[i]=block
    end
  end
  if preserve and state.fit_melody then
    local position=qn
    local duration=0
    for _,block in ipairs(blocks) do duration=duration+block.duration end
    local melody=state.melody and state.melody.notes or Progression.context_notes(app,qn,qn+duration)
    for i,block in ipairs(blocks) do
      local ending=position+block.duration
      if not block.locked then
        local weights={}
        for _,note in ipairs(melody) do
          local length=math.min(note.e,ending)-math.max(note.s,position)
          if length>0 then weights[note.pitch%12]=(weights[note.pitch%12] or 0)+length/block.duration end
        end
        if next(weights) then
          local choices=Draft.alternatives(settings,blocks,i,state.extensions,weights)
          local original=Music.stamp_pitches(block,block.root)
          local original_weight=0
          for _,pitch in ipairs(original) do original_weight=original_weight+(weights[pitch%12] or 0) end
          local best
          for _,choice in ipairs(choices) do
            local weight=0
            for _,interval in ipairs(Music.chords[choice.kind]) do
              weight=weight+(weights[(choice.root+interval)%12] or 0)
            end
            if weight>original_weight+1e-8 then best=choice;original_weight=weight end
          end
          if best then blocks[i]=suggestion_block(block,best) end
        end
      end
      position=ending
    end
  end
  edited(state)
  if not same_count then state.rhythm=nil end
  state.blocks,state.preset,state.count=blocks,index,#blocks
  state.saved_progression=nil
  state.suggestion=nil
  state.category=Draft.presets[index].category
  select_chord(state,U.clamp(state.selected,1,#blocks))
  state.notice=nil
end

local function project_ruler(app,draw,x,y,ruler_bottom,bottom,px,qn,extent,z)
  local I,T=app.ImGui,app.theme
  local index,first,last=reaper.TimeMap_QNToMeasures(0,qn)
  if not first or not last then return end
  local finish=qn+extent
  local measure_line=blend(T.panel,T.bar or T.grid,.44)
  local beat_line=blend(T.panel,T.beat or T.grid,.20)
  for _=1,512 do
    if first>=finish or last<=first then break end
    local _,denom=reaper.TimeMap_GetTimeSigAtTime(0,reaper.TimeMap2_QNToTime(0,first+.000001))
    local beat=4/((denom and denom>0) and denom or 4)
    if first>=qn-1e-8 then
      local at=x+math.max(0,first-qn)*px
      I.DrawList_AddLine(draw,at,ruler_bottom-7*z,at,bottom,measure_line,z)
      I.DrawList_AddText(draw,at+8*z,y+3*z,T.ruler_text or T.hint,Grid.measure_label(first,index))
    end
    if beat*px>=10*z then
      for at=first+beat,math.min(last-1e-8,finish),beat do
        if at>=qn-1e-8 then
          local bx=x+math.max(0,at-qn)*px
          I.DrawList_AddLine(draw,bx,ruler_bottom-4*z,bx,bottom,beat_line,z)
          if first<qn and beat*px>=38*z then
            local beat_index=math.floor((at-first)/beat+.5)+1
            I.DrawList_AddText(draw,bx+8*z,y+3*z,T.hint,Grid.measure_label(first,index)..'.'..beat_index)
          end
        end
      end
    end
    index,first,last=reaper.TimeMap_QNToMeasures(0,last+.000001)
    if not first or not last then break end
  end
end

local function reorder_chords(state,drag,destination)
  local blocks=state.blocks
  local moving,order,durations={},{},{}
  local position=1
  for i,block in ipairs(blocks) do
    durations[i]=block.duration
    if drag.selection[block] then
      moving[#moving+1]=block
    else
      order[#order+1]=block
      if i<destination then position=position+1 end
    end
  end
  for i=#moving,1,-1 do table.insert(order,position,moving[i]) end
  local changed=false
  for i,block in ipairs(order) do
    if block~=blocks[i] then changed=true;break end
  end
  if not changed then return false end

  local range=state.playback_range
  local playing_from=range and (not range.tail or range.first>1) and blocks[range.first]
  local panel=state.suggestion
  local audition=panel and panel.comparing and panel.original
  local focus=audition or drag.block
  -- Durations belong to the timeline slots when changing the chord order.
  for i,block in ipairs(order) do
    blocks[i],block.duration=block,durations[i]
    if block==playing_from then
      range.first=i
      if not range.tail then range.last=i end
    end
    if block==audition then panel.index=i end
    if block==focus then state.selected=i end
  end
  if drag.selection~=state.chord_selection then state.chord_selection=nil end
  state.chord_anchor=nil
  if not audition then state.suggestion=nil end
  edited(state)
  return true
end

local function timeline(app,state,z,qn,h)
  local I,c,T,s=app.ImGui,app.ctx,app.theme,app.settings
  local blocks=state.blocks
  local plan,duration=plan_for(app,state)
  local available=math.max(1,I.GetContentRegionAvail(c))
  local drag=state.timeline_drag
  local px=drag and drag.px or math.max(30*z,available/math.max(1,duration))
  local content=math.max(available,duration*px)
  local overflow=content>available+1
  local ruler,header=21*z,23*z
  local flags=I.WindowFlags_NoScrollWithMouse|(overflow and I.WindowFlags_HorizontalScrollbar or I.WindowFlags_NoScrollbar)
  if not I.BeginChild(c,'##progression_lane',0,h+(overflow and I.GetStyleVar(c,I.StyleVar_ScrollbarSize) or 0),0,flags) then
    if drag and not I.IsMouseDown(c,I.MouseButton_Left) then state.timeline_drag=nil end
    return
  end
  local x,y=I.GetCursorScreenPos(c)
  local mx,my=I.GetMousePos(c)
  local beat=(mx-x)/px
  I.InvisibleButton(c,'##timeline_surface',content,h)
  if overflow then
    local wheel=Controls.wheel(app,drag~=nil)
    if wheel~=0 then I.SetScrollX(c,I.GetScrollX(c)-wheel*48*z) end
    if drag and drag.moved and not drag.resize and I.IsMouseDown(c,I.MouseButton_Left)
      and my>=y+ruler and my<=y+h then
      local scroll=I.GetScrollX(c)
      local left,margin=x+scroll,28*z
      local direction=U.clamp((mx-left-available+margin)/margin,0,1)-U.clamp((left+margin-mx)/margin,0,1)
      if direction~=0 then I.SetScrollX(c,scroll+direction*720*z*I.GetDeltaTime(c)) end
    end
  end
  local point_hit
  if my>=y+ruler and my<=y+h then
    for i,chord in ipairs(plan) do
      if beat>=chord.s and beat<chord.e then point_hit=i;break end
    end
  end
  local hit=I.IsItemHovered(c) and point_hit or nil
  local drop_target
  if not drag and point_hit and I.BeginDragDropTarget(c) then
    drop_target=state.replacement_drag and point_hit or nil
    local accepted,payload=I.AcceptDragDropPayload(c,replacement_payload,I.DragDropFlags_AcceptNoDrawDefaultRect or 0)
    if accepted and type(payload)=='string' then
      local root,kind,inversion,fixed=payload:match('^(%d+),([^,]+),(%d*),([01])$')
      root=tonumber(root)
      if root and root<=127 and Music.chords[kind] then
        local panel=state.suggestion
        local replacement=point_hit==state.selected and panel and panel.preview and state.replacement_preview_drag
          and panel.preview or suggestion_block(blocks[point_hit],{root=root,kind=kind,
            inversion=tonumber(inversion),inversion_fixed=fixed=='1' or nil})
        use_replacement(state,point_hit,replacement)
        plan,duration=plan_for(app,state)
      end
    end
    I.EndDragDropTarget(c)
  end
  local edge=hit and mx>=x+plan[hit].e*px-math.min(9*z,blocks[hit].duration*px*.4)
  if hit and not drag then
    local block=blocks[hit]
    local group=state.chord_selection and state.chord_selection[block] and state.chord_selection
    local mods=U.mods(I,c)
    local selecting=mods.shift or mods.ctrl
    if edge and not selecting then I.SetMouseCursor(c,I.MouseCursor_ResizeEW) end
    if I.IsMouseClicked(c,I.MouseButton_Right) then
      audition_alone(app,state,audition_blocks(state),hit,qn)
    elseif selecting and I.IsMouseClicked(c,I.MouseButton_Left) then
      extend_selection(state,hit,mods.shift)
    elseif not edge and not group and I.IsMouseDoubleClicked(c,I.MouseButton_Left) then
      select_chord(state,hit)
      state.open_replacements=true
    elseif I.IsMouseClicked(c,I.MouseButton_Left) then
      group=not edge and group
      if not (state.suggestion and state.suggestion.comparing) then
        if group then state.selected=hit else select_chord(state,hit) end
      end
      state.timeline_drag={index=hit,block=block,selection=group or {[block]=true},resize=edge,
        px=px,beat=beat,mx=mx,duration=block.duration,rhythm=state.rhythm}
    elseif not edge then
      local chord=plan[hit]
      I.SetTooltip(c,label(state,audition_blocks(state)[hit],chord.label_bass,chord.chord_name)..' · '..Grid.label(blocks[hit].duration)
        ..voiced_bass_hint(state,chord.pitches[1],chord.label_bass)
        ..'\nShift-click to select a range. Ctrl/Command-click to toggle.'
        ..'\nDrag a selected chord to move the selection. Right-click to hear a chord.')
    end
  end

  local destination
  if drag then
    local block=blocks[drag.index]
    if block~=drag.block or I.IsKeyPressed(c,I.Key_Escape) then
      if block==drag.block and drag.resize then
        block.duration=drag.duration
        edited(state)
        state.rhythm=drag.rhythm
        plan,duration=plan_for(app,state)
      end
      state.timeline_drag=nil
    else
      local moved=math.abs(mx-drag.mx)>3*z or drag.moved
      drag.moved=moved
      if moved and drag.resize then
        local step=U.snap_mode(s)~='off' and not I.IsKeyDown(c,I.Mod_Alt) and s.grid_qn or 1/960
        local length=drag.duration+U.snap(beat-drag.beat,step)
        length=U.clamp(length,.125,64)
        if length~=block.duration then
          edited(state)
          state.rhythm=nil
          block.duration=length
          plan,duration=plan_for(app,state)
        end
      elseif moved then
        destination=1
        for _,chord in ipairs(plan) do
          if beat>=(chord.s+chord.e)*.5 then destination=destination+1 end
        end
      end
      if not I.IsMouseDown(c,I.MouseButton_Left) then
        state.timeline_drag=nil
        if destination then
          if reorder_chords(state,drag,destination) then plan,duration=plan_for(app,state) end
          destination=nil
        elseif not moved then
          select_chord(state,drag.index)
          plan,duration=plan_for(app,state)
        end
      end
    end
  end

  local d=I.GetWindowDrawList(c)
  local visible_blocks=audition_blocks(state)
  local right=x+duration*px
  local bottom=y+h
  local note_top=y+ruler+header
  local note_height=h-ruler-header-10*z
  local low,high=127,0
  for _,chord in ipairs(plan) do
    for _,note in ipairs(chord.notes) do low=math.min(low,note.pitch);high=math.max(high,note.pitch) end
  end
  local pitch_span=math.max(12,high-low+2)
  local pitch_center=(low+high)*.5
  local function pitch_y(pitch) return note_top+note_height*(.5+(pitch_center-pitch)/pitch_span) end
  local background_right=math.max(x+available,right)
  local ruler_bottom=y+ruler
  local rounding=7*z
  I.DrawList_AddRectFilled(d,x,y,background_right,bottom,T.panel,rounding)
  I.DrawList_AddRectFilled(d,x,y,background_right,ruler_bottom,blend(T.panel,T.ruler_top,.76),rounding,I.DrawFlags_RoundCornersTop)
  I.DrawList_AddLine(d,x,ruler_bottom,background_right,ruler_bottom,blend(T.panel,T.grid,.48),z)
  if #blocks==0 then I.DrawList_AddText(d,x+10*z,y+ruler+10*z,T.hint,'Add a chord or load a progression preset.') end
  local playing=state.playback_range and app.audition.sequence==state.playback and state.playback.block
  local selection=state.chord_selection
  local card=blend(T.panel,T.panel2,.68)
  for i,chord in ipairs(plan) do
    local left,ending=x+chord.s*px,x+chord.e*px
    local inset=math.min(2*z,(ending-left)*.2)
    local chosen=state.selected==i or selection and selection[blocks[i]]
    local emphasis=drop_target==i and .24 or chosen and .14 or playing==i and .08 or hit==i and .045 or 0
    I.DrawList_AddRectFilled(d,left+inset,ruler_bottom+3*z,ending-inset,bottom-3*z,blend(card,T.accent,emphasis),5*z)
  end
  project_ruler(app,d,x,y,ruler_bottom,bottom,px,qn,(background_right-x)/px,z)
  for i,chord in ipairs(plan) do
    local left,ending=x+chord.s*px,x+chord.e*px
    local active=state.selected==i or selection and selection[blocks[i]] or drop_target==i
    local inset=math.min(2*z,(ending-left)*.2)
    if active then
      I.DrawList_AddRect(d,left+inset,ruler_bottom+3*z,ending-inset,bottom-3*z,T.accent,5*z,I.DrawFlags_None,
        (drop_target==i or state.selected==i and selection) and 1.8*z or z)
    end
    I.DrawList_PushClipRect(d,left+inset,ruler_bottom+3*z,ending-inset,bottom-3*z,true)
    local comparing=visible_blocks[i]~=blocks[i]
    local name=label(state,visible_blocks[i],chord.label_bass,chord.chord_name)..(blocks[i].locked and ' · Locked' or '')
    I.DrawList_AddText(d,left+10*z,ruler_bottom+6*z,comparing and T.accent or T.text,name)
    local length=Grid.label(blocks[i].duration)
    local length_width=I.CalcTextSize(c,length)
    if ending-left>I.CalcTextSize(c,name)+length_width+31*z then
      I.DrawList_AddText(d,ending-length_width-10*z,ruler_bottom+6*z,T.hint,length)
    end
    local note_color=playing==i and blend(T.accent,T.text,.24) or T.note
    for _,note in ipairs(chord.notes) do
      local top=pitch_y(note.pitch)
      local start=math.max(left+inset+3*z,x+note.qn*px)
      local finish=math.min(ending-inset-3*z,x+note.e*px)
      if start<finish then
        local color=blend(card,note_color,.53+.47*note.vel/127)
        I.DrawList_AddRectFilled(d,start,top-1.25*z,finish,top+1.25*z,color,1.25*z)
      end
    end
    I.DrawList_PopClipRect(d)
    if ending-left>15*z then
      local handle=hit==i and T.hint or blend(card,T.hint,.52)
      for offset=6,9,3 do I.DrawList_AddLine(d,ending-offset*z,bottom-11*z,ending-offset*z,bottom-6*z,handle,z) end
    end
  end
  if playing and state.playback_range then
    local sequence=state.playback
    local origin=plan[state.playback_range.first]
    if origin then
      local start_time=reaper.TimeMap2_QNToTime(0,state.playback_qn+origin.s)
      local play_qn=reaper.TimeMap2_timeToQN(0,start_time+reaper.time_precise()-sequence.started)
      local at=x+(play_qn-qn)*px
      if at>=x and at<=right then
        I.DrawList_AddLine(d,at,y+2*z,at,bottom-2*z,T.accent,1.2*z)
        I.DrawList_AddTriangleFilled(d,at-3.5*z,y+1*z,at+3.5*z,y+1*z,at,y+6*z,T.accent)
      end
    end
  end
  if destination then
    local at=x+(plan[destination] and plan[destination].s or duration)*px
    I.DrawList_AddLine(d,at,y+ruler,at,bottom,T.accent,2*z)
  end
  I.EndChild(c)
end

local function sample_keys_popup(app,state)
  local I,c=app.ImGui,app.ctx
  if not I.BeginPopup(c,'##sample_keys') then return end
  local chords={}
  for i,block in ipairs(state.blocks) do
    chords[i]={root=block.root,duration=block.duration,pitches=Progression.preview_pitches(block,state.performance)}
  end
  local matches=Tonality.sample_keys(chords,state.scale_root,state.scale_name)
  if #matches>0 then
    local exact=#matches[1].outside==0
    I.TextDisabled(c,exact and 'Sample labels that fit all chord tones' or 'Closest sample labels')
    local limit=exact and #matches or math.min(3,#matches)
    for i=1,limit do
      local match=matches[i]
      if exact and #match.outside>0 then break end
      local name=root_name({scale_root=match.key,scale_name=match.scale},match.key)..' '..match.scale
      local detail=outside_text(match.outside)
      if detail~='' then name=name..'  ·  '..detail end
      if match.reference then name=name..'  ·  Selected scale' end
      I.Text(c,name)
    end
  end
  I.EndPopup(c)
end

local function scale_guide(app,state,z)
  local I,c,T=app.ImGui,app.ctx,app.theme
  local sequence=state.playback
  local active=sequence and app.audition.sequence==sequence
  local playing=active and state.playback_range and sequence.block
  local block,chord,prefix
  if active and state.solo_chord then
    block,chord,prefix=state.solo_chord,state.solo_chord,'Preview '
  else
    local index=playing or state.selected
    chord=plan_for(app,state)[index]
    if chord then block=audition_blocks(state)[index] end
    prefix=playing and 'Playing ' or ''
  end
  local tones={}
  if chord then
    for _,pitch in ipairs(chord.pitches) do tones[pitch%12]=true end
  end

  local scale,names=scale_notes(state)
  local available=I.GetContentRegionAvail(c)
  local height=I.GetTextLineHeight(c)
  local draw=I.GetWindowDrawList(c)
  I.BeginGroup(c)
  I.BeginDisabled(c,#state.blocks==0)
  if I.SmallButton(c,'Sample keys') then I.OpenPopup(c,'##sample_keys') end
  I.EndDisabled(c)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Find sample labels that fit the chords in this draft.') end
  local button_left=I.GetItemRectMin(c)
  local button_right=I.GetItemRectMax(c)
  local used,degree=button_right-button_left+8*z+I.CalcTextSize(c,'Scale notes'),nil
  I.SameLine(c,0,8*z)
  I.TextDisabled(c,'Scale notes')
  for i,interval in ipairs(scale) do
    local pc=(state.scale_root+interval)%12
    if #scale==7 and block and pc==block.root%12 then degree=i end
    local width=I.CalcTextSize(c,names[pc])+8*z
    if used+3*z+width<=available then I.SameLine(c,0,3*z);used=used+3*z else used=0 end
    local x,y=I.GetCursorScreenPos(c)
    I.Dummy(c,width,height)
    if tones[pc] then I.DrawList_AddRectFilled(draw,x,y,x+width,y+height,blend(T.panel2,T.accent,.35),3*z) end
    I.DrawList_AddText(draw,x+4*z,y,tones[pc] and T.text or T.hint,names[pc])
    used=used+width
  end
  I.EndGroup(c)
  if I.IsItemHovered(c) then I.SetTooltip(c,'The highlighted scale notes are chord tones.') end
  if chord then
    local status=prefix..label(state,block,chord.label_bass,chord.chord_name)
    if degree then status=status..'  ·  Degree '..degree end
    local outside=outside_text(Tonality.outside_scale(state.scale_root,state.scale_name,chord.pitches))
    if outside~='' then status=status..'  ·  '..outside end
    local left=I.GetItemRectMin(c)
    local right=I.GetItemRectMax(c)
    if right-left+12*z+I.CalcTextSize(c,status)<=available then I.SameLine(c,0,12*z) end
    I.PushTextWrapPos(c,0)
    I.TextColored(c,T.text,status)
    I.PopTextWrapPos(c)
  end
  sample_keys_popup(app,state)
end

local function suggestion_choices(app,state,panel,qn)
  local blocks,s=state.blocks,state
  local start=qn
  for i=1,panel.index-1 do start=start+blocks[i].duration end
  local ending=start+panel.original.duration
  local prior=blocks[panel.index-1] or blocks[#blocks]
  local following=blocks[panel.index+1] or blocks[1]
  local take=app.multi_edit_mode and (app.multi_creation_take or app.take) or app.take
  local revision=reaper.GetProjectStateChangeCount(0)
  local context=table.concat({s.scale_root,s.scale_name,tostring(state.extensions),
    start,ending,prior.root,prior.chord_name,following.root,following.chord_name,
    panel.original.root,panel.original.chord_name,tostring(take),revision},'|')
  if panel.context~=context then
    panel.context=context
    local weights={}
    local melody=state.melody and state.melody.notes or Progression.context_notes(app,start,ending)
    for _,note in ipairs(melody) do
      local pc=note.pitch%12
      local sounding=math.min(note.e,ending)-math.max(note.s,start)
      if sounding>0 then weights[pc]=(weights[pc] or 0)+sounding/(ending-start) end
    end
    panel.choices=Draft.alternatives(s,blocks,panel.index,state.extensions,weights,true)
  end
  return panel.choices
end

local function hear_replacement(app,state,qn)
  if not state.playback_range or app.audition.sequence~=state.playback then
    play(app,state,1,#state.blocks,state.loop,qn,true)
  end
end

local function end_audition(state,panel)
  panel.choice,panel.preview,panel.comparing=nil,nil,nil
  edited(state)
end

local function matches_choice(a,b)
  return a and a.root%12==b.root%12 and a.kind==b.kind
end

local function replacement_choices(app,state,panel,qn)
  local choices={}
  local in_key=state.replacement_view=='In key'
  if state.replacement_view=='Suggested' then
    choices=suggestion_choices(app,state,panel,qn)
  elseif state.replacement_view=='All chords' then
    local root=state.replacement_root or panel.original.root%12
    for i,kind in ipairs(Music.chord_order) do choices[i]={root=60+root,kind=kind} end
    return choices
  else
    local settings=state
    local scale=Music.scales[settings.scale_name] or Music.scales.Major
    for degree=1,#scale do
      local root,triad=Draft.chord_at(settings,degree,false)
      local _,seventh=Draft.chord_at(settings,degree,true)
      choices[#choices+1]={root=root,kind=triad}
      if seventh~=triad then choices[#choices+1]={root=root,kind=seventh} end
    end
  end
  if in_key or (state.performance.extension and state.performance.extension~='As written') then
    local unique,positions={},{}
    for _,choice in ipairs(choices) do
      local block=suggestion_block(panel.original,choice)
      local pitches,kind=Progression.preview_pitches(block,state.performance)
      if not in_key or #Tonality.outside_scale(state.scale_root,state.scale_name,pitches)==0 then
        local key=(choice.root%12)..':'..kind
        if not positions[key] then
          unique[#unique+1]=choice
          positions[key]=#unique
        elseif matches_choice(panel.choice,choice) then
          unique[positions[key]]=choice
        end
      end
    end
    return unique
  end
  return choices
end

local function replacement_card(app,z,id,title,scale_names,pitches,selected,width,height)
  local I,c,T=app.ImGui,app.ctx,app.theme
  local x,y=I.GetCursorScreenPos(c)
  local clicked=I.InvisibleButton(c,'##'..id,width,height)
  local hot=I.IsItemHovered(c)
  local draw=I.GetWindowDrawList(c)
  local depth=selected and .23 or hot and .13 or .04
  I.DrawList_AddRectFilled(draw,x,y,x+width,y+height,blend(T.panel,T.accent,depth),5*z)
  I.DrawList_AddRect(draw,x,y,x+width,y+height,selected and T.accent or blend(T.panel,T.grid,.74),5*z)
  I.DrawList_PushClipRect(draw,x+8*z,y,x+width-7*z,y+height,true)
  I.DrawList_AddText(draw,x+9*z,y+7*z,T.text,title)
  local note_x,seen=x+9*z,{}
  for _,pitch in ipairs(pitches) do
    local pc=pitch%12
    if not seen[pc] then
      local scale_name=scale_names[pc]
      local note=scale_name or Music.roots[pc+1]
      I.DrawList_AddText(draw,note_x,y+height-19*z,scale_name and T.hint or T.accent,note)
      note_x=note_x+I.CalcTextSize(c,note)+6*z
      seen[pc]=true
    end
  end
  local title_width=I.CalcTextSize(c,title)
  local space=math.min(24*z,width-title_width-29*z)
  if space>=12*z then
    local low,high=pitches[1],pitches[#pitches]
    local color=selected and T.accent or blend(T.panel,T.note,.65)
    for _,pitch in ipairs(pitches) do
      local top=y+11*z+14*z*(high-pitch)/math.max(12,high-low)
      I.DrawList_AddLine(draw,x+width-9*z-space,top,x+width-9*z,top,color,1.3*z)
    end
  end
  I.DrawList_PopClipRect(draw)
  return clicked,hot
end

local function replacement_grid(app,state,panel,z,qn)
  local I,c=app.ImGui,app.ctx
  local block=panel.original
  local available=I.GetContentRegionAvail(c)
  local gap=6*z
  local choices=replacement_choices(app,state,panel,qn)
  if #choices==0 then I.TextDisabled(c,'No chord choices in this scale.');return end
  local _,scale_names=scale_notes(state)
  local max_columns=math.max(1,math.min(6,math.floor(available/(105*z))))
  local columns=math.max(1,math.ceil(#choices/math.max(1,math.ceil(#choices/max_columns))))
  local rows=math.ceil(#choices/columns)
  local card_height=46*z
  local height=math.max(1,math.min(3,rows))*(card_height+gap)+gap
  if not I.BeginChild(c,'##replacement_cards',0,height) then return end
  available=I.GetContentRegionAvail(c)
  if rows>3 then available=math.min(available,I.GetWindowWidth(c)-I.GetStyleVar(c,I.StyleVar_ScrollbarSize)) end
  local width=math.min(148*z,(available-(columns-1)*gap)/columns)
  for i,choice in ipairs(choices) do
    if (i-1)%columns~=0 then I.SameLine(c,0,gap) end
    local selected=matches_choice(panel.choice,choice)
    local replacement=selected and panel.preview or suggestion_block(block,choice)
    local pitches,chord_name,bass
    if selected and panel.comparing then
      local rendered=plan_for(app,state)[panel.index]
      pitches,chord_name,bass=rendered.pitches,rendered.chord_name,rendered.label_bass
    else
      pitches,chord_name=Progression.preview_pitches(replacement,state.performance)
      bass=pitches[1]
    end
    local sounded=label(state,replacement,bass,chord_name)
    local title=state.replacement_view=='All chords' and not selected and label(state,replacement) or sounded
    local id='replace_'..choice.root%12 ..'_'..choice.kind
    local clicked,hot=replacement_card(app,z,id,title,scale_names,pitches,selected,width,card_height)
    if clicked then
      use_replacement(state,panel.index,replacement)
      hear_replacement(app,state,qn)
      break
    elseif hot and I.IsMouseClicked(c,I.MouseButton_Right) then
      if I.IsKeyDown(c,I.Mod_Alt) then
        if selected and panel.comparing then
          end_audition(state,panel)
        else
          panel.choice,panel.preview,panel.comparing=choice,replacement,true
          edited(state)
          hear_replacement(app,state,qn)
        end
      else
        local slot=plan_for(app,state)[panel.index]
        audition_alone(app,state,{replacement},1,qn+slot.s)
      end
    end
    if I.BeginDragDropSource(c) then
      state.replacement_drag=true
      state.replacement_preview_drag=selected and true or nil
      local fixed=selected and replacement.stamp_inversion_fixed==true
      I.SetDragDropPayload(c,replacement_payload,table.concat({replacement.root,replacement.chord_name,
        fixed and replacement.stamp_inversion or '',fixed and '1' or '0'},','))
      I.Text(c,title)
      I.EndDragDropSource(c)
    elseif hot then
      local detail=choice.dominant and ('Leads to '..root_name(state,choice.dominant)) or sounded
      detail=detail..voiced_bass_hint(state,pitches[1],bass)
      local outside=outside_text(Tonality.outside_scale(state.scale_root,state.scale_name,pitches))
      if outside~='' then detail=detail..'\n'..outside end
      if choice.melody_fit then
        detail=detail..string.format('\nFits %.0f%% of note duration in this slot',choice.melody_fit*100)
      end
      I.SetTooltip(c,detail..'\nRight-click to hear the chord. Alt/Option + right-click to hear it in the loop.'
        ..'\nClick or drag to replace.')
    end
  end
  I.EndChild(c)
end

local function replacements(app,state,z,qn)
  local I,c=app.ImGui,app.ctx
  validate_suggestion(state)
  local block=state.blocks[state.selected]
  if not block then
    I.TextDisabled(c,'Select a chord to see replacements.')
    return
  end
  if not state.suggestion then
    state.suggestion={index=state.selected,original=block}
  end
  local panel=state.suggestion
  local available=I.GetContentRegionAvail(c)
  section_heading(app,z,'Replace chord '..state.selected)
  if state.open_replacements and not I.IsItemVisible(c) then I.SetScrollHereY(c,0) end
  state.open_replacements=nil

  state.replacement_view=state.replacement_view or 'In key'
  for index,view in ipairs(replacement_views) do
    if index>1 then I.SameLine(c) end
    if action(app,view..'##replacement_view',true,state.replacement_view==view) then state.replacement_view=view end
    if I.IsItemHovered(c) then
      if view=='In key' then I.SetTooltip(c,'Every chord tone fits the selected scale.') end
      if view=='Suggested' then I.SetTooltip(c,'Matches the neighboring chords and melody. Can include notes outside the scale.') end
    end
  end
  if state.replacement_view=='All chords' then
    if available>325*z then I.SameLine(c,0,12*z) end
    I.SetNextItemWidth(c,56*z)
    local root,changed=Controls.combo(app,'##replacement_root',pitch_classes,state.replacement_root or block.root%12,
      function(pitch) return root_name(state,pitch) end)
    if changed then state.replacement_root=root end
  end

  replacement_grid(app,state,panel,z,qn)
  if state.suggestion==panel and panel.comparing and I.Button(c,'End audition') then
    end_audition(state,panel)
  end
end

local function add_suggestions(app,state,qn)
  local I,c,s=app.ImGui,app.ctx,draft_settings(app,state)
  if not I.BeginMenu(c,'Add from '..Music.roots[s.scale_root+1]..' '..s.scale_name) then return end
  for _,degree in ipairs((Music.scales[s.scale_name] or Music.scales.Major)) do
    local root=60+s.scale_root+degree
    local pitches=Music.diatonic_chord(s.scale_root,s.scale_name,root,3,0)
    local kind=Music.chord_type(pitches,root)
    if kind then
      local added=I.MenuItem(c,Music.chord_label(pitches,root)..'##degree'..degree)
      local preview=I.IsItemHovered(c) and I.IsMouseClicked(c,I.MouseButton_Right)
      if added or preview then
        local block=Progression.block(s,root,kind)
        block.stamp_inversion=0
        block.stamp_voicing='Close'
        block.duration=state.default_duration
        if added then add(app,state,block) else audition_alone(app,state,{block},1,qn) end
      end
      if I.IsItemHovered(c) then I.SetTooltip(c,'Click to add. Right-click to hear this chord.') end
    end
  end
  I.EndMenu(c)
end

local function chord_inspector(app,state,z,qn)
  local I,c=app.ImGui,app.ctx
  local blocks=state.blocks
  local index=state.selected
  local original=blocks[index]
  if not original then I.TextDisabled(c,'Select a chord to edit it.');return end
  local panel=state.suggestion
  local comparing=panel and panel.comparing
  local block=comparing and panel.preview or original
  local title=comparing and 'Preview' or 'Chord '..index
  local rendered=plan_for(app,state)[index]
  section_heading(app,z,title..'  ·  '..label(state,block,rendered.label_bass,rendered.chord_name),comparing)
  local label_width=math.max(93*z,I.CalcTextSize(c,'Strum spacing')+9*z)
  local function chord_field(name,width) return field(app,name,label_width,width) end
  local root,root_changed=Controls.combo(app,chord_field('Root',56*z),pitch_classes,block.root%12,
    function(pitch) return root_name(state,pitch) end)
  I.SameLine(c,0,8*z)
  I.SetNextItemWidth(c,84*z)
  local octave_changed,octave=I.DragInt(c,'##octave',block.root//12-1,1,-1,9,'Octave %d')
  octave=Controls.wheel_value(app,octave or block.root//12-1,1,-1,9)
  if root_changed or octave_changed or octave~=block.root//12-1 then
    local base=math.min(U.clamp(octave,-1,9)+1,(127-root)//12)
    block.root=base*12+root
    edited(state)
  end
  local length,length_changed=Controls.combo(app,chord_field('Duration'),durations,original.duration,Grid.label)
  if comparing and I.IsItemHovered(c) then I.SetTooltip(c,'Duration applies to the chord slot.') end
  if length_changed then
    edited(state)
    state.rhythm=nil
    original.duration=length
  end
  local performance=state.performance
  local supports_strum=Progression.supports_strum(performance.mode)
  local global_strum=supports_strum and performance.strum and performance.strum~='Per chord'
  local has_strum=supports_strum and not global_strum
  local global_voicing=performance.voicing and performance.voicing~='Per chord'
  local global_velocity=performance.velocity_humanize~=nil
  local global_extension=rendered.chord_name~=block.chord_name
  local auto_inversion=performance.voice_leading==true and performance.mode~='Bassline' and #blocks>1
  if ChordControls.draw(app,block,{field=chord_field,auto_inversion=auto_inversion,
    hide_strum=not has_strum,hide_voicing=global_voicing,hide_velocity=global_velocity,
    strum_choice=function(value) return choice_bar(app,z,'Strum',{'Off','Up','Down'},value,{'Off','Up','Down'}) end,
    voicing_choice=function(values,value) return choice_bar(app,z,'Voicing',values,value,values) end,
    sliders=true,beat_ms=quarter_note_ms(qn+rendered.s)}) then
    edited(state)
  end
  if global_voicing or global_strum or global_velocity or global_extension then
    local shared={}
    if global_extension then shared[#shared+1]='extension' end
    if global_voicing then shared[#shared+1]='voicing' end
    if global_strum then shared[#shared+1]='strum' end
    if global_velocity then shared[#shared+1]='velocity' end
    I.TextDisabled(c,'From All chords  ·  '..table.concat(shared,', '))
  end

  if I.Button(c,'Hear chord') then audition_alone(app,state,audition_blocks(state),index,qn) end
  I.SameLine(c)
  local lock_changed,locked=I.Checkbox(c,'Lock',original.locked==true)
  if lock_changed then original.locked=locked end
  if I.IsItemHovered(c) then I.SetTooltip(c,'Keep this chord when generating a variation.') end
  I.SameLine(c)
  if I.Button(c,'More##chord_actions') then I.OpenPopup(c,'##chord_actions') end
  if I.BeginPopup(c,'##chord_actions') then
    if I.MenuItem(c,'Play from here') then play(app,state,index,#blocks,state.loop,qn,true) end
    if I.MenuItem(c,'Duplicate chord') then
      local copy={}
      for key,value in pairs(original) do copy[key]=value end
      copy.locked=false
      add(app,state,copy)
    end
    if I.MenuItem(c,'Remove chord') then
      edited(state)
      table.remove(blocks,index)
      state.count=#blocks>0 and #blocks or 4
      select_chord(state,math.min(index,#blocks))
      state.rhythm=nil
    end
    I.EndPopup(c)
  end
end

local function saved_presets(state,kind)
  state.user_presets=state.user_presets or {}
  if not state.user_presets[kind] then state.user_presets[kind]=Presets.names(kind) end
  return state.user_presets[kind]
end

local function save_preset_button(app,state,kind)
  local I,c=app.ImGui,app.ctx
  local popup='##save_'..kind..'_preset'
  I.SameLine(c)
  if action(app,'Save##'..kind,#state.blocks>0) then
    state.preset_name=''
    state.preset_error=nil
    I.OpenPopup(c,popup)
  end
  if I.IsItemHovered(c) then I.SetTooltip(c,'Save current '..kind..' as a preset') end
  if I.BeginPopup(c,popup) then
    if I.IsWindowAppearing(c) then I.SetKeyboardFocusHere(c) end
    local submitted
    submitted,state.preset_name=I.InputTextWithHint(c,'##preset_name',
      kind=='rhythm' and 'Rhythm name' or 'Progression name',state.preset_name,I.InputTextFlags_EnterReturnsTrue)
    local name_to_save=state.preset_name:match('^%s*(.-)%s*$')
    local exists=false
    for _,name in ipairs(saved_presets(state,kind)) do
      if name==name_to_save then exists=true;break end
    end
    if I.Button(c,exists and 'Update preset' or 'Save preset') or submitted then
      local name,notice=Presets.save(kind,state.preset_name,state.blocks)
      if name then
        state.user_presets[kind]=Presets.names(kind)
        if kind=='rhythm' then state.rhythm='Saved · '..name else state.saved_progression=name end
        state.notice='Saved '..name..'.'
        I.CloseCurrentPopup(c)
      else
        state.preset_error=notice
      end
    end
    if state.preset_error then I.TextWrapped(c,state.preset_error) end
    I.EndPopup(c)
  end
end

local function apply_rhythm(state,lengths,name)
  for i,block in ipairs(state.blocks) do block.duration=lengths[i] end
  state.rhythm=name
  state.notice=nil
  edited(state)
end

local function rhythm_presets(app,state,z,width,qn)
  local I,c=app.ImGui,app.ctx
  local saved=saved_presets(state,'rhythm')
  local builtins=#Draft.rhythms
  local profiles,current={},0
  local project_bars=builtins+#saved+1
  local function rhythm_name(i)
    if i==project_bars then return 'Fit project bars' end
    return i<=builtins and Draft.rhythms[i].name or 'Saved · '..saved[i-builtins]
  end
  for i=1,project_bars do
    profiles[i]=i
    if state.rhythm==rhythm_name(i) then current=i end
  end
  I.BeginDisabled(c,#state.blocks==0)
  local index,changed=Controls.combo(app,field(app,'Rhythm',76*z,width),profiles,current,rhythm_name,state.rhythm or 'Custom')
  I.EndDisabled(c)
  if #state.blocks>0 and changed then
    local profile,notice=Draft.rhythms[index],nil
    if index==project_bars then
      local position=qn
      local lengths={}
      for i in ipairs(state.blocks) do
        local _,_,ending=reaper.TimeMap_QNToMeasures(0,position+.000001)
        if not ending or ending<=position+1e-8 then break end
        lengths[i]=ending-position
        position=ending
      end
      if #lengths==#state.blocks then apply_rhythm(state,lengths,rhythm_name(index)) end
    elseif index>builtins then
      local durations
      durations,notice=Presets.load('rhythm',saved[index-builtins])
      if durations then profile={weights=durations,minimum=0} end
    end
    if profile then
      apply_rhythm(state,Draft.rhythm_durations(state.blocks,profile),rhythm_name(index))
    elseif notice then
      state.notice=notice
    end
  end
  I.SameLine(c)
  if action(app,'Random##rhythm',#state.blocks>1) then
    local lengths,notice=Draft.random_durations(state.blocks,app.settings.grid_qn)
    if lengths then apply_rhythm(state,lengths,'Randomized') else state.notice=notice end
  end
  if I.IsItemHovered(c) then I.SetTooltip(c,'Randomize durations and keep the chords in order') end
  save_preset_button(app,state,'rhythm')
end

local function load_saved_progression(state,name)
  local blocks,notice=Presets.load('progression',name)
  if not blocks then state.notice=notice;return end
  local same_count=#blocks==#state.blocks
  for i,block in ipairs(blocks) do
    block.duration=same_count and state.blocks[i].duration or state.default_duration
  end
  if not same_count then state.rhythm=nil end
  state.blocks,state.count,state.saved_progression=blocks,#blocks,name
  select_chord(state,U.clamp(state.selected,1,#blocks))
  state.notice=nil
  edited(state)
end

local function presets(app,state,z,qn)
  local I,c,s=app.ImGui,app.ctx,draft_settings(app,state)
  local available=I.GetContentRegionAvail(c)
  local frame=I.GetStyleVar(c,I.StyleVar_FramePadding)
  local spacing=I.GetStyleVar(c,I.StyleVar_ItemSpacing)
  local actions=I.CalcTextSize(c,'Random')+I.CalcTextSize(c,'Save')+4*frame+2*spacing
  local width=math.max(90*z,available-76*z-actions)
  state.category=Controls.combo(app,field(app,'Family',76*z,width),Draft.categories,state.category)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Browse classic progressions, moods, and genres.') end
  local choices={}
  for i,preset in ipairs(Draft.presets) do
    if preset.category==state.category then choices[#choices+1]=i end
  end
  local builtins=#Draft.presets
  local saved=saved_presets(state,'progression')
  local function preset_name(index)
    if index>builtins then return 'Saved · '..saved[index-builtins] end
    local preset=Draft.presets[index]
    if preset.category=='Classic progressions' then
      return Draft.preset_degrees(s,preset)..' · '..preset.name
    end
    return preset.name
  end
  local current=Draft.presets[state.preset].category==state.category and state.preset or 0
  local random={}
  for _,i in ipairs(choices) do if i~=current then random[#random+1]=i end end
  for i,name in ipairs(saved) do
    choices[#choices+1]=builtins+i
    if name==state.saved_progression then current=builtins+i end
  end
  local title=current==0 and 'Choose progression' or preset_name(current)
  local preset,preset_changed=Controls.combo(app,field(app,'Preset',76*z,width),choices,current,preset_name,
    title)
  if preset_changed then
    if preset<=builtins then load_preset(app,state,preset,qn,false)
    else load_saved_progression(state,saved[preset-builtins]) end
  end
  I.SameLine(c)
  if action(app,'Random##progression',#random>0) then
    local count=#state.blocks>0 and #state.blocks or nil
    load_preset(app,state,random[math.random(#random)],qn,true,count)
  end
  if I.IsItemHovered(c) then I.SetTooltip(c,'Try another progression in this genre or mood') end
  save_preset_button(app,state,'progression')

  rhythm_presets(app,state,z,width,qn)
end

local function typed_chords(app,state,z)
  local I,c,s=app.ImGui,app.ctx,draft_settings(app,state)
  local available=I.GetContentRegionAvail(c)
  I.SetNextItemWidth(c,math.max(125*z,available-I.CalcTextSize(c,'Load chords')-24*z))
  local entered
  entered,state.typed=I.InputTextWithHint(c,'##typed_chords','Dm7 G7 Cmaj7',state.typed,I.InputTextFlags_EnterReturnsTrue)
  I.SameLine(c)
  if I.Button(c,'Load chords') or entered then
    local parsed,notice=Draft.parse(s,state.typed,true)
    if parsed then
      local previous=state.blocks
      local same_count=#previous==#parsed
      edited(state)
      state.blocks={}
      state.saved_progression=nil
      if not same_count then state.rhythm=nil end
      for i,chord in ipairs(parsed) do
        local block=Progression.block(s,chord.root,chord.kind)
        block.stamp_inversion,block.stamp_voicing=chord.inversion,'Close'
        block.stamp_inversion_fixed=chord.inversion_fixed
        block.duration=same_count and previous[i].duration or state.default_duration
        state.blocks[i]=block
      end
      state.count,state.notice=#parsed,nil
      select_chord(state,1)
    else state.notice=notice end
  end
end

local function performance(app,state,z,beat_ms)
  local I,c=app.ImGui,app.ctx
  local options=state.performance
  section_heading(app,z,'All chords')
  local label_width=math.max(94*z,I.CalcTextSize(c,'Velocity humanize')+9*z)
  local function control(name,width)
    local available=I.GetContentRegionAvail(c)
    return field(app,name,label_width,math.min(width or 160*z,available-label_width))
  end
  I.BeginDisabled(c,options.mode=='Bassline')
  local extension,extension_changed=choice_bar(app,z,'Extensions',Progression.extensions,options.extension or 'As written',
    Progression.extensions,function(value)
      return value=='As written' and 'Use the chord types on the timeline.'
        or ('Add '..value..' extensions using the progression’s key and scale.')
    end)
  if extension_changed then edited(state);options.extension=extension end
  local layer,layer_changed=choice_bar(app,z,'Layers',Progression.layers,options.layer or 'As written',layer_names,tostring)
  if layer_changed then options.layer=layer;edited(state) end
  I.Spacing(c)
  local voicing,voicing_changed=choice_bar(app,z,'Voicing',voicings,options.voicing or 'Per chord',voicings,
    function(value)
      if value=='Per chord' then return 'Use each chord’s voicing.' end
      if value=='Drop 2' or value=='Drop 3' then return 'Use '..value..' for all chords. Smaller chords use a spread voicing.' end
      return 'Use '..value..' for all chords.'
    end)
  if voicing_changed then edited(state);options.voicing=voicing end
  I.EndDisabled(c)
  local register=options.register or 0
  local register_changed,octaves=I.SliderInt(c,control('Register'),register,-2,2,'%+d octaves')
  octaves=Controls.wheel_value(app,octaves or register,1,-2,2)
  if register_changed or octaves~=register then edited(state);options.register=U.clamp(octaves,-2,2) end
  local mode,mode_changed=choice_bar(app,z,'Play style',styles,options.mode,{'Hold','Arp','Chop','Bass'},tostring)
  if mode_changed then edited(state);options.mode=mode end
  local strum_available=Progression.supports_strum(options.mode)
  I.BeginDisabled(c,not strum_available)
  local strum,changed=choice_bar(app,z,'Strum',{'Per chord','Off','Up','Down'},options.strum or 'Per chord',
    {'Per chord','Off','Up','Down'},
    function(direction)
      if not strum_available then return 'Strum is available in Hold and Chop.' end
      if direction=='Per chord' then return 'Use each chord’s strum settings.' end
      return 'Set strum to '..direction..' for every chord.'
    end,'Strum all chords')
  I.EndDisabled(c)
  if strum_available and changed then edited(state);options.strum=strum end
  local strum_override=strum_available and (strum=='Up' or strum=='Down')
  if strum_override then
    local spacing=options.strum_qn or .03
    local amount=Controls.milliseconds_slider(app,control('Strum spacing'),spacing,.005,.25,beat_ms)
    if amount~=spacing then edited(state);options.strum_qn=amount end
    if I.IsItemHovered(c) then I.SetTooltip(c,'Time between notes at the preview start tempo. Short strokes tighten the spacing to fit.') end
  end
  if options.mode~='Sustain' then
    local rate,rate_changed=Controls.combo(app,control('Step'),{.125,.25,.5,1,2},options.rate,Grid.label)
    if rate_changed then edited(state);options.rate=rate end
    local changed,gate=I.SliderDouble(c,control('Gate'),options.gate,.15,1,'%.2f')
    gate=Controls.wheel_value(app,gate or options.gate,.05,.15,1)
    if changed or gate~=options.gate then edited(state);options.gate=gate end
    if options.mode=='Arpeggio' then
      local pattern,pattern_changed=Controls.combo(app,control('Order'),{'up','down','updown','outside-in','inside-out'},options.pattern)
      if pattern_changed then edited(state);options.pattern=pattern end
    end
  end
  I.BeginDisabled(c,strum_override)
  local timing=options.timing or 0
  local spread=Controls.milliseconds_slider(app,control('Timing humanize'),timing,0,.20,beat_ms)
  I.EndDisabled(c)
  if spread~=timing then edited(state);options.timing=spread end
  if I.IsItemHovered(c,I.HoveredFlags_AllowWhenDisabled) then
    I.SetTooltip(c,'Delays individual attacks within each hit. Strummed chords keep their spacing. 0 ms turns timing humanize off.')
  end
  local velocity=options.velocity_humanize or -1
  local velocity_format=velocity<0 and 'Per chord' or velocity==0 and 'Off' or '±%d'
  local velocity_changed,amount=I.SliderInt(c,control('Velocity humanize'),velocity,-1,63,velocity_format)
  amount=Controls.wheel_value(app,amount or velocity,1,-1,63)
  if velocity_changed or amount~=velocity then edited(state);options.velocity_humanize=amount>=0 and amount or nil end
  if I.IsItemHovered(c) then I.SetTooltip(c,'Varies individual velocities, including repeated hits and octaves. Per chord uses the values in the chord inspector. Off disables variation for all chords.') end
  I.BeginDisabled(c,options.mode=='Bassline')
  local leading_changed,leading=I.Checkbox(c,'Auto voice leading',options.voice_leading==true)
  I.EndDisabled(c)
  if leading_changed then edited(state);options.voice_leading=leading end
  if I.IsItemHovered(c) then I.SetTooltip(c,'Smooths note movement through every chord, including the return to the first. Manual inversions stay in effect.') end
end

local function generation(app,state,z)
  local I,c=app.ImGui,app.ctx
  I.SetNextItemWidth(c,120*z)
  local changed,count=I.DragInt(c,'Chord count',math.max(1,state.count),1,1,64)
  count=Controls.wheel_value(app,count or state.count,1,1,64)
  if changed or count~=state.count then state.count=U.clamp(count,1,64) end
  I.SetNextItemWidth(c,120*z)
  local length_changed,length=I.DragDouble(c,'New chord duration',state.default_duration,.125,.125,16,'%.3g QN')
  length=Controls.wheel_value(app,length or state.default_duration,.125,.125,16)
  if length_changed or length~=state.default_duration then state.default_duration=U.clamp(length,.125,16) end
  local _
  _,state.extensions=I.Checkbox(c,'Prefer seventh chords',state.extensions)
  local fit_label=state.melody and 'Fit variations to selected melody' or 'Fit to MIDI notes at the edit cursor'
  _,state.fit_melody=I.Checkbox(c,fit_label,state.fit_melody)
  if I.Button(c,'Clear draft') then
    edited(state)
    state.blocks,state.count={},4
    select_chord(state,0)
  end
end

local function progression_controls(app,state,z,qn)
  local I,c,s=app.ImGui,app.ctx,draft_settings(app,state)
  section_heading(app,z,'Progression')
  presets(app,state,z,qn)
  I.Spacing(c)
  if action(app,'Generate variation',true,true) then
    local fallback
    for index,preset in ipairs(Draft.presets) do
      if preset.category==state.category then
        fallback=fallback or index
        if index>state.preset then fallback=index;break end
      end
    end
    load_preset(app,state,fallback or 1,qn,true)
  end
  I.SameLine(c)
  if action(app,'Options##generation',true,state.show_generation) then state.show_generation=not state.show_generation end
  I.SameLine(c)
  if action(app,'Enter chords',true,state.show_typed) then state.show_typed=not state.show_typed end
  if state.show_generation then generation(app,state,z) end
  if state.show_typed then typed_chords(app,state,z) end

  I.Spacing(c)
  if I.Button(c,'Add chord') then
    local selected=state.blocks[state.selected]
    local block=Progression.block(s,selected and selected.root or 60+s.scale_root)
    block.duration=state.default_duration
    add(app,state,block)
  end
  I.SameLine(c)
  if I.Button(c,'From scale') then I.OpenPopup(c,'##from_scale') end
  if I.BeginPopup(c,'##from_scale') then
    add_suggestions(app,state,qn)
    I.EndPopup(c)
  end
end

local function workspace(app,state,z,qn)
  local I,c=app.ImGui,app.ctx
  local available=I.GetContentRegionAvail(c)
  local wide=available>=860*z
  local columns=available>=645*z and I.BeginTable(c,'##progression_workspace',wide and 3 or 2,I.TableFlags_BordersInnerV)
  if columns then
    I.TableSetupColumn(c,'Progression and replacements',I.TableColumnFlags_WidthStretch)
    if wide then
      local width=U.clamp(available*.285,265*z,322*z)
      I.TableSetupColumn(c,'Selected chord',I.TableColumnFlags_WidthFixed,width)
      I.TableSetupColumn(c,'All chords',I.TableColumnFlags_WidthFixed,width)
    else
      I.TableSetupColumn(c,'Chord and sound',I.TableColumnFlags_WidthFixed,U.clamp(available*.38,278*z,358*z))
    end
    I.TableNextColumn(c)
    I.TableSetBgColor(c,I.TableBgTarget_CellBg,blend(app.theme.bg,app.theme.panel,.42))
  end
  progression_controls(app,state,z,qn)
  I.Spacing(c)
  I.Separator(c)
  I.Spacing(c)
  replacements(app,state,z,qn)
  if columns then
    I.TableNextColumn(c)
    I.TableSetBgColor(c,I.TableBgTarget_CellBg,blend(app.theme.bg,app.theme.panel,.72))
  else I.Spacing(c);I.Separator(c);I.Spacing(c) end
  I.PushID(c,'selected_chord')
  chord_inspector(app,state,z,qn)
  I.PopID(c)
  if wide and columns then
    I.TableNextColumn(c)
    I.TableSetBgColor(c,I.TableBgTarget_CellBg,blend(app.theme.bg,app.theme.panel,.5))
  else
    I.Spacing(c)
    I.Separator(c)
    I.Spacing(c)
  end
  I.PushID(c,'all_chords')
  performance(app,state,z,quarter_note_ms(qn))
  I.PopID(c)
  if columns then I.EndTable(c) end
end

local function transport(app,state,z,cursor_qn)
  local I,c=app.ImGui,app.ctx
  local qn=state.melody and state.melody.start or cursor_qn
  local available=I.GetContentRegionAvail(c)
  local playing=state.playback and app.audition.sequence==state.playback
  if action(app,playing and 'Stop' or 'Play',#state.blocks>0,true,58*z) then
    if playing then stop(app,state) else play(app,state,1,#state.blocks,state.loop,qn,true) end
  end
  I.SameLine(c)
  local changed,loop=I.Checkbox(c,'Loop',state.loop)
  if changed then
    state.loop=loop
    if state.playback_range and app.audition.sequence==state.playback then state.playback.loop=loop end
  end
  I.SameLine(c,0,12*z)
  local preview_label=state.melody and 'Melody' or 'Item MIDI'
  local midi_changed,with_midi=I.Checkbox(c,preview_label,state.with_midi)
  if midi_changed then edited(state);state.with_midi=with_midi end
  if I.IsItemHovered(c) then I.SetTooltip(c,state.melody and 'Hear the selected melody with the progression.'
    or 'Hear notes from the active MIDI item with the progression.') end
  if available>=545*z then I.SameLine(c,0,20*z) end
  harmony_controls(app,state,z)
  I.SameLine(c,0,12*z)
  if I.Button(c,'Harmonize') then qn=harmonize_selected(app,state) or qn end
  if I.IsItemHovered(c) then I.SetTooltip(c,'Harmonize the selected piano roll notes.') end
  if state.melody then
    if I.Button(c,'Clear melody') then
      state.melody,state.harmonizations=nil,nil
      qn=cursor_qn
      if state.suggestion then state.suggestion.context=nil end
      edited(state)
    else
      I.SameLine(c,0,12*z)
      harmonization_picker(app,state)
    end
  end
  return qn
end

local function footer(app,state,z,qn)
  local I,c,T=app.ImGui,app.ctx,app.theme
  local panel=state.suggestion
  local comparing=panel and panel.comparing
  local available=I.GetContentRegionAvail(c)
  local x,y=I.GetCursorScreenPos(c)
  local width=104*z
  local count=#state.blocks
  local message=state.notice or string.format('%d %s',count,count==1 and 'chord' or 'chords')
  if comparing then
    local rendered=plan_for(app,state)[panel.index]
    message='Previewing '..label(state,panel.preview,rendered.label_bass,rendered.chord_name)
  end
  I.AlignTextToFramePadding(c)
  I.PushClipRect(c,x,y,x+available-width-9*z,y+I.GetFrameHeight(c),true)
  I.TextColored(c,comparing and T.accent or T.hint,message)
  if state.notice and I.IsItemHovered(c) then I.SetTooltip(c,state.notice) end
  I.PopClipRect(c)
  I.SameLine(c)
  I.SetCursorScreenPos(c,x+available-width,y)
  if action(app,'Insert MIDI',count>0 and not comparing,true,width) then
    stop(app,state)
    local ok,notice=Progression.insert(app,state.blocks,qn,state.performance)
    state.notice=ok and 'Progression inserted.' or notice
  end
  if I.IsItemHovered(c,I.HoveredFlags_AllowWhenDisabled) then
    local tip=state.melody and 'Insert at the start of the selected melody.' or 'Insert at the edit cursor.'
    if comparing then tip='Click the replacement card to keep it, or end the audition.' end
    I.SetTooltip(c,tip)
  end
end

function M.draw(app)
  if not app.progression_open then return end
  local I,c,s=app.ImGui,app.ctx,app.settings
  local cursor_qn=reaper.TimeMap2_timeToQN(0,reaper.GetCursorPosition())
  if not app.progression then
    app.progression={
      blocks={},selected=1,loop=false,typed='',extensions=false,fit_melody=false,with_midi=false,
      scale_root=math.floor(s.scale_root or 0)%12,scale_name=Music.scales[s.scale_name] and s.scale_name or 'Major',
      tonal_sources=setmetatable({},{__mode='k'}),
      default_duration=starter_length(app,cursor_qn),
      performance={mode='Sustain',rate=.5,gate=.72,pattern='up',strum='Per chord',strum_qn=.03},
    }
    load_preset(app,app.progression,1,cursor_qn,false)
  end
  local state=app.progression
  state.performance.scale_root,state.performance.scale_name=state.scale_root,state.scale_name
  local z=U.clamp(s.ui_scale or 1,.8,1.5)
  local T=app.theme
  I.SetNextWindowSize(c,900*z,625*z,I.Cond_FirstUseEver)
  local center_x,center_y=I.Viewport_GetCenter(I.GetMainViewport(c))
  I.SetNextWindowPos(c,center_x,center_y,I.Cond_FirstUseEver,.5,.5)
  I.SetNextWindowSizeConstraints(c,370*z,320*z,1500*z,950*z)
  if app.progression_focus then
    I.SetNextWindowFocus(c)
    I.SetNextWindowCollapsed(c,false,I.Cond_Always)
    app.progression_focus=nil
  end
  I.PushStyleVar(c,I.StyleVar_WindowPadding,14*z,10*z)
  I.PushStyleColor(c,I.Col_WindowBg,T.bg)
  I.PushStyleColor(c,I.Col_TitleBg,blend(T.bg,T.panel,.5))
  I.PushStyleColor(c,I.Col_TitleBgActive,T.panel)
  local visible
  local flags=I.WindowFlags_NoScrollWithMouse|I.WindowFlags_NoScrollbar|I.WindowFlags_NoDocking
  -- A separate window ID avoids restoring the builder into an old REAPER docker.
  visible,app.progression_open=I.Begin(c,'ReaRoll / Progression Builder###ReaRollProgressionBuilder',app.progression_open,flags)
  I.PopStyleVar(c)
  I.PopStyleColor(c,3)
  if not app.progression_open then
    if visible then I.End(c) end
    stop(app,state)
    state.timeline_drag=nil
    state.open_replacements=nil
    state.replacement_drag,state.replacement_preview_drag=nil,nil
    if state.suggestion and state.suggestion.comparing then state.plan=nil end
    state.suggestion=nil
    app.progression_harmonize=nil
    return
  end
  if not visible then return end

  if app.progression_harmonize then
    app.progression_harmonize=nil
    harmonize_selected(app,state)
  end
  I.PushStyleColor(c,I.Col_TableBorderLight,blend(T.panel,T.hint,.22))
  I.PushStyleColor(c,I.Col_Separator,blend(T.panel,T.hint,.22))
  I.PushStyleColor(c,I.Col_Border,blend(T.panel2,T.hint,.19))
  I.PushStyleColor(c,I.Col_FrameBg,blend(T.panel,T.panel2,.65))
  I.PushStyleColor(c,I.Col_FrameBgHovered,blend(T.panel2,T.accent,.14))
  I.PushStyleColor(c,I.Col_FrameBgActive,blend(T.panel2,T.accent,.22))
  I.PushStyleColor(c,I.Col_Button,blend(T.panel,T.panel2,.72))
  I.PushStyleColor(c,I.Col_ButtonHovered,blend(T.panel2,T.accent,.19))
  I.PushStyleColor(c,I.Col_ButtonActive,blend(T.panel2,T.accent,.31))
  I.PushStyleColor(c,I.Col_SliderGrab,T.accent)
  I.PushStyleColor(c,I.Col_SliderGrabActive,blend(T.accent,T.text,.26))
  I.PushStyleVar(c,I.StyleVar_CellPadding,12*z,7*z)
  I.PushStyleVar(c,I.StyleVar_FrameRounding,5*z)
  I.PushStyleVar(c,I.StyleVar_FrameBorderSize,.7*z)
  local qn=transport(app,state,z,cursor_qn)
  local _,room=I.GetContentRegionAvail(c)
  timeline(app,state,z,qn,U.clamp(room*.23,66*z,145*z))
  scale_guide(app,state,z)
  I.Spacing(c)
  local height=-I.GetFrameHeightWithSpacing(c)-10*z
  if I.BeginChild(c,'##progression_body',0,height,0,I.WindowFlags_NoScrollWithMouse) then
    workspace(app,state,z,qn)
    Controls.scroll_window(app)
    I.EndChild(c)
  end
  if state.replacement_drag and not I.IsMouseDown(c,I.MouseButton_Left) then
    state.replacement_drag,state.replacement_preview_drag=nil,nil
  end

  I.Separator(c)
  validate_suggestion(state)
  footer(app,state,z,qn)
  I.PopStyleVar(c,3)
  I.PopStyleColor(c,11)
  refresh_playback(app,state,qn)
  I.End(c)
end

return M
