"""Run only on a disposable CI emulator. Screenshots show real rendered UI."""
import pathlib, re, struct, subprocess, sys, time

OUT = pathlib.Path('build/android-smoke')
OUT.mkdir(parents=True, exist_ok=True)
PKG = 'com.example.mailroad'


def adb(*args, timeout=50):
    return subprocess.check_output(['adb','-e',*map(str,args)], timeout=timeout)


def shell(*args):
    return adb('shell', *args).decode(errors='replace')


def snap(name):
    data=adb('exec-out','screencap','-p')
    assert data.startswith(b'\x89PNG\r\n\x1a\n') and len(data)>10000, 'Screen capture missing'
    path=OUT/(name+'.png'); path.write_bytes(data)
    w,h=struct.unpack('>II',data[16:24]); assert w>h,(w,h)
    print(f'{name}: {w}x{h}, {len(data)} bytes',flush=True)
    return w,h,data


def tap(x,y,w,h, delay=1):
    s=min(w/480,h/270); px=round((w-480*s)/2+x*s); py=round((h-270*s)/2+y*s)
    shell('input','tap',px,py);time.sleep(delay)


def focused():
    state=shell('dumpsys','activity','activities');(OUT/'activities.txt').write_text(state)
    assert re.search(r'(?:mResumedActivity|topResumedActivity).*com\.example\.mailroad/',state), 'Game is not foreground'


def launch():
    shell('am','force-stop',PKG)
    v=shell('cmd','package','resolve-activity','--brief','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER',PKG)
    comp=next((line.strip() for line in reversed(v.splitlines()) if line.startswith(PKG+'/')),None)
    assert comp, v
    shell('am','start','-W','-n',comp)
    time.sleep(6)
    focused()


def main():
    assert shell('getprop','ro.kernel.qemu').strip()=='1','Only a disposable emulator is supported'
    adb('install','-r',sys.argv[1],timeout=120)
    shell('pm','clear',PKG); adb('logcat','-c'); launch()
    w,h,home=snap('01-main-menu')
    tap(336,64,w,h); _,_,routes=snap('02-route-selection'); assert routes!=home
    tap(130,130,w,h); _,_,dialog=snap('03-russian-dialogue'); assert dialog!=routes
    tap(82,234,w,h); time.sleep(1); _,_,game=snap('04-gameplay'); assert game!=dialog
    tap(250,150,w,h,delay=.1); snap('05-jump')
    tap(444,23,w,h); _,_,paused=snap('06-pause'); assert paused!=game
    tap(240,154,w,h); snap('07-resume')
    launch(); snap('08-relaunch')
    tap(396,159,w,h); _,_,settings=snap('09-settings'); assert settings!=home
    tap(239,224,w,h,delay=1); _,_,update_panel=snap('10-update-panel')
    assert update_panel!=settings, 'Update panel did not open'
    tap(240,137,w,h,delay=8); _,_,updated=snap('11-update-check')
    assert updated!=update_panel, 'Native update check did not visibly respond'
    focused(); print('Real signed APK installed and exercised; inspect recorded UI frames.',flush=True)

if __name__=='__main__':
    try:
        main()
    finally:
        log=adb('logcat','-d','-v','threadtime',timeout=90).decode(errors='replace');(OUT/'logcat.txt').write_text(log)
        if re.search(r'FATAL EXCEPTION[\s\S]{0,350}?Process: com\.example\.mailroad',log): raise AssertionError('Crash in Mail Road app')
