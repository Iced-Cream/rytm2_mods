# scene-mutes

Port of rytm-mods-src `mods/0018-scene-mutes` (MrScruff; built there, not yet hardware-verified).

A scene can also set the track mutes. Engaging it mutes exactly the tracks it marks; letting go of it
brings back the mutes you had.

| gesture | does |
|---|---|
| hold SCENE, then FUNC + T1..T13 | toggles that track (T13 is FX) in the edited scene's mutes |
| hold SCENE and FUNC | T1..T13 light for the tracks the edited scene mutes |
| engage a scene with mutes | the mutes become the scene's |
| engage a scene without mutes, or none | the mutes from before the first scene come back |
| `<CLEAR>` / `<CLEAR ALL>` | also drop the edited scene's / every scene's mutes |

The first toggle gives the scene mutes, even if it leaves every track playing: such a scene unmutes
everything. Stock's SCENE + FUNC + pad picks the scene to edit without engaging it, so the mutes can
be set silently. Scenes engaged any way set the mutes: pads, CC 92, NRPN or Overbridge. A track muted
or unmuted by hand or by MIDI while a scene is engaged keeps that change when the scene is let go.

Each kit has its own scene mutes, kept in the current kit's record in the stored project image, in
bytes stock never reads or writes (stored kit +0x832..+0x841 and +0x902..+0x90c, with a tag byte at
+0x90c): they persist with the project and follow kit changes, and edits are kept at once, so RELOAD
and kit-ab's A/B do not undo them. These are not the bytes core-ar2's mod storage uses in a stored
kit (+0x816..+0x822).

## How it hooks

Five sites (OS 1.73 addresses; 1.74's are in mod.json `ports`) and one core-ar2 event:

| addr | op | |
|---|---|---|
| 0x400a7d04 | jmp | the entry of kit_scene_set_active, `jmp scene_mutes_ksa_hook` |
| 0x400d0a08 | keep2 | SceneEditView's constructor, `<CLEAR>`'s invoker -> `scene_mutes_sm_clear` |
| 0x400d0a90 | keep2 | the same constructor, `<CLEAR ALL>`'s invoker -> `scene_mutes_sm_clear_all` |
| 0x401e2c40 | ptr | SceneEditView's vtable slot 2, the key handler -> `scene_mutes_sm_keys` |
| 0x401e2c4c | ptr | SceneEditView's vtable slot 5, the LED update -> `scene_mutes_sm_leds` |

and `std_mute` (core-ar2's ev_mute) -> `scene_mutes_tms_hook`.

## Changes from rytm-mods

- rytm-mods detours the entry of track_mute_set to record a mute changed while a scene is engaged.
  core-ar2 0.17 and newer hold that entry for ev_mute, so the port takes the event instead (needs
  core-ar2 0.17, `"resources": {"core": "0.17"}`). The handler does what the detour did and returns
  0, so stock always runs. Two differences, both from core's side of the event: core checks the
  track range before calling, and it leaves out a call that changes nothing (MIDI mute mode 2
  without echo), which the detour would have recorded.
- The rest of the code is unchanged: every label a site names gets a `scene_mutes_` alias, and its
  two caves (cave10 and cave18) are one `.text` placed by the elemod linker.
- It includes `shared/shared.s` with `SHARED_KIT_RECORD` set, for `shared_kit_record`
  (rytm-mods-src abc35f7 moved that helper into 0000-shared).

## Known limits (as rytm-mods')

- While SCENE is held, FUNC + trig belongs to this mod in every mode. Stock's own uses are lost: in
  grid record it places a trigless lock trig, in step record it selects and previews the track.
- COPY / PASTE SCENE, kit copy and paste, and SysEx kit transfer do not carry the mutes. Clearing a
  kit leaves them.
- A kit change while a scene is engaged keeps the old kit's mutes as the ones to return to. A kit
  that loads with a scene engaged has none, so letting go leaves the mutes as they are.
- A mute changed from Overbridge while a scene is engaged is not kept when the scene is let go.

## Test (on a unit)

1. Hold SCENE until the scene edit page opens, then FUNC + T1 and FUNC + T3: holding FUNC lights T1
   and T3.
2. Engage that scene: tracks 1 and 3 mute. Let go: the mutes from before come back.
3. Engage it again, unmute track 1 by hand, let go: track 1's change is kept.
4. Save nothing, power-cycle, engage the scene: tracks 1 and 3 mute.
5. `<CLEAR>` in scene edit: engaging the scene no longer changes the mutes.

## Results so far

- Links with core-ar2 0.17 to 0.22 on OS 1.74; loads as a +Drive mod with drive-loader-ar2 0.12 on
  core-ar2 0.22 (`elekloader.drive check`).
- On a unit (Analog Rytm MKII, OS 1.74, core-ar2 0.22, 2026-11-29, each step first passing in the
  emulator): with a scene mask on BD and SD, engaging the scene silences them; a CH mute made by hand
  while the scene is engaged stays after disengaging. Not checked with core 0.22: CLEAR ALL, CC and
  NRPN engage, kit change, a power cycle.
