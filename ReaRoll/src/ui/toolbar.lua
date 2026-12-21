-- @noindex
local Selection=require 'src.selection'
local U=require 'src.util'
local M={}
local Icons=require 'src.ui.icons'
local Controls=require 'src.ui.controls'
local GridControls=require 'src.ui.grid_controls'
local Harmony=require 'src.ui.harmony'
local ChordControls=require 'src.ui.chord_controls'
local Workspace=require 'src.ui.workspace'
local scale_roots={0,1,2,3,4,5,6,7,8,9,10,11}
local Settings=require 'src.settings'
local stamp_preview=Settings.stamp_preview
local stamp_preview_strum_window=1.6

local function scale_controls(app,z)
  local I,c,s=app.ImGui,app.ctx,app.settings
  local key_changed,scale_changed,snap_changed
  I.SetNextItemWidth(c,58*z)
  s.scale_root,key_changed=Controls.combo(app,'Key',scale_roots,s.scale_root,function(key) return app.music.roots[key+1] end)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Scroll to change the key.') end
  I.SameLine(c,0,12*z)
  I.SetNextItemWidth(c,152*z)
  s.scale_name,scale_changed=Controls.combo(app,'Scale',app.music.scale_order,s.scale_name)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Scroll to change the scale.') end
  snap_changed,s.scale_snap=I.Checkbox(c,'Snap pitch to scale',s.scale_snap)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Snap drawn notes and fixed chord roots to the selected scale.') end
  I.SameLine(c,0,12*z)
  local _
  _,s.scale_enabled=I.Checkbox(c,'Highlight scale',s.scale_enabled)
  return key_changed or scale_changed or snap_changed
end

local function stamp_sample(app,root,qn,hold,settings)
  local s=settings or app.settings
  local base=reaper.TimeMap2_QNToTime(0,qn)
  -- Give the strum its own window. The audition holds after the last attack.
  local ending=reaper.TimeMap2_timeToQN(0,base+stamp_preview_strum_window)
  local voices={}
  for i,note in ipairs(app.music.stamp_notes(s,root,qn,ending)) do
    voices[i]={pitch=note.pitch,velocity=note.vel,channel=s.channel or 0,
      delay=reaper.TimeMap2_QNToTime(0,note.qn)-base}
  end
  return app.audition:play_voices(voices,s.velocity,hold)
end

local function stamp_settings(app,z)
  local I,c,s=app.ImGui,app.ctx,app.settings
  local scale_changed=scale_controls(app,z)
  I.Spacing(c)
  local hover=app.stamp_last_hover
  local qn=hover and hover.qn or reaper.TimeMap2_timeToQN(0,reaper.GetCursorPosition())
  local root=hover and hover.pitch or 60+s.scale_root
  local _,_,bpm=reaper.TimeMap_GetTimeSigAtTime(0,reaper.TimeMap2_QNToTime(0,qn))

  local pitches,sounding_root=app.music.stamp_pitches(s,root)
  I.Button(c,'Hold to hear '..app.music.chord_label(pitches,sounding_root)..'###stamp_hold')
  if I.IsItemActivated(c) then
    app.stamp_sample_due=nil
    if stamp_sample(app,root,qn) then app.stamp_hold={voices=app.audition.voices,button=I.MouseButton_Left} end
  end
  if I.IsItemHovered(c) then
    local names={}
    for i,pitch in ipairs(pitches) do names[i]=U.pitch_name(pitch) end
    I.SetTooltip(c,table.concat(names,'  '))
  end
  I.SameLine(c,0,12*z)
  local _
  _,s.stamp_audition_changes=I.Checkbox(c,'Audition on change',s.stamp_audition_changes)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Hear each choice as you scroll or change a setting.') end

  local function row(label)
    local x=I.GetCursorPosX(c)
    I.AlignTextToFramePadding(c)
    I.TextDisabled(c,label)
    I.SameLine(c)
    I.SetCursorPosX(c,x+112*z)
  end
  local function field(label)
    row(label)
    I.SetNextItemWidth(c,-1)
    return '##'..label
  end

  local previous_hold=s.stamp_preview_seconds or stamp_preview.default
  local _,hold=I.SliderDouble(c,field('Preview length'),previous_hold,stamp_preview.min,stamp_preview.max,'%.1f s')
  s.stamp_preview_seconds=Controls.wheel_value(app,hold or previous_hold,.1,stamp_preview.min,stamp_preview.max)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Scroll to set how long menu auditions ring out after the last note starts.') end
  local previous_octave=s.stamp_octave or 0
  local _,octave=I.SliderInt(c,field('Octave shift'),previous_octave,-3,3,'%+d oct')
  s.stamp_octave=Controls.wheel_value(app,octave or previous_octave,1,-3,3)
  if I.IsItemHovered(c) then I.SetTooltip(c,'Shift the preview and stamped notes by octaves.') end
  _,s.stamp_show_chord_name=I.Checkbox(c,'Show chord name by cursor',s.stamp_show_chord_name~=false)
  local harmony_changed
  harmony_changed,s.stamp_follow_scale=I.Checkbox(c,'Follow key and scale',s.stamp_follow_scale==true)
  if I.IsItemHovered(c) then
    I.SetTooltip(c,require('src.wheel').display('Alt+wheel changes chord size in scale mode or chord type in fixed mode.\nShift+Alt+wheel cycles inversions. Use both over empty grid space.'))
  end
  I.Separator(c)

  local function strum_choice(current)
    local choices={'Off','Up','Down'}
    local selected=current
    row('Strum')
    I.BeginGroup(c)
    for i,direction in ipairs(choices) do
      if i>1 then I.SameLine(c,0,4*z) end
      if direction==current then I.PushStyleColor(c,I.Col_Button,app.theme.button_on or app.theme.beat) end
      if I.Button(c,direction..'##stamp_strum',52*z) then selected=direction end
      if direction==current then I.PopStyleColor(c) end
    end
    I.EndGroup(c)
    if selected~=current then return selected end
    return Controls.cycle(app,choices,current)
  end
  local function preview_type(kind)
    app.stamp_sample_due=nil
    local settings=setmetatable({chord_name=kind},{__index=s})
    stamp_sample(app,root,qn,s.stamp_preview_seconds,settings)
  end

  local changed=ChordControls.draw(app,s,{layers=true,field=field,strum_choice=strum_choice,
    preview_type=preview_type,diatonic=s.stamp_follow_scale,sliders=true,beat_ms=60000/math.max(1,bpm or 120)})
  if (changed or scale_changed or harmony_changed or s.stamp_octave~=previous_octave or s.stamp_preview_seconds~=previous_hold) and s.stamp_audition_changes then
    app.stamp_sample_due=reaper.time_precise()+.075
  end
  if app.stamp_sample_due and reaper.time_precise()>=app.stamp_sample_due then
    app.stamp_sample_due=nil
    if s.stamp_audition_changes then stamp_sample(app,root,qn,s.stamp_preview_seconds) end
  end
  I.Separator(c)
  if I.MenuItem(c,'Notes to Chords…',nil,false,Selection.count(app.selection)>0) then app.notes_to_chords_requested=true end
  if I.MenuItem(c,'Open Progression Builder') then app.progression_open,app.progression_focus=true,true end
  if I.MenuItem(c,'Open Harmony Library') then Harmony.open(app) end
end

local function draw_stamp_popup(app,z)
  local I,c=app.ImGui,app.ctx
  if I.IsPopupOpen(c,'##stamp_settings') then
    I.SetNextWindowSizeConstraints(c,390*z,0,510*z,math.huge)
  end
  if I.BeginPopup(c,'##stamp_settings',I.WindowFlags_NoScrollWithMouse) then
    stamp_settings(app,z)
    Controls.scroll_window(app)
    I.EndPopup(c)
  else
    app.stamp_sample_due=nil
  end
end

local function notes_to_chords(app,z)
  local I,c=app.ImGui,app.ctx
  local title='Notes to Chords'
  if app.notes_to_chords_requested then
    app.notes_to_chords_requested=nil
    if Selection.count(app.selection)>0 and not (app.transform_preview or app.gesture or app.edit.active) then
      app.notes_to_chords_dialog={settings=Settings.load_notes_to_chords(app.settings),refresh=true}
      I.OpenPopup(c,title)
    end
  end
  local dialog=app.notes_to_chords_dialog
  if not dialog then return end
  I.SetNextWindowSizeConstraints(c,400*z,0,440*z,math.huge)
  local flags=I.WindowFlags_NoScrollWithMouse|I.WindowFlags_AlwaysAutoResize
  if I.BeginPopupModal(c,title,nil,flags) then
    local settings=dialog.settings
    local scale_changed
    scale_changed,settings.follow_scale=I.Checkbox(c,'Follow key and scale',settings.follow_scale)
    if settings.follow_scale then
      I.SameLine(c)
      I.TextDisabled(c,app.music.roots[settings.scale_root+1]..' '..settings.scale_name)
    end
    I.PushItemWidth(c,205*z)
    local changed=ChordControls.draw(app,settings,{diatonic=settings.follow_scale,
      hide_inversion=true,hide_strum=true,hide_velocity=true})
    local previous_octave=settings.stamp_octave
    local _,octave=I.SliderInt(c,'Octave shift',previous_octave,-3,3,'%+d oct')
    settings.stamp_octave=Controls.wheel_value(app,octave or previous_octave,1,-3,3)
    changed=changed or scale_changed or settings.stamp_octave~=previous_octave

    if I.CollapsingHeader(c,'More') then
      local overlap_changed,leading_changed
      settings.overlap_mode,overlap_changed=Controls.combo(app,'Overlapping notes',{'Melody','Stack'},settings.overlap_mode)
      if I.IsItemHovered(c) then
        I.SetTooltip(c,'Melody uses the highest note at each onset and trims overlaps. Stack converts every note.')
      end
      if settings.overlap_mode=='Melody' then
        local melody_changed
        melody_changed,settings.keep_melody=I.Checkbox(c,'Keep melody on top',settings.keep_melody)
        changed=changed or melody_changed
      end
      leading_changed,settings.voice_leading=I.Checkbox(c,'Auto voice leading',settings.voice_leading)
      if leading_changed then settings.stamp_inversion_fixed=false end
      local sound_changed=ChordControls.draw(app,settings,{diatonic=settings.follow_scale,
        hide_type=true,hide_voicing=true,layers=true,auto_inversion=settings.voice_leading})
      changed=changed or overlap_changed or leading_changed or sound_changed
    end
    I.PopItemWidth(c)

    if changed then Settings.save_notes_to_chords(settings) end
    if dialog.refresh or changed then
      dialog.refresh=false
      app.transforms.preview_notes_to_chords(app,settings)
    end
    local preview=app.transform_preview
    local ready=preview and preview.kind=='notes_to_chords' and not preview.invalid
    if not ready then
      I.TextWrapped(c,app.scope_notice or app.transform_notice or 'Select notes in an editable MIDI item.')
    end
    I.Separator(c)
    I.BeginDisabled(c,not ready)
    local apply=I.Button(c,'Apply')
    I.EndDisabled(c)
    I.SameLine(c)
    local cancel=I.Button(c,'Cancel') or I.IsKeyPressed(c,I.Key_Escape)
    if apply and app.transforms.commit_preview(app) or cancel then
      if cancel and preview and preview.kind=='notes_to_chords' then app.transforms.cancel_preview(app) end
      app.notes_to_chords_dialog=nil
      I.CloseCurrentPopup(c)
    end
    Controls.scroll_window(app)
    I.EndPopup(c)
  elseif not I.IsPopupOpen(c,title) then
    if app.transform_preview and app.transform_preview.kind=='notes_to_chords' then app.transforms.cancel_preview(app) end
    app.notes_to_chords_dialog=nil
  end
end

local function main_menu(app)
  local I,c,s=app.ImGui,app.ctx,app.settings
  if Icons.button(app,'main_menu','more','Menu and Setup') then I.OpenPopup(c,'##main_menu') end
  if I.BeginPopup(c,'##main_menu') then
    I.TextDisabled(c,'ReaRoll 0.7.8-test'); I.Separator(c)
    if I.MenuItem(c,'Quick guide...') then app.help_open=true end
    Workspace.menu(app)
    if I.MenuItem(c,'Mouse tooltips',nil,s.tooltips_enabled~=false)then s.tooltips_enabled=s.tooltips_enabled==false end
    if I.MenuItem(c,'Reset view') then s.start_qn=app.item_start_qn or 0; s.low_pitch=48; s.visible_qn=8; s.row_height=14 end
    if I.MenuItem(c,'Center C4') then s.low_pitch=48; s.row_height=14 end
    if I.BeginMenu(c,'New MIDI item length') then
      for _,bars in ipairs({1,2,4,8,16}) do if I.MenuItem(c,tostring(bars)..' bar'..(bars==1 and '' or 's'),nil,s.empty_item_bars==bars) then s.empty_item_bars=bars end end
      I.EndMenu(c)
    end
    I.Separator(c)
    if I.MenuItem(c,'Appearance...') then app.appearance_open=true end
    if I.MenuItem(c,'Shortcuts and mouse modifiers...') then app.shortcuts_open=true end
    local changed
    if I.MenuItem(c,'CC follows notes',nil,s.cc_follows_notes==true)then s.cc_follows_notes=not s.cc_follows_notes end
    if I.IsItemHovered(c)then I.SetTooltip(c,'Move and copy controllers with notes. A complete sustain cycle follows when all affected notes move together; otherwise the shared pedal stays in place. MPE voice expression always follows its note.')end
    changed,s.prevent_overlaps=I.Checkbox(c,'Prevent same-pitch overlaps',s.prevent_overlaps)
    if I.IsItemHovered(c) then I.SetTooltip(c,'When enabled, note edits trim or replace overlapping notes on the same pitch and MIDI channel.\nWhen disabled, overlaps are allowed and neighboring notes keep their timing and length.') end
    changed,s.ghost_enabled=I.Checkbox(c,'Ghost notes',s.ghost_enabled)
    if I.IsItemHovered(c) then I.SetTooltip(c,'Show notes from other MIDI items as references. Select a track in the MIDI Track List to edit it.') end
    I.Separator(c); I.TextDisabled(c,'MIDI composition and editing'); I.EndPopup(c)
  end
end

function M.draw(app)
  local I,c,s=app.ImGui,app.ctx,app.settings
  local z=math.max(.8,math.min(1.5,s.ui_scale or 1))
  local Overlap=require 'src.overlap_mode'
  local overlap_owner=app
  if app.multi_edit_mode then
   local target=require('src.multi_notes').creation_take(app)
   if target then overlap_owner=require('src.expression_scope').owner(app,target)end
  end
  local overlap_config,overlap_error=Overlap.state(overlap_owner)
  local overlap_count=app.cache.overlap_count or 0
  local slots={}
  local function slot(width,gap)slots[#slots+1]={width=width or 28*z,gap=gap or 4*z}end
  local function text_width(text)return I.CalcTextSize(c,text)+14*z end
  local range_width=math.max(28*z,text_width('88'))
  slot() -- Item scope.
  for _=1,7 do slot()end -- Note tools.
  slot(nil,8*z);slot();slot() -- Chords and scale.
  slot(nil,8*z);slot(GridControls.width*z) -- Snap and combined grid/rhythm/length control.
  slot(54*z,8*z);slot();slot(75*z) -- Velocity, audition, channel.
  slot(nil,8*z);slot();slot() -- Navigation.
  if s.prevent_overlaps and overlap_count>0 then slot(text_width('Fix overlaps ('..tostring(overlap_count)..')'))end
  slot() -- Glide.
  if overlap_error then slot(text_width('Recover...'))end
  if overlap_config then slot(range_width)end
  slot();slot();slot() -- MPE, selection properties, expression editor.
  local layout=require('src.ui.toolbar_layout').new(app,slots)
  local function same_line()layout:next()end
  if Icons.button(app,'sources_panel','ghost','MIDI Track List',app.sources_open) then app.sources_open=not app.sources_open; if app.sources_open then s.ghost_enabled=true end end
  same_line(28*math.max(.8,math.min(1.5,s.ui_scale or 1)))
  local scope_locked=not app.take or app.gesture~=nil or app.edit.active~=nil or app.expression_direct_gesture~=nil or app.transform_preview~=nil or app.multi_notes and(app.multi_notes.transaction~=nil or app.multi_notes.paint~=nil or app.multi_notes.drag~=nil)or false
  I.BeginDisabled(c,scope_locked)
  if Icons.button(app,'item_scope','item_scope',app.multi_edit_mode and 'Multiple items: click to edit a single item'or 'Single item: click to edit multiple MIDI items',app.multi_edit_mode==true)then
    local Multi=require 'src.multi_notes';if app.multi_edit_mode then Multi.exit(app)else Multi.enter(app)end
  end
  I.EndDisabled(c)
  same_line()
  local first_center_item=true
  local function group_gap()
    same_line(32,8)
  end
  local function icon(id,kind,tip,active)
    if not first_center_item then same_line(28*math.max(.8,math.min(1.5,s.ui_scale or 1))) end
    first_center_item=false
    return Icons.button(app,id,kind,tip,active)
  end
  local modes={'smart','select','paint','slice','glue','mute','razor'}
  for index,mode in ipairs(modes) do
    local name=mode:sub(1,1):upper()..mode:sub(2)
    local tip=name..' tool'
    if mode=='paint'then tip=tip..'\nRight-click: pattern settings\nPaint locks the starting pitch; hold Shift during the stroke to change pitch.'end
    local clicked,hot=icon('mode_'..mode,mode,tip,s.mode==mode)
    if clicked then require('src.midi_mode').tool(app,mode)end
    if mode=='paint'then
      local x=I.GetItemRectMin(c);local _,bottom=I.GetItemRectMax(c)
      if x and bottom then app.paint_popup_anchor={x=x,y=bottom+4}end
      if hot and not I.IsAnyItemActive(c)and I.IsMouseClicked(c,I.MouseButton_Right)then I.OpenPopup(c,'##paint_settings')end
    end
  end
  if app.paint_popup_anchor and I.IsPopupOpen(c,'##paint_settings')then
    local z=math.max(.8,math.min(1.5,s.ui_scale or 1))
    I.SetNextWindowPos(c,app.paint_popup_anchor.x,app.paint_popup_anchor.y,I.Cond_Appearing)
    I.SetNextWindowSizeConstraints(c,230*z,0,230*z,480*z)
  end
  if I.BeginPopup(c,'##paint_settings')then
    I.TextDisabled(c,'Paint pattern');I.Separator(c)
    for _,every in ipairs({1,2,3,4,6,8,16})do
      if I.MenuItem(c,every==1 and 'Every grid cell' or ('Every '..every..' grid cells'),nil,(s.paint_every or 1)==every)then s.paint_every=every end
    end
    I.Separator(c);I.TextWrapped(c,'Notes are one grid cell long. Hold Shift during a stroke to paint across pitches.')
    I.EndPopup(c)
  end
  group_gap()
  local chord_clicked,chord_hot=Icons.button(app,'mode_chord','chord','Chord Stamp\nRight-click button: settings\nRight-click empty grid: audition',s.mode=='chord')
  if chord_clicked then require('src.midi_mode').tool(app,'chord')end
  if chord_hot and I.IsMouseClicked(c,I.MouseButton_Right) then I.OpenPopup(c,'##stamp_settings') end
  draw_stamp_popup(app,z)
  notes_to_chords(app,z)
  if icon('scale_options','scale','Scale: key, highlighting and pitch snapping',s.scale_enabled or s.scale_snap) then
    I.OpenPopup(c,'##scale_settings')
  end
  if I.BeginPopup(c,'##scale_settings') then
    scale_controls(app,z)
    I.EndPopup(c)
  end
  if icon('scale_rows','scale_rows','Show only notes in the selected scale',s.scale_view_only)then s.scale_view_only=not s.scale_view_only end
  group_gap()
  local snap_mode=U.snap_mode(s); local snap_names={off='Off',absolute='Absolute',relative='Relative'}
  local snap_icon='snap_'..snap_mode
  local snap_clicked,snap_hot=Icons.button(app,'snap',snap_icon,'Snap: '..snap_names[snap_mode]..'\nClick: cycle Off / Absolute / Relative\nRight-click: Absolute',snap_mode~='off')
  if snap_clicked then snap_mode=snap_mode=='off' and 'absolute' or snap_mode=='absolute' and 'relative' or 'off'; s.snap_mode=snap_mode; s.snap_enabled=snap_mode~='off' end
  if snap_hot and I.IsMouseClicked(c,I.MouseButton_Right) then s.snap_mode='absolute'; s.snap_enabled=true end
  same_line(GridControls.width);GridControls.draw(app,z)
  group_gap(); I.SetNextItemWidth(c,54*z); local changed
  changed,s.velocity=I.DragInt(c,'##toolbar_velocity',s.velocity,1,1,127,'V %d')
  Controls.number(app,s,'velocity',100,1,1,127,'Insert velocity')
  same_line()
  if Icons.button(app,'audition','speaker','Audition notes while drawing, moving and clicking keys',s.midi_preview_enabled)then s.midi_preview_enabled=not s.midi_preview_enabled;if not s.midi_preview_enabled then app.audition:stop()end end
  same_line(75); I.SetNextItemWidth(c,75*z)
  if I.BeginCombo(c,'##target_channel',(s.edit_all_channels==false and 'Only 'or 'Ch ')..tostring(s.channel+1)) then
    if I.Selectable(c,'Edit all channels',s.edit_all_channels~=false)then s.edit_all_channels=true end
    if I.Selectable(c,'Edit drawing channel only',s.edit_all_channels==false)then s.edit_all_channels=false end
    I.Separator(c)
    for ch=0,15 do if I.Selectable(c,'Channel '..tostring(ch+1),ch==s.channel) then s.channel=ch end end
    I.EndCombo(c)
  end
  Controls.number(app,s,'channel',0,1,0,15,'Active drawing/editing channel (0=channel 1)')
  if I.IsItemHovered(c) then I.SetTooltip(c,'Channel for newly drawn notes. Existing notes keep their channels. Open this selector to edit all channels or only the drawing channel.') end
  group_gap()
  if Icons.button(app,'fit_notes','fit_notes','Fit all notes in time and pitch') then
    if app.multi_edit_mode then
      local state=app.multi_notes
      local selected=state.selection
      state.selection={}
      app:fit_selection()
      state.selection=selected
    else app:fit_notes() end
  end
  same_line()
  local selection_empty=Selection.count(app.selection)==0
  I.BeginDisabled(c,selection_empty)
  if Icons.button(app,'fit_selection','fit_selection','Zoom to selected notes',false,selection_empty) then app:fit_selection() end
  I.EndDisabled(c)
  same_line()
  local follow_active=s.follow_playback and not app.viewport.follow_suspended
  local follow_icon=not s.follow_playback and 'follow_off' or (app.viewport.follow_suspended and 'follow_suspended' or (s.follow_style=='continuous' and 'follow_continuous' or 'follow_page'))
  local follow_tip='Follow: '..app.viewport:follow_label()..'\nClick: cycle Off / Page / Continuous, or resume after manual scrolling.\nPage advances near the right edge. Continuous holds the playhead at 35% of the view.\nStop returns to the starting view; Pause keeps your place.'
  if Icons.button(app,'playback_follow',follow_icon,follow_tip,follow_active) then app.viewport:toggle_follow() end
  if s.prevent_overlaps and overlap_count>0 then
    same_line(); if I.SmallButton(c,'Fix overlaps ('..tostring(overlap_count)..')##native_overlap_fix') then app:repair_overlaps() end
    if I.IsItemHovered(c) then I.SetTooltip(c,'Ambiguous same-channel, same-pitch overlaps detected.\nClick to open REAPER\'s native MIDI editor if needed and run Correct overlapping notes.\nThe MIDI editor will remain open afterward.') end
  end
  same_line(72)
  I.BeginDisabled(c,not app.take or app.gesture~=nil or app.edit.active~=nil or app.expression_direct_gesture~=nil or (app.multi_notes~=nil and(app.multi_notes.transaction~=nil or app.multi_notes.paint~=nil or app.multi_notes.drag~=nil)))
  if Icons.button(app,'glide','slide',overlap_error or 'Glide: overlap notes or chords to bend into the next notes. The overlap sets the timing. With MPE, chord voices glide independently.',overlap_config~=nil)then
    local ok,notice=Overlap.set(overlap_owner,not overlap_config);app.expression_notice=notice
    if ok then app.cache:invalidate();app.cc_cache:invalidate();if app.multi_edit_mode then require('src.multi_notes').refresh(app,true)end end
  end
  I.EndDisabled(c)
  if overlap_error then
    same_line(68)
    if I.SmallButton(c,'Recover...##overlap')then I.OpenPopup(c,'##overlap_recover')end
    if I.BeginPopup(c,'##overlap_recover')then
      I.TextWrapped(c,'Keep the current notes and bends as ordinary MIDI and remove the stored overlap score. This does not restore the original overlapping notes. Undo can reverse this recovery.')
      if I.Button(c,'Keep external MIDI')then
        local ok,notice=Overlap.keep_external(overlap_owner);app.expression_notice=notice
        if ok then app.cache:invalidate();app.cc_cache:invalidate();if app.multi_edit_mode then require('src.multi_notes').refresh(app,true)end end
        I.CloseCurrentPopup(c)
      end
      I.EndPopup(c)
    end
  end
  if overlap_config then
    same_line(58)
    local drawing_setup=Overlap.drawing_settings(overlap_owner)
    local range=drawing_setup.mpe_enabled and drawing_setup.mpe_pitch_bend_range or drawing_setup.pitch_bend_range
    if app.glide_range_take~=overlap_owner.take or app.glide_range_saved~=range then
      app.glide_range_take=overlap_owner.take;app.glide_range_saved=range;app.glide_range_draft=range
    end
    I.SetNextItemWidth(c,range_width)
    I.BeginDisabled(c,app.gesture~=nil or app.edit.active~=nil)
    local changed;changed,app.glide_range_draft=I.InputInt(c,'##glide_range_inline',app.glide_range_draft or range,0,0)
    if I.IsItemDeactivatedAfterEdit(c)then
      local ok,notice=Overlap.range(overlap_owner,app.glide_range_draft);app.expression_notice=notice
      if ok then app.cache:invalidate();app.cc_cache:invalidate();if app.multi_edit_mode then require('src.multi_notes').refresh(app,true)end
      else app.glide_range_draft=range end
    end
    if I.IsItemHovered(c)then I.SetTooltip(c,'Pitch-bend range (+/- semitones). Type a value, then click away. Match your instrument; ReaRoll cannot read its range automatically.')end
    I.EndDisabled(c)
  end
  same_line(58)
  I.BeginDisabled(c,app.gesture~=nil or app.edit.active~=nil or app.expression_direct_gesture~=nil)
  if Icons.button(app,'mpe','mpe','MPE: independent note voices with Pitch, Pressure and Timbre. Click to enable or disable MPE mode.',s.mpe_enabled==true)then
    local ok,notice=require('src.midi_mode').set(app,not s.mpe_enabled);app.expression_notice=notice
  end
  I.EndDisabled(c)
  same_line(28*math.max(.8,math.min(1.5,s.ui_scale or 1)))
  if Icons.button(app,'selection_properties','setup','Selection properties',s.inspector_open)then s.inspector_open=not s.inspector_open end
  same_line(28*math.max(.8,math.min(1.5,s.ui_scale or 1)))
  if Icons.button(app,'expression_editor','expression','Show / hide the note-expression editor',app.expression_editor_open)then require('src.midi_mode').view(app,not app.expression_editor_open)end
  layout:menu();main_menu(app);layout:finish()
  -- Feedback lives in the fixed canvas status line / expression panel.
  -- Adding wrapped rows here moves the note grid underneath a held gesture.
end

function M.draw_chord_palette(app)
  Harmony.draw(app)
  require('src.ui.progression').draw(app)
end
return M
