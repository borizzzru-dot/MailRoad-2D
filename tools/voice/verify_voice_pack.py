#!/usr/bin/env python3
"""Fast, offline integrity/coverage test for final exported game OGG clips."""
from __future__ import annotations
import argparse
from array import array
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import sys


def check(project: Path):
    assets = project/'assets/voices'
    manifest = json.loads((assets/'manifest.json').read_text())
    rows=manifest['реплики']
    assert len(rows)==56, f'expected 56 records, got {len(rows)}'
    # Preserve exact campaign line ordering: main.gd builds names from route
    # and zero-based line index. This catches mislabeled or stale dialogue.
    campaign=(project/'scripts/core/game_data.gd').read_text().split('const DIALOGUES := [',1)[1].split('\nconst ',1)[0]
    entries=re.findall(r'\["([^"\n]+)","([^"\n]+)"\]',campaign)
    assert len(entries)==len(rows), 'campaign/manifest line count differs'
    expected={f'c{c}_{l:02d}.ogg' for c in range(1,9) for l in range(1,8)}
    actual={p.name for p in assets.glob('*.ogg')}
    assert {name for name in actual if not name.startswith('menu_')}==expected, 'missing or extra campaign clips'
    # Menu audio is independently checked; do not relax campaign integrity.
    if any(name.startswith('menu_') for name in actual) or (assets/'menu_manifest.json').exists():
        from verify_menu_voice_pack import check as check_menu
        check_menu(project)
    assert {r['id']+'.ogg' for r in rows}==expected, 'manifest IDs differ'
    sizes=0; total=0.0; exact=0
    for i, (row,(role, text)) in enumerate(zip(rows,entries)):
        assert (row['персонаж'],row['текст'])==(role,text), row['id']+' wrong campaign role/text'
        assert row['id']==f'c{i//7+1}_{i%7+1:02d}', 'wrong order'
        p=assets/(row['id']+'.ogg')
        assert row['файл']=='res://assets/voices/'+p.name
        assert row['sha256']==hashlib.sha256(p.read_bytes()).hexdigest(), f'{p.name}: SHA changed'
        probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(p)]))['streams']
        assert len(probe)==1 and probe[0]['codec_name']=='vorbis' and probe[0]['channels']==1 and int(probe[0]['sample_rate'])==48000, p.name+' wrong audio format'
        pcm=subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ar','48000','-ac','1','-'])
        wave=array('f'); wave.frombytes(pcm)
        if sys.byteorder!='little': wave.byteswap()
        assert len(wave)>4800 and all(math.isfinite(x) for x in wave), p.name+' invalid decode'
        peak=max(abs(x) for x in wave); rms=math.sqrt(sum(x*x for x in wave)/len(wave))
        assert 0.01 < rms < .4 and peak < .99, f'{p.name} silent or clippy: rms={rms} peak={peak}'
        assert abs(len(wave)/48000-row['длительность_сек']) < .01, p.name+' duration changed'
        sizes+=p.stat().st_size; total+=len(wave)/48000
        exact+=row['расхождения_слов_vosk']==0
    for license in ['NOTICE.txt','LICENSE-DIALOGS-OPENRAIL.txt','LICENSE-TERATTS.txt','LICENSE-TERATTS-OPENRAIL.txt']:
        assert (assets/license).stat().st_size>500, f'missing license: {license}'
    print(f'PASS: {len(rows)} exact campaign IDs+roles+texts, SHA-256, mono 48k Vorbis, full decode/no clip, and licenses; {total:.2f}s, {sizes/1048576:.2f} MiB; Vosk recorded {exact}/{len(rows)} exact.')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--project',type=Path,default=Path(__file__).resolve().parents[2])
    check(parser.parse_args().project)
