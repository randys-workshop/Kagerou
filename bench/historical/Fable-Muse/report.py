"""python3 report.py CORE.json EXTENDED.json [REFERENCE.json]. Only uses saved benchmark responses."""
import sys,json,statistics as st,pathlib,csv,html,re,ast,collections
P=pathlib.Path
src=P(sys.argv[1]);root=src.parent;stem=src.stem
def load(p):return json.loads(P(p).read_text())
core=load(src);extra=load(sys.argv[2]);ref=load(sys.argv[3]) if len(sys.argv)>3 else []
rows=core+extra
esc=html.escape
def fmt(n,d=1):return '—' if n is None else f'{n:,.{d}f}'
def med(R,k):return st.median([r[k] for r in R if r.get(k)!=None] or [None])
def total(R,k):return sum(r.get(k) or 0 for r in R)
def pct(a,b):return 100*a/b if b else None
def ratio(R):return pct(total(R,'accepted'),total(R,'draft'))
def choose(R,pre):return [r for r in R if r['case'].startswith(pre) and 'error' not in r]
def rate(R):
 q=[r for r in R if r.get('decode') and r.get('output')]
 return total(q,'output')/sum(r['output']/r['decode'] for r in q) if q else None
def quality(r):
 if 'error' in r:return r['error']
 k=r['case'];a=r['answer'].strip()
 if k.startswith(('logic','json','archive')):
  expected={'total':81,'largest':34} if k.startswith('json') else {'full_boxes':30,'leftover':10} if k=='logic' else {f'{n:05d}':n*53%997 for n in (72,2301,4550)}
  try:return 'Exact JSON' if json.loads(a)==expected else 'Wrong value'
  except ValueError:
   try:return 'Correct values, wrapped' if json.loads(a[a.index('{'):a.rindex('}')+1])==expected else 'Wrong value, wrapped'
   except ValueError:return 'Invalid JSON'
 if k.startswith(('code','longcode')):
  code=re.search(r'```(?:python|py)?\s*(.*?)```',a,re.S)
  try:
   tree=ast.parse(code[1] if code else a)
   tests=sum(isinstance(n,ast.Assert) or isinstance(n,ast.FunctionDef) and n.name.startswith('test') for n in ast.walk(tree))
   return f'Parses, {tests} tests found'
  except SyntaxError:return 'Does not parse'
 if k.startswith('pair'):return 'Returned' if a else 'Empty'
 if k=='tool':return 'Osaka call' if r['finish']=='tool_calls' and r['check'] else 'Inspect call'
 if k.startswith('lookup'):return 'Exact' if a=='RAVEN731' else ('Found in text' if r['check'] else 'Miss')
 return 'Pattern found' if r['check'] else 'Inspect response'
data=[]
for r in rows:
 data.append({k:v for k,v in r.items() if k not in ('answer','thermal','check')}|{'assessment':quality(r),'conditions':' '.join(r.get('thermal',[]))})
with (root/(stem+'-requests.csv')).open('w') as f:
 w=csv.DictWriter(f,fieldnames=list(dict.fromkeys(k for r in data for k in r)));w.writeheader();w.writerows(data)
out=(root/(stem+'.html')).open('w')
def put(s):print(s,file=out)
def table(head,R):
 put('<div><table><thead><tr>'+''.join('<th>'+esc(x)+'</th>' for x in head.split('|'))+'</tr></thead><tbody>')
 for r in R:put('<tr>'+''.join('<td>'+esc(str(x))+'</td>' for x in r)+'</tr>')
 put('</tbody></table></div>')
name=core[0].get('model',stem)
put('''<!doctype html><html lang=en><meta charset=utf-8><meta name=viewport content="width=device-width, initial-scale=1"><title>'''+esc(name)+''' | Kagerou</title><style>
body{font:16px/1.54 system-ui;background:#f6f3ed;color:#20232a;margin:auto;max-width:1080px;padding:4vw}header{color:#fff;background:#181c23;border-left:7px solid #c44125;padding:28px}h1,h2{font-family:Georgia,serif;line-height:1.15}h1{font-size:clamp(24px,4vw,40px);overflow-wrap:anywhere}h2{font-size:27px;margin-top:35px}p{max-width:86ch}small{color:#ffa778;letter-spacing:2px}div{overflow:auto}table{font-size:14px;font-variant-numeric:tabular-nums;border-collapse:collapse;width:100%;white-space:nowrap}td,th{padding:8px;text-align:right;border-bottom:1px solid #d5d0c8}td:first-child,th:first-child{text-align:left}th{background:#e6e0d7}details{margin:9px 0}summary{cursor:pointer}pre{white-space:pre-wrap;overflow-wrap:anywhere;background:#fff;padding:16px}a,strong{color:#9d311a} @media print{body{font-size:12px}td,th{padding:3px;font-size:10px}header{background:white;color:black}details{display:none}h2{break-after:avoid}}</style>''')
quality_file=root/(stem.replace('191','')+'Quality.json')
supp=sum(len(load(f)) for f in (quality_file,quality_file.with_name(quality_file.stem+'Low.json')) if f.exists())
main=[r for r in core if r['case'].startswith(('sequence','code','prose','json')) and r.get('decode')]
put(f'<header><small>KAGEROU &nbsp; / &nbsp; LOCAL INFERENCE</small><h1>{esc(name)}</h1>{len(rows)} performance requests with {total(rows,"output"):,} output tokens · {supp} scored requests · {fmt(rate(main))} tok/s over the repeated workload</header>')
notes=root/(stem+'-notes.html')
if notes.exists():put(notes.read_text())
put('<h2>Repeated workloads</h2><p>Each task ran three times at temperature zero. The table gives the median decode speed, individual results, aggregate draft acceptance, median time to first visible content, and comparison to the supplied reference run.</p>')
T=[]
for label,key in [('Counting','sequence'),('Python','code'),('Explanation','prose'),('Short JSON','json')]:
 q=choose(core,key);r=choose(ref,key);v=med(q,'decode');b=med(r,'decode')
 T.append([label,', '.join(fmt(i.get('decode')) for i in q),fmt(v),fmt(ratio(q)),fmt(med(q,'ttft'),3),fmt(b),f'{100*(v/b-1):+.1f}%' if b and v else '—'])
table('Task|Runs in tok/s|Median|Accepted %|First s|Reference|Change',T)
if ref:put(f'<p>Reference file <b>{esc(P(sys.argv[3]).name)}</b>. The same prompts and output caps were used. Tokenization, response lengths, background activity and cache hits can differ.</p>')
put(f'''<p>The repeated workload produced {total(main,"output"):,} tokens. Its request median was {fmt(med(main,"decode"))} tok/s. The aggregate uses total output divided by summed engine decode time, excluding prompt work. It accepted {int(total(main,"accepted")):,} of {int(total(main,"draft")):,} draft proposals ({fmt(ratio(main))}%). Counting rewards predictable continuations. Prose is a better signal for free-form generation.</p>''')
put('<h2>Context, cache and retrieval</h2>')
T=[]
for q in [r for r in rows if r['case'].startswith(('lookup','archive'))]:
 T.append([q['case'],q.get('prompt'),q.get('cached'),fmt(q.get('prefill')),fmt(q.get('ttft'),3),quality(q)])
table('Case|Prompt|Cached|Prefill tok/s|First s|Result',T)
put('''<p>The 8K and 32K prompts share an opening and ask for one secret word. The archive asks for three separate record values in a 4,600-row ledger. The second pass repeats each prompt exactly. Inspect the cached count on both passes. A fast replay alone does not establish answer quality or maximum usable context.</p>''')
put('<h2>Longer outputs and functional checks</h2>')
table('Case|Output|Decode tok/s|First s|Wall s|Finish|Observed',[[r['case'],r.get('output'),fmt(r.get('decode')),fmt(r.get('ttft'),3),fmt(r.get('wall'),2),r.get('finish'),quality(r)] for r in rows if not r['case'].startswith(('archive','lookup','sequence','prose'))])
pairs=choose(core,'pair')
if pairs:put(f'<p>Two concurrent clients received {total(pairs,"output")} tokens at approximately {fmt(total(pairs,"output")/max(r["wall"] for r in pairs))} combined tok/s including prompt time. This uses the longer client duration. Per-request server counters are omitted during overlap.</p>')
put('''<p>“Length” means generation reached its cap. The table counts generated test examples by parsing Python. Separate execution results, where available, appear in the quality discussion above. A pattern match checks a requested marker only. JSON checks compare all values and distinguish code fences. The tool check reads the requested function and city without contacting any outside service.</p>''')
quality_file=root/(stem.replace('191','')+'Quality.json')
if quality_file.exists():
 tests=load(quality_file)
 put('<h2>16 scored questions</h2><p>Every expected value was computed independently. Correct keys and integer values inside a Markdown code block count for content but fail the raw JSON check. The last column requires both correct content and valid raw JSON. These short prompts used the profile default of none. They are a small diagnostic sample.</p>')
 def score(label,R):return [label,len(R),sum(r.get('correct',False) for r in R),sum(r.get('strict',False) for r in R),sum(r.get('correct',False) and r.get('strict',False) for r in R)]
 table('Category|Items|Exact keys and values|Valid raw JSON|Both',[score(n,[r for r in tests if r.get('group')==k]) for k,n in [('arithmetic','Arithmetic'),('trace','Python tracing'),('records','Record lookup')]]+[score('Total',tests)])
 table('Question|Expected|Returned|Raw JSON',[[r['case'],str(r.get('expected')),r.get('answer','').replace('```json','').replace('```','').strip()[:90],str(r.get('strict',False))] for r in tests])
 put('<p>The scored questions are separate from the core and extended totals. Raw questions and responses are included in the results bundle.</p>')
 low_file=quality_file.with_name(quality_file.stem+'Low.json')
 if low_file.exists():
  low=load(low_file)
  put('<h2>Does a reasoning request help?</h2><p>Each question was repeated with low reasoning requested and an output allowance of 768 tokens, up from 128 to accommodate intermediate computation. This changes two variables. Cache state can also differ. “First” measures the median wait for visible content. Output counts use server-reported completion usage. The client saves only final answers and tool calls.</p>')
  table('Setting|Items|Exact keys and values|Raw JSON|Both|First s|Total wall s|Tokens|Reached cap', [score(n,R)+[fmt(med(R,'ttft'),3),fmt(total(R,'wall'),2),total(R,'output'),sum(q.get('finish')=='length' for q in R)] for n,R in [('Default',tests),('Low',low)]])
  table('Low effort|Items|Exact keys and values|Valid raw JSON|Both',[score(n,[r for r in low if r.get('group')==k]) for k,n in [('arithmetic','Arithmetic'),('trace','Python tracing'),('records','Record lookup')]])
  table('Question|Default correct|Low correct|Low answer|Wall s',[[a['case'],a['correct'],b['correct'],b.get('answer','').strip()[:85] or b.get('error','No final answer'),fmt(b.get('wall'),2)] for a,b in zip(tests,low)])
put('<h2>Engine and system observations</h2>')
for fname in (src,P(sys.argv[2])):
 f=fname.with_suffix('.prom')
 if not f.exists():continue
 m=f.read_text()
 def val(k):
  x=re.search('^splash_'+k+r' ([0-9.]+)$',m,re.M)
  return float(x[1]) if x else None
 put('<h3>'+esc(f.name)+'</h3>')
 T=[]
 for k,n in [('requests_completed_total','Completed'),('requests_failed_total','Failed'),('requests_cancelled_total','Cancelled'),('requests_timed_out_total','Timed out'),('decode_tokens_per_second','Decode tok/s'),('prefill_tokens_per_second','Prefill tok/s'),('ttft_p50_milliseconds','Median first token, ms'),('itl_p50_milliseconds','Median inter-token, ms'),('draft_acceptance_ratio','Draft acceptance, %'),('cache_token_hit_ratio','Prompt reused, %')]:
  v=val(k)
  if v!=None:T.append([n,fmt(v*100 if k.endswith('ratio') else v,0 if k.endswith('total') else 2)])
 for key,v in re.findall(r'splash_memory_account_bytes\{account="([^"]+)",measure="current"\} ([0-9]+)',m):
  if int(v):T.append([key+' GiB',fmt(int(v)/2**30,3)])
 table('Counter since launch|Value',T)
put('<p>Server counters are cumulative across the active process. The second snapshot includes the first. Memory values are Splash accounting at capture, not peak process usage. Client-side first content and engine first token can differ. Samples of memory pressure and thermal state after serial calls show '+esc(', '.join(str(v)+' '+k for k,v in collections.Counter(' / '.join(r['thermal']) for r in rows if r.get('thermal')).items()))+'</p>')
put('<h2>Raw responses</h2><p>Expand any row to inspect the generated answer. Each file also has a request CSV and the original JSON.</p>')
for r in rows:put('<details><summary>'+esc(r['case']+' · '+quality(r))+'</summary><pre>'+esc(r.get('answer',''))+'</pre></details>')
put('</html>')
