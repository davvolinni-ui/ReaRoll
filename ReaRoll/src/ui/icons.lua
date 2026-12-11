-- @noindex
local M={}
local ToolbarIcons=require 'src.ui.toolbar_icons'
-- Draw-list icons use the same pixel geometry on every platform: no icon font.
function M.button(app,id,kind,tip,active,disabled)
  local I,c,T=app.ImGui,app.ctx,app.theme
  local scale=math.max(.8,math.min(1.5,app.settings.ui_scale or 1))
  local function sx(value)return value*scale end
  local x,y=I.GetCursorScreenPos(c)
  local clicked=I.InvisibleButton(c,'##'..id,sx(28),sx(26))
  local hot=I.IsItemHovered(c)
  local d=I.GetWindowDrawList(c)
  if active or hot then I.DrawList_AddRectFilled(d,x,y,x+sx(28),y+sx(26),active and T.beat or T.panel2,sx(4)) end
  local col=active and (T.header_icon or T.note_hover) or (hot and T.text or T.hint)
  if disabled then col=(col&0xFFFFFF00)|math.floor((col&255)*.4) end
  if ToolbarIcons.draw(kind,I,d,x+sx(2),y+sx(1),scale,col,active and T.beat or (hot and T.panel2 or T.panel)) then
    if hot then I.SetTooltip(c,tip) end
    return clicked,hot
  end
  local function line(a,b,e,f) I.DrawList_AddLine(d,x+sx(a),y+sx(b),x+sx(e),y+sx(f),col,sx(1.5)) end
  local function rect(a,b,e,f) I.DrawList_AddRect(d,x+sx(a),y+sx(b),x+sx(e),y+sx(f),col,sx(1),I.DrawFlags_None,sx(1.5)) end
  if kind=='menu' then for k=8,18,5 do line(7,k,21,k) end
  elseif kind=='mpe' then
    local width,height=I.CalcTextSize(c,'MPE')
    I.DrawList_AddText(d,x+(sx(28)-width)*.5,y+(sx(26)-height)*.5,col,'MPE')
  elseif kind=='play' then line(9,6,21,13); line(21,13,9,20); line(9,20,9,6)
  elseif kind=='pause' then rect(8,7,11,19); rect(17,7,20,19)
  elseif kind=='pitch_curve' then line(5,21,23,21);line(5,21,5,5);line(7,16,13,9);line(13,9,21,13);for _,p in ipairs({{7,16},{13,9},{21,13}})do I.DrawList_AddCircleFilled(d,x+sx(p[1]),y+sx(p[2]),sx(2),col)end
  elseif kind=='pitch_overlay' then
    rect(4,18,24,22);line(5,16,11,16);line(11,16,18,6);line(18,6,24,6)
  elseif kind=='pressure' then
    line(5,20,23,20);line(14,17,14,5);line(9,10,14,5);line(14,5,19,10)
    line(7,13,7,17);line(21,13,21,17)
  elseif kind=='timbre' then
    I.DrawList_AddBezierCubic(d,x+sx(4),y+sx(14),x+sx(10),y+sx(0),x+sx(17),y+sx(26),x+sx(24),y+sx(12),col,sx(1.5))
    line(5,22,23,22)
  elseif kind=='velocity' or kind=='release_velocity' then
    for k=0,3 do rect(5+k*5,18-k*3,8+k*5,22)end
    if kind=='release_velocity'then line(6,5,20,5);line(6,5,10,2);line(6,5,10,8)end
  elseif kind=='expression_group' then
    for k=0,2 do local yy=6+k*7;line(5,yy,23,yy);local px=9+k*5;I.DrawList_AddCircleFilled(d,x+sx(px),y+sx(yy),sx(2.5),col)end
  elseif kind=='apply' then line(6,13,12,19);line(12,19,23,7)
  elseif kind=='close' then line(8,7,21,20);line(8,20,21,7)
  elseif kind=='fold' then line(7,6,14,11); line(14,11,21,6); line(7,20,14,15); line(14,15,21,20)
  elseif kind=='phrase' then
    line(10,7,10,18); line(20,5,20,16); line(10,7,20,5); line(10,11,20,9)
    I.DrawList_AddCircleFilled(d,x+sx(7.5),y+sx(19),sx(3.5),col); I.DrawList_AddCircleFilled(d,x+sx(17.5),y+sx(17),sx(3.5),col)
  elseif kind=='tools' then line(7,7,21,21); line(7,21,21,7); I.DrawList_AddCircle(d,x+sx(8),y+sx(8),sx(3),col,0,sx(1.5))
  elseif kind=='view' then I.DrawList_AddCircle(d,x+sx(12),y+sx(11),sx(6),col,0,sx(1.5)); line(16,16,22,22)
  end
  if hot then I.SetTooltip(c,tip) end
  return clicked,hot
end
return M
