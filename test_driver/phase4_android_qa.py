"""Phase 4 runner restricted to the established synthetic recovery AVDs."""
import sys
sys.dont_write_bytecode = True
import argparse, json, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import phase3_android_qa as qa

p=argparse.ArgumentParser()
p.add_argument('action',choices=['install','launch','run','drive','result'])
p.add_argument('--serial',default='emulator-5562')
p.add_argument('--role',choices=['full','denied','regranted','inexact','reopened','rebooted'])
p.add_argument('--apk')
a=p.parse_args();qa.device(a.serial)
if a.action=='install': qa.install(a.serial,a.apk)
elif a.action in {'launch','run'}:
    assert a.role
    qa.put(a.serial,'phase3-phasefour.role',a.role.encode())
    qa.launch(a.serial,'source_reopened')
    if a.action=='run': qa.drive(a.serial,(qa.ROOT/'build'/('phase3-vm-'+a.serial+'.uri')).read_text().strip())
elif a.action=='drive':qa.drive(a.serial,(qa.ROOT/'build'/('phase3-vm-'+a.serial+'.uri')).read_text().strip())
else:
    result=json.loads(qa.get(a.serial,'phase3-phasefour-result.json'))
    print(json.dumps(result,indent=2))
