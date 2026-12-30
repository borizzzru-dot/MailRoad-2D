#!/usr/bin/env python3
"""Merge selected, independently checked retakes into a baseline voice pack."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil


def summary(rows):
    return {'реплик':len(rows),'секунд':round(sum(r['длительность_сек'] for r in rows),2),
            'дословных_распознаваний':sum(r['расхождения_слов_vosk']==0 for r in rows),
            'расхождений_слов':sum(r['расхождения_слов_vosk'] for r in rows),
            'слов':sum(r['слов_в_тексте'] for r in rows)}


def merge(base:Path, refinement:Path, ids:set[str]):
    original_file=base/'manifest.json'; original=json.loads(original_file.read_text())
    refined=json.loads((refinement/'manifest.json').read_text())
    original_by_id={r['id']:r for r in original['реплики']}
    refined_by_id={r['id']:r for r in refined['реплики']}
    assert ids <= set(original_by_id) and ids <= set(refined_by_id)
    for row in original['реплики']:
        if row['модель']=='TeraTTSv2':
            row.setdefault('sampler','distilled');row.setdefault('guidance',3.0)
    merged=[]
    for row in original['реплики']:
        if row['id'] in ids:
            new=refined_by_id[row['id']]
            assert (row['персонаж'],row['текст'])==(new['персонаж'],new['текст'])
            # Do not blindly adopt a less intelligible take.
            assert new['расхождения_слов_vosk']<=row['расхождения_слов_vosk'] or new.get('расхождения_слов_whisper_small')==0, (row['id'],'worse ASR without independent exact confirmation')
            p=refinement/(row['id']+'.ogg'); assert hashlib.sha256(p.read_bytes()).hexdigest()==new['sha256']
            merged.append(new)
        else:
            merged.append(row)
    # A character's intentional timbre must remain constant across scenes;
    # switching its underlying engine is allowed only for all of its lines.
    voice_by_role={}
    for row in merged:
        identity=(row['модель'],row['голос'])
        assert row['персонаж'] not in voice_by_role or voice_by_role[row['персонаж']]==identity,(row['персонаж'],'inconsistent cast')
        voice_by_role[row['персонаж']]=identity
    for row in merged:
        if row['id'] in ids:
            shutil.copy2(refinement/(row['id']+'.ogg'),base/(row['id']+'.ogg'))
    # Retain only model variants actually used in the resulting files.
    models={}
    for model in original['модели']+refined['модели']:
        name=model['название']
        if name.startswith('TeraTTSv2'):
            sampler='teacher' if 'teacher' in name else 'distilled'
            used=any(r.get('sampler')==sampler for r in merged)
            if not used: continue
            # Shared graphs plus selected sampler, not unused local models.
            model['onnx_sha256']={k:v for k,v in model.get('onnx_sha256',{}).items() if not k.startswith('models/sampler_') or sampler in k}
        elif not any(r['модель']==name for r in merged):
            continue
        models[name]=model
    original['модели']=list(models.values());original['реплики']=merged;original['итого']=summary(merged)
    original_file.write_text(json.dumps(original,ensure_ascii=False,indent=2)+'\n')
    print('merged',sorted(ids),original['итого'])


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--base',type=Path,required=True);p.add_argument('--refinement',type=Path,required=True);p.add_argument('--ids',required=True)
    a=p.parse_args();merge(a.base,a.refinement,set(a.ids.split(',')))
