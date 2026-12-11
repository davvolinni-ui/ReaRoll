-- @noindex
local U=require 'src.util'
local Controls=require 'src.ui.controls'
local M={}
local diatonic_sizes={[3]='Triads',[4]='Sevenths',[5]='9ths',[6]='11ths',[7]='13ths'}

local function choose_type(app,label,current,preview)
  local I,c,music=app.ImGui,app.ctx,app.music
  if not preview then return Controls.combo(app,label,music.chord_order,current) end
  if I.BeginCombo(c,label,current,I.ComboFlags_HeightLarge) then
    local choice=current
    for _,group in ipairs(music.chord_groups) do
      I.SeparatorText(c,group[1])
      for _,name in ipairs(group[2]) do
        local active=name==current
        if I.Selectable(c,name,active) then choice=name end
        if active then I.SetItemDefaultFocus(c) end
        if I.IsItemHovered(c) and I.IsMouseClicked(c,I.MouseButton_Right) then preview(name) end
      end
    end
    I.EndCombo(c)
    return choice
  end
  return Controls.cycle(app,music.chord_order,current)
end

function M.draw(app,s,options)
  local I,c=app.ImGui,app.ctx
  options=options or {}
  local field,auto_inversion=options.field,options.auto_inversion
  local function id(label) return field and field(label) or label end
  local chord,inversion,voicing=s.chord_name,s.stamp_inversion,s.stamp_voicing
  local fixed=s.stamp_inversion_fixed
  local strum,old_spacing,old_variation=s.stamp_strum,s.stamp_strum_qn,s.stamp_velocity_variation
  local music=app.music
  local size_changed=false
  local intervals
  if options.diatonic then
    local scale=music.scales[s.scale_name] or music.scales.Major
    if not options.hide_type then
      s.diatonic_size,size_changed=Controls.combo(app,id('Chord size'),{3,4,5,6,7},s.diatonic_size or 3,
        function(size) return #scale==7 and diatonic_sizes[size] or (size..'-note stack') end)
    end
    intervals=music.diatonic_intervals(s.scale_root,s.scale_name,s.scale_root,s.diatonic_size)
  else
    if not options.hide_type then
      s.chord_name=choose_type(app,id('Chord type'),s.chord_name,options.preview_type)
    end
    intervals=music.chords[s.chord_name] or music.chords.Major
  end
  s.stamp_inversion=U.clamp(s.stamp_inversion,0,#intervals-1)
  if not options.hide_inversion then
    local inversions={}
    if auto_inversion then inversions[1]=-1 end
    for n=0,#intervals-1 do inversions[#inversions+1]=n end
    local current=auto_inversion and not fixed and -1 or s.stamp_inversion
    local selected,inversion_changed=Controls.combo(app,id('Inversion'),inversions,current,
      function(n)
        if n==-1 then return 'Auto' end
        return n==0 and 'Root position' or 'Inversion '..n
      end)
    if inversion_changed then
      if selected>=0 then s.stamp_inversion=selected end
      if auto_inversion~=nil then s.stamp_inversion_fixed=selected>=0 end
    end
  end
  if not music.supports_voicing(s.stamp_voicing,#intervals) then s.stamp_voicing='Close' end
  if not options.hide_voicing then
    local voicings={}
    for _,name in ipairs(music.voicing_order) do
      if music.supports_voicing(name,#intervals) then voicings[#voicings+1]=name end
    end
    if options.voicing_choice then s.stamp_voicing=options.voicing_choice(voicings,s.stamp_voicing)
    else s.stamp_voicing=Controls.combo(app,id('Voicing'),voicings,s.stamp_voicing) end
  end
  local old_layer=s.stamp_layer
  if options.layers then
    s.stamp_layer=Controls.combo(app,id('Octave layers'),music.layers,s.stamp_layer or 'As written')
  end
  if not options.hide_strum then
    if options.strum_choice then s.stamp_strum=options.strum_choice(s.stamp_strum)
    else s.stamp_strum=Controls.combo(app,id('Strum'),{'Off','Up','Down'},s.stamp_strum) end
  end
  if not options.hide_strum and s.stamp_strum~='Off' then
    local spacing_id=id('Strum spacing')
    if options.beat_ms then
      s.stamp_strum_qn=Controls.milliseconds_slider(app,spacing_id,s.stamp_strum_qn,.005,.25,options.beat_ms)
      if I.IsItemHovered(c) then I.SetTooltip(c,'Time between notes at this tempo. Short strokes tighten the spacing to fit.') end
    else
      local changed,spacing=I.DragDouble(c,spacing_id,s.stamp_strum_qn,.005,.005,.25,'%.3f beats')
      if changed then s.stamp_strum_qn=U.clamp(spacing,.005,.25) end
      s.stamp_strum_qn=Controls.wheel_value(app,s.stamp_strum_qn,.005,.005,.25)
    end
  end
  if not options.hide_velocity then
    local variation_id=field and field('Velocity ±') or 'Velocity variation'
    local changed,variation
    if options.sliders then
      changed,variation=I.SliderInt(c,variation_id,s.stamp_velocity_variation,0,63,'±%d')
    else
      changed,variation=I.DragInt(c,variation_id,s.stamp_velocity_variation,1,0,63,'±%d')
    end
    if changed then s.stamp_velocity_variation=U.clamp(variation,0,63) end
    s.stamp_velocity_variation=Controls.wheel_value(app,s.stamp_velocity_variation,1,0,63)
  end
  return size_changed or old_layer~=s.stamp_layer or chord~=s.chord_name or inversion~=s.stamp_inversion or voicing~=s.stamp_voicing or fixed~=s.stamp_inversion_fixed
    or strum~=s.stamp_strum or old_spacing~=s.stamp_strum_qn or old_variation~=s.stamp_velocity_variation
end

return M
