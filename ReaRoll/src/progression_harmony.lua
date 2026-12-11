-- @noindex
local Music=require 'src.music'
local M={}

function M.key_shift(from,to)
  local difference=to-from
  local shift=(difference+6)%12-6
  return shift==-6 and difference>0 and 6 or shift
end

function M.transpose(root,semitones)
  local pitch=root+semitones
  while pitch<0 do pitch=pitch+12 end
  while pitch>127 do pitch=pitch-12 end
  return pitch
end

function M.outside_scale(key,scale,pitches)
  local outside,seen={},{}
  for _,pitch in ipairs(pitches) do
    local pc=pitch%12
    if not seen[pc] and not Music.contains(key,scale,pc) then
      outside[#outside+1]=pc
      seen[pc]=true
    end
  end
  table.sort(outside)
  return outside
end

function M.sample_keys(chords,reference_key,reference_scale)
  local pitches,weights,root_weight,resolutions={},{},{},{}
  for i,chord in ipairs(chords) do
    local root=chord.root%12
    local duration=chord.duration
    local tones={}
    for _,pitch in ipairs(chord.pitches) do
      local pc=pitch%12
      if not tones[pc] then
        if not weights[pc] then pitches[#pitches+1]=pc end
        weights[pc]=(weights[pc] or 0)+duration
        tones[pc]=true
      end
    end
    root_weight[root]=(root_weight[root] or 0)+duration
    local following=chords[i%#chords+1]
    local target=following.root%12
    if root==(target+7)%12 and tones[(root+4)%12] then
      resolutions[target]=(resolutions[target] or 0)+math.min(duration,following.duration)
    end
  end
  if #pitches==0 then return {} end

  local matches={}
  local function compare_scale(key,scale)
    local outside=M.outside_scale(key,scale,pitches)
    local cost=0
    for _,pc in ipairs(outside) do cost=cost+weights[pc] end
    matches[#matches+1]={key=key,scale=scale,outside=outside,cost=cost,
      emphasis=(root_weight[key] or 0)+(resolutions[key] or 0),
      reference=key==reference_key and scale==reference_scale}
  end
  for key=0,11 do
    compare_scale(key,'Major')
    compare_scale(key,'Minor')
  end
  local scale=Music.scales[reference_scale]
  if reference_key and scale and #scale<12 and reference_scale~='Major' and reference_scale~='Minor' then
    compare_scale(reference_key,reference_scale)
  end
  -- Keep note compatibility ahead of tonic evidence. Relative keys can
  -- fit the same chord tones even when the progression favors one tonic.
  table.sort(matches,function(a,b)
    if a.cost~=b.cost then return a.cost<b.cost end
    if a.emphasis~=b.emphasis then return a.emphasis>b.emphasis end
    if a.reference~=b.reference then return a.reference end
    if a.key~=b.key then return a.key<b.key end
    return a.scale<b.scale
  end)
  return matches
end

local function in_scale(root,kind,key,scale)
  for _,offset in ipairs(Music.chords[kind]) do
    if not Music.contains(key,scale,root+offset) then return false end
  end
  return true
end

local extension_size={[7]=4,[9]=5,[11]=6,[13]=7}
local naturals={[4]=11,[5]=14,[6]=17,[7]=21}
local degrees={[4]='7',[5]='9',[6]='11',[7]='13'}
local candidates={
  [4]={10,11,9},[5]={14,13,15},[6]={17,18,16},[7]={21,20,22},
}

local function tone_name(slot,interval)
  local offset=interval-naturals[slot]
  local accidental=offset<0 and string.rep('b',-offset) or string.rep('#',offset)
  return accidental..degrees[slot]
end

local function extension_name(intervals,added,size)
  local exact=Music.chord_type(intervals,0)
  if exact then return exact end
  local triad={intervals[1],intervals[2],intervals[3]}
  local base=Music.chord_type(triad,0)
  local seventh
  if added[4] then
    triad[4]=added[4]
    seventh=Music.chord_type(triad,0)
  end
  local family=({Major7='maj',Minor7='m',Dominant7='', ['Minor major7']='m(maj'})[seventh]
  local alterations={}
  if family then
    for slot=5,size do
      local interval=added[slot]
      if not interval then alterations[#alterations+1]='no'..degrees[slot]
      elseif interval~=naturals[slot] then alterations[#alterations+1]=tone_name(slot,interval) end
    end
    local name=family..degrees[size]..(seventh=='Minor major7' and ')' or '')
    return #alterations>0 and name..'('..table.concat(alterations,',')..')' or name
  end
  local name=Music.chord_suffix(seventh or base or '')
  for slot=seventh and 5 or 4,size do
    if added[slot] then alterations[#alterations+1]=tone_name(slot,added[slot]) end
  end
  return #alterations>0 and name..'(add'..table.concat(alterations,',')..')' or name
end

function M.extend(root,kind,key,scale_name,extension)
  local scale=Music.scales[scale_name]
  local size=extension_size[extension]
  local written=Music.chords[kind]
  if key==nil or not scale or not size or not written or #written<3 then return end
  local offset=(root-key)%12
  local degree
  for i,pitch in ipairs(scale) do if pitch==offset then degree=i;break end end

  local seventh
  for i=4,#written do
    local pitch=written[i]
    if pitch==10 or pitch==11 or kind=='Diminished7' and pitch==9 then seventh=pitch;break end
  end
  local intervals={written[1],written[2],written[3]}
  local used={[intervals[1]%12]=true,[intervals[2]%12]=true,[intervals[3]%12]=true}
  local added={}
  for slot=4,size do
    local interval=slot==4 and seventh or nil
    if not interval then
      if degree and #scale==7 then
        local index=degree-1+2*(slot-1)
        interval=scale[index%7+1]+12*(index//7)-offset
      else
        -- A borrowed root or a scale with another number of degrees
        -- has no seven-note tertian stack. Use nearby in-scale tensions.
        for _,candidate in ipairs(candidates[slot]) do
          if not used[candidate%12] and Music.contains(key,scale_name,root+candidate) then
            interval=candidate
            break
          end
        end
      end
    end
    if interval and not used[interval%12] then
      added[slot]=interval
      used[interval%12]=true
      intervals[#intervals+1]=interval
    end
  end
  return intervals,extension_name(intervals,added,size)
end

local function closest_quality(root,kind,key,scale)
  local tones=Music.chords[kind]
  local source={}
  for _,offset in ipairs(tones) do source[offset%12]=true end
  local best,score=nil,-math.huge
  for _,candidate in ipairs(Music.chord_order) do
    if in_scale(root,candidate,key,scale) then
      local intervals=Music.chords[candidate]
      local shared=0
      for _,offset in ipairs(intervals) do
        if source[offset%12] then shared=shared+1 end
      end
      local rank=shared-3*math.abs(#tones-#intervals)
      if rank>score then best,score=candidate,rank end
    end
  end
  return best
end

function M.adapt(root,kind,key,from_scale,to_scale)
  if from_scale==to_scale or not in_scale(root,kind,key,from_scale) then
    return root,kind
  end
  local source=Music.scales[from_scale] or Music.scales.Major
  local target=Music.scales[to_scale] or Music.scales.Major
  local offset=(root-key)%12
  local degree
  for i,tone in ipairs(source) do if tone==offset then degree=i;break end end
  local expected=target[degree]
  if not expected then
    local distance=math.huge
    for _,tone in ipairs(target) do
      local move=math.abs(M.key_shift(offset,tone))
      if move<distance then expected,distance=tone,move end
    end
  end
  local pitch=M.transpose(root,expected-offset)
  if in_scale(pitch,kind,key,to_scale) then return pitch,kind end
  local size=#Music.chords[kind]
  if size==3 or size==4 then
    local old_stack=Music.diatonic_chord(key,from_scale,root,size,0)
    if Music.chord_type(old_stack,root)==kind then
      local new_stack=Music.diatonic_chord(key,to_scale,pitch,size,0)
      local name=Music.chord_type(new_stack,pitch)
      if name and #Music.chords[name]==size then return pitch,name end
    end
  end
  local quality=closest_quality(pitch,kind,key,to_scale)
  if quality then return pitch,quality end

  -- Some exotic degrees have no named ReaRoll chord inside the scale.
  -- Choose the nearest degree that does, keeping the chord in scale.
  local best_pitch,best_quality,distance=nil,nil,math.huge
  for _,tone in ipairs(target) do
    local step=M.key_shift(expected,tone)
    if math.abs(step)<distance then
      local alternative=M.transpose(pitch,step)
      local name=closest_quality(alternative,kind,key,to_scale)
      if name then best_pitch,best_quality,distance=alternative,name,math.abs(step) end
    end
  end
  return best_pitch or pitch,best_quality or kind
end

return M
