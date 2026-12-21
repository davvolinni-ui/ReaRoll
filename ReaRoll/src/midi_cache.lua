-- @noindex
local Notes=require 'src.note_events'
local U=require 'src.util'
local Cache={}; Cache.__index=Cache
local function detect_overlaps(take)
  local stream=take and Notes.read(take)
  return stream and stream:overlap_count() or 0
end
Cache.detect_overlaps=detect_overlaps
function Cache.new() return setmetatable({take=nil,hash=nil,notes={},overlap_count=0,dirty=true,next_poll=0},Cache) end
function Cache:set_take(take) if self.take==take then return end; self.time_bounds=nil; self.take,self.hash,self.notes,self.overlap_count,self.dirty,self.next_poll=take,nil,{},0,true,0 end
function Cache:invalidate() self.dirty=true; self.hash=nil end
local function available(cache)
  if Notes.available(cache.take)then return true end
  cache.time_bounds=nil; cache.notes={}; cache.hash=nil; cache.overlap_count=0
  cache.dirty=cache.take~=nil; cache.next_poll=0
  return false
end
function Cache:rebuild(committed)
  if not available(self)then return end
  self.time_bounds=nil; self.notes={}; if not self.take then self.dirty=false return end
  local a=self.edit and self.edit.active
  if committed and committed.take~=self.take then committed=nil end
  local stream=committed or a and a.take==self.take and a.stream or Notes.read(self.take)
  if not stream then self.dirty=true; return end
  local sources=stream.notes
  if committed then
    -- A move can change the note-on order. Recreate the indices Notes.read
    -- would assign without mutating the transaction's original note array.
    sources={}
    for i,n in ipairs(stream.notes) do sources[i]=n end
    table.sort(sources,function(a,b)return a.on.written_index<b.on.written_index end)
  end
  for i,source in ipairs(sources) do
    local n=Notes.copy_note(source)
    if committed then n.index=i-1 end
    n.id=string.format('%.3f:%d:%d:%d:%d',n.s,n.pitch,n.chan,n.vel,n.index)
    self.notes[#self.notes+1]=n
  end
  self.overlap_count=stream:overlap_count()
  local ok,hash=reaper.MIDI_GetHash(self.take,true,''); self.hash=ok and hash or nil; self.dirty=false
end
function Cache:get(active)
  if not available(self)then return self.notes end
  active=active or self.edit and self.edit.active~=nil
  if self.dirty then self:rebuild() end
  local now=reaper.time_precise()
  if not active and now>=self.next_poll and self.take then self.next_poll=now+.12; local ok,h=reaper.MIDI_GetHash(self.take,true,''); if ok and h~=self.hash then self:rebuild() end end
  return self.notes
end
function Cache:visible(s,e,lo,hi,active)
  local notes,out=self:get(active),{}
  -- Gesture previews mutate cached notes in place, before the next rebuild.
  if active or (self.edit and self.edit.active) or #notes<256 then
    self.time_bounds=nil
    for _,n in ipairs(notes) do
      if n.e>=s and n.s<=e and n.pitch>=lo and n.pitch<=hi then out[#out+1]=n end
    end
  else
    for first,last in U.note_ranges(self,notes,s,e,'s','e') do
      for i=first,last do
        local n=notes[i]
        if n.e>=s and n.s<=e and n.pitch>=lo and n.pitch<=hi then out[#out+1]=n end
      end
    end
  end
  return out
end
return Cache
