"""Destructive-storage QA is restricted to the two named synthetic-only AVDs.

Never point this runner at a physical phone or an existing data-bearing AVD.
No uninstall, clear-data, database reset or installer fallback is implemented.
"""
import argparse, base64, json, os, pathlib, re, shutil, subprocess, time, tempfile

ROOT=pathlib.Path(__file__).resolve().parent.parent
SDK=pathlib.Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or pathlib.Path.home()/'AppData/Local/Android/Sdk')
ADB=os.environ.get('NOTEABLE_ADB_BINARY') or shutil.which('adb') or str(SDK/'platform-tools/adb.exe')
FLUTTER=os.environ.get('NOTEABLE_FLUTTER_BINARY') or shutil.which('flutter') or r'C:\flutter\src\flutter\bin\flutter.bat'
PACKAGE='com.example.digital_memory'
ALLOWED={'emulator-5560':'Noteable_Recovery_A_API35_20261020','emulator-5562':'Noteable_Recovery_B_API35_20261020'}

def adb(serial,*args,data=None,check=True):
    return subprocess.run([ADB,'-s',serial,*args],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=check).stdout

def device(serial):
    assert serial in ALLOWED
    name=adb(serial,'emu','avd','name').decode().splitlines()[0].strip()
    assert name==ALLOWED[serial], 'Refusing any device except a task-owned disposable AVD'
    assert adb(serial,'shell','getprop','sys.boot_completed').strip()==b'1', 'AVD is not ready'

def put(serial,name,data):
    assert re.fullmatch(r'phase3-[a-z_.-]+',name)
    adb(serial,'shell','run-as',PACKAGE,'mkdir','-p','app_flutter')
    # Windows adb shell stdin treats Ctrl-Z in binary ciphertext as EOF.
    # Transport ASCII and decode inside the disposable app sandbox.
    adb(serial,'shell','-T',f"run-as {PACKAGE} sh -c 'base64 -d > app_flutter/{name}'",data=base64.b64encode(data))
    assert get(serial,name)==data, 'Fixture transport read-back differs'

def get(serial,name):
    assert re.fullmatch(r'phase3-[a-z_.-]+',name)
    return adb(serial,'exec-out','run-as',PACKAGE,'cat','app_flutter/'+name)

def install(serial,apk):
    device(serial)
    package=adb(serial,'shell','pm','path',PACKAGE,check=False).strip()
    if package:
        marker=adb(serial,'exec-out','run-as',PACKAGE,'cat','app_flutter/phase3-qa.role',check=False).decode().strip()
        assert marker in {'source','source_reopened','target','target_retry','crash','recovered','repair_fixture_media','save','save_cancel'}, 'Existing app lacks our disposable fixture marker'
    free=int(adb(serial,'shell','df','-k','/data').decode().splitlines()[-1].split()[3])*1024
    assert free>pathlib.Path(apk).stat().st_size*3+64*1024*1024,'Not enough storage for a safe non-destructive update'
    output=adb(serial,'install','-r',str(apk)).decode()
    assert 'Success' in output, output
    print('Explicit install -r succeeded on '+serial,flush=True)

def launch(serial,role):
    device(serial)
    assert role in {'source','source_reopened','target','target_retry','crash','recovered','repair_fixture_media','save','save_cancel'}
    adb(serial,'shell','am','force-stop',PACKAGE)
    put(serial,'phase3-qa.role',role.encode())
    adb(serial,'logcat','-c')
    adb(serial,'shell','am','start','-W','-n',PACKAGE+'/.MainActivity')
    print('Launched disposable '+serial+' role '+role,flush=True)
    for _ in range(90):
        log=adb(serial,'logcat','-d','-s','flutter').decode(errors='replace')
        matches=re.findall(r'(?:Dart VM service is listening on|Dart VM Service is available at) (http://127\.0\.0\.1:(\d+)/[^\s]+)',log,re.I)
        if matches:
            uri,port=matches[-1]
            local=18860 if serial.endswith('60') else 18862
            adb(serial,'forward','tcp:'+str(local),'tcp:'+port)
            value=re.sub(r':\d+/',':'+str(local)+'/',uri)
            (ROOT/'build'/('phase3-vm-'+serial+'.uri')).write_text(value)
            print('VM service forwarded; URI kept in ignored build output.',flush=True)
            return value
        time.sleep(1)
    raise RuntimeError('VM service was not announced')

def drive(serial,uri):
    log=ROOT/'build'/('phase3-driver-'+serial+'.txt')
    with log.open('w',encoding='utf8') as output:
        result=subprocess.run([FLUTTER,'drive','-d',serial,'--no-pub','--no-dds','--driver=test_driver/phase3_recovery_driver.dart','--use-existing-app='+uri],cwd=ROOT,stdout=output,stderr=subprocess.STDOUT)
    print('Integration driver exit: '+str(result.returncode),flush=True)
    if result.returncode:
        print(log.read_text(encoding='utf8')[-6000:].encode('ascii','backslashreplace').decode('ascii'))
        raise SystemExit(result.returncode)

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('action',choices=['install','run','launch','result','transfer','drive','capture','receive'])
    parser.add_argument('--serial',default='emulator-5560')
    parser.add_argument('--role',default='source')
    parser.add_argument('--apk')
    args=parser.parse_args()
    if args.action=='install': install(args.serial,args.apk)
    elif args.action in {'run','launch'}:
        uri=launch(args.serial,args.role)
        if args.action=='run': drive(args.serial,uri)
    elif args.action=='drive': drive(args.serial,(ROOT/'build'/('phase3-vm-'+args.serial+'.uri')).read_text().strip())
    elif args.action=='result':
        value=json.loads(get(args.serial,'phase3-'+args.role+'.result.json'))
        print(json.dumps(value,sort_keys=True))
    elif args.action=='capture':
        device('emulator-5560')
        stage=pathlib.Path(tempfile.mkdtemp(prefix='noteable-phase3-transfer-'))
        for name in ['phase3-transfer.nblbackup','phase3-transfer-secret.json','phase3-source-proof.json']:
            (stage/name).write_bytes(get('emulator-5560',name))
        (ROOT/'build'/'phase3-transfer-location.txt').write_text(str(stage))
        print('Synthetic transfer fixture captured in private host temporary storage.',flush=True)
    elif args.action=='receive':
        device('emulator-5562')
        stage=pathlib.Path((ROOT/'build'/'phase3-transfer-location.txt').read_text())
        assert stage.parent==pathlib.Path(tempfile.gettempdir()) and stage.name.startswith('noteable-phase3-transfer-')
        for name in ['phase3-transfer.nblbackup','phase3-transfer-secret.json','phase3-source-proof.json']:
            put('emulator-5562',name,(stage/name).read_bytes())
        print('Portable fixture delivered to independent target sandbox; no source databases or PINs transferred.',flush=True)
    else:
        for serial in ALLOWED: device(serial)
        for name in ['phase3-transfer.nblbackup','phase3-transfer-secret.json','phase3-source-proof.json']:
            put('emulator-5562',name,get('emulator-5560',name))
        print('Encrypted archive, synthetic passphrase and hash-only source proof transferred directly between disposable app sandboxes. No credentials or source databases transferred.',flush=True)

if __name__=='__main__': main()
