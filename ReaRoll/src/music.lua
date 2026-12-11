-- @noindex
local U=require 'src.util'
local M={}
M.roots={'C','C#','D','D#','E','F','F#','G','G#','A','A#','B'}
M.scales={
  Major={0,2,4,5,7,9,11}, Minor={0,2,3,5,7,8,10},
  Dorian={0,2,3,5,7,9,10}, Phrygian={0,1,3,5,7,8,10}, Lydian={0,2,4,6,7,9,11}, Mixolydian={0,2,4,5,7,9,10}, Locrian={0,1,3,5,6,8,10},
  ['Harmonic Minor']={0,2,3,5,7,8,11}, ['Melodic Minor']={0,2,3,5,7,9,11}, ['Phrygian Dominant']={0,1,4,5,7,8,10}, ['Lydian Dominant']={0,2,4,6,7,9,10}, Altered={0,1,3,4,6,8,10},
  Pentatonic={0,2,4,7,9}, ['Minor Pent.']={0,3,5,7,10}, Blues={0,3,5,6,7,10}, ['Major Blues']={0,2,3,4,7,9},
  ['Whole Tone']={0,2,4,6,8,10}, ['Diminished H-W']={0,1,3,4,6,7,9,10}, ['Diminished W-H']={0,2,3,5,6,8,9,11}, Chromatic={0,1,2,3,4,5,6,7,8,9,10,11},
  ['Bebop Major']={0,2,4,5,7,8,9,11}, ['Bebop Dominant']={0,2,4,5,7,9,10,11},
  ['Double Harmonic']={0,1,4,5,7,8,11}, ['Hungarian Minor']={0,2,3,6,7,8,11}, Hirajoshi={0,2,3,7,8}, ['Japanese In']={0,1,5,7,8},
}
M.scale_groups={
  {'Common',{'Major','Minor'}},
  {'Modes',{'Dorian','Phrygian','Lydian','Mixolydian','Locrian'}},
  {'Minor & melodic',{'Harmonic Minor','Melodic Minor','Phrygian Dominant','Lydian Dominant','Altered'}},
  {'Pentatonic & blues',{'Pentatonic','Minor Pent.','Blues','Major Blues'}},
  {'Symmetrical',{'Whole Tone','Diminished H-W','Diminished W-H','Chromatic'}},
  {'Jazz',{'Bebop Major','Bebop Dominant'}},
  {'World & exotic',{'Double Harmonic','Hungarian Minor','Hirajoshi','Japanese In'}},
}
M.scale_order={}
for _,group in ipairs(M.scale_groups) do for _,name in ipairs(group[2]) do M.scale_order[#M.scale_order+1]=name end end
M.chords={
  Major={0,4,7}, Minor={0,3,7}, Diminished={0,3,6}, Augmented={0,4,8}, Power={0,7},
  Sus2={0,2,7}, Sus4={0,5,7}, Add9={0,4,7,14}, ['Minor add9']={0,3,7,14},
  Major6={0,4,7,9}, Minor6={0,3,7,9}, ['6/9']={0,4,7,9,14},
  Major7={0,4,7,11}, Minor7={0,3,7,10}, Dominant7={0,4,7,10}, ['Minor major7']={0,3,7,11},
  Diminished7={0,3,6,9}, ['Half-diminished7']={0,3,6,10}, ['Dominant7 sus4']={0,5,7,10},
  Major9={0,4,7,11,14}, Minor9={0,3,7,10,14}, Dominant9={0,4,7,10,14},
  Major11={0,4,7,11,14,17}, Minor11={0,3,7,10,14,17}, Dominant11={0,4,7,10,14,17},
  Major13={0,4,7,11,14,17,21}, Minor13={0,3,7,10,14,17,21}, Dominant13={0,4,7,10,14,17,21},
}
M.chord_groups={
  {'Basic',{'Major','Minor','Diminished','Augmented','Power'}},
  {'Suspended & added',{'Sus2','Sus4','Add9','Minor add9'}},
  {'Sixth chords',{'Major6','Minor6','6/9'}},
  {'Seventh chords',{'Major7','Minor7','Dominant7','Minor major7','Diminished7','Half-diminished7','Dominant7 sus4'}},
  {'Extended chords',{'Major9','Minor9','Dominant9','Major11','Minor11','Dominant11','Major13','Minor13','Dominant13'}},
}
M.chord_order={}
for _,group in ipairs(M.chord_groups) do for _,name in ipairs(group[2]) do M.chord_order[#M.chord_order+1]=name end end
M.voicing_order={'Close','Open','Drop 2','Drop 3','Spread'}
local voicing_minimum={Close=2,Open=3,['Drop 2']=4,['Drop 3']=4,Spread=2}
function M.supports_voicing(name,count)
  local minimum=voicing_minimum[name]
  return minimum~=nil and count>=minimum
end
function M.contains(root,name,pitch)
  local pc=(pitch-root)%12; for _,v in ipairs(M.scales[name] or M.scales.Major) do if pc==v then return true end end; return false
end
function M.snap(root,name,pitch,direction)
  pitch=U.clamp(math.floor(pitch+.5),0,127); if M.contains(root,name,pitch) then return pitch end
  for d=1,11 do
    local up=U.clamp(pitch+d,0,127); local down=U.clamp(pitch-d,0,127)
    if direction and direction<0 then if M.contains(root,name,down) then return down end; if M.contains(root,name,up) then return up end
    else if M.contains(root,name,up) then return up end; if M.contains(root,name,down) then return down end end
  end
  return pitch
end
local function voice(pitches,inversion)
  inversion=math.max(0,math.min(#pitches-1,math.floor(inversion or 0)))
  for i=1,inversion do
    local raised=pitches[i]+12
    local collision=true
    while collision do
      collision=false
      for j,pitch in ipairs(pitches) do if j~=i and pitch==raised then raised=raised+12; collision=true; break end end
    end
    pitches[i]=raised
  end
  table.sort(pitches)
  -- Keep intervals intact near MIDI's boundaries instead of collapsing
  -- several chord tones onto pitch 127.
  while pitches[#pitches]>127 do for i,p in ipairs(pitches) do pitches[i]=p-12 end end
  while pitches[1]<0 do for i,p in ipairs(pitches) do pitches[i]=p+12 end end
  return pitches
end

M.layers={'As written','Octave bass','Octave top','Bass + top','Full octaves'}

function M.add_octaves(pitches,layer)
  if not layer or layer=='As written' then return end
  local lowest,highest=pitches[1],pitches[#pitches]
  local added,present={},{}
  for _,pitch in ipairs(pitches) do present[pitch]=true end
  for _,pitch in ipairs(pitches) do
    local octave
    if pitch==lowest and (layer=='Octave bass' or layer=='Bass + top') then octave=pitch-12
    elseif layer=='Full octaves' or pitch==highest and (layer=='Octave top' or layer=='Bass + top') then octave=pitch+12 end
    if octave and octave>=0 and octave<=127 and not present[octave] then
      added[pitch],present[octave]=octave,true
    end
  end
  for i=1,#pitches do
    local octave=added[pitches[i]]
    if octave then pitches[#pitches+1]=octave end
  end
  table.sort(pitches)
  return added
end

function M.stamp_pitches(settings,root,skip_layer)
  local intervals=settings.stamp_intervals or M.chords[settings.chord_name] or M.chords.Major
  local compound=settings.stamp_compound or settings.stamp_follow_scale
  if settings.stamp_follow_scale then
    intervals,root=M.diatonic_intervals(settings.scale_root or 0,settings.scale_name,root,settings.diatonic_size)
  elseif settings.scale_snap then
    local scale_root=settings.scale_root or 0
    root=M.snap(scale_root,settings.scale_name,root)
  end
  root=root+12*U.clamp(math.floor(settings.stamp_octave or 0),-3,3)
  local inversion=U.clamp(math.floor(settings.stamp_inversion or 0),0,#intervals-1)
  local bass=intervals[inversion+1]
  if not compound then bass=bass%12 end
  local pitches={}
  for _,interval in ipairs(intervals) do
    local from_bass=interval-bass
    if not compound or from_bass<0 then from_bass=from_bass%12 end
    pitches[#pitches+1]=root+bass+from_bass
  end
  table.sort(pitches)
  if settings.stamp_voicing=='Open' and #pitches>=3 then
    pitches[2]=pitches[2]+12
  elseif settings.stamp_voicing=='Drop 2' and #pitches>=4 then
    pitches[#pitches-1]=pitches[#pitches-1]-12
  elseif settings.stamp_voicing=='Drop 3' and #pitches>=4 then
    pitches[#pitches-2]=pitches[#pitches-2]-12
  elseif settings.stamp_voicing=='Spread' then
    for i=#pitches//2+1,#pitches do pitches[i]=pitches[i]+12 end
  end
  if settings.stamp_follow_scale or (compound and settings.stamp_intervals) then
    -- A scale with fewer degrees than the chord uses octave doublings.
    local used={}
    for i,pitch in ipairs(pitches) do
      while used[pitch] do pitch=pitch+12 end
      pitches[i],used[pitch]=pitch,true
    end
  end
  voice(pitches,0)
  return pitches,root,not skip_layer and M.add_octaves(pitches,settings.stamp_layer) or nil
end

function M.humanized_velocity(velocity,variation,pitch,start_qn)
  if variation<=0 then return U.clamp(velocity,1,127) end
  local seed=math.floor(start_qn*960+.5)
  -- Use the same variation on each audition and when writing MIDI.
  local hash=(seed*1103515245+pitch*2654435761)&0xffffffff
  local offset=((hash~(hash>>16))%(variation*2+1))-variation
  return U.clamp(velocity+offset,1,127)
end

function M.melody_on_top(pitches,melody)
  local anchor
  for index=#pitches,1,-1 do
    local pitch=pitches[index]
    if pitch==melody then anchor=index; break end
    if not anchor and pitch%12==melody%12 then anchor=index end
  end
  local result,used={melody},{[melody]=true}
  for index=#pitches,1,-1 do
    if index~=anchor then
      local pitch=pitches[index]
      while pitch>=melody or used[pitch] do pitch=pitch-12 end
      if pitch>=0 then
        result[#result+1]=pitch
        used[pitch]=true
      end
    end
  end
  table.sort(result)
  return result
end

function M.stamp_notes(settings,root,start_qn,end_qn,voiced,melody)
  local pitches,sounding_root,added
  if voiced then
    pitches,sounding_root=voiced,root
    if not melody then added=M.add_octaves(pitches,settings.stamp_layer) end
  else
    pitches,sounding_root,added=M.stamp_pitches(settings,root,melody~=nil)
  end
  if melody then
    pitches=M.melody_on_top(pitches,melody)
    pitches[#pitches]=nil
    added=M.add_octaves(pitches,settings.stamp_layer)
    pitches[#pitches+1]=melody
    table.sort(pitches)
    pitches=M.melody_on_top(pitches,melody)
  end
  local doubled={}
  for _,octave in pairs(added or {}) do doubled[octave]=true end
  local spacing=0
  if #pitches>1 and (settings.stamp_strum=='Up' or settings.stamp_strum=='Down') then
    spacing=math.min(settings.stamp_strum_qn or .03,(end_qn-start_qn)/2/(#pitches-1))
  end
  local variation=U.clamp(math.floor(settings.stamp_velocity_variation or 0),0,63)
  local notes={}
  for index,pitch in ipairs(pitches) do
    local step=settings.stamp_strum=='Down' and #pitches-index or index-1
    local base=settings.velocity or 100
    if doubled[pitch] then base=math.max(1,math.floor(base*.82+.5)) end
    local velocity=M.humanized_velocity(base,variation,pitch,start_qn)
    if pitch==melody then step,velocity=0,settings.velocity or 100 end
    notes[index]={pitch=pitch,qn=start_qn+step*spacing,vel=velocity}
  end
  return notes,pitches,sounding_root
end

function M.diatonic_intervals(root,name,pitch,size)
  local scale=M.scales[name] or M.scales.Major
  local snapped=M.snap(root,name,pitch)
  local relative=snapped-root; local octave=math.floor(relative/12); local pc=relative%12
  local degree=1
  for i,value in ipairs(scale) do if value==pc then degree=i; break end end
  local pitches={}; size=math.max(3,math.min(7,math.floor(size or 3)))
  for tone=0,size-1 do
    local index=degree+tone*2; local extra=math.floor((index-1)/#scale); local value=scale[(index-1)%#scale+1]
    pitches[#pitches+1]=root+(octave+extra)*12+value-snapped
  end
  return pitches,snapped
end

function M.diatonic_chord(root,name,pitch,size,inversion)
  local pitches,snapped=M.diatonic_intervals(root,name,pitch,math.min(4,size or 3))
  for index,interval in ipairs(pitches) do pitches[index]=snapped+interval end
  return voice(pitches,inversion)
end

-- The roll and Harmony panel share the same voicing calculation.
function M.chord_pitches(settings,root)
  if settings.chord_diatonic then
    return M.diatonic_chord(settings.scale_root,settings.scale_name,root,settings.chord_size,settings.chord_inversion)
  end
  local pitches={}
  for _,interval in ipairs(M.chords[settings.chord_name] or M.chords.Major) do pitches[#pitches+1]=root+interval end
  return voice(pitches,settings.chord_inversion)
end

local suffixes={Major='',Minor='m',Diminished='dim',Augmented='aug',Power='5',Sus2='sus2',Sus4='sus4',Add9='add9',
  ['Minor add9']='m(add9)',Major6='6',Minor6='m6',['6/9']='6/9',Major7='maj7',Minor7='m7',Dominant7='7',
  ['Minor major7']='m(maj7)',Diminished7='dim7',['Half-diminished7']='m7b5',['Dominant7 sus4']='7sus4',
  Major9='maj9',Minor9='m9',Dominant9='9',Major11='maj11',Minor11='m11',Dominant11='11',Major13='maj13',Minor13='m13',Dominant13='13'}
function M.chord_type(pitches,root)
  local actual={}; for _,pitch in ipairs(pitches) do actual[(pitch-root)%12]=true end
  for _,name in ipairs(M.chord_order) do
    local expected={}; for _,interval in ipairs(M.chords[name]) do expected[interval%12]=true end
    local matches=true
    for pc=0,11 do if (actual[pc] or false)~=(expected[pc] or false) then matches=false; break end end
    if matches then return name end
  end
end
function M.chord_label(pitches,root)
  local name=M.chord_type(pitches,root)
  if name then return M.roots[root%12+1]..(suffixes[name] or name) end
  return M.roots[root%12+1]..' scale stack'
end
function M.chord_suffix(name) return suffixes[name] or name end
return M
