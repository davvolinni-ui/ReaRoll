-- @noindex
local M={}
function M.new() return {ids={}} end
function M.clear(s) s.ids={} end
function M.has(s,id) return s.ids[id]==true end
function M.set_only(s,id) s.ids={[id]=true} end
function M.toggle(s,id) s.ids[id]=not s.ids[id]; if not s.ids[id] then s.ids[id]=nil end end
function M.add(s,id) s.ids[id]=true end
function M.count(s) local n=0 for _ in pairs(s.ids) do n=n+1 end return n end
function M.list(s,notes) local out={} for _,n in ipairs(notes) do if s.ids[n.id] then out[#out+1]=n end end return out end
-- Preserve cache order for ties and allow a missing channel to match any
-- channel. Single-note edits need no index and can stop at an exact match.
function M.restore(selection,notes,wanted)
  M.clear(selection)
  if #wanted==0 then return end
  local buckets,used={},{}
  if #wanted>1 then
    for _,n in ipairs(notes) do
      local pitch=buckets[n.pitch] or {}
      buckets[n.pitch]=pitch
      local group=pitch[n.vel] or {}
      pitch[n.vel]=group
      group[#group+1]=n
    end
  end
  for _,w in ipairs(wanted) do
    local group=#wanted==1 and notes or (buckets[w.pitch] and buckets[w.pitch][w.vel])
    local best,distance
    for _,n in ipairs(group or {}) do
      if not used[n] and n.pitch==w.pitch and n.vel==w.vel and (w.chan==nil or n.chan==w.chan) then
        local d=math.abs(n.s-w.s)+math.abs(n.e-w.e)
        if not distance or d<distance then best,distance=n,d end
        if d==0 then break end
      end
    end
    if best then used[best]=true; M.add(selection,best.id) end
  end
end
return M
