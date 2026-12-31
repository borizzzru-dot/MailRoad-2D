#!/usr/bin/env python3
"""Render Mail Road v15's *original game dialogue*, not music.

Model snapshots must be downloaded separately from the authors; this script
never downloads models, accesses an API, or needs the source voice recordings.
It writes final game-size Ogg Vorbis clips and a reproducibility/QA manifest.
Run with the environment and pinned model revisions in tools/voice/README.md.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt, resample_poly
import torch
from vosk import Model, KaldiRecognizer, SetLogLevel

DIALOGS_REPO = "https://huggingface.co/frappuccino/dialogs-ru-vits2"
DIALOGS_REV = "72b3253b8e3dabc75fcaf1efcce1b83c2b4c52bb"
DIALOGS_SHA = "b565b7b5311bd29102f15d2700c69ea71569605bc756fb5bb49d98afdc5e1e43"
TERA_REPO = "https://huggingface.co/TeraSpace/TeraTTSv2"
TERA_REV = "4c3bf2eb99c148cb657af10bd3bf717befb714c8"

# Fixed speaker for each role. Speaker repeats are candidly documented; each
# role keeps its voice across scenes rather than randomly changing timbre.
# Tera provides adult native-Russian timbres not available as Dialogs IDs.
ROLES = {
    "Сакура": ("tera", "ru_f1"),            # clearer native female heroine
    "Начальница почты": ("tera", "ru_f2"), # composed, warm supervisor
    "Садовник": ("tera", "ru_m5"),          # deliberate, conversational gardener
    "Смотритель": ("tera", "ru_m1"),      # steady caretaker
    "Пассажирка": ("dialogs", 1),         # Sveta, emotional revelation
    "Пекарь": ("tera", "ru_f2"),          # the woman in the market portrait
    "Врач": ("tera", "ru_f2"),             # gentle and measured doctor
    "Капитан": ("tera", "ru_m1"),          # more deliberate captain
    "Мэр": ("tera", "ru_m1"),             # measured speech, repeated timbre
}
DIALOGS_SPEAKERS = ["Masha", "Sveta", "Dima"]
EMOTIONS = ["neutral", "happy", "surprise", "arrogance", "yawn", "fear", "laughing", "whisper", "disgust", "angry", "sad", "tongue-twister", "poem"]


def sha256(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def tokens(txt):
    return re.findall(r"[а-я]+", txt.lower().replace('ё','е'))


def distance(a, b):
    # Standard word edit distance (not merely character similarity).
    prev = list(range(len(b)+1))
    for i, x in enumerate(a, 1):
        cur = [i]
        for j, y in enumerate(b, 1):
            cur.append(min(cur[-1] + 1, prev[j] + 1, prev[j-1] + (x != y)))
        prev = cur
    return prev[-1]


def resample(x, src, dst):
    if src == dst:
        return x
    n = math.gcd(src, dst)
    return resample_poly(x, dst//n, src//n)


def dbfs(x):
    return float(20 * np.log10(max(float(x), 1e-9)))


def clean(x, fs):
    x = np.asarray(x).astype(np.float32)
    # All engine outputs passed here are float32. Some vocoders overshoot
    # unity; preserve their relative level and attenuate with headroom below.
    if x.ndim != 1 or len(x) < fs * .20 or not np.isfinite(x).all():
        raise ValueError('invalid raw synthesis')
    # A transparent low-cut removes handling/decoder DC without changing pitch.
    x = sosfiltfilt(butter(2, 55, fs=fs, btype='highpass', output='sos'), x).astype(np.float32)
    step = max(1, fs//100)
    blocks = np.pad(x, (0, (-len(x)) % step)).reshape(-1, step)
    energies = np.sqrt(np.mean(blocks**2, axis=1))
    peak_rms = float(np.max(energies))
    if peak_rms <= 2e-4:
        raise ValueError('empty/silent synthesis')
    # Trim only low-level edge silence, retaining 50/80 ms of neighboring
    # signal so that final consonants and breathy endings are not clipped.
    active = np.flatnonzero(energies > max(peak_rms * .006, 0.00012))
    start = max(0, int(active[0]-5) * step)
    stop = min(len(x), int(active[-1]+9) * step)
    x = x[start:stop]
    fade = min(max(1,fs//140),len(x)//2)
    x[:fade] *= np.linspace(0,1,fade)
    x[-fade:] *= np.linspace(1,0,fade)
    # Match perceptual level by RMS on activity, no flattening compression,
    # no voice-changing pitch shifts, and ample headroom for game SFX.
    active_rms = float(np.sqrt(np.mean(x*x)))
    peak = float(np.max(np.abs(x)))
    scale = min(10**(-20.8/20)/max(active_rms,1e-6), 10**(-2.8/20)/max(peak,1e-6))
    x *= scale
    return np.pad(x, (round(fs*.065), round(fs*.14)))


def recognize(asr, wave, fs):
    wave = resample(wave,fs,16000)
    pcm = np.rint(np.clip(wave,-1,1)*32767).astype('<i2').tobytes()
    rec = KaldiRecognizer(asr,16000)
    texts = []
    for i in range(0,len(pcm),8000):
        if rec.AcceptWaveform(pcm[i:i+8000]):
            texts.append(json.loads(rec.Result()).get('text',''))
    texts.append(json.loads(rec.FinalResult()).get('text',''))
    return ' '.join(s for s in texts if s).strip()


def render(args):
    rows=json.loads(args.lines.read_text())
    roles=dict(ROLES)
    if args.roles_file is not None:
        roles.update(json.loads(args.roles_file.read_text()))
    if args.only:
        ids=set(args.only.split(','))
        rows=[row for row in rows if row['id'] in ids]
        assert {row['id'] for row in rows}==ids
    assert len({r['id'] for r in rows}) == len(rows)
    for row in rows:
        assert row['marked'].replace('+','') == row['text']
        assert not re.search(r'\+(?![аеёиоуыэюяАЕЁИОУЫЭЮЯ])',row['marked'])
        assert row['character'] in roles
        if 'segments' in row:
            assert ' '.join(seg['marked'] for seg in row['segments']).replace('+','') == row['text']

    os.environ['TORCH_FORCE_WEIGHTS_ONLY_LOAD']='1'
    os.environ['DIALOGS_LOCAL_CKPT'] = str(args.dialogs)
    sys.path.insert(0,str(args.dialogs))
    sys.path.insert(0,str(args.tera))
    assert sha256(args.dialogs/'averaged_G_615000.pth') == DIALOGS_SHA
    from tts import DialogsTTS
    import teratts
    torch.set_num_threads(args.threads)
    torch.set_num_interop_threads(1)
    engines={roles[r['character']][0] for r in rows}
    dialogs=DialogsTTS() if 'dialogs' in engines else None
    tera=teratts.load_model(args.tera, model=args.tera_model, threads=args.threads, russian_stress=False) if 'tera' in engines else None
    SetLogLevel(-1)
    asr=Model(str(args.asr))
    args.output.mkdir(parents=True,exist_ok=True)
    generated=[]
    with tempfile.TemporaryDirectory() as td:
        temp=Path(td)/'speech.wav'
        for row in rows:
            engine, speaker = roles[row['character']]
            ref=tokens(row['text'])
            tried=[]
            # Deterministic alternative takes. Preserve intended emotion for
            # the first three attempts; only use neutral as a last resort for
            # difficult VITS articulation. All alternatives retain role timbre.
            for retry in range(args.takes):
                seed=1701+int(row['id'][1])*100+int(row['id'][-2:])*7+retry*101
                speed=float(row['length_scale']) * [1.0,1.04,.98,1.08,1.0,1.06][retry%6]
                emotion=int(row['emotion'])
                try:
                    segments=row.get('segments') or [dict(marked=row['marked'],emotion=emotion,length_scale=row['length_scale'],pause_ms_after=0)]
                    takes=[]
                    used_texts=[]
                    for j, seg in enumerate(segments):
                        seg_emo=int(seg['emotion'])
                        if retry>=4 and 'segments' not in row:
                            seg_emo=0
                        seg_speed=float(seg['length_scale'])*speed/float(row['length_scale'])
                        seg_seed=seed+13*j
                        if engine=='dialogs':
                            torch.manual_seed(seg_seed)
                            fs, x, used = dialogs.synthesize(seg['marked'].replace('—',','), speaker_id=speaker, emotion_id=seg_emo, auto_stress=False, normalize=False, noise_scale=.667 if retry<3 else .55, length_scale=seg_speed)
                            x = x.astype(np.float32)/32768.0
                        else:
                            fs=teratts.SAMPLE_RATE
                            tag=f"<ru>{seg['marked']}</ru>"
                            used=teratts.normalize_text(tera,tag)
                            x=teratts.generate_speech(tera,tag,speaker,duration_scale=seg_speed,seed=seg_seed,guidance=args.guidance)
                        used_texts.append(used)
                        y=clean(x,fs)
                        if j+1 < len(segments):
                            # The 65/140ms per-clip tail/head are already part
                            # of the natural gap. Add only the requested excess.
                            extra=max(0,int(seg.get('pause_ms_after',0))-90)
                            y=np.pad(y,(0,round(fs*extra/1000)))
                        takes.append(y)
                    wave=np.concatenate(takes)
                    used=' '.join(used_texts)
                except ValueError as error:
                    print(f"{row['id']} invalid take {retry+1}: {error}",flush=True)
                    continue
                dur=len(wave)/fs
                heard=recognize(asr,wave,fs)
                errors=distance(ref,tokens(heard))
                # Realistic pace guard: 1.1–5.5 words/sec, not an abrupt
                # truncated ending or a prolonged, empty output.
                wps=len(ref)/dur
                suspect=(not(1.1 <= wps <= 5.5))
                # Prefer script accuracy, retain chosen emotion/pace if equal.
                rank=(errors + (len(ref) if suspect else 0), retry>=4, retry)
                tried.append(dict(rank=rank,wave=wave,fs=fs,heard=heard,errors=errors,emotion=emotion,speed=speed,seed=seed,retry=retry,used=used))
                print(f"{row['id']} {engine}:{speaker} take={retry+1} {dur:.2f}s words={len(ref)} errs={errors} | {heard}",flush=True)
                if errors==0 and not suspect:
                    break
                # Identical word substitutions in repeated independent takes
                # are often a small ASR lexicon limitation. Avoid needlessly
                # rendering six effectively identical takes.
                if len(tried)>=3 and len({r['heard'] for r in tried[-3:]})==1:
                    break
            if not tried:
                raise RuntimeError(f"No valid synthesis for {row['id']}")
            best=min(tried,key=lambda r:r['rank'])
            fs=best['fs']; wave=best['wave']
            wavfile.write(temp,fs,np.rint(np.clip(wave,-1,1)*32767).astype('<i2'))
            out=args.output/f"{row['id']}.ogg"
            subprocess.run(['ffmpeg','-nostdin','-hide_banner','-loglevel','error','-y','-i',str(temp),'-map_metadata','-1','-ac','1','-ar','48000','-c:a','libvorbis','-q:a','5',str(out)],check=True)
            # Independent decode of the actual shipping asset, not the WAV.
            pcm=subprocess.check_output(['ffmpeg','-v','error','-i',str(out),'-f','f32le','-ac','1','-ar','48000','-'])
            decoded=np.frombuffer(pcm,dtype='<f4')
            assert np.isfinite(decoded).all() and len(decoded)>4800
            assert np.max(np.abs(decoded))<.99
            final_heard=recognize(asr,decoded,48000)
            final_err=distance(ref,tokens(final_heard))
            result={
                'id':row['id'],'персонаж':row['character'],'текст':row['text'],
                'модель':('Dialogs-RU VITS2' if engine=='dialogs' else 'TeraTTSv2'),
                'голос':(DIALOGS_SPEAKERS[speaker] if engine=='dialogs' else speaker),
                'эмоция':('/'.join(EMOTIONS[seg['emotion']] for seg in row['segments']) if engine=='dialogs' and 'segments' in row else EMOTIONS[best['emotion']] if engine=='dialogs' else 'текст, паузы и темп; без отдельного переключателя эмоции'),
                'пожелание_эмоции':EMOTIONS[row['emotion']],
                'синтез_с_ударением':row['marked'],
                'темп_length_scale':round(best['speed'],4),'seed':best['seed'],'дубль':best['retry']+1,
                'длительность_сек':round(len(decoded)/48000,3),
                'файл':f"res://assets/voices/{row['id']}.ogg",'sha256':sha256(out),
                'пик_dbfs':round(dbfs(np.max(np.abs(decoded))),2),
                'средний_dbfs':round(dbfs(np.sqrt(np.mean(decoded**2))),2),
                'проверочная_транскрипция_vosk':final_heard,
                'расхождения_слов_vosk':final_err,
                'слов_в_тексте':len(ref),
            }
            if engine=='tera':
                result['sampler']=args.tera_model
                result['guidance']=args.guidance
            if 'segments' in row:
                result['сегменты']=row['segments']
            generated.append(result)
    names={'text_encoder.onnx','duration_predictor.onnx','vocoder.onnx', 'sampler_teacher_8step.onnx' if args.tera_model=='teacher' else 'sampler_distilled_cfg3_8step.onnx'}
    model_hashes={str(p.relative_to(args.tera)):sha256(p) for p in sorted((args.tera/'models').glob('*.onnx')) if p.name in names}
    manifest={
        'формат':'OGG Vorbis, моно, 48000 Гц',
        'модели':[
            {'название':'Dialogs-RU VITS2','авторы':'Ilya Shigabeev, Ilia Latyshev / Langswap','лицензия':'OpenRAIL','источник':DIALOGS_REPO,'revision':DIALOGS_REV,'checkpoint_sha256':DIALOGS_SHA},
            {'название':'TeraTTSv2 '+args.tera_model,'авторы':'TeraSpace','лицензия':'Open RAIL-M with Commercial Attribution 1.0 (сгенерированное аудио не требует дополнительного условия)','источник':TERA_REPO,'revision':TERA_REV,'onnx_sha256':model_hashes}],
        'реплики':generated,
        'проверка_речи':'Vosk small ru 0.22, распознавание именно декодированных OGG; не оценка на слух и не гарантия естественной интонации. Все слова на входе соответствуют субтитрам.',
        'итого':{'реплик':len(generated),'секунд':round(sum(r['длительность_сек'] for r in generated),2),'дословных_распознаваний':sum(r['расхождения_слов_vosk']==0 for r in generated),'расхождений_слов':sum(r['расхождения_слов_vosk'] for r in generated),'слов':sum(r['слов_в_тексте'] for r in generated)},
    }
    (args.output/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    print(manifest['итого'],flush=True)


if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--lines',type=Path,default=Path(__file__).with_name('dialogue_v15.json'))
    parser.add_argument('--dialogs',type=Path,required=True)
    parser.add_argument('--tera',type=Path,required=True)
    parser.add_argument('--asr',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--roles-file',type=Path)
    parser.add_argument('--tera-model',choices=('distilled','teacher'),default='distilled')
    parser.add_argument('--guidance',type=float,default=3.0)
    parser.add_argument('--only',help='Comma-separated precise line IDs for a refinement pass')
    parser.add_argument('--threads',type=int,default=3)
    parser.add_argument('--takes',type=int,default=6)
    args=parser.parse_args()
    render(args)
