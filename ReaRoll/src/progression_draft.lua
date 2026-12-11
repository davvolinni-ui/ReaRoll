-- @noindex
local Music=require 'src.music'
local U=require 'src.util'
local M={}

M.presets={}
M.categories={}
local categories={}
local function add_presets(category,definitions)
  if not categories[category] then
    M.categories[#M.categories+1]=category
    categories[category]=true
  end
  for _,entry in ipairs(definitions) do
    M.presets[#M.presets+1]={name=entry[1],category=category,major=entry[2],minor=entry[3] or entry[2],qualities=entry[4]}
  end
end

add_presets('Classic progressions',{
  {'Four-chord loop',{1,5,6,4},{1,6,3,7}},
  {'Tonic to subdominant',{1,3,2,4}},
  {'Fifties turnaround',{1,6,4,5},{1,6,4,5}},
  {'Rhythm changes',{1,6,2,5}},
  {'Three-chord cadence',{1,4,5,1}},
  {'Two-five-one',{2,5,1}},
  {'Descending circle',{6,2,5,1},{4,7,3,1}},
  {'Pachelbel sequence',{1,5,6,3,4,1,4,5}},
  {'Tonic pedal',{1,4,1,5},{1,7,1,4}},
  {'Minor descent',{6,5,4,3},{1,7,6,5}},
  {'Plagal close',{1,5,4,1}},
  {'Twelve-bar blues',{1,1,1,1,4,4,1,1,5,4,1,5},nil,'Dominant7'},
  {'Minor cadence',{1,4,5,1},nil,{'Minor','Minor','Dominant7','Minor'}},
  {'Plagal cadence',{1,4,1}},
  {'Half cadence',{1,2,4,5}},
  {'Decade pop loop',{1,6,2,4}},
})

add_presets('Pop & Indie',{
  {'Anthem',{6,4,1,5},{1,6,3,7}},
  {'Open chorus',{4,1,5,6},{6,3,7,1}},
  {'Bright verse',{1,4,6,5},{3,6,1,7}},
  {'Lift into chorus',{2,4,6,5},{4,6,1,7}},
  {'Tender indie',{1,3,4,6},{1,3,6,4}},
  {'Wide chorus',{4,6,5,1},{6,1,7,3}},
  {'Power ballad',{1,5,4,6,2,4,5,1},{1,7,6,3,4,6,7,1}},
  {'Dream pop',{1,3,6,4},{1,3,4,6}},
})

add_presets('Rock & Roots',{
  {'Four-bar rock',{1,4,1,5},{1,7,1,4}},
  {'Roots verse',{1,1,4,5},{1,1,4,7}},
  {'Folk refrain',{1,4,1,5,6,4,5,1},{1,6,1,7,3,6,7,1}},
  {'Marching rock',{1,5,4,5},{1,7,6,7}},
  {'Acoustic climb',{1,2,3,4},{1,3,4,6}},
  {'Driving minor',{6,6,4,5},{1,1,6,7}},
  {'Garage refrain',{1,4,5,4},{1,4,7,4}},
  {'Country turnaround',{1,4,1,5,1,4,5,1}},
})

add_presets('Jazz, Soul & R&B',{
  {'Jazz turnaround',{1,6,2,5}},
  {'Extended turnaround',{3,6,2,5,1,4,2,5},{3,6,2,5,1,4,2,5}},
  {'Soul loop',{4,3,2,1},{6,5,4,1}},
  {'Late-night R&B',{4,3,6,2},{6,5,1,4}},
  {'Gospel movement',{1,4,3,6,2,5,1,4},{1,6,3,4,2,5,1,6}},
  {'Modal vamp',{2,5,2,5},{1,4,1,4}},
  {'Soft cadence',{1,3,2,5},{1,3,4,5}},
  {'Bossa turnaround',{1,4,2,5}},
})

add_presets('Dance & Electronic',{
  {'House lift',{4,5,6,1},{6,7,1,3}},
  {'Trance chorus',{6,4,1,5},{1,6,3,7}},
  {'After-hours vamp',{6,2,6,4},{1,4,1,6}},
  {'Synthwave drive',{6,4,2,5},{1,6,4,5}},
  {'Festival lift',{4,5,1,6},{6,7,3,1}},
  {'Deep house',{2,4,6,3},{1,6,4,3}},
  {'Breakbeat loop',{1,2,6,5},{1,7,4,6}},
  {'Minimal pulse',{1,1,6,1},{1,1,4,1}},
})

add_presets('Film, Games & Tension',{
  {'Heroic rise',{1,4,6,5},{1,3,6,7}},
  {'Tension cue',{6,2,4,5},{1,2,6,5}},
  {'Bittersweet resolution',{6,4,5,1},{1,6,7,3}},
  {'Dark entrance',{6,7,3,6},{1,2,5,1}},
  {'Suspense pedal',{1,2,1,7},{1,2,1,6}},
  {'Horizon',{4,1,6,5},{6,3,1,7}},
  {'Slow reveal',{1,3,4,5,6,4,2,1},{1,3,4,5,6,4,2,1}},
  {'Long resolve',{2,6,4,1},{4,6,7,1}},
})

add_presets('Moods',{
  {'Hopeful',{1,3,4,5},{3,6,7,1}},
  {'Nostalgic',{1,6,3,4},{1,3,7,6}},
  {'Playful',{1,2,4,5},{3,4,6,7}},
  {'Warm',{1,3,4,1},{3,1,6,3}},
  {'Reflective',{6,3,4,1},{1,3,6,1}},
  {'Restless',{2,3,6,5},{2,4,6,5}},
  {'Melancholy',{6,4,3,5},{1,6,5,4}},
  {'Calm',{1,4,2,1},{1,6,4,1}},
  {'Triumphant',{4,5,1,1,2,4,5,1},{6,7,1,1,3,6,7,1}},
  {'Wistful',{1,3,6,2,4,5,1,3},{1,3,6,4,7,3,6,1}},
  {'Intimate',{1,4,1,2},{1,6,1,4},'Add9'},
  {'Somber',{6,3,2,6},{1,3,4,1},'Minor7'},
  {'Dramatic',{6,2,5,1,4,2,5,6},{1,2,5,1,6,4,5,1}},
  {'Unsettled',{1,2,7,4},{1,2,6,5}},
  {'Gentle resolve',{1,6,4,1},{1,3,6,1}},
  {'Suspended',{1,4,2,5},nil,'Sus4'},
  {'Lonely',{3,6,2,3},{1,4,6,1}},
  {'Buoyant',{4,5,3,6,2,5,1,1},{6,7,5,1,4,7,3,1}},
  {'Yearning',{3,4,1,5},{1,6,3,7}},
  {'Quiet ending',{1,3,4,2,1},{1,3,6,4,1}},
})

add_presets('Hip-hop & Trap',{
  {'Late sample loop',{6,4,3,2},{1,6,3,4}},
  {'Nocturnal minor',{6,2,6,3},{1,2,1,6}},
  {'Minor keys',{6,4,2,6},{1,6,4,1},'Minor7'},
  {'Boom-bap turnaround',{1,6,2,5},{1,4,6,5}},
  {'Jazz sample cadence',{2,5,1,6},nil,{'Minor7','Dominant7','Major7','Minor7'}},
  {'Half-time refrain',{6,4,1,3},{1,6,3,5}},
  {'Descending sample',{1,7,6,3},{1,7,6,5}},
  {'Cloud rap',{4,6,1,1},{6,1,3,3}},
  {'Two-chord pocket',{2,5},{1,6},'Minor7'},
  {'Sparse piano',{1,6,1,4},{1,3,1,6}},
  {'Late-night turnaround',{3,6,4,2},{1,4,6,7}},
  {'Dark bass motif',{6,7,6,5},{1,2,1,7},'Power'},
})

add_presets('Ambient & Downtempo',{
  {'Suspended drone',{1,4,1,2},{1,6,1,4},'Sus2'},
  {'Slow orbit',{1,3,6,4},{1,3,6,7}},
  {'Still water',{1,2,1,4},nil,{'Major7','Sus2','Add9','Major7'}},
  {'Wide horizon',{4,1,2,6},{6,3,4,1}},
  {'Rising wash',{1,2,3,4,5,4,3,2},{1,3,4,6,7,6,4,3}},
  {'Open-air pad',{1,5,2,4},nil,'Sus2'},
  {'Distant return',{6,3,5,1},{1,6,7,3}},
  {'Evening swell',{4,6,2,1},{6,1,4,3}},
  {'Quiet pulse',{1,1,4,1},{1,1,6,1}},
  {'Drifting seventh',{1,3,4,6},{1,3,6,4}},
  {'Low drone',{1,5,1,7},{1,5,1,6},'Power'},
  {'Daybreak',{1,4,6,2,5,1},{1,6,3,4,7,1}},
})

add_presets('Blues & Funk',{
  {'Quick change blues',{1,4,1,1,4,4,1,1,5,4,1,5},nil,'Dominant7'},
  {'Eight-bar blues',{1,5,4,4,1,5,1,5},nil,'Dominant7'},
  {'Minor blues',{1,1,1,1,4,4,1,1,6,5,1,5},nil,
    {'Minor7','Minor7','Minor7','Minor7','Minor7','Minor7','Minor7','Minor7','Dominant7','Dominant7','Minor7','Dominant7'}},
  {'Blues turnaround',{1,4,1,5},nil,'Dominant7'},
  {'Funk turnaround',{1,4,2,5},nil,{'Dominant9','Dominant9','Minor7','Dominant7'}},
  {'Two-chord funk vamp',{1,4},nil,{'Dominant9','Dominant9'}},
  {'Minor funk vamp',{1,4},nil,{'Minor7','Dominant9'}},
  {'Gospel blues',{1,4,1,6,2,5,1,4},nil,{'Dominant7','Dominant7','Dominant7','Dominant7','Minor7','Dominant7','Dominant7','Dominant7'}},
  {'Soul blues cadence',{1,6,4,5},nil,{'Dominant7','Minor7','Dominant7','Dominant7'}},
  {'Boogie loop',{1,1,4,1,5,4,1,5},nil,'Dominant7'},
  {'Slow blues refrain',{1,4,1,1,5,4,1,5},nil,'Dominant7'},
  {'Jazz blues turnaround',{1,4,1,6,2,5,1,5},nil,{'Dominant7','Dominant7','Dominant7','Dominant7','Minor7','Dominant7','Dominant7','Dominant7'}},
})

add_presets('Neo-soul & Extended chords',{
  {'Soft sevenths',{1,6,2,5},nil,{'Major7','Minor7','Minor7','Dominant7'}},
  {'Ninth chords',{1,3,6,2},nil,{'Major9','Minor9','Minor9','Minor9'}},
  {'Neo-soul turnaround',{4,3,6,2},nil,{'Major9','Minor7','Minor9','Minor7'}},
  {'Major resolution',{2,5,1},nil,{'Minor9','Dominant13','Major9'}},
  {'Minor resolution',{2,5,1},nil,{'Half-diminished7','Dominant7','Minor9'}},
  {'Secondary dominant turn',{1,6,2,5},nil,{'Major7','Dominant7','Minor7','Dominant7'}},
  {'Extended circle',{3,6,2,5},nil,{'Minor7','Dominant9','Minor9','Dominant13'}},
  {'Late-night ballad',{1,4,3,6,2,5,1,1},nil,{'Major7','Major7','Minor7','Minor7','Minor7','Dominant7','Major7','Major7'}},
  {'Chromatic color',{1,4,4,1},nil,{'Major9','Major9','Minor7','Major9'}},
  {'Dusky turnaround',{1,6,2,5},nil,{'Major9','Dominant7','Half-diminished7','Dominant7'}},
  {'Soul cadence',{4,5,3,6},nil,{'Major7','Dominant9','Minor7','Minor9'}},
  {'Turnaround to four',{1,2,3,4,3,6,2,5},nil,{'Major7','Minor7','Minor7','Major7','Minor7','Dominant7','Minor7','Dominant7'}},
})

add_presets('Dance & Electronic',{
  {'French house',{4,3,6,2},{6,5,1,4},'Minor7'},
  {'Piano house',{1,5,6,4},{3,7,1,6}},
  {'Early house vamp',{2,5,2,5},{1,4,1,4},'Minor7'},
  {'Deep chord loop',{6,2,4,3},{1,4,6,3},'Minor9'},
  {'Techno pedal',{1,1,7,1},{1,1,2,1},'Power'},
  {'Minimal tension',{1,2,1,5},{1,2,1,6}},
  {'Trance lift',{6,4,1,5,4,5,6,1},{1,6,3,7,6,7,1,3}},
  {'Progressive build',{4,6,2,5},{6,1,4,7}},
  {'Warehouse loop',{6,3,6,5},{1,6,1,7},'Sus2'},
  {'Breakdown chords',{1,3,4,6},{1,3,6,4},'Add9'},
  {'Rave refrain',{6,4,6,5},{1,6,1,7}},
  {'Euphoric ending',{4,5,6,3,4,5,1,1},{6,7,1,5,6,7,3,3}},
})

add_presets('Folk, Country & Gospel',{
  {'Country verse',{1,4,1,5,1,4,5,1}},
  {'Folk walk',{1,2,3,4,1,4,5,1},{1,3,4,6,1,6,7,1}},
  {'Campfire chorus',{1,5,6,4}},
  {'Western turnaround',{1,6,2,5},nil,{'Major','Dominant7','Dominant7','Dominant7'}},
  {'Slow country ballad',{1,4,6,5,4,1,5,1}},
  {'Roots minor',{1,7,6,5},{1,7,6,5}},
  {'Gospel plagal close',{1,4,1,4,2,5,4,1}},
  {'Gospel walk-up',{1,2,3,4,3,6,2,5}},
  {'Southern resolve',{1,4,4,1},nil,{'Major','Major','Minor','Major'}},
  {'Americana lift',{4,1,6,5,4,1,5,1}},
  {'Open tuning refrain',{1,4,1,5},nil,'Sus2'},
  {'Last chorus',{1,5,6,3,4,1,5,1}},
})

add_presets('Film, Games & Tension',{
  {'Opening titles',{1,5,6,4,2,4,5,1},{1,6,3,7,4,6,7,1}},
  {'Boss encounter',{1,2,6,5},{1,2,6,5},'Power'},
  {'Upward motif',{1,2,4,6},{1,3,4,6}},
  {'Night traversal',{6,2,3,6},{1,4,3,1},'Minor7'},
  {'Rising tension',{1,2,4,5,6,7,5,1},{1,2,4,6,7,5,2,1}},
  {'Downward tension',{6,5,4,3,2,5,6,6},{1,7,6,5,4,2,5,1}},
  {'Dread',{1,2,1,7},nil,'Diminished'},
  {'Discovery',{1,3,4,2,5,1},{1,3,6,4,7,3}},
  {'Safe room',{1,4,2,1},{1,6,4,1},'Add9'},
  {'Chase cue',{6,7,6,5},{1,2,1,7},'Power'},
  {'Credits',{1,6,4,5,2,4,5,1},{1,3,6,7,4,6,7,1}},
  {'Final scene',{4,1,6,2,4,5,1,1},{6,3,1,4,6,7,1,1}},
})

M.rhythms={
  {name='Even',weights={1,1,1,1}},
  {name='Late change',weights={1.5,.5,1.5,.5}},
  {name='Quick turnaround',weights={1.5,1,.5,1}},
  {name='Long resolution',weights={.5,1,.5,2}},
  {name='Early change',weights={.5,1.5,.5,1.5}},
  {name='Anticipated third chord',weights={1,.5,1.5,1}},
  {name='Dotted pairs',weights={1.5,1.5,.5,.5}},
  {name='Tresillo pickup',weights={.75,.75,.5,2}},
  {name='Three dotted eighths',weights={.75,.75,.75,1.75}},
  {name='Two quick changes',weights={.5,.5,1.5,1.5}},
  {name='Long opening',weights={2,.5,.5,1}},
  {name='Dotted turnaround',weights={2,.75,.75,.5}},
  {name='Final hold',weights={.5,.5,.5,2.5}},
  {name='Sixteenth-note anticipation',weights={1,.75,1.25,1}},
  {name='Late turnaround',weights={1,1,.5,1.5}},
  {name='Quick middle changes',weights={1,.5,.5,2}},
  {name='Triplet pickup',weights={1,2/3,1/3,2}},
}

function M.chord_at(settings,degree,extended)
  local scale=Music.scales[settings.scale_name] or Music.scales.Major
  local tonic=settings.scale_root or 0
  local root=60+tonic+scale[(degree-1)%#scale+1]
  local triad=Music.diatonic_chord(tonic,settings.scale_name,root,3,0)
  local pitches=extended and Music.diatonic_chord(tonic,settings.scale_name,root,4,0) or triad
  local name=Music.chord_type(pitches,root) or Music.chord_type(triad,root)
  if name then return root,name end
  -- Some scales stack intervals that don't have a named shape. Use a
  -- recognizable voicing drawn from the same pitch classes where possible.
  for _,kind in ipairs({'Minor','Major','Sus2','Sus4','Diminished','Augmented','Power'}) do
    local matches=true
    for _,offset in ipairs(Music.chords[kind]) do
      if not Music.contains(tonic,settings.scale_name,root+offset) then matches=false;break end
    end
    if matches then return root,kind end
  end
  return root,'Power'
end

function M.shape(settings,preset)
  local sample=Music.diatonic_chord(settings.scale_root or 0,settings.scale_name,60+(settings.scale_root or 0),3,0)
  local root=60+(settings.scale_root or 0)
  local minor=false
  for _,pitch in ipairs(sample) do if (pitch-root)%12==3 then minor=true;break end end
  return minor and preset.minor or preset.major
end

function M.preset_chord(settings,preset,degree,index,extended)
  local root,kind=M.chord_at(settings,degree,extended)
  local quality=preset.qualities
  if type(quality)=='table' then quality=quality[index] end
  return root,quality or kind
end

function M.rhythm_durations(blocks,profile)
  local durations={}
  local weights=profile.weights
  local minimum=profile.minimum or .125
  local n=#weights
  for first=1,#blocks,n do
    local last=math.min(first+n-1,#blocks)
    local total,weight=0,0
    for i=first,last do
      total=total+blocks[i].duration
      weight=weight+weights[i-first+1]
    end
    local mean=total/(last-first+1)
    local spread=1
    for i=first,last do
      local target=total*weights[i-first+1]/weight
      if target<minimum and mean>target then
        spread=math.min(spread,math.max(0,(mean-minimum)/(mean-target)))
      end
    end
    for i=first,last do durations[i]=mean+(total*weights[i-first+1]/weight-mean)*spread end
  end
  return durations
end

function M.random_durations(blocks,grid)
  if #blocks<2 then return nil,'Add at least two chords to randomize the rhythm.' end
  local step=U.clamp(grid or .25,.125,4)
  local lengths={}
  for _=1,12 do
    local changed=false
    for first=1,#blocks,4 do
      local last=math.min(first+3,#blocks)
      local total=0
      for i=first,last do total=total+blocks[i].duration end
      local division=step
      while division>.125 and math.floor(total/division+1e-9)<last-first+2 do
        division=math.max(.125,division/2)
      end
      local remaining=math.floor(total/division+1e-9)
      if remaining>=last-first+1 then
        local used=0
        for i=first,last-1 do
          local average=remaining/(last-i+1)
          local max_units=math.min(remaining-(last-i),math.max(1,math.floor(average*1.6)))
          local min_units=math.min(max_units,math.max(1,math.floor(average*.5)))
          local units=math.random(min_units,max_units)
          lengths[i]=units*division
          used=used+lengths[i]
          remaining=remaining-units
        end
        lengths[last]=total-used
      else
        for i=first,last do lengths[i]=blocks[i].duration end
      end
      for i=first,last do
        if math.abs(lengths[i]-blocks[i].duration)>1e-8 then changed=true end
      end
    end
    if changed then return lengths end
  end
  return nil,'These durations leave no room for a different rhythm.'
end

local function pitch_classes(pitches)
  local set={}
  for _,pitch in ipairs(pitches) do set[pitch%12]=true end
  return set
end

function M.alternatives(settings,blocks,index,extended,melody,include_variations)
  local current=blocks[index]
  local before=blocks[index-1] or (#blocks>1 and blocks[#blocks])
  local after=blocks[index+1] or (#blocks>1 and blocks[1])
  local prior=before and pitch_classes(Music.stamp_pitches(before,before.root)) or {}
  local following=after and pitch_classes(Music.stamp_pitches(after,after.root)) or {}
  local scale=Music.scales[settings.scale_name] or Music.scales.Major
  local candidates,seen={},{}
  local melody_total=0
  for _,weight in pairs(melody or {}) do melody_total=melody_total+weight end
  local function add(root,kind,degree,dominant)
    local key=(root%12)..':'..kind
    if seen[key] or (root%12==current.root%12 and kind==current.chord_name) then return end
    seen[key]=true
    local score,shared,fit=0,0,0
    for offset in pairs(pitch_classes(Music.chords[kind])) do
      local pc=(root+offset)%12
      score=score+(prior[pc] and 1 or 0)+(following[pc] and 1 or 0)
      if prior[pc] or following[pc] then shared=shared+1 end
      fit=fit+(melody and melody[pc] or 0)
    end
    score=score+fit*4
    if (before and root%12==before.root%12) or (after and root%12==after.root%12) then score=score-2 end
    candidates[#candidates+1]={
      root=root,kind=kind,score=score,degree=degree,shared=shared,dominant=dominant,
      melody_fit=melody_total>0 and fit/melody_total or nil,
    }
  end
  if include_variations and after then add(60+(after.root+7)%12,'Dominant7',#scale+1,after.root) end
  for degree=1,#scale do
    local root,kind=M.chord_at(settings,degree,extended)
    add(root,kind,degree)
    if include_variations and root%12==current.root%12 then
      local _,variation=M.chord_at(settings,degree,not extended)
      add(root,variation,degree)
    end
  end
  table.sort(candidates,function(a,b)
    if a.score~=b.score then return a.score>b.score end
    if a.degree~=b.degree then return a.degree<b.degree end
    return a.kind<b.kind
  end)
  return candidates
end

local letters={C=0,D=2,E=4,F=5,G=7,A=9,B=11}
local numerals={'I','II','III','IV','V','VI','VII','VIII','IX','X','XI','XII'}
local degrees={}
for index,numeral in ipairs(numerals) do degrees[numeral]=index end
local chromatic={'I','bII','II','bIII','III','IV','#IV','V','bVI','VI','bVII','VII'}
local suffixes={['']='Major',major='Major',maj='Major',minor='Minor',min='Minor',m='Minor',
  ['+']='Augmented',o='Diminished',maj6='Major6',m7b5='Half-diminished7'}
for _,name in ipairs(Music.chord_order) do suffixes[Music.chord_suffix(name):lower()]=name end

local function letter_pc(letter,accidental)
  return (letters[letter:upper()]+(accidental=='#' and 1 or accidental=='b' and -1 or 0))%12
end

function M.degree_label(settings,root,kind)
  local offset=(root-(settings.scale_root or 0))%12
  local scale=Music.scales[settings.scale_name] or Music.scales.Major
  local degree=chromatic[offset+1]
  for i,pitch in ipairs(scale) do
    if pitch==offset then degree=numerals[i];break end
  end
  local suffix=Music.chord_suffix(kind)
  if kind:match('^Minor') then
    degree=degree:gsub('[IVX]+',string.lower)
    suffix=suffix:gsub('^m','',1)
  elseif kind=='Diminished' or kind=='Diminished7' then
    degree=degree:gsub('[IVX]+',string.lower)
    suffix=kind=='Diminished7' and '°7' or '°'
  end
  return degree..suffix
end

function M.preset_degrees(settings,preset)
  local labels={}
  for i,degree in ipairs(M.shape(settings,preset)) do
    local root,kind=M.preset_chord(settings,preset,degree,i,false)
    labels[i]=M.degree_label(settings,root,kind)
  end
  return table.concat(labels,'–')
end

function M.parse(settings,input,names_only)
  local parsed={}
  input=input:gsub('♭','b'):gsub('♯','#'):gsub('°','dim'):gsub('–','-'):gsub('—','-'):gsub('→','-')
  for token in input:gmatch('[^,%s|%-]+') do
    local name,bass_letter,bass_accidental=token:match('^(.-)/([A-Ga-g])([#b]?)$')
    name=name or token
    local accidental,roman,suffix=name:match('^([#b]?)([IVXivx]+)(.*)$')
    local root,default_kind
    local numeric=tonumber(name)
    if not names_only and numeric and math.tointeger(numeric) and numeric>=1 and numeric<=#(Music.scales[settings.scale_name] or Music.scales.Major) then
      root,default_kind=M.chord_at(settings,numeric,false)
      suffix=''
    elseif not names_only and roman then
      local scale=Music.scales[settings.scale_name] or Music.scales.Major
      local degree=degrees[roman:upper()]
      local shift=accidental=='b' and -1 or accidental=='#' and 1 or 0
      if shift~=0 then scale=Music.scales.Major end
      if degree and scale[degree] then root=((settings.scale_root or 0)+scale[degree]+shift)%12 end
      if roman==roman:lower() and (suffix=='' or suffix:match('^%d+$')) then suffix='m'..suffix end
    else
      local letter,accidental
      letter,accidental,suffix=name:match('^([A-Ga-g])([#b]?)(.*)$')
      if letter then root=letter_pc(letter,accidental) end
    end
    local major_extension=suffix and suffix:match('^M(%d+)$')
    local kind=default_kind or suffix and suffixes[(major_extension and 'maj'..major_extension or suffix):lower()]
    if not root or not kind then return nil,'Unrecognized chord: '..token end
    local inversion=0
    if bass_letter then
      local bass=letter_pc(bass_letter,bass_accidental)
      local found
      for i,interval in ipairs(Music.chords[kind]) do
        if (root+interval)%12==bass then inversion=i-1;found=true;break end
      end
      if not found then return nil,'The slash bass must be a chord tone: '..token end
    end
    parsed[#parsed+1]={root=60+root%12,kind=kind,inversion=inversion,inversion_fixed=bass_letter~=nil}
    if #parsed>64 then return nil,'Enter up to 64 chords at a time.' end
  end
  if #parsed==0 then return nil,'Enter a progression such as Dm7, G7, Cmaj7.' end
  return parsed
end

return M
