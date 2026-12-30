#!/usr/bin/env python3
"""Independent small Whisper sanity check for selected ambiguous recognition results.

A disagreement is flagged for listening, not treated as proof of wrong speech.
This script uses the local CTranslate2 checkpoint, no external audio upload.
"""
from pathlib import Path
import argparse,json,subprocess,re
import numpy as np
from faster_whisper import WhisperModel


def words(t):return re.findall('[а-я]+',t.lower().replace('ё','е'))

def edits(a,b):
    p=list(range(len(b)+1))
    for i,x in enumerate(a,1):
        q=[i]
        for j,y in enumerate(b,1):q.append(min(p[j]+1,q[-1]+1,p[j-1]+(x!=y)))
        p=q
    return p[-1]


def main():
    p=argparse.ArgumentParser();p.add_argument('--model',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--threads',type=int,default=2);p.add_argument('files',type=Path,nargs='+');a=p.parse_args()
    rows={r['id']:r for r in json.loads(Path(__file__).with_name('dialogue_v15.json').read_text())}
    model=WhisperModel(str(a.model),device='cpu',compute_type='int8',cpu_threads=a.threads,num_workers=1,local_files_only=True)
    results=[]
    for path in a.files:
        ref=rows[path.stem]['text']
        pcm=subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-f','f32le','-ar','16000','-ac','1','-'])
        data=np.frombuffer(pcm,dtype='<f4').copy()
        segments,_=model.transcribe(data,language='ru',beam_size=4,condition_on_previous_text=False,vad_filter=False,temperature=0)
        transcript=' '.join(s.text.strip() for s in segments).strip()
        score=edits(words(ref),words(transcript))
        results.append({'path':str(path),'id':path.stem,'text':ref,'whisper':transcript,'word_errors':score})
        print(path,score,transcript,flush=True)
    a.output.write_text(json.dumps(results,ensure_ascii=False,indent=2)+'\n')

if __name__=='__main__': main()
