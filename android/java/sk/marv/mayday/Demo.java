package sk.marv.mayday;

/** Demo na 30 dní a licencia, rovnaké pravidlá ako kod/demo.py. Bez Androidu, aby sa dalo skúšať na počítači. Dni sú od 1. 1. 2026. */
final class Demo {
    static final int DEMO = 30, UPOZORNI = 7, PRIPOMEN = 14, VYDANE = 365;      // 1. 1. 2027, skôr appka nebola: starší dátum znamená zle nastavené hodiny a nezapisuje sa
    static boolean zapis(int[] z) { return z[1] >= VYDANE; }
    /** uloží sa iba platný kľúč, ktorý platí dlhšie než doterajší */
    static boolean vymen(Licencia.Stav stary, int doStary, Licencia.Stav novy, int doNovy) { return novy == Licencia.Stav.plati && !(stary == Licencia.Stav.plati && doStary >= doNovy); }
    enum Co { PLATI, DEMO, DEMO_KONIEC, SKONCILA }
    final Co co; final int dni, doDna; final boolean smie, upozorni;
    private Demo(Co c, int n, int d, boolean u) { co = c; dni = n; doDna = d; smie = c == Co.PLATI || c == Co.DEMO; upozorni = u || !smie; }

    /** {prvý deň, posledný videný deň}. zac, posl = uložené alebo -1. Demo beží od prvého spustenia, ako hovorí licencia. Vrátené hodiny ho nepredĺžia; odinštalovanie a vymazanie údajov appky áno, mimo nich si appka bez ďalšieho povolenia nič uložiť nevie. */
    static int[] zaznam(int zac, int posl, int aktualizovane, int dnes) { int p = Math.max(dnes, Math.max(posl, aktualizovane)); return new int[]{zac >= 0 ? Math.min(zac, p) : p, p}; }
    static Demo stav(int[] z, Licencia.Stav l, int doDna, int dnes) {
        if (l == Licencia.Stav.plati) return new Demo(Co.PLATI, doDna - dnes + 1, doDna, doDna - dnes < PRIPOMEN);
        int n = Math.max(0, DEMO - (z[1] - z[0])); if (n > 0) return new Demo(Co.DEMO, n, z[0] + DEMO - 1, n <= UPOZORNI);
        return l == Licencia.Stav.skoncila ? new Demo(Co.SKONCILA, 0, doDna, true) : new Demo(Co.DEMO_KONIEC, 0, -1, true);
    }
    /** 64 B zo súboru verejny.hex, alebo null: kľúče sa ešte nevydávajú */
    static byte[] verejny(String h) {
        if (h == null || !h.trim().matches("([0-9a-fA-F]{128}){1,2}")) return null; h = h.trim(); byte[] b = new byte[h.length() / 2]; for (int i = 0; i < b.length; i++) b[i] = (byte) Integer.parseInt(h.substring(2 * i, 2 * i + 2), 16); return b;
    }
}
