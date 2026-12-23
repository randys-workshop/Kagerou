"""Deterministic answer checks on synthetic inputs. Usage: python3 quality.py LABEL [PORT]."""
from benchmark import run,model
import json,re,sys,pathlib
rows=[]
def check(group,question,expected):
 r=run(group+str(len(rows)+1),question+' Return only the answer as JSON. Use precisely the requested keys and integer values.',128)
 a=r.get('answer','').strip()
 try:
  value=json.loads(a);strict=True
 except ValueError:
  strict=False
  try:value=json.loads(a[a.index('{'):a.rindex('}')+1])
  except ValueError:value=None
 r.update(group=group,question=question,expected=expected,strict=strict,correct=value==expected and all(type(x)==int for x in value.values()))
 rows.append(r)
 pathlib.Path(sys.argv[1]+'.json').write_text(json.dumps(rows,indent=2))
for x,y,bad,n in [(17,24,38,12),(8,15,6,10),(13,19,7,8),(27,16,12,7),(9,42,23,16),(12,12,0,6)]:
 q,m=divmod(x*y-bad,n)
 check('arithmetic',f'We have {x} crates of {y} apples each. Remove {bad} spoiled apples. Repack in boxes of {n}. Give full_boxes and leftover.',dict(full_boxes=q,leftover=m))
for code,value in [('sum(i*i for i in range(6) if i%2)',35),('len(set([1,2,2,4,4,4]))',3),('sum([3,5,7,9,11][1::2])',14),('sum(range(10,1,-3))',21),("len('kagerou'[::-2])",4),('(-7 // 3) + (7 % 3)',-2)]:
 check('trace','Evaluate this Python expression and return key result: '+code,{'result':value})
for i in range(4):
 records=[{'part':f'P{j:02d}','qty':(i*7+j*17)%103,'available':j%3!=1} for j in range(18)]
 lookup=(i+3)*2
 check('records',f'From these records, find qty of P{lookup:02d} and qty of P{lookup+1:02d} regardless of availability. Use keys first and second in that order. '+json.dumps(records,separators=(',',':')),dict(first=records[lookup]['qty'],second=records[lookup+1]['qty']))
print(model,len(rows),sum(r['correct'] for r in rows),sum(r['strict'] for r in rows))

# Optional paired test. Keep default runs distinct from the low-effort follow-up.
if pathlib.Path('include-low.flag').exists():
 low=[]
 for base in rows:
  prompt=base['question']+' Return only the answer as JSON. Use precisely the requested keys and integer values.'
  r=run(base['case'],prompt,768,effort='low')
  a=r.get('answer','').strip()
  try:value=json.loads(a);strict=True
  except ValueError:
   strict=False
   try:value=json.loads(a[a.index('{'):a.rindex('}')+1])
   except ValueError:value=None
  r.update(group=base['group'],question=base['question'],expected=base['expected'],effort='low',strict=strict,correct=value==base['expected'] and all(type(x)==int for x in value.values()))
  low.append(r)
  pathlib.Path(sys.argv[1]+'Low.json').write_text(json.dumps(low,indent=2))
  if 'error' in r:break
 print(model,'low',len(low),sum(r['correct'] for r in low),sum(r['strict'] for r in low))
