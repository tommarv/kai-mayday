package sk.marv.mayday;

import java.math.BigInteger; import java.nio.charset.StandardCharsets; import java.security.*; import java.security.spec.X509EncodedKeySpec; import java.util.*;

/** Overenie licenčného kľúča bez internetu. Formát a pravidlá: licencia.py. */
final class Licencia {
    enum Stav { plati, skoncila, ine_zariadenie, neplatny }
    private static final String A = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
    private static String cisty(String s) { return s.replaceAll("[\\s\\-–—]", "").toUpperCase(Locale.ROOT); }
    static byte[] z32(String s) {
        s = cisty(s); byte[] v = new byte[s.length() * 5 / 8]; int n = 0, b = 0, i = 0;
        for (char c : s.toCharArray()) { int h = A.indexOf(c); if (h < 0) return null; n = (n << 5 | h) & 0xFFFF; b += 5; if (b >= 8) { b -= 8; v[i++] = (byte) (n >> b); } }
        return b < 5 && (n & ((1 << b) - 1)) == 0 ? v : null;
    }
    static String b32(byte[] d) { StringBuilder s = new StringBuilder(); int n = 0, b = 0; for (byte x : d) { n = (n << 8 | x & 255) & 0xFFFF; b += 8; while (b >= 5) { b -= 5; s.append(A.charAt(n >> b & 31)); } } if (b > 0) s.append(A.charAt(n << (5 - b) & 31)); return s.toString(); }
    private static byte[] sha(byte[] d) throws GeneralSecurityException { return MessageDigest.getInstance("SHA-256").digest(d); }
    static String kodZariadenia(String id) throws GeneralSecurityException {
        byte[] h = Arrays.copyOf(sha(("KAI Mayday zariadenie 1|" + id.trim().toLowerCase(Locale.ROOT)).getBytes(StandardCharsets.UTF_8)), 10), k = Arrays.copyOf(h, 11); k[10] = sha(h)[0]; return b32(k).replaceAll("(.{6})(?=.)", "$1-");
    }
    private static byte[] der(byte[] d, int i) { return new BigInteger(1, Arrays.copyOfRange(d, i, i + 32)).toByteArray(); }
    /** Kúpený kľúč KAI-XXXXX-XXXXX-XXXXX-XXXXX bez pomlčiek, inak null. Sám nič neodomkne: stránka marvtechnologies.sk ho priradí k zariadeniu a vráti licenciu KAI1-… */
    static String kupeny(String k) { k = cisty(k); return k.matches("KAI[A-Z2-7]{20}") ? k : null; }
    /** verejny = 64 B autora, za nimi môže byť 64 B kľúča webu. dnes a výsledok[0] = dni od 1. 1. 2026 (java.time.LocalDate.now().toEpochDay() - 20454) */
    static Stav over(String kluc, String kod, byte[] verejny, long dnes, int[] vysledok) {
        try {
            String k = cisty(kluc); byte[] b, z = z32(kod); if (k.length() > 200 || !k.startsWith("KAI1") || (b = z32(k.substring(4))) == null || b.length != 81 || b[0] != 1) return Stav.neplatny;
            if (z == null || z.length != 11 || sha(Arrays.copyOf(z, 10))[0] != z[10]) return Stav.neplatny;
            byte[] x = new BigInteger("3059301306072a8648ce3d020106082a8648ce3d030107034200", 16).toByteArray(), p = Arrays.copyOf(x, 91); p[26] = 4; 
            byte[] r = der(b, 17), s = der(b, 49), q = new byte[6 + r.length + s.length]; q[0] = 48; q[1] = (byte) (q.length - 2); q[2] = 2; q[3] = (byte) r.length; System.arraycopy(r, 0, q, 4, r.length); q[4 + r.length] = 2; q[5 + r.length] = (byte) s.length; System.arraycopy(s, 0, q, 6 + r.length, s.length);
            boolean sedi = false; for (int i = 0; i < verejny.length && !sedi; i += 64) { System.arraycopy(verejny, i, p, 27, 64); Signature g = Signature.getInstance("SHA256withECDSA"); g.initVerify(KeyFactory.getInstance("EC").generatePublic(new X509EncodedKeySpec(p))); g.update(b, 0, 17); sedi = g.verify(q); } if (!sedi) return Stav.neplatny;
            vysledok[0] = (b[1] & 255) << 8 | b[2] & 255; return !Arrays.equals(Arrays.copyOfRange(b, 3, 13), Arrays.copyOf(z, 10)) ? Stav.ine_zariadenie : dnes <= vysledok[0] ? Stav.plati : Stav.skoncila;
        } catch (GeneralSecurityException | RuntimeException e) { return Stav.neplatny; }
    }
}
