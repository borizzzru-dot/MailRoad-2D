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
    entries=re.findall(r'\["([^"\n]+)",\s*"([^"\n]+)"\]',campaign)
    assert len(entries)==70, 'campaign line count differs'
    legacy_entries=entries[:56]
    cities_entries=entries[56:]
    expected={f'c{c}_{l:02d}.ogg' for c in range(1,9) for l in range(1,8)}
    actual={p.name for p in assets.glob('*.ogg')}
    city_ids={f'c{c}_{l:02d}.ogg' for c in [9,10] for l in range(1,8)}
    assert {name for name in actual if re.fullmatch(r'c\d+_\d+\.ogg',name)}==expected|city_ids, 'missing or extra campaign clips'
    assert all(name in expected|city_ids or name.startswith(('menu_','game_')) for name in actual), 'unknown voice asset'
    # Menu audio is independently checked; do not relax campaign integrity.
    if any(name.startswith('menu_') for name in actual) or (assets/'menu_manifest.json').exists():
        from verify_menu_voice_pack import check as check_menu
        check_menu(project)
    assert {r['id']+'.ogg' for r in rows}==expected, 'manifest IDs differ'
    # Both baker portraits in the market have a female character. Check all
    # alternate lines as well as the production cast, not just the first clip.
    bakery = [r for r in rows if r['персонаж']=='Пекарь']
    assert [r['id'] for r in bakery]==['c5_02','c5_05','c5_07']
    assert all(r['голос']=='ru_f2' for r in bakery), 'market baker voice mismatch'
    cast = json.loads((project/'tools/voice/cast_v15.json').read_text())
    assert cast['roles']['Пекарь']==['tera','ru_f2']
    sizes=0; total=0.0; exact=0
    for i, (row,(role, text)) in enumerate(zip(rows,legacy_entries)):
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
    city_manifest=json.loads((assets/'cities_manifest.json').read_text())
    city_rows=city_manifest['lines']
    assert len(city_rows)==14 and {r['id']+'.ogg' for r in city_rows}==city_ids
    for i,(r,(role,text)) in enumerate(zip(city_rows,cities_entries)):
        assert r['id']==f'c{i//7+9}_{i%7+1:02d}' and r['text']==text
        assert r['marked'].replace('+','')==text
        assert not re.search(r'\+(?![аеёиоуыэюяАЕЁИОУЫЭЮЯ])',r['marked'])
        assert r['speaker']==('ru_f1' if role=='Сакура' else 'ru_f2')
        p=assets/(r['id']+'.ogg')
        assert hashlib.sha256(p.read_bytes()).hexdigest()==r['sha256']
        probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(p)]))['streams']
        assert len(probe)==1 and probe[0]['codec_name']=='vorbis' and probe[0]['channels']==1 and int(probe[0]['sample_rate'])==48000
        pcm=subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ar','48000','-ac','1','-'])
        wave=array('f');wave.frombytes(pcm)
        if sys.byteorder!='little':wave.byteswap()
        peak=max(abs(x) for x in wave);rms=math.sqrt(sum(x*x for x in wave)/len(wave))
        assert len(wave)>4800 and all(math.isfinite(x) for x in wave) and 0.01<rms<.4 and peak<.99
        assert abs(len(wave)/48000-r['duration_seconds'])<.01
    print('PASS: 14 separate city campaign clips, exact text/order, speaker, hand accents, SHA, format and full decode.')
    print(f'PASS: {len(rows)} exact campaign IDs+roles+texts, SHA-256, mono 48k Vorbis, full decode/no clip, and licenses; {total:.2f}s, {sizes/1048576:.2f} MiB; Vosk recorded {exact}/{len(rows)} exact.')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--project',type=Path,default=Path(__file__).resolve().parents[2])
    check(parser.parse_args().project)
