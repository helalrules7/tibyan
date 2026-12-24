"""Verse timing as mp3quran publishes it, checked against the sound verse by
verse, with word timing measured inside it: data/timing/<slug>/NNN.json for
reciters 18 (Ahmad Naina) and 19 (Mahmoud Abdulhakam).

Needs, in tools/.cache: mp3quran_ayat_timing.json (fetch_ayat_timing.py), the
surah files as the app plays them (audio/<id>/NNN.mp3) and aligned_<id>.json
(build_aligned_timing.py align).

A published start is kept when it cuts neither the verse before it nor its own
first word: it lies in the quiet between the two, EDGE ms either side, or, when
the reciter joins them, within JOIN ms of the point where they meet. Any other
start is replaced by the measured one and listed in the report. A verse ends
where the next one starts; the last one at its published end, or where its
sound ends when that is later. Words are the aligned ones, kept inside their
verse. Only times are written; the Quran text is read, never changed.

Usage: python3 tools/build_published_timing.py ID REPORT.json [surah ...]
"""
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

import build_aligned_timing as al
import build_content_db as c
import timing_files as tf

EDGE = 80
JOIN = 150


def quiet_between(sm, a_ms, z_ms):
    """(start_ms, end_ms) of the quiet between two verses whose last and first
    letters are heard at a_ms and z_ms, or None when they are joined: the
    longest run 12 dB under the speech around, 100 ms or longer."""
    lo, hi = max(0, a_ms // 10 - 25), min(len(sm), z_ms // 10 + 25)
    if hi - lo < 10:
        return None
    level = np.percentile(sm[max(0, lo - 300):hi + 300], 80) - 12
    runs = al.quiet_runs(sm[lo:hi], level, 10)
    if not runs:
        return None
    # one pause may hold a breath: from its first quiet run to its last
    return (lo + runs[0][0]) * 10, (lo + runs[-1][1]) * 10


def surah(job):
    reciter, slug, s, published, aligned, duration = job
    env, sm, _ = al.listen(al.CACHE / 'audio' / str(reciter) / f'{s:03d}.mp3')
    measured = {a: (st, en) for a, st, en in aligned['verses']}
    speech = {a: (st, en) for a, st, en in aligned['speech']}
    words = {}
    for a, w, st, en in aligned['words']:
        words.setdefault(a, []).append([w, st, en])
    given = {a: (st, en) for a, st, en in published if a}
    starts, changed = {}, []
    for a in sorted(given):
        p = given[a][0]
        before = speech[a - 1][1] if a > 1 else max(0, speech[a][0] - 1500)
        gap = quiet_between(sm, before, speech[a][0])
        if gap:
            good = gap[0] - EDGE <= p <= gap[1] + EDGE
        else:
            good = abs(p - measured[a][0]) <= JOIN
        starts[a] = p if good else measured[a][0]
        if not good:
            changed.append([s, a, p, measured[a][0], gap])
    last = max(given)
    end = min(duration, max(given[last][1], measured[last][1]))
    rows, dropped = [], [[s, a, why] for a, why in aligned['flagged']]
    if starts[1] > 0:
        rows.append([0, 0, starts[1], []])
    for a in sorted(given):
        z = starts.get(a + 1, end)
        kept = [[w, max(st, starts[a]), min(en, z)] for w, st, en in words.get(a, [])]
        if any(en - st < al.FRAME_MS for _, st, en in kept):
            dropped.append([s, a, 'a word falls outside the verse', kept])
            kept = []
        rows.append([a, starts[a], z, kept])
    doc = {'format': tf.FORMAT, 'reciter': slug, 'surah': s, 'verses': rows}
    issues = [i for i in tf.validate(doc, slug, s, tf.counts_for(slug, s), duration)
              if i['code'] != 'words_missing']
    return doc, changed, dropped, issues


def main():
    reciter, report, *only = sys.argv[1:]
    reciter = int(reciter)
    read = next(r[-1] for r in c.RECITERS if r[0] == reciter)
    slug = next(r['slug'] for r in tf.reciters() if r['id'] == reciter)
    published = json.loads((al.CACHE / 'mp3quran_ayat_timing.json').read_text())[str(read)]
    aligned = json.loads((al.CACHE / f'aligned_{reciter}.json').read_text())
    durations = tf.durations(slug)
    jobs = [(reciter, slug, s, published[str(s)], aligned[str(s)], durations[s])
            for s in ([int(x) for x in only] or range(1, 115))]
    out = {'changed': [], 'without_words': [], 'issues': []}
    verses = 0
    with ProcessPoolExecutor(4) as pool:
        for doc, changed, dropped, issues in pool.map(surah, jobs):
            s = doc['surah']
            tf.surah_path(slug, s).write_text(tf.dumps(doc), encoding='utf-8')
            verses += sum(1 for v in doc['verses'] if v[0])
            out['changed'] += changed
            out['without_words'] += dropped
            out['issues'] += [[s, i] for i in issues]
    Path(report).write_text(json.dumps(out, ensure_ascii=False, indent=0))
    print(f'{slug}: {verses} verses; {len(out["changed"])} starts replaced, '
          f'{len(out["without_words"])} verses without words, {len(out["issues"])} issues')


if __name__ == '__main__':
    main()
