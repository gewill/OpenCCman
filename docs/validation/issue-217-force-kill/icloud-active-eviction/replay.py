import pathlib,subprocess,json,time,datetime,hashlib,sys
if len(sys.argv)==3 and sys.argv[1]=='--release-guard':
 p=pathlib.Path(sys.argv[2]);start=time.monotonic();reason='deadline'
 while time.monotonic()-start<45:
  if (p/'request-finished').exists():reason='request observation complete';break
  time.sleep(.05)
 d={'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'monotonic':time.monotonic(),'elapsed':time.monotonic()-start,'reason':reason}
 (p/'release').write_text(json.dumps(d));(p/'release-guard-result.json').write_text(json.dumps(d,indent=2)+'\n');sys.exit(0)
if len(sys.argv)!=6:raise SystemExit('Usage: replay.py PROBE SOURCE ORIGINAL ORACLE NEW_OUTPUT_DIRECTORY')
binary,cloud,original_path,oracle_path,out=sys.argv[1:]
p=pathlib.Path(out);p.mkdir(exist_ok=False)
original=pathlib.Path(original_path).read_bytes();oracle=pathlib.Path(oracle_path).read_bytes()
hash=lambda b:hashlib.sha256(b).hexdigest()
assert hash(original)=='ffe8121483d51b45f5506add18552d8adbf8a0b768b4006b055279f82b9a551f'
assert hash(oracle)=='d2c942e321b641a7fb95e8937e8b60c16dff607d4c25aaeb81e2bf1e2a081826'
trial=p/'trial';trial.mkdir(exist_ok=False)
sentinel=b'OpenCCman 217 active eviction old destination\n'
for mode in ['paused','normal']:(trial/(mode+'-output.txt')).write_bytes(sentinel)
result={'source_sha256':hash(original),'oracle_sha256':hash(oracle),'sentinel_sha256':hash(sentinel),'events':[]}
def event(name,**kw):
 d={'event':name,'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'monotonic':time.monotonic(),**kw};result['events'].append(d);(p/'report.json').write_text(json.dumps(result,indent=2)+'\n');return d
def command(name,args,timeout=15):
 start=event(name+'-start');code=None;output='';timed=False
 try:r=subprocess.run(args,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=timeout);code=r.returncode;output=r.stdout
 except subprocess.TimeoutExpired as e:timed=True;output=(e.stdout or b'').decode() if isinstance(e.stdout,bytes) else (e.stdout or '')
 (p/(name+'.txt')).write_text(output);event(name+'-end',returncode=code,timeout=timed,elapsed=time.monotonic()-start['monotonic']);return code,output

def state(name):
 code,out=command(name,[binary,'state',cloud]);assert code==0
 d=json.loads(out);(p/(name+'.json')).write_text(json.dumps(d,indent=2)+'\n');return d
worker=None;guard=None;restore_needed=False
try:
 initial=state('before');result['initial']=initial
 assert initial['isUbiquitousItem'] and initial['dataless'] and initial['isUploaded'] and not initial['isUploading']
 restore_needed=True
 code,_=command('source-validate-before',[binary,'validate',cloud,original_path],60);assert code==0
 state('downloaded-before-convert')
 log=(p/'worker-paused.jsonl').open('w');worker=subprocess.Popen([binary,'paused',cloud,str(trial)],stdout=log,stderr=subprocess.STDOUT);event('worker-started',pid=worker.pid)
 deadline=time.monotonic()+30
 while not (trial/'paused.json').exists():
  assert worker.poll() is None,'worker exited before pause'
  assert time.monotonic()<deadline,'pause timeout';time.sleep(.05)
 paused=json.loads((trial/'paused.json').read_text());result['paused']=paused
 stage=pathlib.Path(paused['stage_path']);body=stage.read_bytes();assert 0<len(body)<len(oracle) and body==oracle[:len(body)] and hash(body)==paused['stage_sha256'];(p/'paused-body.bin').write_bytes(body)
 assert (trial/'paused-output.txt').read_bytes()==sentinel
 state('paused-before-request');event('paused-observed',worker_pid=worker.pid,stage_bytes=len(body),read_input_bytes=paused['read_input_bytes'])
 guard=subprocess.Popen([sys.executable,__file__,'--release-guard',str(trial)]);event('release-guard-started',pid=guard.pid)
 assert worker.poll() is None and not (trial/'release').exists()
 command('active-eviction-request',[binary,'evict',cloud],35)
 state('paused-after-request');time.sleep(1);state('paused-after-request-1s')
 assert worker.poll() is None and not (trial/'release').exists(), 'release deadline elapsed before paused observations finished'
 assert (trial/'paused-output.txt').read_bytes()==sentinel
 assert stage.read_bytes()==body
 (trial/'request-finished').write_text('observed')
 worker.wait(timeout=60);log.close();guard.wait(timeout=50);event('worker-returned',returncode=worker.returncode)
 result['after_conversion']=state('after-conversion-before-any-source-read')
 for name in ['paused','normal']:
  if name=='normal':
   code,_=command('normal-retry',[binary,'normal',cloud,str(trial)],60);assert code==0
  b=(trial/(name+'-output.txt')).read_bytes();result[name+'_target']={'bytes':len(b),'sha256':hash(b),'matches_oracle':b==oracle,'matches_sentinel':b==sentinel};assert b==oracle or b==sentinel
 code,_=command('source-validate-after',[binary,'validate',cloud,original_path],60);assert code==0
 result['records_after']=len(list((trial/'recovery').iterdir()));result['stage_exists_after']=stage.exists()
 assert result['normal_target']['matches_oracle']
 event('verified')
finally:
 (trial/'request-finished').write_text('finally release')
 if guard is not None:
  try:guard.wait(timeout=50)
  except subprocess.TimeoutExpired:guard.kill();guard.wait();(trial/'release').touch()
 else:(trial/'release').touch()
 if worker is not None and worker.poll() is None:
  try:worker.wait(timeout=30)
  except subprocess.TimeoutExpired:worker.kill();worker.wait();event('own-worker-timeout-killed',pid=worker.pid)
 # Restore only after the initial uploaded placeholder identity was accepted.
 # A rejected initial state must never trigger an eviction as cleanup.
 if restore_needed:
  command('restore-evict',[binary,'evict',cloud],35)
  restored=None
  for i in range(30):
   restored=state('restore-state')
   if restored['dataless'] and restored['downloadingStatus'].endswith('NotDownloaded'):break
   time.sleep(1)
  identity=['dev','inode','size','mtimeSec','mtimeNsec']
  restored_ok=bool(restored and restored['isUploaded'] and not restored['isUploading'] and restored['dataless'] and restored['downloadingStatus'].endswith('NotDownloaded') and all(restored[k]==initial[k] for k in identity))
  result['restored']=restored;event('finished',restored_not_downloaded=restored_ok)
  if not restored_ok:raise SystemExit('Restoration not confirmed; inspect report before any further action')
 else:event('skipped-restoration',reason='initial state was not accepted; no eviction requested')
