#!/usr/bin/env python3
"""Offline menu voice pack: identical pinned TeraTTSv2 ru_f1 to the campaign.

Requires the local model snapshot; no network or external service is used.
All script lines are original, wholesome menu reactions. No music generation.
"""
from __future__ import annotations
import argparse, hashlib, json, math, re, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfiltfilt,resample_poly
from scipy.io import wavfile
from vosk import Model,KaldiRecognizer,SetLogLevel

MODEL_REV='4c3bf2eb99c148cb657af10bd3bf717befb714c8'
MODEL_SOURCE='https://huggingface.co/TeraSpace/TeraTTSv2'
MODEL_SHA={
 'duration_predictor.onnx':'15248b4751493fe48543f01164cd9b74d103b4483c63367a01c344442ebf03d8',
 'sampler_distilled_cfg3_8step.onnx':'921a050f19794bf97234ca8ffc0298559eaca466d9f7f3b72ec41dfefb37acc6',
 'text_encoder.onnx':'d59b7911fe9e465988f26bedbf7c34ef9b2c5588d9b0da5f86d41340a3324a12',
 'vocoder.onnx':'d4e4cf9a9b9de8cca28f309c4cb7735327322b5a764ba61dfc3706c3c7942c07',
}


def sha(p):
 h=hashlib.sha256()
 with Path(p).open('rb') as f:
  for block in iter(lambda:f.read(1024*1024),b''):h.update(block)
 return h.hexdigest()


def words(s):return re.findall('[а-я]+',s.lower().replace('ё','е'))


def distance(a,b):
 prev=list(range(len(b)+1))
 for i,x in enumerate(a,1):
  curr=[i]
  for j,y in enumerate(b,1):curr.append(min(curr[-1]+1,prev[j]+1,prev[j-1]+(x!=y)))
  prev=curr
 return prev[-1]


def dbfs(x):return round(20*math.log10(max(float(x),1e-9)),2)


def clean(x,fs):
 x=np.asarray(x).astype(np.float32)
 assert x.ndim==1 and len(x)>fs*.18 and np.isfinite(x).all()
 x=sosfiltfilt(butter(2,55,fs=fs,btype='highpass',output='sos'),x).astype(np.float32)
 step=fs//100;blocks=np.pad(x,(0,(-len(x))%step)).reshape(-1,step)
 rms=np.sqrt(np.mean(blocks**2,axis=1));assert rms.max()>.0002
 active=np.flatnonzero(rms>max(float(rms.max())*.006,.00012));assert len(active)
 x=x[max(0,int(active[0]-5)*step):min(len(x),int(active[-1]+9)*step)]
 fade=min(fs//140,len(x)//2);x[:fade]*=np.linspace(0,1,fade);x[-fade:]*=np.linspace(1,0,fade)
 gain=min(10**(-20.8/20)/max(float(np.sqrt(np.mean(x*x))),1e-6),10**(-2.8/20)/max(float(np.max(np.abs(x))),1e-6));x*=gain
 return np.pad(x,(round(fs*.065),round(fs*.14)))


def recognize(asr,x,fs):
 gcd=math.gcd(fs,16000);x=resample_poly(x,16000//gcd,fs//gcd)
 pcm=np.rint(np.clip(x,-1,1)*32767).astype('<i2').tobytes();r=KaldiRecognizer(asr,16000);texts=[]
 for i in range(0,len(pcm),8000):
  if r.AcceptWaveform(pcm[i:i+8000]):texts.append(json.loads(r.Result()).get('text',''))
 texts.append(json.loads(r.FinalResult()).get('text',''));return ' '.join(s for s in texts if s).strip()


def main():
 p=argparse.ArgumentParser();p.add_argument('--tera',type=Path,required=True);p.add_argument('--asr',type=Path,required=True);p.add_argument('--out',type=Path,required=True);p.add_argument('--lines',type=Path,default=Path(__file__).with_name('menu_dialogue_v16.json'));p.add_argument('--threads',type=int,default=3);p.add_argument('--takes',type=int,default=5);p.add_argument('--only',default='');p.add_argument('--manifest',default='menu_manifest.json');p.add_argument('--version',type=int,default=16);a=p.parse_args()
 rows=json.loads(a.lines.read_text())
 if a.only:
  wanted=set(a.only.split(','));rows=[r for r in rows if r['id'] in wanted];assert len(rows)==len(wanted)
 for r in rows:
  assert r['marked'].replace('+','')==r['text'];assert not re.search(r'\+(?![аеёиоуыэюяАЕЁИОУЫЭЮЯ])',r['marked'])
  if 'segments' in r:assert ' '.join(x['marked'] for x in r['segments']).replace('+','')==r['text']
 for name,digest in MODEL_SHA.items():assert sha(a.tera/'models'/name)==digest,name+' hash mismatch'
 sys.path.insert(0,str(a.tera));import teratts
 loaded=teratts.load_model(a.tera,model='distilled',threads=a.threads,russian_stress=False);fs=teratts.SAMPLE_RATE
 SetLogLevel(-1);asr=Model(str(a.asr));a.out.mkdir(parents=True,exist_ok=True);result=[]
 with tempfile.TemporaryDirectory() as temporary:
  raw=Path(temporary)/'raw.wav'
  for idx,row in enumerate(rows):
   ref=words(row['text']);candidates=[]
   for take in range(a.takes):
    seed=2227+sum(ord(c) for c in row['id'])*13+take*107;rate=[1.0,1.05,.98,1.09,1.02,1.12][take%6];parts=[]
    segments=row.get('segments') or [dict(marked=row['marked'],length_scale=row['length_scale'],pause_ms=0)]
    for j,part in enumerate(segments):
     # Em dash separates phrases in the on-screen line; the model vocabulary
     # lacks it, so use a normal comma solely as a spoken punctuation cue.
     tag='<ru>'+part['marked'].replace('—',',')+'</ru>'
     x=teratts.generate_speech(loaded,tag,row.get('speaker','ru_f1'),duration_scale=part['length_scale']*rate,seed=seed+13*j)
     y=clean(x,fs)
     if j+1<len(segments):y=np.pad(y,(0,round(fs*max(0,part.get('pause_ms',0)-90)/1000)))
     parts.append(y)
    wave=np.concatenate(parts);heard=recognize(asr,wave,fs);errors=distance(ref,words(heard));duration=len(wave)/fs
    rank=(errors,not(0.7<=duration<=7.5),take)
    candidates.append((rank,wave,seed,rate,heard)); print(row['id'],take+1,round(duration,2),errors,heard,flush=True)
    if errors==0 and rank[1]==False:break
   chosen=min(candidates,key=lambda c:c[0]);rank,wave,seed,rate,heard=chosen
   wavfile.write(raw,fs,np.rint(np.clip(wave,-1,1)*32767).astype('<i2'))
   out=a.out/(row['id']+'.ogg');subprocess.run(['ffmpeg','-v','error','-y','-i',str(raw),'-map_metadata','-1','-ar','48000','-ac','1','-c:a','libvorbis','-q:a','5',str(out)],check=True)
   decoded=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(out),'-f','f32le','-ar','48000','-ac','1','-']),dtype='<f4')
   assert np.isfinite(decoded).all() and np.max(np.abs(decoded))<.99 and len(decoded)>4800
   final=recognize(asr,decoded,48000);errs=distance(ref,words(final))
   result.append(dict(id=row['id'],zone=row['zone'],text=row['text'],marked=row['marked'],tone=row['tone'],speaker=row.get('speaker','ru_f1'),model='TeraTTSv2 distilled',seed=seed,take=rank[2]+1,length_scale_multiplier=rate,segments=row.get('segments'),file='res://assets/voices/'+out.name,sha256=sha(out),duration_seconds=round(len(decoded)/48000,3),peak_dbfs=dbfs(np.max(np.abs(decoded))),rms_dbfs=dbfs(np.sqrt(np.mean(decoded**2))),vosk_transcript=final,vosk_word_errors=errs))
   manifest=dict(version=a.version,voice='ru_f1' if all(r.get('speaker','ru_f1')=='ru_f1' for r in rows) else 'ru_f1/ru_f2',model='TeraTTSv2 distilled',model_source=MODEL_SOURCE,revision=MODEL_REV,onnx_sha256=MODEL_SHA,format='OGG Vorbis, mono, 48000 Hz',license_files=['NOTICE.txt','LICENSE-TERATTS.txt','LICENSE-TERATTS-OPENRAIL.txt'],lines=result,qa='Vosk small ru 0.22 on actual OGG decode. Independent ASR is not a human listening evaluation.')
   (a.out/a.manifest).write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
 print('Finished',len(result),'Vosk exact',sum(r['vosk_word_errors']==0 for r in result),flush=True)

if __name__=='__main__':main()
