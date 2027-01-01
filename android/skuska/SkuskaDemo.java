package sk.marv.mayday;

import java.nio.file.*; import java.time.LocalDate; import java.util.regex.*;

public class SkuskaDemo {
    static int n; static void ok(boolean b, String s) { if (!b) throw new AssertionError(s); n++; }
    static String v(String t, String k) { Matcher m = Pattern.compile("\"" + k + "\": \"([^\"]*)\"").matcher(t); m.find(); return m.group(1); }
    static Demo d(int zac, int posl, int ak, int dnes) { return Demo.stav(Demo.zaznam(zac, posl, ak, dnes), Licencia.Stav.neplatny, 0, dnes); }
    public static void main(String[] a) throws Exception {
        ok(d(-1, -1, 400, 400).dni == 30 && !d(-1, -1, 400, 400).upozorni, "prvý deň"); ok(d(-1, -1, 300, 400).dni == 30, "demo beží od prvého spustenia, nie od inštalácie"); ok(!d(400, 400, 400, 422).upozorni && d(400, 400, 400, 423).upozorni, "upozornenie 7 dní");
        ok(d(400, 428, 400, 429).smie && d(400, 428, 400, 429).dni == 1, "30. deň"); ok(d(400, 429, 400, 430).co == Demo.Co.DEMO_KONIEC, "31. deň"); ok(!d(400, 430, 400, 405).smie, "vrátené hodiny"); ok(d(-1, -1, 500, 400).dni == 30, "hodiny pred inštaláciou"); ok(d(900, 3, -1, 410).smie, "poškodený záznam nezhodí appku");
        ok(!Demo.zapis(Demo.zaznam(-1, -1, -400, -400)) && d(-1, -1, -400, -400).dni == 30 && Demo.zapis(Demo.zaznam(-1, -1, 365, 365)), "hodiny pred rokom 2026 sa nezapíšu"); Licencia.Stav P = Licencia.Stav.plati, N = Licencia.Stav.neplatny, S = Licencia.Stav.skoncila;
        ok(!Demo.vymen(P, 900, P, 700) && !Demo.vymen(P, 900, P, 900) && Demo.vymen(P, 700, P, 900) && Demo.vymen(S, 300, P, 900) && Demo.vymen(N, 0, P, 900) && !Demo.vymen(N, 0, S, 900), "starý kľúč nezoberie novší");
        String t = new String(Files.readAllBytes(Path.of(a[0])), "UTF-8"); byte[] p = Demo.verejny(v(t, "verejny_hex") + "\n"); String kod = v(t, "kod"), k = v(t, "kluc"); int D = (int) (LocalDate.parse(v(t, "plati_do")).toEpochDay() - 20454); int[] r = {0};
        ok(Licencia.kodZariadenia(v(t, "id_systemu")).equals(kod), "kód zariadenia");
        for (int x : new int[]{D - 14, D - 13, D, D + 1}) { Licencia.Stav s = Licencia.over(k, kod, p, x, r); Demo m = Demo.stav(new int[]{0, x}, s, r[0], x); ok(m.smie == (x <= D) && m.upozorni == (x > D - 14) && (x <= D ? m.co == Demo.Co.PLATI : m.co == Demo.Co.SKONCILA), "deň " + (x - D)); }
        ok(Licencia.over(" " + k.toLowerCase().replace('-', ' ') + "\n", kod, p, D, r) == Licencia.Stav.plati, "malé písmená"); ok(Licencia.over(k.substring(0, k.length() - 3) + "AAA", kod, p, D, r) == Licencia.Stav.neplatny, "preklep"); ok(Licencia.over("", kod, p, D, r) == Licencia.Stav.neplatny, "prázdny");
        ok(Licencia.over(k, v(t, "iny_kod"), p, D, r) == Licencia.Stav.ine_zariadenie, "iné zariadenie"); ok(Demo.verejny(null) == null && Demo.verejny("zle") == null, "bez verejného kľúča"); System.out.println("OK demo a licencia " + n);
    }
}
