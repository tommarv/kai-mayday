package sk.marv.mayday;

import java.util.*;

/** Rozhodne, či telefón vie prepísať reč sám. Bez Androidu, aby sa dalo skúšať na počítači. Iná cesta než prepis v telefóne nie je. */
final class Jazyk {
    enum Co { PREPISUJ, STIAHNI, STAHUJE_SA, NEVIE, STARY }
    final Co co; final String znacka;      // znacka: presný jazyk, ktorý telefón ponúka, napríklad sk-SK
    private Jazyk(Co c, String z) { co = c; znacka = z; }

    /** až Android 13 vie pred zapnutím mikrofónu povedať, ktoré jazyky sú v telefóne */
    static final int OD = 33;
    static Jazyk bezPrepisu(int sdk) { return new Jazyk(sdk < OD ? Co.STARY : Co.NEVIE, null); }

    static Jazyk zisti(boolean en, List<String> su, List<String> stahuju, List<String> daju) {
        String z = najdi(en, su); if (z != null) return new Jazyk(Co.PREPISUJ, z);
        z = najdi(en, stahuju); if (z != null) return new Jazyk(Co.STAHUJE_SA, z);
        z = najdi(en, daju); return new Jazyk(z != null ? Co.STIAHNI : Co.NEVIE, z);
    }
    static String chcem(boolean en) { return en ? "en-US" : "sk-SK"; }
    private static String najdi(boolean en, List<String> l) {
        String n = null; if (l == null) return null;
        for (String j : l) { if (j == null) continue; String s = j.replace('_', '-'); if (s.equalsIgnoreCase(chcem(en))) return j; if (n == null && s.toLowerCase(Locale.ROOT).split("-")[0].equals(en ? "en" : "sk")) n = j; }
        return n;
    }
}
