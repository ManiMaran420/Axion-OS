"""Verify an immutable tested Axion app bundle before embedding its ARM64 packages."""
import hashlib,json,re,subprocess,sys,tarfile
from pathlib import Path
if len(sys.argv)!=4:raise SystemExit('Usage: prepare-appstore.py ARCHIVE DEST LOCK')
archive,dest,lock=map(Path,sys.argv[1:])
meta=json.loads(lock.read_text())
if dest.exists():raise SystemExit('Destination already exists')
if hashlib.sha256(archive.read_bytes()).hexdigest()!=meta['sha256']:raise SystemExit('Bundle hash mismatch')
with tarfile.open(archive,'r:gz') as tar:
    entries=tar.getmembers();names=set();total=0
    for m in entries:
        n=m.name
        if n in names:raise SystemExit('Duplicate archive entry')
        names.add(n);total+=m.size
        allowed=(n=='pool' and m.isdir()) or (m.isfile() and re.fullmatch(r'(?:pool/axion-[a-z0-9+.-]+_[a-zA-Z0-9.+~:-]+_arm64\.deb|[a-zA-Z0-9-]+\.json|SHA256SUMS)',n))
        if not allowed or m.issym() or m.islnk() or m.mode&0o7000:raise SystemExit('Unsafe archive entry')
    if total>128*1024*1024 or len(entries)>500:raise SystemExit('Excessive bundle size')
    dest.mkdir(parents=True)
    tar.extractall(dest,filter='data')
checks={}
for line in (dest/'SHA256SUMS').read_text().splitlines():
    m=re.fullmatch(r'([a-f0-9]{64})  (pool/axion-[a-z0-9+.-]+_[a-zA-Z0-9.+~:-]+_arm64\.deb|[a-zA-Z0-9-]+\.json)',line)
    if not m or m[2] in checks:raise SystemExit('Invalid checksum file')
    checks[m[2]]=m[1]
actual={p.relative_to(dest).as_posix() for p in dest.rglob('*') if p.is_file()}-{'SHA256SUMS'}
if checks.keys()!=actual:raise SystemExit('Incomplete checksum manifest')
for path,digest in checks.items():
    if hashlib.sha256((dest/path).read_bytes()).hexdigest()!=digest:raise SystemExit('Payload hash mismatch')
provenance=json.loads((dest/'provenance.json').read_text())
if provenance['commit']!=meta['commit'] or str(provenance['run'])!=str(meta['run']):raise SystemExit('Unexpected build provenance')
security=json.loads((dest/'security-summary.json').read_text())
assert security['status']=='passed' and not any(security.get('counts',{}).get(k,0) for k in ('HIGH','CRITICAL'))
assert not security.get('high_or_critical',[])
control=json.loads((dest/'control-test.json').read_text())
assert control['package']=='axion-luci-app-irqbalance' and all(control.get(k) is True for k in ('real_native_service','native_process_args','enable_disable','rollback','restore_native_defaults','invalid_input_refused'))
assert control.get('physical_hardware') is False
signing=json.loads((dest/'signing-test.json').read_text())
assert signing=={'disposable_key':'verified','wrong_fingerprint':'rejected','tampered_release':'rejected','production_key':'not accessed'}
preflight=json.loads((dest/'ci-preflight.json').read_text())
assert preflight['schema']>=2 and preflight['observer_tests']['exercised']==meta['observers'] and preflight['observer_tests']['pending']==0
contracts=json.loads((dest/'contracts.json').read_text())
assert len(contracts)==meta['apps'] and not any(a['full_port_certified'] for a in contracts)
tested=json.loads((dest/'observer-tests.json').read_text())
traced=json.loads((dest/'trace-results.json').read_text())
assert set(tested)==set(traced) and len(tested)==meta['observers']
assert not any(x['protected_write_attempts'] for x in traced.values())
names=set()
for package in sorted((dest/'pool').glob('*.deb')):
    def field(name):return subprocess.check_output(['dpkg-deb','-f',str(package),name],text=True).strip()
    name=field('Package');arch=field('Architecture')
    assert arch=='arm64' and package.name.startswith(name+'_') and name not in names
    assert name in ('axion-compat','axion-appstore','axion-actf') or re.fullmatch(r'axion-luci-(?:app|proto|theme)-[a-z0-9+.-]+',name)
    names.add(name)
assert len(names)==meta['packages'] and {'axion-compat','axion-appstore','axion-actf'}<=names
assert set(tested)<=names
(dest/'source.txt').write_text('ManiMaran420/Axion-LuCI-AppStore '+meta['tag']+' '+meta['commit']+'\n')
(dest/'package-names.txt').write_text('\n'.join(sorted(names))+'\n')
print(f'Verified {len(names)} tested ARM64 packages and {len(contracts)} app contracts')
