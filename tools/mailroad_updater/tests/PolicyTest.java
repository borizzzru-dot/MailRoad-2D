package com.example.mailroad.update;
import org.json.*;
import java.net.URI;
public final class PolicyTest {
    private static final String APK_SHA="a".repeat(64), META_SHA="b".repeat(64);
    interface Check { void run() throws Exception; }
    private static int count;
    private static void test(String name,Check c) throws Exception {
        c.run(); count++; System.out.println("PASS "+name);
    }
    private static void reject(String name,Check c) throws Exception {
        boolean failed=false;
        try { c.run(); } catch(JSONException e){failed=true;}
        if(!failed) throw new AssertionError("expected rejection "+name);
        count++; System.out.println("PASS reject "+name);
    }
    private static void assertTrue(boolean x) { if(!x) throw new AssertionError(); }
    private static JSONObject asset(String ext,long size,String sha) {
        String name="MailRoad-v15.0."+ext;
        return new JSONObject().put("name",name).put("state","uploaded")
            .put("browser_download_url","https://github.com/borizzzru-dot/MailRoad-2D/releases/download/v15.0/"+name)
            .put("size",size).put("digest","sha256:"+sha);
    }
    private static JSONObject release(){ return new JSONObject()
        .put("draft",false).put("prerelease",false).put("tag_name","v15.0")
        .put("assets",new JSONArray().put(asset("apk",999999,APK_SHA)).put(asset("json",456,META_SHA))); }
    private static JSONObject meta(){ return new JSONObject().put("schema",1).put("packageName",UpdatePolicy.PACKAGE)
        .put("tag","v15.0").put("versionName","15.0").put("versionCode",15).put("size",999999)
        .put("apk","MailRoad-v15.0.apk").put("signerSha256",UpdatePolicy.PIN).put("sha256",APK_SHA); }
    private static JSONObject apk(JSONObject r){ return r.getJSONArray("assets").getJSONObject(0); }
    public static void main(String[] args)throws Exception {
        final UpdatePolicy.Release r=UpdatePolicy.parseRelease(release(),14);
        test("new stable release and metadata",()->{assertTrue(r.code==15&&r.version.equals("15.0"));assertTrue(UpdatePolicy.parseMetadata(meta(),r).sha256.equals(APK_SHA));});
        test("already current",()->assertTrue(UpdatePolicy.parseRelease(release(),15)==null));
        test("older release refused as update",()->assertTrue(UpdatePolicy.parseRelease(release(),16)==null));
        reject("draft",()->UpdatePolicy.parseRelease(release().put("draft",true),14));
        reject("prerelease",()->UpdatePolicy.parseRelease(release().put("prerelease",true),14));
        reject("string boolean",()->UpdatePolicy.parseRelease(release().put("draft","false"),14));
        reject("arbitrary tag",()->UpdatePolicy.parseRelease(release().put("tag_name","latest"),14));
        reject("tag traversal",()->UpdatePolicy.parseRelease(release().put("tag_name","v15.0/../../x"),14));
        reject("duplicate asset",()->{JSONObject j=release();j.getJSONArray("assets").put(asset("apk",999999,APK_SHA));UpdatePolicy.parseRelease(j,14);});
        reject("missing APK",()->UpdatePolicy.parseRelease(release().put("assets",new JSONArray().put(asset("json",456,META_SHA))),14));
        reject("missing metadata",()->UpdatePolicy.parseRelease(release().put("assets",new JSONArray().put(asset("apk",999999,APK_SHA))),14));
        reject("unknown URL",()->{JSONObject j=release();apk(j).put("browser_download_url","https://evil.example/update.apk");UpdatePolicy.parseRelease(j,14);});
        reject("HTTP URL",()->{JSONObject j=release();apk(j).put("browser_download_url",apk(j).getString("browser_download_url").replace("https:","http:"));UpdatePolicy.parseRelease(j,14);});
        reject("digest absent",()->{JSONObject j=release();apk(j).remove("digest");UpdatePolicy.parseRelease(j,14);});
        reject("digest invalid",()->{JSONObject j=release();apk(j).put("digest","sha256:foo");UpdatePolicy.parseRelease(j,14);});
        reject("APK too large",()->{JSONObject j=release();apk(j).put("size",UpdatePolicy.MAX_APK_BYTES+1);UpdatePolicy.parseRelease(j,14);});
        reject("empty APK",()->{JSONObject j=release();apk(j).put("size",0);UpdatePolicy.parseRelease(j,14);});
        reject("fractional number",()->{JSONObject j=release();apk(j).put("size",2.5);UpdatePolicy.parseRelease(j,14);});
        reject("asset not uploaded",()->{JSONObject j=release();apk(j).put("state","new");UpdatePolicy.parseRelease(j,14);});
        reject("wrong schema",()->UpdatePolicy.parseMetadata(meta().put("schema",2),r));
        reject("wrong package",()->UpdatePolicy.parseMetadata(meta().put("packageName","other.app"),r));
        reject("wrong tag",()->UpdatePolicy.parseMetadata(meta().put("tag","v16.0"),r));
        reject("wrong versionName",()->UpdatePolicy.parseMetadata(meta().put("versionName","16.0"),r));
        reject("wrong code",()->UpdatePolicy.parseMetadata(meta().put("versionCode",14),r));
        reject("numeric string code",()->UpdatePolicy.parseMetadata(meta().put("versionCode","15"),r));
        reject("wrong size",()->UpdatePolicy.parseMetadata(meta().put("size",1),r));
        reject("wrong APK name",()->UpdatePolicy.parseMetadata(meta().put("apk","../test.apk"),r));
        reject("wrong digest",()->UpdatePolicy.parseMetadata(meta().put("sha256",META_SHA),r));
        reject("wrong signing pin",()->UpdatePolicy.parseMetadata(meta().put("signerSha256",META_SHA),r));
        test("GitHub release CDN",()->assertTrue(UpdatePolicy.allowedAssetRedirect(new URI("https://release-assets.githubusercontent.com/github-production-release-asset/x?token=y"))));
        test("GitHub objects CDN",()->assertTrue(UpdatePolicy.allowedAssetRedirect(new URI("https://objects.githubusercontent.com/path"))));
        test("reject insecure redirects",()->{
            for(String u : new String[]{"http://release-assets.githubusercontent.com/x","https://release-assets.githubusercontent.com.evil.test/x","https://evil.test/x","https://release-assets.githubusercontent.com:8443/x","https://attacker@release-assets.githubusercontent.com/x","https://release-assets.githubusercontent.com/x#frag","//release-assets.githubusercontent.com/x"}) {
                assertTrue(!UpdatePolicy.allowedAssetRedirect(new URI(u)));
            }
        });
        System.out.println("PASS "+count+" policy tests");
    }
}
