#!/usr/bin/env python3
import json,time,csv
from pathlib import Path
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
ROOT=Path(__file__).resolve().parent; DATA=ROOT/'data'; WEB=ROOT/'web'
def readj(name,default):
    try:return json.loads((DATA/name).read_text())
    except Exception:return default
def status():
    c=readj('current.json',{}); p=readj('prediction.json',{}); sl=readj('sleep.json',{'sleeping':False})
    alerts=[]
    log=DATA/'alerts.log'
    if log.exists():
        try:alerts=log.read_text(errors='ignore').splitlines()[-50:]
        except Exception:pass
    # Assignment mood priority: security, fever, disk, CPU/load, prediction, sleep, healthy.
    if any('WARNING' in x for x in alerts[-5:]):m='scared'
    elif c.get('temperature') is not None and c['temperature']>=80:m='feverish'
    elif c.get('disk_free_percent',100)<10:m='hungry'
    elif c.get('cpu',0)>=70 or c.get('load',0)>=2:m='tired'
    elif p.get('mood')=='worried':m='worried'
    elif sl.get('sleeping'):m='sleeping'
    else:m='happy'
    c['mood']=m;c['alerts_count']=len(alerts)
    return c
class Handler(BaseHTTPRequestHandler):
    def sendj(self,obj):
        b=json.dumps(obj).encode();self.send_response(200);self.send_header('Content-Type','application/json');self.send_header('Cache-Control','no-store');self.send_header('Content-Length',str(len(b)));self.end_headers();self.wfile.write(b)
    def do_GET(self):
        path=self.path.split('?',1)[0]
        if path=='/api/status':return self.sendj(status())
        if path=='/api/prediction':return self.sendj(readj('prediction.json',{}))
        if path=='/api/sleep':return self.sendj(readj('sleep.json',{'sleeping':False}))
        if path=='/api/alerts':
            p=DATA/'alerts.log'; lines=p.read_text(errors='ignore').splitlines()[-50:] if p.exists() else [];return self.sendj({'alerts':lines})
        if path=='/api/history':
            p=DATA/'history.csv'; rows=[]
            if p.exists():
                with p.open() as f:rows=list(csv.DictReader(f))[-60:]
            return self.sendj({'rows':rows})
        if path=='/report':
            c=status();body=('<!doctype html><html><head><meta charset="utf-8"><title>SysPet Report</title><style>body{font:16px Arial;max-width:850px;margin:40px auto;color:#17334a}table{border-collapse:collapse;width:100%}td,th{padding:10px;border-bottom:1px solid #ddd;text-align:left}</style></head><body><h1>SysPet — Last-hour report</h1><p>Generated: '+time.strftime('%Y-%m-%d %H:%M:%S')+'</p><h2>Current mood: '+str(c.get('mood','unknown')).upper()+'</h2><table>'+''.join(f'<tr><th>{k}</th><td>{v}</td></tr>' for k,v in c.items())+'</table><p><a href="/">Back to dashboard</a></p></body></html>').encode()
            self.send_response(200);self.send_header('Content-Type','text/html; charset=utf-8');self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body);return
        rel='/index.html' if path=='/' else path
        target=(WEB/rel.lstrip('/')).resolve()
        if not str(target).startswith(str(WEB.resolve())) or not target.is_file():self.send_error(404);return
        data=target.read_bytes();mime={'.html':'text/html','.css':'text/css','.js':'text/javascript'}.get(target.suffix,'application/octet-stream')
        self.send_response(200);self.send_header('Content-Type',mime+'; charset=utf-8');self.send_header('Content-Length',str(len(data)));self.end_headers();self.wfile.write(data)
    def log_message(self,*args):pass
if __name__=='__main__':
    print('SysPet is running at http://127.0.0.1:8765')
    try:ThreadingHTTPServer(('127.0.0.1',8765),Handler).serve_forever()
    except KeyboardInterrupt:print('\nStopping SysPet web server.')
