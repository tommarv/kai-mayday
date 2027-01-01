package sk.marv.mayday;
import java.util.*;
public class SkuskaJazyka {
    static int n; static void ok(boolean b, String s) { if (!b) throw new AssertionError(s); n++; }
    static Jazyk.Co co(boolean en, String su, String st, String da) { return Jazyk.zisti(en, l(su), l(st), l(da)).co; }
    static List<String> l(String s) { return s.isEmpty() ? List.of() : List.of(s.split(" ")); }
    public static void main(String[] a) {
        ok(co(false, "en-US sk-SK", "", "") == Jazyk.Co.PREPISUJ, "jazyk je");
        ok(co(false, "en-US", "", "de-DE sk-SK") == Jazyk.Co.STIAHNI, "dá sa stiahnuť");
        ok(co(false, "en-US", "sk-SK", "sk-SK") == Jazyk.Co.STAHUJE_SA, "sťahuje sa");
        ok(co(false, "en-US cs-CZ", "", "de-DE") == Jazyk.Co.NEVIE, "nie je, čeština ho nenahradí");
        ok(co(false, "sl-SI skr-XX", "", "") == Jazyk.Co.NEVIE, "podobná značka nestačí");
        ok(co(false, "sk", "", "") == Jazyk.Co.PREPISUJ && co(false, "sk_SK", "", "") == Jazyk.Co.PREPISUJ, "iný zápis značky");
        ok("en-GB".equals(Jazyk.zisti(true, l("de-DE en-GB"), l(""), l("")).znacka), "použije angličtinu, ktorá v telefóne je");
        ok("en-US".equals(Jazyk.zisti(true, l("en-GB en-US"), l(""), l("")).znacka), "presná zhoda má prednosť");
        ok(Jazyk.zisti(false, null, null, null).co == Jazyk.Co.NEVIE, "telefón nič nepovedal");
        for (int i = 26; i < 33; i++) ok(Jazyk.bezPrepisu(i).co == Jazyk.Co.STARY, "starý Android " + i);
        ok(Jazyk.bezPrepisu(33).co == Jazyk.Co.NEVIE, "nový Android bez prepisu v telefóne");
        System.out.println("OK jazyk " + n);
    }
}
