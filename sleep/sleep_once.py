#!/usr/bin/env python3
import csv,json,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]; DATA=ROOT/'data'; hist=DATA/'history.csv'
rows=[]
if hist.exists():
    with hist.open() as f: rows=list(csv.DictReader(f))[-18:]
low=len(rows)>=18 and all(float(r['cpu'])<10 and float(r['load'])<0.5 for r in rows)
(DATA/'sleep.json').write_text(json.dumps({'sleeping':low,'reason':'CPU and load stayed low for approximately 3 minutes' if low else 'System activity detected','timestamp':time.time()}))
