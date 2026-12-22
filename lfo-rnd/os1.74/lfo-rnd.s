        | SPDX-License-Identifier: GPL-2.0-only
        | lfo-rnd - elemod port of rytm-mods-src 0004-lfo-rnd (MrScruff). Code unchanged but for
        | the lines marked elemod and the global labels the sites name, each an alias
        | carrying the mod id beside the original label.
        |
        | Mod 0004 - LFO RND. Phase 1: page, editing, dial, popup, storage.
        | Phase 2: the modifiers are applied.
        |
        | The four settings are four 4-bit sound fields in core-ar2's mod
        | storage (the live sound's spare bytes, saved in the stored sound's
        | spare slots with core's layout ID), each a lockable parameter
        | (core-ar2 0.8/0.9; elemod 1.3, was one 16-bit field, lfo_rnd_cfg):
        |
        |   lfo_rnd_ds1   R1 DST   index into dst_indices   lockable, not smoothed
        |   lfo_rnd_dp1   R1 DEP   index into shared_amounts  lockable, not
        |                          smoothed, LFO, velocity and aftertouch destination
        |   lfo_rnd_ds2   R2 DST
        |   lfo_rnd_dp2   R2 DEP
        |
        | Inside the mod they still travel as one packed word, as before:
        |
        |   bits 0..3   R1 DST
        |   bits 4..7   R1 DEP
        |   bits 8..11  R2 DST
        |   bits 12..15 R2 DEP
        |
        | word_of packs the four fields and set_field writes all four back, so
        | the page code is unchanged. At a note's start the audio interrupt
        | takes each setting as core plays it (core_param_values: the sound's
        | value, or the trig's p-lock, the scene's lock, plus the performances,
        | the LFO and the velocity and aftertouch routes), so the settings can
        | be p-locked, scene-locked, reached over MIDI and modulated (elemod
        | 1.3, needs core-ar2 0.9).
        |
        | The page's four knobs are the mod's own knob ids, __knobs + 0..3 (elemod
        | 1.4, "knobs": 4; 1.3 and rytm-mods borrowed stock ids 1..4, dead Error
        | records renamed by registry patches). Field = id - __knobs, so the
        | nibble shift is field * 4 and odd fields are depths. Their labels and
        | names are core_lock_params', their looks core_knob_looks' (below).
        |
        | lfo-rnd 1.0 and rytm-mods kept the same word in the sound's parameter
        | word at sound index 0 (live sound +0x14, storage slot 41), which no stock
        | parameter uses. 1.1 reads that word while the field is 0, so sounds saved
        | by the older builds keep their settings, and moves it into the field at
        | the first edit, clearing word 0 (word_of, set_field).

        .include "../include/ar2-1.74.inc"

        | elemod: rytm-mods' default build params, as its build passed them
        .equ    P_DEST_LIST, 1
        .equ    P_PHASE, 2

        .equ    PAGE_RND,       12
        .equ    PAGE_LFO,       3
        .equ    ID_FIRST,       __knobs           | elemod 1.4: the linker's run of 4
        .equ    LOOK_DST,       67                | stock id 67, LFO DST: its knob draws the name
        .equ    LOOK_DEP,       2                 | stock id 2: the dial DP1 had in 1.3
        .equ    OFF_PARAMS,     0x14              | live sound parameter array
        .equ    OFF_MACHINE,    0x68              | live sound machine byte
        .equ    PARAM_ROM,      0x401bfbc8        | 0x34-byte ROM parameter records
        .equ    PARAM_ROM_SHORT, 0x30
        .equ    LIST_X,         184               | the list view's x; +188 is its width
        .equ    LR_TRACKSEL,    48                | project: the selected track
        .equ    LR_KIT,         352               | project: the active kit
        .equ    VT_CONFIG_CHANGED, 16             | the sound accessor's change notice
        .equ    SOUND_CONFIG_CHANGED, 0x401cb88c  | SoundConfigChangedInfo's vtable

        .extern core_store_get, core_store_set, core_param_handle, core_param_values, core_knob_list_id
        .extern lfo_rnd_ds1, lfo_rnd_dp1, lfo_rnd_ds2, lfo_rnd_dp2

        .text

        | Page 12 is in core-ar2 0.4's core_pages (lfo_rnd_page, below), and
        | ids 1..4 in its core_params (lfo_rnd_params): core asks get, delta and
        | text below for them from page_info, page_get_value, param_apply_delta
        | and param_value_text's entries. (1.1 detoured those four itself.)

        | The header's title after the page key's step is core-ar2 0.4's (1.1 and
        | 1.2's first builds pushed it here, for every view).

        | ------------------------------------------------------------------
        | field_of(d0 = parameter id) -> d0 = field 0..3, or C set if not ours
        | ------------------------------------------------------------------
        | inlined below as: subq #1; moveq #3,d1; cmp.l d1,d0; bhi not-ours

        | ------------------------------------------------------------------
        | word_of(a0 = a live sound) -> d0 = its packed word
        |
        | core's four fields, packed (elemod 1.3); while they are all 0, the word
        | lfo-rnd 1.0 kept in the sound's parameter word 0, so a sound saved by it
        | keeps its settings until the first edit moves them into the fields. A
        | stock sound has 0 there too. Keeps a0; clobbers d0/d1/a0/a1. Safe in any
        | context (the sequencer interrupt calls it): core_store_get masks
        | interrupts for its loop.
        | ------------------------------------------------------------------
        .align  2
word_of:
        lea     -12(%sp),%sp
        movem.l %d2-%d3/%a2,(%sp)
        move.l  %a0,%a2                           | the live sound
        clr.l   %d2                               | the packed word
        lea     fields_hi,%a0
        moveq   #3,%d3                            | field 3 (R2 DEP) first
1:      clr.l   -(%sp)                            | index, unused for a sound
        move.l  %a2,-(%sp)                        | item: the live sound
        move.l  (%a0,%d3.l*4),-(%sp)              | the field's descriptor
        jsr     core_store_get
        lea     12(%sp),%sp
        lsl.l   #4,%d2
        moveq   #15,%d1
        and.l   %d1,%d0
        or.l    %d0,%d2
        lea     fields_hi,%a0
        subq.l  #1,%d3
        bpl.s   1b
        move.l  %d2,%d0
        bne.s   2f
        mvzw    OFF_PARAMS(%a2),%d0               | lfo-rnd 1.0's word, or stock's 0
2:      move.l  %a2,%a0
        movem.l (%sp),%d2-%d3/%a2
        lea     12(%sp),%sp
        rts

        | ------------------------------------------------------------------
        | put_word(a0 = a live sound, d0 = a packed word): the word's four
        | settings into core's four fields (elemod 1.3). Keeps a0; clobbers
        | d0/d1/a1.
        | ------------------------------------------------------------------
        .align  2
put_word:
        lea     -12(%sp),%sp
        movem.l %d2-%d3/%a2,(%sp)
        move.l  %a0,%a2
        move.l  %d0,%d2
        clr.l   %d3                               | field 0 (R1 DST) first
1:      moveq   #15,%d0
        and.l   %d2,%d0
        move.l  %d0,-(%sp)                        | value
        clr.l   -(%sp)                            | index
        move.l  %a2,-(%sp)                        | item: the live sound
        lea     fields_hi,%a0
        move.l  (%a0,%d3.l*4),-(%sp)              | the field's descriptor
        jsr     core_store_set
        lea     16(%sp),%sp
        lsr.l   #4,%d2
        addq.l  #1,%d3
        moveq   #4,%d0
        cmp.l   %d0,%d3
        bne.s   1b
        move.l  %a2,%a0
        movem.l (%sp),%d2-%d3/%a2
        lea     12(%sp),%sp
        rts

        | ------------------------------------------------------------------
        | notify() - the change notice stock's sound settings setters send
        |
        | {SoundConfigChangedInfo, 1} through the selected track's sound
        | accessor, vtable +16, as stock's ENV RESET setter (0x400bcee4) and
        | voice-dac do: without it a write to the live sound's bytes outside the
        | 42 parameters is lost at a reboot unless the kit is saved. Clobbers
        | d0/d1/a0/a1.
        | ------------------------------------------------------------------
        .align  2
notify:
        jsr     project_singleton
        move.l  %d0,%a0
        pea     LR_TRACKSEL(%a0)
        jsr     track_index_of
        addq.l  #4,%sp
        move.l  %d0,-(%sp)                        | the track
        jsr     project_singleton
        move.l  %d0,%a0
        pea     LR_KIT(%a0)                       | the active kit
        jsr     kit_track_sound
        addq.l  #8,%sp
        tst.l   %d0
        beq.s   9f
        lea     -8(%sp),%sp                       | SoundConfigChangedInfo, kind 1
        move.l  #SOUND_CONFIG_CHANGED,(%sp)
        move.b  #1,4(%sp)
        move.l  %sp,-(%sp)
        move.l  %d0,-(%sp)                        | the accessor
        move.l  %d0,%a0
        move.l  (%a0),%a0
        move.l  VT_CONFIG_CHANGED(%a0),%a0
        jsr     (%a0)
        lea     16(%sp),%sp
9:      rts

        | ------------------------------------------------------------------
        | nibble(d1 = field) -> d0 = that setting's 0..15, from the current sound
        | Clobbers d0/d1/a0/a1. Returns 0 when there is no sound.
        | ------------------------------------------------------------------
        .align  2
nibble:
        move.l  %d1,-(%sp)
        jsr     shared_cur_sound
        move.l  (%sp)+,%d1                        | sets the flags from d1, so
        tst.l   %d0                               | test the sound again
        beq.s   1f
        move.l  %d1,-(%sp)
        bsr.w   word_of
        move.l  (%sp)+,%d1
        lsl.l   #2,%d1
        lsr.l   %d1,%d0
        moveq   #15,%d1
        and.l   %d1,%d0
1:      rts

        | ------------------------------------------------------------------
        | setting_of(d0 = field 0..3) -> d0 = the setting, d1 = the field
        |
        | A destination answers its container index, which is what DST's value is; a
        | depth answers its raw 0..15, because its two readers want different things
        | - the dial wants the stop, the picker wants the setting. The field comes
        | back in d1 so the caller can tell them apart without re-deriving it.
        | Clobbers d0/d1/a0/a1.
        | ------------------------------------------------------------------
        .align  2
setting_of:
        move.l  %d0,%d1
        move.l  %d1,-(%sp)
        bsr.w   nibble
        move.l  (%sp)+,%d1
        btst    #0,%d1
        bne.s   1f
        lea     dst_indices,%a0
        mvzb    %a0@(0,%d0:l),%d0                 | its container index
1:      rts

        | ------------------------------------------------------------------
        | get(id, *value), core_params: the four knob ids for the dials.
        |
        | Values are 8.8 on the 0..127 scale. A destination answers its
        | container index, which LFO DST's knob draws as its name. A depth shows
        | as its stop: the sixteen depths spread evenly over the knob's travel,
        | so each turn of the knob moves the needle the same distance and the
        | knob reads as a sixteen position selector. The popup reads the setting
        | from the sound instead, so it shows N or the destination's name (text).
        | ------------------------------------------------------------------
        .align  2
lfo_rnd_get:
        move.l  4(%sp),%d0
        sub.l   #ID_FIRST,%d0
        bsr.s   setting_of
        btst    #0,%d1
        beq.s   2f
        lea     shared_stops,%a0
        mvzb    %a0@(0,%d0:l),%d0                 | depth: the setting's stop
2:      lsl.l   #8,%d0
        move.l  8(%sp),%a0
        move.l  %d0,(%a0)
        moveq   #1,%d0
        rts

        | ------------------------------------------------------------------
        | delta(view, id, delta, func), core_params: a turn on ids 1..4.
        |
        | The delta is 8.8; whole steps change the setting. Taking the turn
        | means stock never creates a p-lock for these parameters, and core
        | redraws the view, which the write here does not.
        |
        | A destination writes on every turn, as LFO DST does: the destination
        | list does not scroll itself, the picker moves its highlight to the
        | value it reads back after the write. YES commits that entry through
        | apply_gate; NO writes back the value the list opened on.
        | ------------------------------------------------------------------
        .align  2
lfo_rnd_delta:
        lea     -12(%sp),%sp
        movem.l %d2-%d3/%a2,(%sp)                 | view 16, id 20, delta 24
        move.l  16(%sp),%a2                       | the view, for shared_mark_changed
        move.l  20(%sp),%d3
        sub.l   #ID_FIRST,%d3                     | field
        move.l  24(%sp),%d2
        asr.l   #8,%d2                            | whole steps, sign preserved
        beq.s   7f
        move.l  %d3,%d1
        bsr.w   nibble                            | the old setting
        add.l   %d2,%d0
        bpl.s   1f
        clr.l   %d0
1:      moveq   #15,%d1
        cmp.l   %d1,%d0
        ble.s   2f
        move.l  %d1,%d0                           | clamp to 15
2:      move.l  %d3,%d1
        bsr.w   set_field
        tst.l   %d1
        beq.s   7f
        subq.l  #1,%d1
        beq.s   3f
        clr.l   -(%sp)                            | lfo-rnd 1.0's word moved out:
        move.l  %sp@(24),-(%sp)                   | clear it in the kit's bank too
        jsr     shared_mark_changed
        addq.l  #8,%sp
3:      jsr     notify
7:      movem.l (%sp),%d2-%d3/%a2
        lea     12(%sp),%sp
        moveq   #1,%d0
        rts

        | ------------------------------------------------------------------
        | text(t), core_params: ids 1..4' text; t = {obj, id, value, buf}.
        |
        | The text comes from the sound, not the passed value: a destination
        | prints its parameter's short name for the sound's machine, a depth
        | prints N.
        | ------------------------------------------------------------------
        .align  2
lfo_rnd_text:
        move.l  %d2,-(%sp)
        move.l  8(%sp),%a0
        move.l  4(%a0),%d0
        sub.l   #ID_FIRST,%d0
        move.l  %d0,%d2                           | field
        move.l  %d0,%d1
        bsr.w   nibble                            | d0 = 0..15
        btst    #0,%d2
        bne.s   5f

        lea     dst_indices,%a0
        mvzb    %a0@(0,%d0:l),%d0                 | position -> container index
        bsr.w   dst_name                          | a0 = the destination's name
        move.l  8(%sp),%a1
        move.l  12(%a1),%a1                       | output
1:      move.b  (%a0)+,(%a1)+
        bne.s   1b
        bra.s   8f

5:      move.l  8(%sp),%a1
        move.l  12(%a1),%a1                       | output
        lea     shared_amounts,%a0
        mvzb    %a0@(0,%d0:l),%d0                 | N
        jsr     shared_fmt_u8

8:      move.l  (%sp)+,%d2
        moveq   #1,%d0
        rts

        | ------------------------------------------------------------------
        | dst_name(d0 = container index) -> a0 = its short name
        |
        | The index is a parameter id for the current sound's machine, and that ROM
        | record's +0x30 is the short name. "--" when there is no sound, or no such
        | parameter on the machine. Clobbers d0/d1/a0/a1.
        | ------------------------------------------------------------------
        .align  2
dst_name:
        move.l  %d0,-(%sp)                        | container index
        jsr     shared_cur_sound
        beq.s   8f
        mvzb    OFF_MACHINE(%a0),%d0
        move.l  (%sp),%d1                         | container index
        move.l  %d0,(%sp)                         | machine
        move.l  %d1,-(%sp)                        | sound index
        jsr     sound_param_id_for_index
        addq.l  #4,%sp
        tst.l   %d0
        beq.s   8f
        moveq   #0x34,%d1
        mulsl   %d1,%d0
        add.l   #PARAM_ROM+PARAM_ROM_SHORT,%d0
        move.l  %d0,%a0
        move.l  (%a0),%a0                         | its short name
        bra.s   9f
8:      lea     str_none,%a0
9:      addq.l  #4,%sp                            | the machine, or the position
        rts

        | ------------------------------------------------------------------
        | DS1 and DS2's dial: stock's LFO DST graphic (lfo_dst_knob_draw), which
        | draws the destination's short name with no dial. elemod 1.4: through
        | core_knob_looks (lfo_rnd_looks_ds1/_ds2, below), where 1.3 jumped from
        | param_knob_draw's entry itself, the instructions core-ar2 0.13 takes.
        | ------------------------------------------------------------------

        | ------------------------------------------------------------------
        | set_field(d0 = new setting 0..15, d1 = field)
        |   -> d0 = the new packed word, d1 = 0 when there is no sound, 1 when
        |      written, 2 when written and lfo-rnd 1.0's word 0 was cleared (the
        |      caller then clears it in the kit's parameter bank as well)
        |
        | Reads the word (word_of), puts the setting in, and writes the whole word
        | to core's field. Only the UI writes the field, so the read-modify-write
        | needs no lock. Clobbers d0/d1/a0/a1.
        | ------------------------------------------------------------------
        .align  2
set_field:
        move.l  %d1,-(%sp)                        | field
        move.l  %d0,-(%sp)                        | the new setting
        jsr     shared_cur_sound
        beq.s   9f
        move.l  %d2,-(%sp)
        move.l  %a0,-(%sp)                        | 0 sound, 4 d2, 8 setting, 12 field
        bsr.w   word_of                           | d0 = the old word
        move.l  12(%sp),%d1
        lsl.l   #2,%d1                            | shift
        moveq   #15,%d2
        lsl.l   %d1,%d2
        not.l   %d2                               | its mask
        and.l   %d0,%d2
        move.l  8(%sp),%d0
        lsl.l   %d1,%d0
        or.l    %d0,%d2                           | the new packed word
        moveq   #1,%d1
        move.l  (%sp),%a0
        tst.w   OFF_PARAMS(%a0)
        beq.s   1f
        clr.w   OFF_PARAMS(%a0)                   | lfo-rnd 1.0's word: now the field's
        moveq   #2,%d1
1:      move.l  %d1,8(%sp)                        | the answer, over the setting
        move.l  %d2,%d0                           | the new packed word
        bsr.w   put_word                          | elemod 1.3: into the four fields
        move.l  %d2,%d0                           | the new packed word
        move.l  8(%sp),%d1
        move.l  4(%sp),%d2
        lea     16(%sp),%sp
        rts
9:      addq.l  #8,%sp
        clr.l   %d1
        rts

        .if     P_DEST_LIST
        | ------------------------------------------------------------------
        | pos_of(d0 = container index) -> d0 = its position 0..15, or -1
        | Clobbers d0/d1/a0.
        | ------------------------------------------------------------------
        .align  2
pos_of:
        move.l  %d0,-(%sp)                        | the index being looked for
        lea     dst_indices,%a0
        moveq   #15,%d1
1:      mvzb    %a0@(0,%d1:l),%d0
        cmp.l   (%sp),%d0
        beq.s   2f
        subq.l  #1,%d1
        bpl.s   1b
2:      move.l  %d1,%d0                           | the position, or -1
        addq.l  #4,%sp
        rts

        | ------------------------------------------------------------------
        | param_set_read for ids 1..4.
        |
        | Entered by a jmp at the entry: (%sp) return, 4 the parameter set, 8 the id.
        | The picker reads the current destination through here, straight from the
        | sound, so it would otherwise see the packed word and read a nibble pair as
        | a container index. Answers what stock would have stored: the destination's
        | container index shifted up by 8. A depth answers its setting the same way;
        | nothing reads one through here, and a raw nibble is at least in range.
        | ------------------------------------------------------------------
        .align  2
        .globl  lfo_rnd_read_gate
lfo_rnd_read_gate:
read_gate:
        move.l  8(%sp),%d0
        sub.l   #ID_FIRST,%d0
        moveq   #3,%d1
        cmp.l   %d1,%d0
        bhi.s   9f
        bsr.w   setting_of
        lsl.l   #8,%d0
        rts
9:      lea     %sp@(-16),%sp                     | displaced
        moveml  %d2/%a2/%fp,%sp@                  | displaced
        jmp     param_set_read_body

        | ------------------------------------------------------------------
        | Where the destination list's commit lands for ids 1..4 (1.5).
        |
        | YES commits through the parameter set's setter, which since core 0.17
        | is core's (ev_param_set), so lfo-rnd no longer takes its entry. The
        | setter clamps, checks and calls the class's apply (+0x30), which asks
        | param_container_index for the id and returns at once for a negative
        | one: what core answers for every own id. This stub is that branch,
        | the 8 bytes after the call (the stack pop, the result kept and the
        | branch on a negative one), so it runs
        | only for an own id, with the set in %a2, the id in %d2 and the clamped
        | value (8.8) in %d3; the apply's frame saved %d2-%d7/%a2, and its exit
        | restores them. The value is the chosen parameter's container index,
        | which maps back to a position, and the field is rewritten in place.
        | A destination the sixteen do not hold, a depth id and every other own
        | id leave as stock would: nothing written. The setter's return reads
        | the value back through read_gate, so ev_param_set sees the new one.
        | ------------------------------------------------------------------
        .equ    APPLY_RESUME,   0x400a9e32        | the apply after its blt.w
        .equ    APPLY_DONE,     0x400a9f1e        | the apply's exit
        .align  2
        .globl  lfo_rnd_apply_gate
lfo_rnd_apply_gate:
        addq.l  #4,%sp                            | displaced
        move.l  %d0,%d4                           | displaced
        blt.s   1f
        jmp     APPLY_RESUME
1:      move.l  %d2,%d0
        sub.l   #ID_FIRST,%d0
        moveq   #3,%d1
        cmp.l   %d1,%d0
        bhi.s   9f                                | not ours
        btst    #0,%d0
        bne.s   9f                                | a depth: nothing to write
        move.l  %d0,-(%sp)                        | field
        move.l  %d3,%d0
        lsr.l   #8,%d0                            | -> container index
        bsr.w   pos_of
        tst.l   %d0
        bmi.s   8f                                | not one of ours: leave it alone
        move.l  (%sp),%d1                         | field
        bsr.w   set_field
        tst.l   %d1
        beq.s   8f
        subq.l  #1,%d1
        beq.s   7f
        clr.l   -(%sp)                            | lfo-rnd 1.0's word moved out:
        move.l  %d2,-(%sp)                        | clear it in the kit's bank too
        move.l  %a2,%a1                           | the parameter set
        jsr     shared_mark_changed_set
        addq.l  #8,%sp
7:      jsr     notify
8:      addq.l  #4,%sp
9:      jmp     APPLY_DONE

        | ------------------------------------------------------------------
        | The destination list, filtered to our sixteen.
        |
        | Reached by a jmp over the call to dest_list_build inside the list view's
        | constructor - the six bytes are that call alone, and the stack pop of its
        | two arguments after it is NOT displaced, so it must not be re-emitted here: the stub
        | rejoins at it and stock pops the arguments once. The frame is still the
        | constructor's: %fp@(20) is the CONTAINER
        | INDEX of the parameter the list is for - not its id - and %fp@(-88) takes
        | the vector, whose +0 and +4 are begin and end.
        |
        | Three things have to match. The mask at %fp@(32) is 0x600 for the LFO DST
        | list and 0x200 for MOD SETUP's, which the same constructor builds at
        | 0x4004bab8; the index is -1, what core's param_container_index answers
        | for a mod's own knob id (LFO DST's own is 4; elemod 1.4, was the 0 1.3's
        | record patches gave ids 1..4); and core_knob_list_id is DS1 or DS2 (1.5).
        |
        | The panel is moved to the left edge here too. Its geometry reached the view
        | before this point - x at +184, width at +188 - and stock's 49 + 79 puts it
        | flush right. Only the x moves, so it keeps stock's width.
        |
        | Stock builds every modulation destination the sound
        | has; for our two ids the entries outside dst_indices are dropped by
        | compacting the vector in place and moving its end back. The rows, their
        | labels and the highlighted entry are all built from the vector after
        | this, so they follow. Every other id is left exactly as stock built it.
        | ------------------------------------------------------------------
        .align  2
        .globl  lfo_rnd_list_filter_gate
lfo_rnd_list_filter_gate:
list_filter_gate:
        jsr     dest_list_build                   | displaced
        lea     -24(%sp),%sp
        movem.l %d0-%d2/%a0-%a2,(%sp)
        move.l  #0x600,%d0                        | LFO DST's list, not MOD SETUP's
        cmp.l   %fp@(32),%d0
        bne.s   8f
        moveq   #-1,%d0                           | container index -1, a knob with
        cmp.l   %fp@(20),%d0                      | no sound slot (elemod 1.4: was 0)
        bne.s   8f
        move.l  core_knob_list_id,%d0             | and the list DS1's or DS2's
        bsr.w   ds_of
        bne.s   8f
        move.l  %fp@(8),%a0                       | the view being built
        clr.l   LIST_X(%a0)                       | against the left edge, not the right
        move.l  %fp@(-88),%a0
        move.l  (%a0),%a2                         | read cursor
        move.l  %a2,%d2                           | write cursor
1:      move.l  %fp@(-88),%a0                     | pos_of clobbers a0
        move.l  %a2,%d0
        cmp.l   4(%a0),%d0
        beq.s   3f
        move.l  (%a2)+,%d0                        | the parameter id
        move.l  %d0,-(%sp)                        | kept, and the argument
        jsr     param_container_index
        bsr.w   pos_of
        tst.l   %d0
        bmi.s   2f                                | not one of ours: drop it
        move.l  (%sp),%d0
        move.l  %d2,%a1
        move.l  %d0,(%a1)
        addq.l  #4,%d2
2:      addq.l  #4,%sp
        bra.s   1b
3:      move.l  %d2,4(%a0)                        | the new end
8:      movem.l (%sp),%d0-%d2/%a0-%a2
        lea     24(%sp),%sp
        jmp     dest_list_build_resume

        | ------------------------------------------------------------------
        | ds_of(d0 = a knob id) -> Z set when it is DS1's or DS2's. Clobbers d0.
        | ------------------------------------------------------------------
        .align  2
ds_of:
        sub.l   #ID_FIRST,%d0
        bclr    #1,%d0                            | 0 (DS1) and 2 (DS2) -> 0
        tst.l   %d0
        rts

        | ------------------------------------------------------------------
        | cidx_of(4(%sp) = a knob id, d0 = stock's container index) -> d0
        |
        | A mod's own knob id has container index -1 (core's
        | param_container_index), as has the list DS1 or DS2 opens. So that only
        | the knob whose list it is matches it, the page's other three answer
        | -2, which no list holds: DS1 and DS2 do not share a list, and DP1 and
        | DP2 cancel it on release as any other knob does (elemod 1.4; in 1.3
        | they shared index 0 from the record patches). Changes only d0.
        | ------------------------------------------------------------------
        .align  2
cidx_of:
        move.l  %d1,-(%sp)
        move.l  8(%sp),%d1                        | the id
        sub.l   #ID_FIRST,%d1
        cmpi.l  #3,%d1
        bhi.s   9f                                | not one of ours: stock's index
        btst    #0,%d1
        bne.s   1f                                | DP1, DP2
        add.l   #ID_FIRST,%d1
        cmp.l   core_knob_list_id,%d1
        beq.s   9f                                | the list's own DS: stock's -1
1:      moveq   #-2,%d0
9:      move.l  (%sp)+,%d1
        rts

        | ------------------------------------------------------------------
        | The picker's test for whether the open list is this knob's.
        |
        | Reached by a jmp over the call to param_container_index at 0x40039d32, with
        | the id at (%sp). Stock keeps the open list when its container index
        | matches the knob's, and cancels it and opens the knob's own otherwise.
        | DS1 and DS2 share index -1, so turning one with the other's list up
        | would move that list, and YES would write the value into the list's
        | parameter. The list does not record its parameter; core keeps its
        | knob in core_knob_list_id (1.5), and cidx_of answers -2 for the others.
        | ------------------------------------------------------------------
        .equ    LIST_SAME_RESUME, 0x40039d38
        .align  2
        .globl  lfo_rnd_list_same_gate
lfo_rnd_list_same_gate:
        jsr     param_container_index             | displaced
        move.l  (%sp),-(%sp)                      | the id
        bsr.w   cidx_of
        addq.l  #4,%sp
        jmp     LIST_SAME_RESUME


        | ------------------------------------------------------------------
        | The knob-release test.
        |
        | Reached by a jmp over the call to param_container_index in the page view key
        | handler's knob-event path, with the id at (%sp) and in d4. The result is
        | kept at %fp@(-20) and read only by the release, at 0x4003aa1e: a list
        | whose container index matches the released knob's is confirmed, any
        | other is cancelled. Our four knobs all have index -1, as DS1's and
        | DS2's lists do, so cidx_of gives every one but the list's own -2:
        | releasing DP1, DP2 or the other DS cancels as any other knob's does.
        | ------------------------------------------------------------------
        .equ    KNOB_CIDX_RESUME, 0x4003a5f8
        .text                     | elemod: was .section .kgate,"ax"
        .align  2
        .globl  lfo_rnd_knob_cidx_gate
lfo_rnd_knob_cidx_gate:
knob_cidx_gate:
        jsr     param_container_index             | displaced
        move.l  %d4,-(%sp)                        | the id
        bsr.w   cidx_of
        addq.l  #4,%sp
        jmp     KNOB_CIDX_RESUME

        | ------------------------------------------------------------------
        | The list flag and the list's knob (elemod 1.5): core-ar2 0.17 takes
        | the picker's list creation (0x40039d94), the turn's two flag reads
        | (0x40039fbe, 0x4003a224) and the push's (0x4003a890), which 1.4 gated
        | here. DS1 and DS2 get CORE_KNOB_LIST from their core_knob_flags
        | entries (lfo_rnd_flags_ds1, _ds2, below), and the knob a list opened
        | for is core's core_knob_list_id, which 1.4 kept as list_owner.
        | ------------------------------------------------------------------
        .text
        .endif

        .if     P_PHASE >= 2
        | ==================================================================
        | Phase 2: apply the modifiers.
        |
        | trig_fire (sequencer interrupt) keeps lfo-rnd 1.0's word, for a sound that
        | still has one, in cfg. The audio interrupt, before the LFO runs, redraws that
        | track's two offsets when its trig flag says a note started this block,
        | and adds the held offsets to the effective parameter array every block.
        | The array is rebuilt from the smoother each block, so the add does not
        | accumulate - the LFO relies on the same property.
        | ==================================================================
        .equ    VOICE_TRACKS,   12
        .equ    TF_TRACK,       92                | trig_fire's track, from its frame
        .equ    TRIG_FLAGS,     0x8000e508        | per-track long, 1 on a note this block
        .equ    PARAMS_EFF,     0x8000f7a8        | effective array, track 0 index 0
        .equ    TRACK_STRIDE,   0x54
        .equ    PARAM_MAX,      0x7fff            | the LFO's clamp

        | ------------------------------------------------------------------
        | trig_fire, once the event is valid.
        |
        | Reached by a jmp over the two stores into the event at +12 and +24, after
        | the event has been marked valid, so only trigs that play arrive here.
        | Everything the stub touches is saved; the frame is balanced here, so the
        | track argument is at TF_TRACK(%sp) on arrival.
        | ------------------------------------------------------------------
        .align  2
        .globl  lfo_rnd_trig_cfg_gate
lfo_rnd_trig_cfg_gate:
trig_cfg_gate:
        movel   %d5,%a4@(12)                      | displaced
        movel   %d0,%a4@(24)                      | displaced
        lea     -16(%sp),%sp
        movem.l %d0-%d1/%a0-%a1,(%sp)
        move.l  16+TF_TRACK(%sp),%d0
        moveq   #VOICE_TRACKS-1,%d1
        cmp.l   %d1,%d0
        bhi.s   9f                                | voice tracks only
        move.l  %d0,-(%sp)                        | the track, across the calls
        jsr     shared_sound_of                   | -> the live sound
        tst.l   %d0
        beq.s   8f
        move.l  %d0,%a0
        mvzw    OFF_PARAMS(%a0),%d0               | lfo-rnd 1.0's word: 0 on any
        beq.s   7f                                | sound 1.0 did not save
        move.l  %d0,-(%sp)
        bsr.w   word_of
        cmp.l   (%sp)+,%d0
        beq.s   7f                                | the fields are still empty
        clr.l   %d0                               | they are set: the old word is void
7:      move.l  (%sp),%d1                         | the track
        lea     cfg,%a1
        add.l   %d1,%d1
        move.w  %d0,%a1@(0,%d1:l)
8:      addq.l  #4,%sp
9:      movem.l (%sp),%d0-%d1/%a0-%a1
        lea     16(%sp),%sp
        jmp     trig_fire_cfg_resume

        | ------------------------------------------------------------------
        | block(pre): core-ar2 0.37's ev_param_block (elemod 1.6), in place of
        | this mod's own jmp over the call to the LFO's pass.
        |
        | Pre 1, before the pass, does the work. Per voice track: on a note this
        | block, draw both offsets; then add the held offsets to their
        | destinations, clamped to 0..PARAM_MAX. Pre 0, after the pass, returns.
        |
        | A track's entry in held is one long, {dst, offset} twice, and a modifier
        | with no offset is kept as {0, 0}. So the long is 0 for a track with
        | nothing to add, and a block with no note and nothing held is this loop
        | alone. A C call in the audio interrupt: d0/d1/a0/a1 only.
        | ------------------------------------------------------------------
        .balign 16
        .globl  lfo_rnd_block
lfo_rnd_block:
        tst.l   4(%sp)
        beq.s   9f
        lea     TRIG_FLAGS,%a0
        lea     held,%a1
        moveq   #VOICE_TRACKS,%d1                 | tracks left
1:      moveq   #1,%d0
        cmp.l   (%a0)+,%d0
        beq.s   4f
2:      tst.l   (%a1)+
        bne.s   5f
3:      subq.l  #1,%d1
        bne.s   1b
9:      rts
4:      bsr.w   redraw
        bra.s   2b
5:      bsr.s   add_held
        bra.s   3b

        | ------------------------------------------------------------------
        | add_held(d1 = tracks left, a1 = past the track's entry): the held
        | offsets into the track's slice. Keeps every register but d0.
        |
        | An offset is held as one signed byte: the draw is a whole value in -64..64
        | and the array wants it in 8.8, so the shift happens on the way out. The
        | destination is an index into the sound's 42 parameters, so it is a byte too.
        | ------------------------------------------------------------------
        .align  2
add_held:
        lea     -20(%sp),%sp
        movem.l %d1-%d3/%a0-%a1,(%sp)
        moveq   #VOICE_TRACKS,%d0
        sub.l   %d1,%d0                           | track
        moveq   #TRACK_STRIDE,%d1
        mulsl   %d1,%d0
        add.l   #PARAMS_EFF,%d0
        move.l  %d0,%a0                           | this track's slice
        subq.l  #4,%a1
        moveq   #2,%d2                            | modifiers left
1:      mvzb    (%a1)+,%d0                        | destination index
        mvsb    (%a1)+,%d1                        | offset
        beq.s   4f
        lsl.l   #8,%d1                            | back to the 8.8 the array holds
        mvsw    %a0@(0,%d0:l:2),%d3
        add.l   %d1,%d3
        bpl.s   2f
        clr.l   %d3
2:      cmp.l   #PARAM_MAX,%d3
        ble.s   3f
        move.l  #PARAM_MAX,%d3
3:      move.w  %d3,%a0@(0,%d0:l:2)
4:      subq.l  #1,%d2
        bne.s   1b
        movem.l (%sp),%d1-%d3/%a0-%a1
        lea     20(%sp),%sp
        rts

        | ------------------------------------------------------------------
        | redraw(d1 = tracks left, a1 = the track's entry): a note started, so
        | draw both offsets from the track's settings. Keeps every register but d0.
        | ------------------------------------------------------------------
        .align  2
redraw:
        lea     -32(%sp),%sp
        movem.l %d1-%d5/%a0-%a2,(%sp)
        move.l  %a1,%a2
        moveq   #VOICE_TRACKS,%d2
        sub.l   %d1,%d2                           | track
        bsr.w   eff_word                          | elemod 1.3: as core plays them
        move.l  %d0,%d3                           | settings word
        moveq   #2,%d4                            | modifiers left
1:      clr.l   %d5                               | {dst, offset}
        move.l  %d3,%d0
        lsr.l   #4,%d0
        moveq   #15,%d1
        and.l   %d1,%d0
        beq.s   2f                                | depth 0
        lea     shared_amounts,%a0
        mvzb    %a0@(0,%d0:l),%d1                 | N
        lea     rng_state,%a0                     | this mod's own stream
        jsr     shared_rnd                        | -> d0 = -N..N
        mvzb    %d0,%d5                           | offset, whole; -64..64 fits a byte
        beq.s   2f
        moveq   #15,%d0
        and.l   %d3,%d0                           | destination position
        lea     dst_indices,%a0
        mvzb    %a0@(0,%d0:l),%d0                 | destination index, 0..41
        lsl.l   #8,%d0
        or.l    %d0,%d5
2:      move.w  %d5,(%a2)+
        lsr.l   #8,%d3
        subq.l  #1,%d4
        bne.s   1b
        movem.l (%sp),%d1-%d5/%a0-%a2
        lea     32(%sp),%sp
        rts

        | ------------------------------------------------------------------
        | eff_word(d2 = track) -> d0 = the track's packed word as core plays it
        | (elemod 1.3): each setting is core_param_int's value of its field, so a
        | p-lock, a scene lock, the performances, the LFO and the velocity and
        | aftertouch routes count. While all four come back 0, the word trig_fire
        | kept in cfg: lfo-rnd 1.0's, for a sound saved by it.
        |
        | elemod 1.6: read by handle, two at a time (core_param_values, core 0.10),
        | the depths first. With both 0 and no 1.0 word there is nothing to draw
        | and the destinations are not read. Clobbers d1/a0/a1.
        | ------------------------------------------------------------------
        .align  2
eff_word:
        lea     -20(%sp),%sp                      | 0..15 the four values, 16 d3
        move.l  %d3,16(%sp)
        tst.l   h_dep
        bne.s   1f
        bsr.w   find_handles
1:      lea     h_dep,%a0
        move.l  %sp,%a1
        bsr.w   two_values                        | dp1, dp2
        move.l  4(%sp),%d0
        bsr.s   whole_d0
        move.l  %d0,%d3
        lsl.l   #8,%d3
        move.l  (%sp),%d0
        bsr.s   whole_d0
        or.l    %d0,%d3
        lsl.l   #4,%d3                            | the depths' nibbles
        bne.s   2f
        lea     cfg,%a0
        mvzw    %a0@(0,%d2:l:2),%d0
        beq.s   9f                                | nothing to draw
2:      lea     h_dst,%a0
        lea     8(%sp),%a1
        bsr.w   two_values                        | ds1, ds2
        move.l  12(%sp),%d0
        bsr.s   whole_d0
        lsl.l   #8,%d0
        or.l    %d0,%d3
        move.l  8(%sp),%d0
        bsr.s   whole_d0
        or.l    %d3,%d0
        bne.s   9f
        lea     cfg,%a0
        mvzw    %a0@(0,%d2:l:2),%d0               | 1.0's word, from trig_fire
9:      move.l  16(%sp),%d3
        lea     20(%sp),%sp
        rts

        | whole_d0(d0 = a value, 8.8, or CORE_PARAM_NONE) -> d0 = 0..15
        .align  2
whole_d0:
        add.l   #0x80,%d0
        bpl.s   1f
        clr.l   %d0                               | CORE_PARAM_NONE: no code
1:      lsr.l   #8,%d0
        moveq   #15,%d1
        cmp.l   %d1,%d0
        ble.s   2f
        move.l  %d1,%d0
2:      rts

        | two_values(a0 = two handles, a1 = out, d2 = track)
        .align  2
two_values:
        move.l  %a1,-(%sp)                        | out
        clr.l   -(%sp)                            | flags
        pea     2.w
        move.l  %a0,-(%sp)
        move.l  %d2,-(%sp)
        jsr     core_param_values
        lea     20(%sp),%sp
        rts

        | find_handles(): the fields' handles, once, at the first note
        .align  2
find_handles:
        move.l  %d2,-(%sp)
        move.l  %a2,-(%sp)
        lea     h_dep+16,%a2
        moveq   #3,%d2                            | h_dep last: it says they are known
1:      lea     h_fields,%a0
        move.l  %a0@(0,%d2:l:4),-(%sp)
        jsr     core_param_handle
        addq.l  #4,%sp
        move.l  %d0,-(%a2)
        subq.l  #1,%d2
        bpl.s   1b
        move.l  (%sp)+,%a2
        move.l  (%sp)+,%d2
        rts
        .endif

        | ------------------------------------------------------------------
        | Data
        | ------------------------------------------------------------------
        .align  2
        .globl  lfo_rnd_view_page                 | core_view_pages: behind LFO
lfo_rnd_view_page:
        .long   4, PAGE_RND, 0                    | CORE_VIEW_LFO, always shown

        .globl  lfo_rnd_page, lfo_rnd_params
lfo_rnd_page:                                     | core_pages: page 12
        .long   PAGE_RND
page_rnd:                                         | {name, top row, bottom row}
        .long   str_page
        .long   ID_FIRST, ID_FIRST+2, 0, 0
        .long   ID_FIRST+1, ID_FIRST+3, 0, 0

lfo_rnd_params:                                   | core_params: the four knob ids
        .long   ID_FIRST, ID_FIRST+3, lfo_rnd_get, lfo_rnd_delta, lfo_rnd_text

        | Destination list: the 8 machine parameters, then sample FIN and STA,
        | filter FRQ and RES, amp DEC and PAN, DEL and REV sends.
dst_indices:
        .byte   9, 10, 11, 12, 13, 14, 15, 16
        .byte   18, 21, 30, 31, 35, 38, 40, 41


        | the four fields' descriptors, in packed order (elemod 1.3)
        .align  2
fields_hi:
        .long   lfo_rnd_ds1, lfo_rnd_dp1, lfo_rnd_ds2, lfo_rnd_dp2

        | core_lock_params (elemod 1.3): {field, knob id, min, max, short
        | name, name, category}, ids 1..4 the page's knobs
        .globl  lfo_rnd_lock_ds1, lfo_rnd_lock_dp1, lfo_rnd_lock_ds2, lfo_rnd_lock_dp2
lfo_rnd_lock_ds1:
        .long   lfo_rnd_ds1, ID_FIRST
        .word   0, 15
        .long   str_r1dst, str_r1dst_l, str_cat
lfo_rnd_lock_dp1:
        .long   lfo_rnd_dp1, ID_FIRST+1
        .word   0, 15
        .long   str_r1dep, str_r1dep_l, str_cat
lfo_rnd_lock_ds2:
        .long   lfo_rnd_ds2, ID_FIRST+2
        .word   0, 15
        .long   str_r2dst, str_r2dst_l, str_cat
lfo_rnd_lock_dp2:
        .long   lfo_rnd_dp2, ID_FIRST+3
        .word   0, 15
        .long   str_r2dep, str_r2dep_l, str_cat

        | core_knob_looks (core-ar2 0.13; elemod 1.4): {first, last, look, ui,
        | min, max}. DS1 and DS2 draw as stock's LFO DST knob, which draws the
        | destination's name (lfo_dst_knob_draw); DP1 and DP2 as the dial
        | ids 1..4 had in 1.3, on 0..127 (8.8), as 1.3's record patches made it.
        .globl  lfo_rnd_looks_ds1, lfo_rnd_looks_ds2, lfo_rnd_looks_dp1, lfo_rnd_looks_dp2
lfo_rnd_looks_ds1:
        .long   ID_FIRST, ID_FIRST, LOOK_DST, 0, 0, 0
lfo_rnd_looks_ds2:
        .long   ID_FIRST+2, ID_FIRST+2, LOOK_DST, 0, 0, 0
lfo_rnd_looks_dp1:
        .long   ID_FIRST+1, ID_FIRST+1, LOOK_DEP, 0, 0, 0x7f00
lfo_rnd_looks_dp2:
        .long   ID_FIRST+3, ID_FIRST+3, LOOK_DEP, 0, 0, 0x7f00

        | core_knob_flags (core-ar2 0.17; elemod 1.5): {first, last, flags}.
        | DS1 and DS2 open stock's destination list on a turn or a push.
        .globl  lfo_rnd_flags_ds1, lfo_rnd_flags_ds2
lfo_rnd_flags_ds1:
        .long   ID_FIRST, ID_FIRST, 0x10000       | CORE_KNOB_LIST
lfo_rnd_flags_ds2:
        .long   ID_FIRST+2, ID_FIRST+2, 0x10000

        .if     P_PHASE >= 2
        .align  2
rng_state:      .long   0x6c8e9cf5                | the draw itself is 0000-shared's
cfg:            .space  2*VOICE_TRACKS            | settings word per voice track
held:           .space  4*VOICE_TRACKS            | {dst, offset} bytes, x2 per track
        | elemod 1.6: the settings' handles, dp1, dp2, ds1, ds2
h_fields:       .long   lfo_rnd_dp1, lfo_rnd_dp2, lfo_rnd_ds1, lfo_rnd_ds2
h_dep:          .long   0, 0
h_dst:          .long   0, 0
        .endif


str_none:       .asciz  "--"
str_cat:        .asciz  "RND"                     | elemod 1.3: the parameters' category
str_r1dst_l:    .asciz  "Random 1 Dest"
str_r1dep_l:    .asciz  "Random 1 Depth"
str_r2dst_l:    .asciz  "Random 2 Dest"
str_r2dep_l:    .asciz  "Random 2 Depth"
        | One label, two uses: the page's name and the four parameters' group name
        | are the same text, so page_rnd points at it too.
str_page:
str_group:      .asciz  "LFO RND"
str_r1dst:      .asciz  "DS1"
str_r1dep:      .asciz  "DP1"
str_r2dst:      .asciz  "DS2"
str_r2dep:      .asciz  "DP2"

        | elemod: 0000-shared's runtime, a private copy in this unit
        .text
        .include "../shared/shared.s"
