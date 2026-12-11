-- @noindex
local Draft=require 'src.progression_draft'
local Music=require 'src.music'
local U=require 'src.util'
local M={}

local function boundaries(melody,durations)
  local first,last=melody.start,melody.ending
  local edges={first}
  local cursor=first
  if durations and #durations>0 then
    for _,length in ipairs(durations) do
      cursor=cursor+length
      edges[#edges+1]=cursor
    end
    return edges
  end
  for _=1,63 do
    local _,_,bar_end=reaper.TimeMap_QNToMeasures(0,cursor+.000001)
    if not bar_end or bar_end<=cursor or bar_end>=last-.125 then break end
    if bar_end-edges[#edges]>=.125 then edges[#edges+1]=bar_end end
    cursor=bar_end
  end
  -- A melody contained in one bar can still have a chord change halfway
  -- through. Keep the split on a project beat when the phrase has room.
  if #edges==1 and last-first>=2 then
    local _,bar_start,bar_end=reaper.TimeMap_QNToMeasures(0,first+.000001)
    local time=reaper.TimeMap2_QNToTime(0,bar_start or first)
    local _,denom=reaper.TimeMap_GetTimeSigAtTime(0,time)
    local beat=4/(denom and denom>0 and denom or 4)
    local split=(bar_start or first)+U.snap((first+last)*.5-(bar_start or first),beat)
    if bar_end and last<=bar_end+1e-8 and split-first>=.5 and last-split>=.5 then
      edges[#edges+1]=split
    end
  end
  edges[#edges+1]=last
  return edges
end

local function choices(settings,extensions,register)
  local scale=Music.scales[settings.scale_name] or Music.scales.Major
  local out={}
  for degree=1,#scale do
    local root,kind=Draft.chord_at(settings,degree,extensions)
    local pc=root%12
    local tones,valid={},true
    for _,interval in ipairs(Music.chords[kind]) do
      local pitch=root+interval
      if not Music.contains(settings.scale_root,settings.scale_name,pitch) then valid=false;break end
      tones[pitch%12]=true
    end
    if valid then
      root=pc+12*math.floor((register-pc)/12+.5)
      out[#out+1]={root=root,pc=pc,kind=kind,tones=tones,tonic=degree==1}
    end
  end
  return out
end

local function melody_weights(notes,first,last)
  local weights,total={},0
  for _,note in ipairs(notes) do
    local duration=math.min(last,note.e)-math.max(first,note.s)
    if duration>0 then
      local pc=note.pitch%12
      local accent=math.abs(note.s-first)<.0625 and 1.4 or 1
      local weight=duration*accent
      weights[pc]=(weights[pc] or 0)+weight
      total=total+weight
    end
  end
  return weights,total
end

local function transition(a,b,has_melody)
  if a==b then return has_melody and -.45 or .45 end
  local shared=0
  for pc in pairs(a.tones) do if b.tones[pc] then shared=shared+1 end end
  local fifth=(a.pc-b.pc)%12==7 and .45 or 0
  return shared*.16+fifth
end

local function rank(a,b)
  if a.score~=b.score then return a.score>b.score end
  return a.order<b.order
end

local function ranked_paths(candidates,edges,notes)
  local previous
  for i=1,#edges-1 do
    local weights,total=melody_weights(notes,edges[i],edges[i+1])
    local layer={}
    for j,choice in ipairs(candidates) do
      local match=0
      for pc,duration in pairs(weights) do if choice.tones[pc] then match=match+duration end end
      local fit=total>0 and (8*match+.6*(weights[choice.pc] or 0))/total or 0
      if choice.tonic and (i==1 or i==#edges-1) then fit=fit+.35 end
      local found={}
      if previous then
        for k,ranks in ipairs(previous) do
          local score=transition(candidates[k],choice,total>0)+fit
          for _,path in ipairs(ranks) do
            local order=#found+1
            found[order]={score=path.score+score,order=order,index=j,parent=path}
          end
        end
        table.sort(found,rank)
        for k=#found,9,-1 do found[k]=nil end
      else
        found[1]={score=fit,order=j,index=j}
      end
      layer[j]=found
    end
    previous=layer
  end
  local paths={}
  for _,layer in ipairs(previous) do
    for _,path in ipairs(layer) do
      local indices,node={},path
      for i=#edges-1,1,-1 do
        indices[i]=node.index
        node=node.parent
      end
      local order=#paths+1
      paths[order]={score=path.score,order=order,indices=indices}
    end
  end
  table.sort(paths,rank)
  return paths
end

local function distinct_options(paths,candidates,edges)
  local selected,options={},{}
  for i=1,math.min(4,#paths) do
    local best,best_score=nil,-math.huge
    for _,path in ipairs(paths) do
      local distance=math.huge
      for _,other in ipairs(selected) do
        local different=0
        for j,choice in ipairs(path.indices) do
          if choice~=other.indices[j] then different=different+1 end
        end
        distance=math.min(distance,different)
      end
      -- Prefer meaningful alternatives among similarly good melody fits.
      local score=path.score+math.min(distance,3)*.35
      if distance>0 and score>best_score then best,best_score=path,score end
    end
    if not best then break end
    selected[i]=best
    local blocks={}
    for j,index in ipairs(best.indices) do
      local chord=candidates[index]
      blocks[j]={root=chord.root,kind=chord.kind,duration=edges[j+1]-edges[j]}
    end
    options[i]=blocks
  end
  return options
end

function M.harmonize(melody,settings,extensions,durations)
  local pitch,weight=0,0
  for _,note in ipairs(melody.notes) do
    local length=note.e-note.s
    pitch,weight=pitch+note.pitch*length,weight+length
  end
  local register=U.clamp(pitch/weight-16,24,66)
  local candidates=choices(settings,extensions,register)
  if #candidates==0 then return nil,'Choose a scale with named chords to harmonize this melody.' end
  local edges=boundaries(melody,durations)
  local variants=distinct_options(ranked_paths(candidates,edges,melody.notes),candidates,edges)
  return variants[1],nil,variants
end

return M
