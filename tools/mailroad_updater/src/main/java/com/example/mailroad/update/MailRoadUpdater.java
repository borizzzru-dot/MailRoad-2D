package com.example.mailroad.update;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.ComponentName;
import android.content.pm.ApplicationInfo;
import android.content.pm.ResolveInfo;
import android.content.pm.SigningInfo;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONObject;
import org.json.JSONException;
import javax.net.ssl.HttpsURLConnection;
import java.net.URL;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.io.*;
import java.security.MessageDigest;
import java.util.concurrent.Executors;
import java.util.concurrent.ExecutorService;

public final class MailRoadUpdater extends GodotPlugin {
    private final ExecutorService executor=Executors.newSingleThreadExecutor();
    private final Object lock=new Object();
    private volatile boolean cancelled=false;
    private volatile HttpsURLConnection activeConnection=null;
    private static final class UpdateFailure extends IOException {
        UpdateFailure(String russian) { super(russian); }
    }
    // These fields are private and mutated under lock. No raw remote URL or file is
    // ever accepted from GDScript; all input is derived from the pinned release.
    private String phase="idle",message="Нажмите «Проверить», чтобы узнать об обновлении.";
    private int progress=0;
    private UpdatePolicy.Candidate candidate=null;
    private boolean busy=false;

    public MailRoadUpdater(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "MailRoadUpdater"; }

    private void state(String p,String m,int value) {
        synchronized(lock) { phase=p; message=m; progress=value; }
    }
    @UsedByGodot
    public String getUpdateState() {
        synchronized(lock) {
            JSONObject result=new JSONObject();
            try {
                result.put("phase",phase);
                result.put("message",message);
                result.put("progress",progress);
                result.put("busy",busy);
                result.put("version",candidate==null?"":candidate.release.version);
            } catch(JSONException impossible) {}
            return result.toString();
        }
    }
    interface Work { void run() throws Exception; }
    private void start(String p,String m,Work w) {
        synchronized(lock) {
            if(busy) return;
            busy=true; cancelled=false; state(p,m,0);
            executor.execute(() -> {
                try { w.run(); }
                catch(Exception e) {
                    if(cancelled) {
                        erasePartial();
                        state("idle","Проверка или скачивание отменены.",0);
                    } else {
                        try { eraseCache(ctx()); } catch(Exception ignored) {}
                        synchronized(lock) { candidate=null; }
                        state("error",e instanceof UpdateFailure?e.getMessage():"Не удалось проверить или скачать обновление. Проверьте интернет и попробуйте снова.",0);
                    }
                } finally { synchronized(lock) { busy=false; } }
            });
        }
    }
    private Context ctx() throws IOException {
        Activity a=getActivity();
        if(a==null) throw new IOException("no activity");
        return a.getApplicationContext();
    }
    private void checkCancelled() throws IOException {
        if(cancelled || Thread.currentThread().isInterrupted()) throw new IOException("cancelled");
    }
    private File partial(Context c) { return new File(UpdateFileProvider.folder(c),"package.part"); }
    private void erasePartial() {
        try { partial(ctx()).delete(); } catch(Exception ignored){}
    }
    private void eraseCache(Context c) {
        partial(c).delete();
        UpdateFileProvider.apk(c).delete();
    }

    private static String hex(byte[] a) {
        StringBuilder result=new StringBuilder(a.length*2);
        for(byte b:a) result.append(String.format(java.util.Locale.ROOT,"%02x",b&255));
        return result.toString();
    }
    private static String sha(byte[] data) throws Exception { return hex(MessageDigest.getInstance("SHA-256").digest(data)); }
    private static long version(PackageInfo p) {
        return Build.VERSION.SDK_INT>=28?p.getLongVersionCode():p.versionCode;
    }
    private static int sigFlags() {
        return Build.VERSION.SDK_INT>=28?PackageManager.GET_SIGNING_CERTIFICATES:PackageManager.GET_SIGNATURES;
    }
    private static String singleSigner(Signature[] s) throws Exception {
        if(s==null || s.length!=1) throw new IOException("unexpected signer set");
        return sha(s[0].toByteArray());
    }
    private static String signer(PackageInfo p) throws Exception {
        if(p==null) throw new IOException("invalid package");
        Signature[] s=Build.VERSION.SDK_INT>=28?(p.signingInfo==null?null:p.signingInfo.getApkContentsSigners()):p.signatures;
        return singleSigner(s);
    }
    private PackageInfo installed(Context c) throws Exception {
        if(!UpdatePolicy.PACKAGE.equals(c.getPackageName())) throw new IOException("unexpected app id");
        return c.getPackageManager().getPackageInfo(c.getPackageName(),sigFlags());
    }
    private PackageInfo pinnedInstalled(Context c) throws Exception {
        PackageInfo p=installed(c);
        if(!UpdatePolicy.PIN.equals(signer(p))) throw new UpdateFailure("Эта сборка подписана другим ключом. Используйте официальный APK Mail Road.");
        return p;
    }

    private HttpsURLConnection connect(String requested,boolean allowAssetRedirect) throws Exception {
        URL current=new URL(requested);
        if(!"https".equals(current.getProtocol())) throw new IOException("require https");
        for(int n=0;n<4;n++) {
            checkCancelled();
            HttpsURLConnection c=(HttpsURLConnection) current.openConnection();
            c.setInstanceFollowRedirects(false);
            c.setConnectTimeout(15000);
            c.setReadTimeout(20000);
            c.setRequestProperty("User-Agent","MailRoad-Android-Update/1");
            c.setRequestProperty("Accept",allowAssetRedirect?"application/octet-stream":"application/vnd.github+json");
            c.setRequestProperty("Accept-Encoding","identity");
            if(!allowAssetRedirect) c.setRequestProperty("X-GitHub-Api-Version","2022-11-28");
            activeConnection=c;
            int status;
            try { status=c.getResponseCode(); }
            catch(IOException e) { c.disconnect(); activeConnection=null; throw e; }
            if(status==200) return c;
            if(allowAssetRedirect && (status==301 || status==302 || status==303 || status==307 || status==308)) {
                String loc=c.getHeaderField("Location"); c.disconnect(); activeConnection=null;
                if(loc==null) throw new IOException("missing redirect");
                URI redirect=new URI(loc);
                if(!UpdatePolicy.allowedAssetRedirect(redirect)) throw new IOException("redirect refused");
                current=redirect.toURL();
                continue;
            }
            c.disconnect(); activeConnection=null;
            if(!allowAssetRedirect && status==404) return null;
            throw new IOException("unexpected response");
        }
        throw new IOException("redirect limit");
    }
    private byte[] bytes(String uri,int limit,boolean asset) throws Exception {
        HttpsURLConnection c=connect(uri,asset);
        if(c==null) return null;
        try (InputStream in=new BufferedInputStream(c.getInputStream());
             ByteArrayOutputStream out=new ByteArrayOutputStream()) {
            byte[] buf=new byte[8192]; int n;
            while((n=in.read(buf))!=-1) {
                checkCancelled();
                if(out.size()+n>limit) throw new IOException("response too large");
                out.write(buf,0,n);
            }
            checkCancelled(); return out.toByteArray();
        } finally { c.disconnect(); activeConnection=null; }
    }

    @UsedByGodot
    public void checkForUpdate() {
        synchronized(lock) {
            if(busy) return;
            candidate=null;
            start("checking","Проверяем последнюю версию…",()-> {
                Context c=ctx();
                eraseCache(c);
                PackageInfo p=pinnedInstalled(c);
                byte[] body=bytes(UpdatePolicy.API,UpdatePolicy.MAX_RELEASE_BYTES,false);
                if(body==null) { state("current","Пока нет опубликованных обновлений.",0); return; }
                UpdatePolicy.Release r=UpdatePolicy.parseRelease(new JSONObject(new String(body,StandardCharsets.UTF_8)),version(p));
                if(r==null) { state("current","У вас установлена последняя версия игры.",0); return; }
                byte[] meta=bytes(r.meta.url,UpdatePolicy.MAX_METADATA_BYTES,true);
                if(meta==null||meta.length!=r.meta.size||!sha(meta).equals(r.meta.digest))
                    throw new IOException("metadata checksum");
                UpdatePolicy.Candidate verified=UpdatePolicy.parseMetadata(new JSONObject(new String(meta,StandardCharsets.UTF_8)),r);
                checkCancelled();
                synchronized(lock) { candidate=verified; state("available","Доступна версия "+r.version+". Нажмите «Скачать».",0); }
            });
        }
    }
    private void validateFile(Context c,File apk,UpdatePolicy.Candidate wanted) throws Exception {
        checkCancelled();
        if(!apk.isFile()||apk.length()!=wanted.release.apk.size) throw new IOException("size mismatch");
        MessageDigest digest=MessageDigest.getInstance("SHA-256");
        try(InputStream in=new BufferedInputStream(new FileInputStream(apk))) {
            byte[] buf=new byte[65536]; int n;
            while((n=in.read(buf))!=-1) { checkCancelled(); digest.update(buf,0,n); }
        }
        if(!wanted.sha256.equals(hex(digest.digest()))) throw new UpdateFailure("Контрольная сумма APK не совпала. Установка отменена.");
        PackageInfo old=pinnedInstalled(c);
        PackageInfo next=c.getPackageManager().getPackageArchiveInfo(apk.getAbsolutePath(),sigFlags());
        if(next==null || !UpdatePolicy.PACKAGE.equals(next.packageName) ||
           version(next)!=wanted.release.code || version(next)<=version(old) ||
           !wanted.release.version.equals(next.versionName) ||
           !UpdatePolicy.PIN.equals(signer(next)) || !signer(old).equals(signer(next)))
            throw new UpdateFailure("APK не соответствует версии или подписи Mail Road. Установка отменена.");
        // API 36 adds explicit platform APK signing verification with a minimum scheme.
        if(Build.VERSION.SDK_INT>=36) {
            SigningInfo verified=PackageManager.getVerifiedSigningInfo(apk.getAbsolutePath(),SigningInfo.VERSION_SIGNING_BLOCK_V2);
            if(!UpdatePolicy.PIN.equals(singleSigner(verified.getApkContentsSigners())))
                throw new UpdateFailure("Подпись APK не совпала. Установка отменена.");
        }
    }

    @UsedByGodot
    public void downloadUpdate() {
        synchronized(lock) {
            if(busy || !"available".equals(phase) || candidate==null) return;
            final UpdatePolicy.Candidate wanted=candidate;
            start("downloading","Скачиваем обновление…",()-> {
                Context c=ctx(); File dir=UpdateFileProvider.folder(c);
                if(!dir.isDirectory()&&!dir.mkdirs()) throw new IOException("cache directory");
                eraseCache(c);
                if(dir.getUsableSpace()<wanted.release.apk.size+16*1024*1024L) throw new UpdateFailure("Недостаточно свободного места для скачивания APK.");
                File tmp=partial(c), dest=UpdateFileProvider.apk(c);
                HttpsURLConnection con=connect(wanted.release.apk.url,true);
                if(con==null) throw new IOException("missing apk");
                try (InputStream in=new BufferedInputStream(con.getInputStream());
                     FileOutputStream out=new FileOutputStream(tmp)) {
                    byte[] buf=new byte[65536]; int n; long size=0;
                    while((n=in.read(buf))!=-1) {
                        checkCancelled();
                        size+=n;
                        if(size>wanted.release.apk.size) throw new IOException("size overflow");
                        out.write(buf,0,n);
                        state("downloading","Скачиваем обновление…",(int)(100*size/wanted.release.apk.size));
                    }
                    out.getFD().sync();
                    if(size!=wanted.release.apk.size) throw new IOException("truncated apk");
                } finally { con.disconnect(); activeConnection=null; }
                // PackageManager parses the actual package file. Rename into
                // its final .apk path only within our private cache before verification.
                if(!tmp.renameTo(dest)) throw new IOException("rename failed");
                boolean verified=false;
                try {
                    state("verifying","Проверяем целостность и подпись APK…",100);
                    validateFile(c,dest,wanted); checkCancelled(); verified=true;
                    state("verified","Обновление проверено. Нажмите «Установить».",100);
                } finally { if(!verified) dest.delete(); }
            });
        }
    }

    @UsedByGodot
    public void installUpdate() {
        synchronized(lock) {
            if(busy || candidate==null || !("verified".equals(phase)||"installer".equals(phase))) return;
            final UpdatePolicy.Candidate wanted=candidate;
            start("verifying","Повторно проверяем подпись APK…",()-> {
                Context c=ctx(); File dest=UpdateFileProvider.apk(c);
                validateFile(c,dest,wanted); checkCancelled();
                if(Build.VERSION.SDK_INT>=26&&!c.getPackageManager().canRequestPackageInstalls()) {
                    state("permission","Android требует разрешить установку из Mail Road. Нажмите «Разрешение Android».",100);
                    return;
                }
                Activity a=getActivity();
                if(a==null) throw new IOException("no activity");
                // Installer is a separate, system-owned confirmation screen.
                // This method never commits an installation or requests silent installs.
                a.runOnUiThread(()-> {
                    if(cancelled) { state("verified","Установка отменена. APK проверен.",100); return; }
                    try {
                        Intent intent=new Intent(Intent.ACTION_VIEW);
                        Uri uri=Uri.parse("content://"+c.getPackageName()+UpdateFileProvider.SUFFIX+UpdateFileProvider.PATH);
                        intent.setDataAndType(uri,"application/vnd.android.package-archive");
                        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                        intent.setClipData(android.content.ClipData.newRawUri("MailRoad-update",uri));
                        ResolveInfo handler=null;
                        for(ResolveInfo ri:c.getPackageManager().queryIntentActivities(intent,PackageManager.MATCH_DEFAULT_ONLY)) {
                            if(ri.activityInfo==null||ri.activityInfo.applicationInfo==null) continue;
                            int flags=ri.activityInfo.applicationInfo.flags;
                            if((flags&(ApplicationInfo.FLAG_SYSTEM|ApplicationInfo.FLAG_UPDATED_SYSTEM_APP))!=0) {
                                handler=ri; break;
                            }
                        }
                        if(handler==null) throw new IOException("system package installer unavailable");
                        intent.setComponent(new ComponentName(handler.activityInfo.packageName,handler.activityInfo.name));
                        a.startActivity(intent);
                        state("installer","Подтвердите обновление в системном окне Android.",100);
                    } catch(Exception ignored) { state("verified","Не удалось открыть установщик Android. Попробуйте снова.",100); }
                });
            });
        }
    }
    @UsedByGodot
    public void openInstallPermissionSettings() {
        synchronized(lock) {
            if(busy || !"permission".equals(phase)) return;
            if(Build.VERSION.SDK_INT<26) {
                state("verified","Нажмите «Установить».",100); return;
            }
            Activity a=getActivity();
            if(a==null) return;
            a.runOnUiThread(()-> {
                try {
                    a.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:"+a.getPackageName())));
                    state("verified","После разрешения Android нажмите «Установить» снова.",100);
                } catch(Exception ignored) { state("permission","Не удалось открыть настройки Android.",100); }
            });
        }
    }
    @Override
    public void onMainDestroy() {
        cancelled=true;
        HttpsURLConnection con=activeConnection;
        if(con!=null) con.disconnect();
        executor.shutdownNow();
        // Keep a verified APK while the system installer may still hold its URI.
        // The next explicit update check removes the private cached file.
        super.onMainDestroy();
    }

    @UsedByGodot
    public void cancelUpdate() {
        synchronized(lock) {
            if(!busy || !"downloading".equals(phase)) return;
            cancelled=true; state("cancelling","Отменяем скачивание…",progress);
            HttpsURLConnection con=activeConnection;
            if(con!=null) con.disconnect();
        }
    }
}
