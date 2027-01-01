// Skúška pravidiel bez iPhonu: swiftc Spolocne/Slova.swift skuska/main.swift
func r(_ a: String?, _ b: String?) { precondition(a == b, "\(a ?? "nil") != \(b ?? "nil")") }
r(Slova.poMayday("Mayday, kúp chlieb"), "kúp chlieb"); r(Slova.poMayday("May day kúp chlieb"), "kúp chlieb"); r(Slova.poMayday("Kúp chlieb"), "Kúp chlieb"); r(Slova.poMayday("Mayday"), ""); r(Slova.poMayday(""), "")
r(Slova.predKoncom("Kúp chlieb, koniec.", en: false), "Kúp chlieb,"); r(Slova.predKoncom("koniec", en: false), ""); r(Slova.predKoncom("Kúp na koniec týždňa", en: false), nil); r(Slova.predKoncom("", en: false), nil)
r(Slova.predKoncom("Buy bread. Over and out.", en: true), "Buy bread."); r(Slova.predKoncom("The game is over", en: true), nil); print("OK slová")
