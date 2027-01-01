package sk.marv.mayday;

public class SkuskaSlova {
    static void r(Object a, Object b) { if (!java.util.Objects.equals(a, b)) throw new AssertionError(a + " != " + b); }
    public static void main(String[] x) {
        r(Slova.poMayday("Mayday, kúp chlieb"), "kúp chlieb"); r(Slova.poMayday("May day kúp chlieb"), "kúp chlieb"); r(Slova.poMayday("Kúp chlieb"), "Kúp chlieb"); r(Slova.poMayday("Mayday"), "");
        r(Slova.predKoncom("Kúp chlieb, koniec.", false), "Kúp chlieb,"); r(Slova.predKoncom("koniec", false), ""); r(Slova.predKoncom("Kúp chlieb na koniec týždňa", false), null); r(Slova.predKoncom("", false), null);
        r(Slova.predKoncom("Buy bread. Over and out.", true), "Buy bread."); r(Slova.predKoncom("The game is over", true), null); r(Slova.predKoncom("Kúp chlieb koniec", true), null);
        System.out.println("OK slová");
    }
}
