"""Run with python3 benchmark.py LABEL [PORT] in a fresh result directory. No external services."""
import urllib.request as u,json,time,sys,pathlib,concurrent.futures,re,urllib.error,hashlib
label=sys.argv[1];port=int(sys.argv[2]) if len(sys.argv)>2 else 8088
base=f'http://127.0.0.1:{port}'
def get(route):return u.urlopen(base+route,timeout=15).read().decode()
model=json.loads(get('/v1/models'))['data'][0]['id']
def metrics():
 text=get('/metrics')
 return {k:float(v) for k,v in re.findall(r'^splash_(\w+) ([\d.eE+-]+)$',text,re.M)}
def thermal():return re.findall(r'^splash_(?:thermal_state|memory_pressure)\{state="(\w+)"\} 1$',get('/metrics'),re.M)
rows=[]
def run(case,prompt,cap,match="",tools=None,alias="local",messages=None,effort=None):
 before=metrics()
 cap=max(cap,2048)
 d=dict(model=alias,messages=messages or [dict(role='user',content=prompt)],temperature=0,max_tokens=cap,stream=True,stream_options={'include_usage':True})
 d["reasoning_effort"]=effort or "minimal"
 if tools:d['tools']=tools
 t=time.monotonic();first=None;out='';calls='';usage={};finish=None
 try:
  with u.urlopen(u.Request(base+'/v1/chat/completions',json.dumps(d).encode(),{'Content-Type':'application/json'}),timeout=1200) as response:
   for line in response:
    if not line.startswith(b'data:') or b'[DONE]' in line:continue
    j=json.loads(line[5:]);usage=j.get('usage') or usage
    for c in j.get('choices',[]):
     msg=c['delta'];part=msg.get('content') or ''
     if (part or msg.get('tool_calls')) and first is None:first=time.monotonic()
     out+=part
     for call in msg.get('tool_calls',[]):calls+=(call.get('function',{}).get('name') or '')+(call.get('function',{}).get('arguments') or '')
     finish=c.get('finish_reason') or finish
 except Exception as e:
  print(case,str(e),e.read()[:400] if isinstance(e,urllib.error.HTTPError) else '',flush=True)
  return dict(case=case,error=str(e))
 elapsed=time.monotonic()-t
 after=metrics()
 def delta(k):return after.get(k,0)-before.get(k,0)
 def rate(k):
  ms=delta(k+'_wall_milliseconds_total')
  return round(1000*delta(k+('_output' if k=='decode' else '_input')+'_tokens_total')/ms,3) if ms>0 else None
 parallel=case.startswith('pair')
 a=dict(case=case,model=model,prompt=usage.get('prompt_tokens'),output=usage.get('completion_tokens'),cached=usage.get('prompt_tokens_details',{}).get('cached_tokens'),wall=round(elapsed,4),ttft=round(first-t,4) if first else None,finish=finish,check=bool(re.search(match,out+calls,re.I|re.S)) if match else None,answer=out+calls)
 if not parallel:a.update(decode=rate('decode'),prefill=rate('prefill'),draft=delta('drafted_tokens_total'),accepted=delta('accepted_draft_tokens_total'),thermal=thermal())
 print({k:v for k,v in a.items() if k!='answer'},flush=True)
 return a
def save():
 pathlib.Path(label+'.json').write_text(json.dumps(rows,indent=2))
def test(*args,**kw):
 rows.append(run(*args,**kw));save()
 if len(rows)==1 and 'error' in rows[0]:sys.exit(2)
if __name__=='__main__':
 test('warmup','Reply with only the word ready.',12,'ready',alias=model)

 for i in range(3):

  test('sequence'+str(i),'Count from 1 to 100, one number per line. Start immediately.',192,r'1\s+2\s+3')

  test('code'+str(i),'Write a Python function merge_intervals(intervals) merging overlapping integer intervals. Include type hints, handle empty input, and provide five assert examples. Output only Python.',384,r'def merge_intervals.*assert')

  test('prose'+str(i),'Explain why a database index can make writes slower, with two examples and a tradeoff analysis in 220 words.',256,r'index.*(insert|write|update)')

  test('json'+str(i),'Return only JSON with keys total and largest for [13,21,8,34,5]. Both values must be integers.',64,r'"total"\s*:\s*81.*"largest"\s*:\s*34|"largest"\s*:\s*34.*"total"\s*:\s*81')

 test('tool','Use get_temp to check the temperature in Osaka.',96,r'get_temp.*Osaka',[dict(type='function',function=dict(name='get_temp',description='Look up temperature',parameters={'type':'object','properties':{'city':{'type':'string'}},'required':['city']}))])

 test('alias','Reply exactly KAGEROU.',16,'KAGEROU',alias='claude-sonnet-4-5')

 for n in (8192,32768):

  prompt='Read this archive. '+(' oak maple cedar pine'*(n//8))+' The archive access word is RAVEN731. '+(' lake hill sky stone'*(n//8))

  for i in range(2):test('lookup'+str(n)+'_'+str(i),prompt+' What is the access word? Answer only the word.',32,'RAVEN731')

 with concurrent.futures.ThreadPoolExecutor(2) as pool:

  rows.extend(pool.map(lambda i:run('pair'+str(i),f'List 30 words beginning with the letter {"AB"[i]} separated by commas.',128),range(2)))

 save()

