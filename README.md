# ReaRoll

ReaRoll is a MIDI piano roll for REAPER by Davvo. **0.7.8-test** improves note editing and playback display, especially in large MIDI items with dense controller data. This is a release for user testing.

## Requirements

- REAPER
- ReaPack
- ReaImGui 0.10 or newer
- Optional: js_ReaScriptAPI (install through ReaPack) reads physical modifier keys for wheel actions over ReaRoll on Windows and macOS, whether focused or unfocused. Without it, modifiers use ReaImGui's native key state and may require clicking ReaRoll first.
- SWS with MIDI source preview is optional. It plays the Progression Builder through the editing track with precise timing.

## Install or update

1. In REAPER, choose **Extensions > ReaPack > Import repositories**.
2. Import `https://raw.githubusercontent.com/davvolinni-ui/ReaRoll/main/index.xml`.
3. Synchronize packages, then install or update **ReaRoll**. If the testing version is not offered, enable pre-releases for this package or select **0.7.8-test** in the package browser.
4. Close an already running ReaRoll instance, then run **ReaRoll - MIDI piano roll** from the Action List. The action file remains `ReaRoll/ReaRoll.lua`.

Existing preferences are retained. The package also installs **ReaRoll - Reset Window** for recovering a hidden or off-screen window.

## If note or chord preview is silent

ReaRoll sends piano-key, note, and chord previews through REAPER's Virtual MIDI Keyboard input. Progression Builder uses SWS MIDI preview through the editing track when available. This plays through the track's FX with precise note timing, including when the track is disarmed.

1. Turn on the speaker button in the ReaRoll toolbar.
2. On the instrument track, check that it is armed, **Monitor Input** is on, and its MIDI input accepts Virtual MIDI Keyboard events. **All MIDI Inputs** can already receive them.
3. If preview is still silent, temporarily select **Input: MIDI > Virtual MIDI Keyboard** and try a piano key in ReaRoll. Use all source channels if you preview notes on multiple channels. For monitoring without recording, choose **Record: disable (input monitoring only)**.

## What's new in 0.7.8-test

- Drawing, moving, resizing and deleting notes feels more responsive. Short notes are easier to grab, and dragging to a shared edge gives clearer feedback.
- ReaRoll uses the final pointer position when you release a drag, including when drawing in multi-item views.
- Dense passages take less work to display, especially with the velocity lane, ghost notes or playback highlighting enabled.
- Moving a large selection restores the selected notes faster. Controller-heavy edits spend less time finding which events follow the moved notes.

## What's new in 0.7.7-test

- Progression Builder adds chord and rhythm presets, live replacements, voice leading, and melody harmonization.
- Chord Stamp adds scale-aware triads through 13ths, octave shift, chord labels by the cursor, and audition while drawing. Alt/Option + wheel changes the chord type or size. Shift + Alt/Option + wheel cycles inversions.
- Notes to Chords previews the conversion in the piano roll. Chord type or size, voicing, and octave are up front. More holds strum, octave layers, voice leading, and Melody or Stack overlap handling.
- The toolbar has redrawn icons, with separate Off, Absolute, and Relative snap states and the redrawn MIDI Track List ghost.
- Ghost notes are easier to see. The MIDI Track List handles deletion of the active item.

## What's new in 0.7.6-test

- Straight, Triplet and Dotted grids from whole notes through 1/128 notes. Auto grid keeps your selected rhythm as you zoom.
- One compact toolbar control for grid, rhythm and note length. T means Triplet; D means Dotted. Rhythm choices support the mouse wheel.
- Follow grid, Fixed and Learn from notes are directly visible. Fixed length uses a short size list and separate rhythm choices.
- Fix beat/bar lines and shading splitting dotted or coarse grid cells. Off-grid markers stay in the ruler, with grid lines and snapping aligned below.
- Fix native Command-wheel detection when ReaImGui's macOS key swapping is disabled. Confirmation against the Mac user's specific issue remains pending.

## What's new in 0.7.5-test

- Customize wheel scrolling, zoom, note values and divisions, including direction reversal and horizontal wheel / trackpad input.
- See the four REAPER navigation gestures and Shift + wheel together in the main settings.
- Select the REAPER preset to apply its default wheel navigation over notes and the empty roll.
- Display Command and Option on macOS. Existing custom bindings are preserved until you select a preset.
- Automated Windows/macOS input checks pass; live macOS verification is pending.

## What's new in 0.7.4-test

- Handle horizontal wheel input for scrolling and modifier zoom in the note grid, plus horizontal modifier zoom over piano keys and in the empty roll.
- Read physical wheel modifiers on Windows and macOS regardless of focus when js_ReaScriptAPI is installed; preserve existing vertical wheel shortcuts.
- These input-handling changes address ignored horizontal input and incomplete native modifier state. Confirmation against the reported user issue is pending.

## What's new in 0.7.3-test

- Fix notes moving upward when clicked or held near the ruler.
- Start drag auto-scroll only when the pointer moves beyond the note grid, keeping all visible rows and time positions usable.
- Increase scrolling speed with distance outside the grid and stop when the pointer returns inside.

## What's new in 0.7.2-test

- Fix Shape Apply staying greyed out for valid single-item previews; keep the window open if committing fails.
- Use ReaImGui's modifier state for drawing, selection and keyboard shortcuts.
- Limit physical modifier polling to wheel actions over an unfocused ReaRoll panel on Windows and macOS, with js_ReaScriptAPI installed. The Windows behavior has been user-tested; live macOS verification is pending.

## What's new in 0.7.1-test

- Fix Shape velocity selection across editable MIDI channels and multiple items.
- Keep selected notes selected during Shape previews, Apply and Cancel, and clear old errors after a successful preview.
- Start the empty piano roll at project zero instead of the previous item's scroll position.

## What's new in 0.7.0-test

- Overlap-driven mono glides and independent MPE chord glides.
- Automatic MPE member-channel allocation for drawing, per-note Pitch/Pressure/Timbre editing, live curve previews and multi-note expression editing.
- Multiple-item editing through the same piano roll, with the original note tools and navigation.
- Scale-aware chord palettes, click or drag chord placement, pitch-locked note painting and tool context menus.
- Expanded controller lanes, controller editing tools, and controller/sustain following for supported note moves and copies.
- Compact toolbar controls, optional mouse tooltips, stronger key-color selection feedback and recalled floating-window placement.
- Fixes for drawing, resizing, take lifetime handling and glide persistence at item boundaries.

## Getting started

- **Notes:** click empty grid to draw; drag while inserting to set the end. Drag a note body to move it or either edge to resize. Input presets can change these gestures.
- **Chord Stamp** opens from a right-click on the Chord button. Set **Key**, **Scale**, and pitch snap in the same menu as the chord controls. These settings are shared with the Scale button. **Audition on change** plays the chord at the last hovered pitch. **Preview length** sets how long menu and wheel auditions ring out. Right-click a type in the picker to hear it, or hold right-click on empty grid space to sustain the preview. Left-click to place or drag in either direction to set the duration.
- **Notes to Chords:** select your root notes and choose **Notes to Chords** from the Chord Stamp menu. Change the voicing and performance settings to update the preview in the roll, then click **Apply** or **Cancel**.
- **Progression Builder** puts presets, rhythm, chord replacements, the selected chord, and **All chords** controls on one page. **Classic progressions** labels staples with their Roman-numeral formulas. Use **Enter chords** to type chord names. Rhythm presets and random rhythms keep the chord sequence and total length. Select **Fit project bars** from the rhythm menu to align chord changes to REAPER bars. Generating a variation keeps each existing slot’s duration, strum, and velocity variation. **Lock** keeps the chord itself as well.
- **Timeline selection** supports Shift-click for a range and Ctrl/Command-click for individual chords. Drag any selected chord to move the group in order. The rhythm stays attached to the timeline slots, and **Auto voice leading** fits the voicings to the new order while preserving each chord's tones and name.
- **Chord replacements** follow the focused timeline block. Click a card to replace that chord, or drag the card onto any timeline block. Right-click to hear a chord on its own. Alt/Option + right-click on a replacement card auditions it in the loop. Click the card to keep it, or use **End audition** to return to the progression. Hover over a chord to see its voiced bass when it differs from the label.
- **All chords** controls set extensions, octave layers, voicing, register, play style, and strum while the progression plays. Choose **7th**, **9th**, **11th**, or **13th** to extend compatible chords using the progression’s key and scale. In C major, G becomes G7. **As written** recalls the original chord types. **Strum all chords** applies one direction and spacing across the timeline in **Hold** and **Chop**. Use **Per chord** for individual strum or voicing settings. **Auto voice leading** considers every chord, including the transition from the last chord back to the first. Choose a specific **Inversion** to keep it on that chord.
- **Strum spacing** shows the time between note attacks in milliseconds at the preview start tempo. Up and down strokes follow the pitch order of the whole voicing, including octave layers. Short strokes tighten the spacing to fit.
- **Velocity humanize** varies individual velocities, including octave layers and repeated hits. **Per chord** uses each chord’s own amount. **Off** gives every chord zero velocity variation. **Timing humanize** delays individual attacks within each hit. It applies to chords with strum off and keeps the play style and chord durations.
- **Progression key and scale** can match the key and scale on an audio loop's label. Set **Key** and **Scale** above the timeline. **In key** is the default replacement view and checks every chord tone, including extensions. The scale notes under the timeline highlight the selected or auditioned chord's tones and list any notes outside the scale. **Suggested** can include chromatic chords that lead into a neighbor. Key transposes the draft, and Scale adapts its in-key chords by degree. The piano roll has its own scale and snapping settings.
- **Sample keys** checks the completed chord draft against major and minor sample labels and the selected tonal scale. It lists the labels that fit all chord tones. For a draft with chromatic tones and no complete fit, it lists the closest labels and the tones outside each scale.
- **Harmonize selected notes:** select a melody in the piano roll and click **Harmonize selected notes** in the builder. ReaRoll suggests chords around the project’s barlines and loops them with the selected melody. Use the numbered **Harmonization** controls to compare up to four chord options in the same loop. The melody and chord durations stay in place. Turn off **With selected melody** to hear the chords alone, or use **Insert at melody start** to write the draft when you’re ready.
- **Glide:** enable the glide icon, then overlap successive notes. The overlap sets the transition timing. For independent chord voices, enable MPE in ReaRoll and use an MPE-capable instrument.
- **MPE:** match the instrument's zone, member-channel count and pitch-bend range. New MPE notes receive channels automatically. The expression icon opens Pitch, Pressure and Timbre editing; right-drag selects curve points. Changing ReaRoll's MPE switch changes its editing mode and does not remove MIDI already written.
- **Multiple items:** use the overlapping-items icon to choose the editing scope and drawing destination.
- **Settings:** use the three-dot menu for mouse tooltips, appearance, shortcuts and mouse modifiers. **Quick guide** explains the editing gestures.

ReaRoll's pitch-bend range must match the instrument. It does not automatically configure a plug-in. Ordinary MIDI pitch bends affect their whole channel; independent simultaneous bends use MPE member channels.

## Input presets

Open **the three-dot menu > Shortcuts and mouse modifiers** to choose **ReaRoll Default**, **REAPER**, **FL Studio**, or **Ableton Live**. Applying a preset replaces keyboard and note-grid mouse bindings; individual edits become **Custom**. Existing saved shortcuts are preserved until you choose a preset.

Presets adapt familiar Windows controls to supported ReaRoll actions. See [input preset details](docs/INPUT_PRESETS.md).

Mouse wheel actions are customizable under **Shortcuts and mouse modifiers > Mouse wheel and zoom**. The main view shows Wheel, Ctrl/Command + wheel, Alt/Option + wheel, Ctrl/Command + Alt/Option + wheel, and Shift + wheel, with a Reverse option for each. **Advanced wheel settings** contains additional combinations, horizontal wheel / trackpad input, piano keys, and the empty roll. On macOS the dialog displays Command and Option; Windows displays Ctrl and Alt. Changes save when ReaRoll closes. Selecting **REAPER** applies its four main wheel bindings over notes and the empty roll: wheel zooms horizontally, Ctrl/Command + wheel zooms vertically, Alt/Option + wheel scrolls horizontally, and Ctrl/Command + Alt/Option + wheel scrolls vertically. Modifier bindings also apply to horizontal input. **ReaRoll Default** resets all wheel settings; FL Studio and Ableton Live preserve them. Existing saved settings are kept until you explicitly apply a preset. **Reset wheel settings** restores the wheel defaults. Keyboard zoom and Fit shortcuts appear below.

## Feedback and license

Report issues in the [ReaRoll forum thread](https://forum.cockos.com/showthread.php?t=311021). Include the exact steps, expected and actual results, active tool, REAPER/ReaImGui versions, and instrument settings when relevant. A small reproducible MIDI example is helpful.

ReaRoll is distributed under its [End User License Agreement](ReaRoll/EULA.md). Public access to this repository does not grant an open-source license. See also [third-party notices](ReaRoll/THIRD_PARTY_NOTICES.md).
