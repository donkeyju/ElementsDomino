import com.android.apksig.*;
import java.io.*;
import java.security.*;
import java.security.cert.X509Certificate;
import java.util.*;

// apksigner 대신 쓰는 작은 서명 도구: "sign --ks 파일 --ks-pass pass:비번 --ks-key-alias 이름 apk" / "verify apk"
public class Sign {
  public static void main(String[] a) throws Exception {
    if (a.length == 0 || a[0].equals("--version") || a[0].equals("version")) { System.out.println("0.9"); return; }
    String ks = null, pass = "android", alias = null, apk = null;
    for (int i = 1; i < a.length; i++) {
      switch (a[i]) {
        case "--ks": ks = a[++i]; break;
        case "--ks-pass": pass = a[++i].replaceFirst("^pass:", ""); break;
        case "--ks-key-alias": alias = a[++i]; break;
        case "--key-pass": i++; break;
        case "--verbose": case "-v": break;
        default: if (a[i].startsWith("--")) { if (i + 1 < a.length && !a[i+1].startsWith("--")) i++; } else apk = a[i];
      }
    }
    File f = new File(apk);
    if (a[0].equals("verify")) {
      ApkVerifier.Result r = new ApkVerifier.Builder(f).build().verify();
      System.out.println("Verifies: " + r.isVerified() + " v1=" + r.isVerifiedUsingV1Scheme() + " v2=" + r.isVerifiedUsingV2Scheme());
      for (Object e : r.getErrors()) System.out.println("ERROR: " + e);
      System.exit(r.isVerified() ? 0 : 1);
    }
    KeyStore k = KeyStore.getInstance(KeyStore.getDefaultType());
    try (FileInputStream in = new FileInputStream(ks)) { k.load(in, pass.toCharArray()); }
    if (alias == null) alias = k.aliases().nextElement();
    PrivateKey key = (PrivateKey) k.getKey(alias, pass.toCharArray());
    X509Certificate cert = (X509Certificate) k.getCertificate(alias);
    ApkSigner.SignerConfig sc = new ApkSigner.SignerConfig.Builder("CERT", key, Collections.singletonList(cert)).build();
    File tmp = new File(apk + ".signed");
    new ApkSigner.Builder(Collections.singletonList(sc)).setInputApk(f).setOutputApk(tmp)
      .setV1SigningEnabled(false).setV2SigningEnabled(true).setMinSdkVersion(24).build().sign();
    if (!tmp.renameTo(f)) throw new IOException("rename failed");
    System.out.println("Signed");
  }
}
