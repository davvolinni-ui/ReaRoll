-- @noindex
local Music=require 'src.music'
local M={}

local function center(pitches)
  return (pitches[1]+pitches[#pitches])*.5
end

local function move_cost(a,b)
  local distance=math.abs(a-b)
  return distance+math.max(0,distance-7)*.5
end

local function transition(a,b)
  if #a==#b then
    local cost=0
    for i,pitch in ipairs(a) do cost=cost+move_cost(pitch,b[i]) end
    return cost
  end
  if #a>#b then a,b=b,a end
  -- Match voices in pitch order. When the chord sizes differ, let the
  -- extra voices enter or leave without forcing the inner voices to cross.
  local costs={[0]=0}
  for i=1,#a do costs[i]=math.huge end
  for i,pitch in ipairs(b) do
    for j=math.min(i,#a),1,-1 do
      costs[j]=math.min(costs[j],costs[j-1]+move_cost(a[j],pitch))
    end
  end
  return costs[#a]
end

local function candidates(block,original,register)
  local original_center=center(original)
  local options={{pitches=original,bias=0}}
  local seen={[table.concat(original,',')]=true}
  local first=block.stamp_inversion_fixed and block.stamp_inversion or 0
  local count=#original
  if block.melody then
    count=#(block.stamp_intervals or Music.chords[block.chord_name] or Music.chords.Major)
  end
  local last=block.stamp_inversion_fixed and block.stamp_inversion or count-1
  for inversion=first,last do
    local settings={chord_name=block.chord_name,stamp_voicing=block.stamp_voicing,stamp_inversion=inversion,
      stamp_compound=block.stamp_compound,stamp_intervals=block.stamp_intervals,stamp_octave=block.stamp_octave}
    local shape=Music.stamp_pitches(settings,block.root)
    local octave=math.floor((register-center(shape))/12+.5)
    for shift=octave-1,octave+1 do
      local semitones=shift*12
      if shape[1]+semitones>=0 and shape[#shape]+semitones<=127 then
        local pitches={}
        for i,pitch in ipairs(shape) do pitches[i]=pitch+semitones end
        if block.melody then pitches=Music.melody_on_top(pitches,block.melody) end
        local key=table.concat(pitches,',')
        if not seen[key] then
          seen[key]=true
          options[#options+1]={pitches=pitches,bias=math.abs(center(pitches)-original_center)/128+.015}
        end
      end
    end
  end
  return options
end

function M.choose(blocks,original)
  local count=#original
  if count<2 then return original end
  local register=0
  for _,pitches in ipairs(original) do register=register+center(pitches) end
  register=register/count
  local layers={}
  for index,pitches in ipairs(original) do layers[index]=candidates(blocks[index],pitches,register) end

  -- Each transition includes its destination's bias.
  local edges,parents={},{}
  for index,options in ipairs(layers) do
    parents[index]={}
    local following=layers[index%count+1]
    local costs={}
    for to,choice in ipairs(following) do
      local incoming={}
      for from,previous in ipairs(options) do
        incoming[from]=transition(previous.pitches,choice.pitches)+choice.bias
      end
      costs[to]=incoming
    end
    edges[index]=costs
  end

  local previous,current={},{}
  local result,lowest={},math.huge
  -- Try every first voicing and find its cheapest path back to itself.
  for first=1,#layers[1] do
    for i=1,#layers[1] do previous[i]=i==first and 0 or math.huge end
    for index=2,count do
      local prior_count=#layers[index-1]
      for to,incoming in ipairs(edges[index-1]) do
        local cost,parent=math.huge,nil
        for from=1,prior_count do
          local score=previous[from]+incoming[from]
          if score<cost then cost,parent=score,from end
        end
        current[to],parents[index][to]=cost,parent
      end
      previous,current=current,previous
    end
    local last
    for i,closing_cost in ipairs(edges[count][first]) do
      local score=previous[i]+closing_cost
      if score<lowest then lowest,last=score,i end
    end
    if last then
      for index=count,1,-1 do
        local choice=layers[index][last]
        result[index]=choice.pitches
        if index>1 then last=parents[index][last] end
      end
    end
  end
  return result
end

return M
