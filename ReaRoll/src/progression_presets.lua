-- @noindex
local Music=require 'src.music'
local M={section='ReaRoll.ProgressionPresets'}
local directions={Off=true,Up=true,Down=true}
local function key(kind,name)
  return kind..'_'..(name:gsub('.',function(ch) return string.format('%02x',ch:byte()) end))
end

function M.names(kind)
  local names={}
  for name in reaper.GetExtState(M.section,kind..'_names'):gmatch('[^|]+') do
    names[#names+1]=name
  end
  return names
end

local function bounded(value,lo,hi,integer)
  local n=tonumber(value)
  if n and n==n and n>=lo and n<=hi and (not integer or n%1==0) then return n end
end

function M.load(kind,name)
  local raw=reaper.GetExtState(M.section,key(kind,name))
  local preset={}
  for record in raw:gmatch('[^;]+') do
    if kind=='rhythm' then
      local length=bounded(record,0,1024)
      if not length or length==0 then return nil,'This rhythm preset has invalid durations.' end
      preset[#preset+1]=length
    else
      local pitch,chord,inversion,voicing,direction,spacing,variation,marker=
        record:match('^([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)(.*)$')
      local tones=Music.chords[chord]
      local root=bounded(pitch,0,127,true)
      local n=tones and bounded(inversion,0,#tones-1,true)
      local delay=bounded(spacing,0,.25)
      local velocity=bounded(variation,0,63,true)
      if not root or not n or not delay or not velocity or not Music.supports_voicing(voicing,7) or not directions[direction]
        or (marker~='' and marker~=',1') then
        return nil,'This progression preset has invalid chord settings.'
      end
      preset[#preset+1]={
        root=root,chord_name=chord,stamp_inversion=n,stamp_inversion_fixed=marker==',1',
        stamp_voicing=Music.supports_voicing(voicing,#tones) and voicing or 'Close',
        stamp_strum=direction,stamp_strum_qn=delay,stamp_velocity_variation=velocity,
      }
    end
    if #preset>64 then return nil,'This preset has more than 64 blocks.' end
  end
  if #preset==0 then return nil,'This preset is empty or missing.' end
  return preset
end

function M.save(kind,name,blocks)
  name=(name or ''):match('^%s*(.-)%s*$')
  if #name==0 or #name>80 or name:find('[|%c]') then
    return nil,'Enter a preset name of 1–80 bytes without a vertical bar.'
  end
  if #blocks==0 or #blocks>64 then return nil,'Save a draft with 1–64 chords.' end
  local records={}
  for i,block in ipairs(blocks) do
    if kind=='rhythm' then
      records[i]=string.format('%.17g',block.duration)
    else
      local chord=Music.chords[block.chord_name] and block.chord_name or 'Major'
      local inversion=math.max(0,math.min(block.stamp_inversion or 0,#Music.chords[chord]-1))
      local voicing=Music.supports_voicing(block.stamp_voicing,#Music.chords[chord]) and block.stamp_voicing or 'Close'
      records[i]=table.concat({
        block.root,chord,inversion,voicing,
        block.stamp_strum or 'Off',string.format('%.17g',block.stamp_strum_qn or .03),block.stamp_velocity_variation or 0,
      },',')
      if block.stamp_inversion_fixed then records[i]=records[i]..',1' end
    end
  end
  local names=M.names(kind)
  local found=false
  for _,existing in ipairs(names) do if existing==name then found=true;break end end
  if not found then names[#names+1]=name;table.sort(names) end
  reaper.SetExtState(M.section,key(kind,name),table.concat(records,';'),true)
  reaper.SetExtState(M.section,kind..'_names',table.concat(names,'|'),true)
  return name
end

return M
