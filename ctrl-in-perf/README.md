# ctrl-in-perf

Port of rytm-mods-src `mods/0017-ctrl-in-perf` (MrScruff; built there, not yet hardware-verified).

A CTRL IN jack can drive one of the twelve performance macros, so a CV or an expression pedal plays
PF1..PF12 as the macro's knob would.

Open CONTROL INPUT 1 or 2 and set MODE to CV or EXPR. PERF DEST appears below the port's other
settings: OFF or PF1..PF12. A MODE change takes effect when the page is left, as stock; PERF DEST
takes effect at once.

| MODE | 0 | 127 |
|---|---|---|
| CV | CV ZERO LEVEL and below | CV MAX LEVEL and above |
| EXPR | the bottom of the learned range | the top |

The macro's locks follow the input, and in PERF mode its pad lights to show the value. Each new value
is reached over about 22 ms, the knob's glide. The value moves only when the input passes three
quarters of a step beyond the current one, so a noisy CV does not make it jitter. While a port drives
a macro the input always wins: the macro's knob, its pad and CC 35..47 are overridden at the next
audio block. The two ports can drive different macros; CONTROL IN 1 MOD and 2 MOD keep working.

PERF DEST belongs to the device, like the rest of the CONTROL INPUT page, and is kept over a power
cycle, in the persisted gap at 0x405c8e84 under a tag (a bad tag reads as OFF). In OFF and FSW modes
the item is hidden and the port drives nothing. Nothing is sent on MIDI or Overbridge, and the kit is
not marked edited.

## How it hooks

Two sites, as rytm-mods' detours (OS 1.73 addresses; 1.74's are in mod.json `ports`):

| addr | op | |
|---|---|---|
| 0x40120e9e | jmp | the audio interrupt, just after adc_pedal_update returns: `jmp ctrl_in_perf_ctrl_in_perf`; writes each mapped macro's target every block |
| 0x40131962 | jmp | ControlInputConfig::rebuild, where its mode branches converge: `jmp ctrl_in_perf_cip_menu`; appends PERF DEST in CV and EXPR |

## Changes from rytm-mods

- The code is unchanged: each label a site names gets a `ctrl_in_perf_` alias, cave19 becomes
  `.text` placed by the elemod linker, and the build params are fixed at the default build's
  (`probe` 0: no hard-coded mapping).

## Test (on a unit)

1. CONTROL INPUT 1, MODE CV: PERF DEST is listed; set it to PF1.
2. PERF mode: sweeping the CV from CV ZERO LEVEL to CV MAX LEVEL moves PF1's pad LED from off to full,
   and PF1's locks follow.
3. Turn PF1's knob while the CV is still: the value returns to the CV's at once.
4. Power-cycle: PERF DEST still reads PF1. MODE FSW hides it.

## Results so far

- Links with every core-ar2 from 0.1 to 0.22 on OS 1.74; loads as a +Drive mod with
  drive-loader-ar2 0.12 on core-ar2 0.22 (`elekloader.drive check`).
- On a unit (Analog Rytm MKII, OS 1.74, core-ar2 0.22, 2026-11-29, each step first passing in the
  emulator): PERF DEST appears in CV mode, steps OFF to PF12 and is hidden in OFF mode; PF1 is kept
  over a power cycle. Not checked with core 0.22: a real CV on the CTRL IN jack, EXPR mode and
  CONTROL INPUT 2.
