#!/usr/bin/env python3
"""Offline integrity, coverage and text check for Sakura's menu reactions."""
from __future__ import annotations
import argparse, hashlib, json, math, re, subprocess, sys
from array import array
from pathlib import Path


def words(s): return re.findall('[а-я]+',s.lower().replace('ё','е'))


def check(project:Path):
 assets=project/'assets/voices'; rows=json.loads((project/'tools/voice/menu_dialogue_v17.json').read_text())
 manifest=json.loads((assets/'menu_manifest.json').read_text()); lines=manifest['lines']
 assert len(rows)==30 and len(lines)==len(rows), 'menu reaction count differs'
 expected={r['id']+'.ogg' for r in rows}; actual={p.name for pattern in ('menu_*.ogg','game_*.ogg') for p in assets.glob(pattern)}
 assert actual==expected and {r['id']+'.ogg' for r in lines}==expected,'menu reaction IDs/files differ'
 assert manifest['voice']=='ru_f1' and manifest['revision']=='4c3bf2eb99c148cb657af10bd3bf717befb714c8','wrong Sakura voice/model'
 sources={r['id']:r for r in rows}
 menu_script=(project/'scripts/core/voice_reactions.gd').read_text()
 game_texts=dict(re.findall(r'"id":\s*"([a-z_0-9]+)"\s*,\s*"line":\s*"([^"\n]+)"',menu_script))
 assert game_texts=={r['id']:r['text'] for r in rows if r['zone'] not in ('idle','wave')},'actual tap/game texts do not match voice recipe'
 assert {z:sum(r['zone']==z for r in rows) for z in ('hat','face','uniform','hands','bag','shoes','hair','hit','death')}=={**{z:3 for z in ('hat','face','uniform','hands','bag','shoes','hair','hit')},'death':4}
 assert sources['menu_hands']['marked'].startswith('Мне нел+овко!'), 'нело́вко stress'
 seconds=0.;size=0;ves=0;any_exact=0
 for r in lines:
  src=sources[r['id']];assert (r['zone'],r['text'],r['marked'],r['tone'])==(src['zone'],src['text'],src['marked'],src['tone'])
  assert r['marked'].replace('+','')==r['text'] and r['speaker']=='ru_f1'
  p=assets/(r['id']+'.ogg');assert r['file']=='res://assets/voices/'+p.name
  assert hashlib.sha256(p.read_bytes()).hexdigest()==r['sha256'],p.name+' hash mismatch'
  streams=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(p)]))['streams']
  assert len(streams)==1 and streams[0]['codec_name']=='vorbis' and streams[0]['channels']==1 and int(streams[0]['sample_rate'])==48000,p.name+' invalid codec'
  wave=array('f');wave.frombytes(subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ar','48000','-ac','1','-']))
  if sys.byteorder!='little':wave.byteswap()
  duration=len(wave)/48000;assert .3<=duration<=8 and abs(duration-r['duration_seconds'])<.01
  rms=math.sqrt(sum(x*x for x in wave)/len(wave));peak=max(abs(x) for x in wave)
  assert .01<rms<.4 and peak<.99 and all(math.isfinite(x) for x in wave),p.name+' invalid level/decoded audio'
  seconds+=duration;size+=p.stat().st_size
  vosk_exact=r['vosk_word_errors']==0; whisper_exact=r.get('whisper_word_errors')==0
  if vosk_exact:assert words(r['vosk_transcript'])==words(r['text']);ves+=1
  if whisper_exact:assert words(r['whisper_transcript'])==words(r['text'])
  any_exact+=vosk_exact or whisper_exact
 for lic in manifest['license_files']:assert (assets/lic).is_file() and (assets/lic).stat().st_size>500
 print(f'PASS: {len(lines)} menu and gameplay clips, exact text and zone IDs, ru_f1, SHA-256, full decoded mono 48k OGG, no clipping; {seconds:.2f}s, {size/1024:.1f} KiB; Vosk exact {ves}/{len(lines)}, at least one ASR exact {any_exact}/{len(lines)}.')

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--project',type=Path,default=Path(__file__).resolve().parents[2]);check(p.parse_args().project)
