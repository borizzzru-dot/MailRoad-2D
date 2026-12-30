package com.example.mailroad.update;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.database.MatrixCursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.provider.OpenableColumns;
import java.io.File;
import java.io.FileNotFoundException;

/** Serves just the one pre-verified, app-private APK to the system installer.
 * It is not exported; the install intent grants transient read access. */
public final class UpdateFileProvider extends ContentProvider {
    static final String SUFFIX = ".mailroad.update";
    static final String PATH = "/package.apk";
    static File folder(android.content.Context ctx) { return new File(ctx.getCacheDir(),"mailroad-update"); }
    static File apk(android.content.Context ctx) { return new File(folder(ctx),"package.apk"); }

    private File checked(Uri uri) throws FileNotFoundException {
        if (getContext()==null || !"content".equals(uri.getScheme()) ||
            !(getContext().getPackageName()+SUFFIX).equals(uri.getAuthority()) ||
            !PATH.equals(uri.getPath()) || uri.getQuery()!=null || uri.getFragment()!=null)
            throw new FileNotFoundException("unknown URI");
        File f=apk(getContext());
        if (!f.isFile()) throw new FileNotFoundException("missing file");
        return f;
    }
    @Override public boolean onCreate() { return true; }
    @Override public String getType(Uri uri) {
        try { checked(uri); return "application/vnd.android.package-archive"; }
        catch(FileNotFoundException e) { return null; }
    }
    @Override public ParcelFileDescriptor openFile(Uri uri,String mode) throws FileNotFoundException {
        if (!"r".equals(mode)) throw new FileNotFoundException("read only");
        return ParcelFileDescriptor.open(checked(uri), ParcelFileDescriptor.MODE_READ_ONLY);
    }
    @Override public Cursor query(Uri uri,String[] projection,String selection,String[] selectionArgs,String sortOrder) {
        if (projection==null) projection=new String[]{OpenableColumns.DISPLAY_NAME,OpenableColumns.SIZE};
        MatrixCursor cursor=new MatrixCursor(projection);
        try {
            File file=checked(uri);
            Object[] row=new Object[projection.length];
            for(int i=0;i<projection.length;i++) {
                if(OpenableColumns.DISPLAY_NAME.equals(projection[i])) row[i]="MailRoad-update.apk";
                if(OpenableColumns.SIZE.equals(projection[i])) row[i]=file.length();
            }
            cursor.addRow(row);
        } catch(FileNotFoundException ignored) {}
        return cursor;
    }
    @Override public Uri insert(Uri uri, ContentValues values) { throw new UnsupportedOperationException("read only"); }
    @Override public int delete(Uri uri, String selection,String[] args) { throw new UnsupportedOperationException("read only"); }
    @Override public int update(Uri uri, ContentValues values,String selection,String[] args) { throw new UnsupportedOperationException("read only"); }
}
