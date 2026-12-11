-- @noindex
-- Toolbar symbols use the 24 px grid from the SVG mockup.
local M={}

function M.draw(kind,I,d,x,y,scale,ink,panel)
  local function alpha(factor)
    return (ink&0xFFFFFF00)|math.floor((ink&255)*factor)
  end
  local muted,wash=alpha(.42),alpha(.22)
  local function stroke(color,width,...)
    for index=1,select('#',...),2 do
      local px,py=select(index,...)
      I.DrawList_PathLineTo(d,x+px*scale,y+py*scale)
    end
    I.DrawList_PathStroke(d,color,I.DrawFlags_None,width*scale)
  end
  local function line(...)
    stroke(ink,1.65,...)
  end
  local function rect(left,top,right,bottom,radius)
    I.DrawList_AddRect(d,x+left*scale,y+top*scale,x+right*scale,y+bottom*scale,
      ink,radius*scale,I.DrawFlags_None,1.65*scale)
  end
  local function fill(left,top,right,bottom,radius,color)
    I.DrawList_AddRectFilled(d,x+left*scale,y+top*scale,x+right*scale,y+bottom*scale,color or ink,radius*scale)
  end
  local function dot(cx,cy,radius)
    I.DrawList_AddCircleFilled(d,x+cx*scale,y+cy*scale,radius*scale,ink)
  end
  local function curve(ax,ay,bx,by,cx,cy,dx,dy)
    I.DrawList_AddBezierCubic(d,x+ax*scale,y+ay*scale,x+bx*scale,y+by*scale,
      x+cx*scale,y+cy*scale,x+dx*scale,y+dy*scale,ink,1.65*scale)
  end

  if kind=='ghost' then
    fill(5,11.5,19,17.5,1,wash)
    curve(5,12,5,2.4,19,2.4,19,12)
    line(5,12,5,19.5,8.3,17.4,12,19.9,15.7,17.4,19,19.5,19,12)
    dot(9.5,11,1)
    dot(14.5,11,1)
    curve(11,14,11.6,15,12.4,15,13,14)
  elseif kind=='item_scope' then
    rect(3.5,4.5,15.5,15.5,2)
    line(8.5,16,8.5,18,10,19.5,19.5,19.5,21,18,21,10,19.5,8.5,16,8.5)
    line(12,13.5,17,13.5)
  elseif kind=='smart' then
    line(4.5,19.5,5.5,15.3,16.3,4.5,17.4,4,18.4,4.5,19.5,5.6,20,6.7,19.5,7.7,8.7,18.5,4.5,19.5)
    line(14.8,6,18,9.2)
  elseif kind=='select' then
    fill(8,8,16,16,1.3,wash)
    line(4,9,4,6,6,4,9,4)
    line(15,4,18,4,20,6,20,9)
    line(20,15,20,18,18,20,15,20)
    line(9,20,6,20,4,18,4,15)
  elseif kind=='paint' then
    line(7,13,15,4,16.5,3.7,18,4.8,18,6.6,10.6,15.6)
    curve(7,13,3.2,12.5,3.2,14,3.3,16.4)
    curve(3.3,16.4,1.5,19,9.3,19.2,10.6,15.6)
    line(13,19,15,19)
    line(18,19,21,19)
  elseif kind=='slice' then
    line(4,6,12,6)
    line(4,12,20,12)
    line(12,18,20,18)
    line(15,3,9,21)
  elseif kind=='glue' then
    rect(3,7,11,17,2)
    rect(13,7,21,17,2)
    line(8,12,16,12)
  elseif kind=='mute' then
    line(4,9,8,9,12,6,12,18,8,15,4,15,4,9)
    line(16,9,20,15)
    line(20,9,16,15)
  elseif kind=='razor' then
    fill(9.8,5.8,14.2,18.2,.7,wash)
    rect(3.5,5,20.5,19,2)
    line(9,5,9,19)
    line(15,5,15,19)
    line(4,12,20,12)
  elseif kind=='chord' then
    line(4,5,4,19)
    fill(7.2,4.5,20,8,1)
    fill(7.2,10.25,16.2,13.75,1)
    fill(7.2,16,20,19.5,1)
  elseif kind=='scale' then
    rect(3,5,21,19,2)
    for _,px in ipairs({9,15}) do
      line(px,5,px,19)
      fill(px-1.2,5.8,px+1.2,11.3,0)
    end
    for _,px in ipairs({6,12,18}) do dot(px,15.5,.9) end
  elseif kind=='scale_rows' then
    for _,py in ipairs({6,12,18}) do line(5,py,py==12 and 15 or 19,py) end
    stroke(muted,1.65,5,9,14,9)
    stroke(muted,1.65,5,15,14,15)
    dot(19,12,1.25)
  elseif kind=='snap_absolute' or kind=='snap_off' then
    for _,px in ipairs({6,12,18}) do stroke(muted,1.65,px,4,px,20) end
    for _,py in ipairs({7,17}) do stroke(muted,1.65,4,py,20,py) end
    if kind=='snap_absolute' then
      fill(9.4,9.4,14.6,14.6,1.2)
    else
      stroke(panel,4.8,4,4,20,20)
      line(4,4,20,20)
    end
  elseif kind=='snap_relative' then
    I.DrawList_AddCircle(d,x+6*scale,y+16.5*scale,2*scale,muted,0,1.65*scale)
    line(8,16.5,12,16.5,12,7.5,16,7.5)
    fill(16,5,21,10,1.2)
  elseif kind=='speaker' then
    line(3.5,9,7.5,9,12,5.5,12,18.5,7.5,15,3.5,15,3.5,9)
    curve(15.5,9,17.5,10.5,17.5,13.5,15.5,15)
    curve(18,6.5,21.8,9.1,21.8,14.9,18,17.5)
  elseif kind=='fit_notes' or kind=='fit_selection' then
    line(8,5,5,5,5,8)
    line(16,5,19,5,19,8)
    line(19,16,19,19,16,19)
    line(8,19,5,19,5,16)
    if kind=='fit_notes' then line(8,12,16,12)
    else fill(8,8,16,16,1.5,wash); rect(8,8,16,16,1.5) end
  elseif kind=='follow_page' or kind=='follow_continuous' or kind=='follow_suspended' or kind=='follow_off' then
    line(4,5,20,5)
    line(4,19,20,19)
    if kind=='follow_page' then
      line(18,9,18,15)
      line(5,12,15,12)
      line(12,9,15,12,12,15)
    elseif kind=='follow_continuous' then
      line(12,8,12,16)
      line(9,12,4.5,12,6.5,10)
      line(15,12,19.5,12,17.5,10)
    elseif kind=='follow_suspended' then
      line(9,9,9,15)
      line(15,9,15,15)
    else
      line(5,19,19,5)
    end
  elseif kind=='slide' then
    line(3.5,17.5,6.5,17.5)
    curve(6.5,17.5,12,17.5,12,6.5,17.5,6.5)
    line(17.5,6.5,20.5,6.5)
    dot(4,17.5,1.5)
    dot(20,6.5,1.5)
  elseif kind=='setup' then
    for index,px in ipairs({5,12,19}) do
      local py=({7,13,9})[index]
      line(px,4,px,20)
      fill(px-1.7,py,px+1.7,py+4,1,panel)
      rect(px-1.7,py,px+1.7,py+4,1)
    end
  elseif kind=='expression' then
    rect(3,4.5,21,19.5,2)
    line(6.5,15,11,10,14.4,12.8,17.5,8.8)
    dot(11,10,1.35)
    dot(17.5,8.8,1.35)
  elseif kind=='more' then
    for _,px in ipairs({5.5,12,18.5}) do dot(px,12,1.5) end
  else
    return false
  end
  return true
end

return M
