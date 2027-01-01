package sk.marv.mayday;

import java.text.Normalizer;
import java.util.*;

/** Pravidlá pre „Mayday“ a „koniec“, rovnaké ako v kod/mayday.py a kod/jazyky. Bez Androidu, dajú sa skúšať samostatne. */
final class Slova {
    static final Set<String> START = Set.of("mayday", "mejdej", "majdaj", "mejday", "majdej", "meday", "maidei", "mejdei", "medzej", "mayde");
    static final Set<String> KONIEC = Set.of("koniec", "koniek", "konec", "konjec", "koniecz", "koniac", "konies", "koniecc", "konietz", "konic", "kones");

    static String bez(String s) {
        StringBuilder b = new StringBuilder();
        for (char c : Normalizer.normalize(s.toLowerCase(Locale.ROOT), Normalizer.Form.NFD).toCharArray()) if (Character.isLetter(c)) b.append(c);
        return b.toString();
    }
    static String spoj(String[] s, int a, int b) { return String.join(" ", Arrays.copyOfRange(s, a, Math.max(a, b))); }

    /** text bez „Mayday“, ak ho povedal na začiatku */
    static String poMayday(String t) {
        String[] s = t.trim().split("\\s+");
        for (int i = 0; i < Math.min(3, s.length); i++) {
            if (START.contains(bez(s[i]))) return spoj(s, i + 1, s.length);
            if (i + 1 < s.length && START.contains(bez(s[i]) + bez(s[i + 1]))) return spoj(s, i + 2, s.length);
        }
        return t.trim();
    }
    /** text pred koncovým slovom, alebo null */
    static String predKoncom(String t, boolean en) {
        String[] s = t.trim().split("\\s+"); int n = s.length;
        if (!en) return KONIEC.contains(bez(s[n - 1])) ? spoj(s, 0, n - 1) : null;
        return n >= 3 && bez(s[n - 3]).equals("over") && bez(s[n - 2]).equals("and") && bez(s[n - 1]).equals("out") ? spoj(s, 0, n - 3) : null;
    }
}
