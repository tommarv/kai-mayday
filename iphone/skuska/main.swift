// Skúška pravidiel bez iPhonu: swiftc Spolocne/Slova.swift skuska/main.swift
import Foundation
func r(_ a: String?, _ b: String?) { precondition(a == b, "\(a ?? "nil") != \(b ?? "nil")") }
r(Slova.poMayday("Mayday, kúp chlieb"), "kúp chlieb"); r(Slova.poMayday("May day kúp chlieb"), "kúp chlieb"); r(Slova.poMayday("Kúp chlieb"), "Kúp chlieb"); r(Slova.poMayday("Mayday"), ""); r(Slova.poMayday(""), "")
r(Slova.predKoncom("Kúp chlieb, koniec.", en: false), "Kúp chlieb,"); r(Slova.predKoncom("koniec", en: false), ""); r(Slova.predKoncom("Kúp na koniec týždňa", en: false), nil); r(Slova.predKoncom("", en: false), nil)
r(Slova.predKoncom("Buy bread. Over and out.", en: true), "Buy bread."); r(Slova.predKoncom("The game is over", en: true), nil); 
let T = Date(timeIntervalSince1970: 1e9); var o = Odovzdaj(); precondition(o.vezmi(T) == nil); o.daj("kúp chlieb", T); r(o.vezmi(T + 5), "kúp chlieb"); r(o.vezmi(T + 6), nil); o.daj("staré", T); r(o.vezmi(T + 31), nil); o.daj("budúce", T); r(o.vezmi(T - 5), nil)
r(Odovzdaj.adresa(gpt: false).absoluteString, "shortcuts://x-callback-url/run-shortcut?name=Mayday&x-success=kaimayday://odoslane&x-cancel=kaimayday://neodoslane&x-error=kaimayday://neodoslane"); precondition(Odovzdaj.adresa(gpt: true).absoluteString.contains("name=Mayday%20ChatGPT&"))
r(Slova.naRec("## Nákup\n- **chlieb**\n* `mlieko`\n[web](https://x.sk) 3 * 4"), "Nákup\nchlieb\nmlieko\nweb 3 * 4"); r(Slova.naRec(" ** "), "")
print("OK slová a odovzdanie")
