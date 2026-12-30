package com.example.mailroad.update;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;
import java.net.URI;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Pure policy: reject malformed, ambiguous or unrelated releases before any APK I/O. */
public final class UpdatePolicy {
    public static final String PACKAGE = "com.example.mailroad";
    public static final String PIN = "6e925fc6a2a2ffe8c18d6902eeb49fe9fece017ac239442ec4604aef858d6036";
    public static final String API = "https://api.github.com/repos/borizzzru-dot/MailRoad-2D/releases/latest";
    private static final String DOWNLOAD = "https://github.com/borizzzru-dot/MailRoad-2D/releases/download/";
    public static final long MAX_APK_BYTES = 512L * 1024 * 1024;
    public static final int MAX_RELEASE_BYTES = 1024 * 1024;
    public static final int MAX_METADATA_BYTES = 65536;
    private static final Pattern TAG = Pattern.compile("^v([1-9][0-9]{0,5})\\.0$");
    private static final Pattern SHA = Pattern.compile("^[a-f0-9]{64}$");
    private UpdatePolicy() {}

    public static final class Asset {
        public final String name, url, digest;
        public final long size;
        Asset(String name, String url, String digest, long size) {
            this.name = name; this.url = url; this.digest = digest; this.size = size;
        }
    }
    public static final class Release {
        public final String tag, version;
        public final long code;
        public final Asset apk, meta;
        Release(String tag, long code, Asset apk, Asset meta) {
            this.tag=tag; this.code=code; this.version=tag.substring(1); this.apk=apk; this.meta=meta;
        }
    }
    public static final class Candidate {
        public final Release release;
        public final String sha256;
        Candidate(Release release, String sha256) {
            this.release=release; this.sha256=sha256;
        }
    }

    public static void require(boolean b) throws JSONException {
        if (!b) throw new JSONException("metadata rejected");
    }
    private static String string(JSONObject j,String key) throws JSONException {
        Object value=j.get(key); require(value instanceof String); return (String)value;
    }
    private static long number(JSONObject j,String key) throws JSONException {
        Object v=j.get(key);
        require(v instanceof Integer || v instanceof Long);
        return ((Number)v).longValue();
    }
    private static boolean bool(JSONObject j,String key) throws JSONException {
        Object v=j.get(key); require(v instanceof Boolean); return (Boolean)v;
    }
    public static long code(String tag) throws JSONException {
        Matcher match=TAG.matcher(tag); require(match.matches()); return Long.parseLong(match.group(1));
    }
    public static boolean isSha(String s) { return s != null && SHA.matcher(s).matches(); }
    private static Asset asset(JSONObject a,String tag,String name,long limit) throws JSONException {
        require(string(a,"name").equals(name));
        require(string(a,"state").equals("uploaded"));
        String url=string(a,"browser_download_url");
        require(url.equals(DOWNLOAD+tag+"/"+name));
        long size=number(a,"size"); require(size>0 && size<=limit);
        String digest=string(a,"digest");
        require(digest.startsWith("sha256:") && isSha(digest.substring(7)));
        return new Asset(name,url,digest.substring(7),size);
    }

    /** null means the newest valid stable release is not newer. */
    public static Release parseRelease(JSONObject j,long installedCode) throws JSONException {
        require(!bool(j,"draft") && !bool(j,"prerelease"));
        String tag=string(j,"tag_name");
        long code=code(tag);
        if (code<=installedCode) return null;
        String base="MailRoad-"+tag;
        JSONArray as=j.getJSONArray("assets");
        require(as.length()<=128);
        Asset apk=null,meta=null;
        for (int i=0;i<as.length();i++) {
            JSONObject a=as.getJSONObject(i);
            String name=string(a,"name");
            if (name.equals(base+".apk")) {
                require(apk==null); apk=asset(a,tag,name,MAX_APK_BYTES);
            } else if (name.equals(base+".json")) {
                require(meta==null); meta=asset(a,tag,name,MAX_METADATA_BYTES);
            }
        }
        require(apk!=null && meta!=null);
        return new Release(tag,code,apk,meta);
    }

    public static Candidate parseMetadata(JSONObject j,Release r) throws JSONException {
        require(number(j,"schema")==1);
        require(string(j,"packageName").equals(PACKAGE));
        require(string(j,"tag").equals(r.tag));
        require(string(j,"versionName").equals(r.version));
        require(number(j,"versionCode")==r.code);
        require(string(j,"apk").equals(r.apk.name));
        require(number(j,"size")==r.apk.size);
        require(string(j,"signerSha256").equals(PIN));
        String sha=string(j,"sha256");
        require(isSha(sha)&&sha.equals(r.apk.digest));
        return new Candidate(r,sha);
    }

    /** Only a redirect away from a known GitHub release asset to GitHub's signed
     * asset CDN is accepted. HTTPS only; no ports, credentials or fragments. */
    public static boolean allowedAssetRedirect(URI u) {
        if (u==null || !"https".equalsIgnoreCase(u.getScheme()) || u.getUserInfo()!=null ||
            u.getPort()!=-1 || u.getFragment()!=null || u.getHost()==null) return false;
        String host=u.getHost().toLowerCase(java.util.Locale.ROOT);
        return host.equals("release-assets.githubusercontent.com") || host.equals("objects.githubusercontent.com");
    }
}
