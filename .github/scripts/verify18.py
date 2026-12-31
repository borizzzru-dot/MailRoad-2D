"""Run only on a disposable CI emulator. Screenshots show real rendered UI."""
import pathlib, re, struct, subprocess, sys, time, xml.etree.ElementTree as ET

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
    time.sleep(12)
    focused()


def current_install_time():
    info=shell('dumpsys','package',PKG)
    match=re.search(r'firstInstallTime=(.+)',info)
    assert match,'Missing install time'
    return match.group(1).strip(),info


def upgrade_from_v17(w,h,previous,new):
    # Only use a dedicated emulator; this test must never uninstall a user's app.
    assert shell('getprop','ro.kernel.qemu').strip()=='1'
    adb('uninstall',PKG,timeout=120)
    adb('install',previous,timeout=120)
    launch()
    first,info=current_install_time(); assert 'versionCode=17' in info
    snap('12-baseline-v17')
    tap(396,159,w,h)
    tap(405,76,w,h)
    tap(130,178,w,h)
    snap('13-baseline-v17-settings')
    # Real package manager upgrade over the old app with its untouched data.
    adb('install','-r',new,timeout=120)
    second,info=current_install_time()
    assert 'versionCode=18' in info and second==first, 'Version upgrade did not preserve original install'
    launch(); snap('14-upgrade-v18-home')
    tap(396,159,w,h); snap('15-upgrade-v18-settings')
    focused()
    print('Real package upgrade v17 to v18, firstInstallTime preserved; inspect settings snapshots.',flush=True)


def main():
    assert shell('getprop','ro.kernel.qemu').strip()=='1','Only a disposable emulator is supported'
    adb('install','-r',sys.argv[1],timeout=120)
    shell('pm','clear',PKG); adb('logcat','-c')
    # Android's first-use immersive-mode education bubble sits over the canvas.
    # This is only a disposable emulator preference, not a permission or security change.
    shell('settings','put','secure','immersive_mode_confirmations','confirmed')
    launch()
    # If the OS still shows its educational popup, dismiss the visible Got it button.
    try:
        shell('uiautomator','dump','/sdcard/mailroad-ui.xml')
        root=ET.fromstring(shell('cat','/sdcard/mailroad-ui.xml'))
        for node in root.iter('node'):
            if node.get('text','').lower()=='got it':
                x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds','')))
                shell('input','tap',(x1+x2)//2,(y1+y2)//2)
                time.sleep(2)
                break
    except (ET.ParseError, subprocess.SubprocessError, ValueError):
        pass
    w,h,home=snap('01-main-menu')
    tap(52,220,w,h,delay=.12); _,_,bark=snap('01-dog'); assert bark!=home
    tap(326,198,w,h); _,_,skins=snap('01-skins'); assert skins!=home
    tap(391,68,w,h); _,_,pets=snap('01-pets'); assert pets!=skins
    tap(310,150,w,h); _,_,preview=snap('01-shiba'); assert preview!=pets
    tap(54,32,w,h); snap('01-home-return')
    tap(106,128,w,h,delay=.15); _,_,reaction=snap('01b-sakura-hat'); assert reaction!=home
    time.sleep(4.5)
    tap(110,147,w,h,delay=.15); snap('01c-sakura-face')
    tap(336,64,w,h); _,_,routes=snap('02-route-selection'); assert routes!=home
    tap(413,28,w,h); _,_,city=snap('02a-city-scheme'); assert city!=routes
    tap(57,35,w,h); _,_,routes_again=snap('02a-city-return'); assert routes_again!=city
    tap(239,241,w,h); _,_,new_districts=snap('02b-new-districts'); assert new_districts!=routes
    tap(388,241,w,h); _,_,russian_cities=snap('02b-russian-cities'); assert russian_cities!=new_districts
    tap(130,241,w,h); _,_,first_districts=snap('02c-first-districts'); assert first_districts!=new_districts
    tap(130,120,w,h); _,_,dialog=snap('03-russian-dialogue'); assert dialog!=routes
    tap(82,234,w,h); time.sleep(1); _,_,game=snap('04-gameplay'); assert game!=dialog
    tap(250,150,w,h,delay=.1); snap('05-jump')
    time.sleep(.8)
    # Actual Android input holds the lower-left crouch control; capture while held.
    scale=min(w/480,h/270); cx=round((w-480*scale)/2+28*scale); cy=round((h-270*scale)/2+252*scale)
    hold=subprocess.Popen(['adb','-e','shell','input','swipe',str(cx),str(cy),str(cx),str(cy),'1600'], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    time.sleep(.45); snap('05b-crouch-held'); hold.communicate(timeout=7); assert hold.returncode==0
    time.sleep(.35); snap('05c-crouch-release')
    tap(444,23,w,h); _,_,paused=snap('06-pause'); assert paused!=game
    tap(240,154,w,h); snap('07-resume')
    launch(); snap('08-relaunch')
    tap(396,159,w,h); _,_,settings=snap('09-settings'); assert settings!=home
    tap(190,148,w,h); snap('09a-music-muted')
    tap(260,148,w,h); snap('09aa-music-adjusted')
    tap(407,28,w,h); _,_,notices=snap('09b-voice-notices'); assert notices!=settings
    tap(57,35,w,h); _,_,settings_return=snap('09c-settings-return'); assert settings_return!=notices
    tap(239,224,w,h,delay=1); _,_,update_panel=snap('10-update-panel')
    assert update_panel!=settings, 'Update panel did not open'
    tap(240,137,w,h,delay=8); _,_,updated=snap('11-update-check')
    assert updated!=update_panel, 'Native update check did not visibly respond'
    focused(); print('Real signed APK installed and exercised; inspect recorded UI frames.',flush=True)
    if len(sys.argv)>2: upgrade_from_v17(w,h,sys.argv[2],sys.argv[1])

if __name__=='__main__':
    try:
        main()
    finally:
        log=adb('logcat','-d','-v','threadtime',timeout=90).decode(errors='replace');(OUT/'logcat.txt').write_text(log)
        if re.search(r'FATAL EXCEPTION[\s\S]{0,350}?Process: com\.example\.mailroad',log): raise AssertionError('Crash in Mail Road app')
