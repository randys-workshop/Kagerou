"""Additional functional and sustained tests. Pass model run label and optional port as for benchmark.py."""
from benchmark import test,get,model
import base64,pathlib,json,sys
test('history','',64,'LARCH-409',messages=[{'role':'user','content':'Retain the ticket LARCH-409. Reply OK.'},{'role':'assistant','content':'OK'},{'role':'user','content':'What ticket did I give you? Reply with only its ID.'}])
test('debug','A Python function def add(x, items=[]): items.append(x); return items is called twice. Explain the bug, show correct code, and provide two separate calls to demonstrate independence.',320,r'None')
test('logic','There are 17 crates with 24 apples each. 38 apples are spoiled. Repack the good apples in boxes of 12. Return just JSON with keys full_boxes and leftover, as integers.',128,r'"full_boxes"\s*:\s*30.*"leftover"\s*:\s*10|"leftover"\s*:\s*10.*"full_boxes"\s*:\s*30')
test('sustained','Write 75 numbered troubleshooting tips for maintaining a local database, each one sentence on its own line. Include a specific example in each tip. Begin immediately.',1024,'1[.)]')
test('longcode','Write a self-contained Python LRU cache class with O(1) get and put, capacity validation, clear(), update handling and 10 distinct unittest cases. No explanations.',1536,r'class .*unittest')
for i in range(2):
 archive=''.join(f"Record {k:05d} is filed in bay {k*53%997:03d}.\n" for k in range(4600))
 test('archive'+str(i),'Look up the following records.\n'+archive+'\nReturn only a JSON object mapping the exact keys "00072", "02301", "04550" to their integer bay numbers.',128,'.*'.join(str(k*53%997) for k in [72,2301,4550]))
if json.loads(get('/v1/models'))['data'][0]['vision']:
 image=base64.b64encode(pathlib.Path(__file__).with_name('vision.png').read_bytes()).decode()
 test('vision',[{'type':'text','text':'Read the code at the top and name the color of the circle. Answer code then color.'},{'type':'image_url','image_url':{'url':'data:image/png;base64,'+image}}],128,'K7P4.*blue')
pathlib.Path(sys.argv[1]+'.prom').write_text(get('/metrics'))
