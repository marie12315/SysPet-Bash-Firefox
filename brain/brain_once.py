#!/usr/bin/env python3
import csv,json,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]; DATA=ROOT/'data'; hist=DATA/'history.csv'; out=DATA/'prediction.json'
rows=[]
if hist.exists():
    with hist.open() as f: rows=list(csv.DictReader(f))[-6:]
if len(rows)<3:
    result={'timestamp':time.time(),'mood':'curious','state':'NEED_MORE_HISTORY','reason':'Collecting at least three real measurements.','horizon_minutes':30}
else:
    vals=[(float(r['cpu']),float(r['memory_used']),float(r['disk_used']),float(r['load'])) for r in rows]
    avg=[sum(x[i] for x in vals)/len(vals) for i in range(4)]
    first,last=vals[0],vals[-1]
    cpu_trend=last[0]-first[0]
    if avg[0]>=70 or (avg[0]>=55 and cpu_trend>=15): mood='worried'; reason=f"Recent CPU average is {avg[0]:.1f}% and its trend is {cpu_trend:+.1f} points."
    elif avg[1]>=85: mood='worried'; reason=f"Recent memory average is high ({avg[1]:.1f}%)."
    elif avg[2]>=90: mood='worried'; reason=f"Recent disk usage is high ({avg[2]:.1f}%)."
    else: mood='happy'; reason=f"Recent averages are within selected limits (CPU {avg[0]:.1f}%, memory {avg[1]:.1f}%)."
    result={'timestamp':time.time(),'mood':mood,'state':'TROUBLE' if mood=='worried' else 'NORMAL','reason':reason,'horizon_minutes':30,'averages':{'cpu':round(avg[0],1),'memory':round(avg[1],1),'disk':round(avg[2],1),'load':round(avg[3],2)}}
out.write_text(json.dumps(result))
