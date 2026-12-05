#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Rename a mod in an elekloader lockfile, so a build with the renamed mod keeps its settings.

elekloader's lockfile keys each storage field, lock code, CC and knob id by (mod id, symbol). A mod
whose id changes is a new mod to it: the old id's fields are dropped and the new id's are placed again,
which can repack a whole scope (every mod's data in that scope then loads at defaults) and moves the
mod's lock codes, CCs and knob ids. Renaming the id in the lockfile before the next build keeps every
placement and the layout ID, so projects, kits and sounds saved before read the same.

usage: lock_rename_mod.py LOCKFILE OLD_ID NEW_ID

e.g. python3 -I tools/lock_rename_mod.py rytm-mods.lock.json voice-dac voice-dac-nd
(for a lockfile whose builds used voice-dac-nodep, whose id was voice-dac until release v1.6.
Don't run it on a lockfile whose builds used voice-dac with DEP: that mod is still voice-dac.)

Writes LOCKFILE.bak first, then LOCKFILE in place.
"""
import json, shutil, sys


def rename(o, old, new):
    n = 0
    if isinstance(o, dict):
        for k, v in o.items():
            if k == 'mod' and v == old:
                o[k] = new
                n += 1
            else:
                n += rename(v, old, new)
    elif isinstance(o, list):
        for x in o:
            n += rename(x, old, new)
    return n


def count(o, mid):
    return rename(o, mid, mid)


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    path, old, new = sys.argv[1:4]
    with open(path, encoding='utf-8') as f:
        lock = json.load(f)
    if 'elekloader_store' not in lock:
        sys.exit('%s: not an elekloader lockfile' % path)
    if count(lock, new):
        sys.exit('%s: already has entries for %s; nothing changed' % (path, new))
    n = rename(lock, old, new)
    if not n:
        sys.exit('%s: no entries for %s; nothing changed' % (path, old))
    shutil.copyfile(path, path + '.bak')
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(lock, f, indent=1)
        f.write('\n')
    print('%s: %d entries renamed from %s to %s (layout ID %s kept; the old file is %s.bak)'
          % (path, n, old, new, lock.get('id'), path))


if __name__ == '__main__':
    main()
