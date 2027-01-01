<img src="web/icon.svg" width="96" alt="">

# KAI Mayday

Povieš **„Mayday“**, hovoríš, povieš **„koniec“**. Aplikácia rozpozná reč priamo v počítači a text odovzdá agentovi, napríklad Claude.

*A Slovak voice front end for AI agents on macOS. Speech recognition runs on the device.* [English](README.en.md)

**Stav: skúšobná verzia 1.14.0 pre Mac.** Na cudzom počítači ešte nebola vyskúšaná. Inštalácia a používanie: [návod](NAVOD.md), [manual in English](MANUAL_EN.md).

## Čo vie

- diktát a voľný rozhovor po slovensky
- odhad, či hovorí správny človek; neistú vetu neodošle
- otázky s tlačidlami, s možnosťou Späť
- okno s ukážkami: text, fotky, zvuk, video a web
- čítanie súborov txt, md, pdf, csv a kódu v okne aj nahlas
- jazyk okna a jazyk reči zvlášť, vlastné slovo na začiatok a koniec

## Čo nevie

- Kontrola hlasu **nie je zámok**. Nahrávka alebo podobný hlas môže prejsť.
- Skočiť agentovi do reči hlasom ide iba so slúchadlami. Spoľahlivo ho zastaví tlačidlo Prerušiť.
- Živým človekom je reč overená iba po slovensky. Angličtina prešla skúškou so syntetickým hlasom.

## Systémy

| Systém | Stav |
|---|---|
| macOS 26 a novší, Apple Silicon | používa sa |
| Windows | skúšobná verzia 0.7, na Windows ešte nespustená |
| Android 13 a novší | skúšobná verzia 0.4, zatiaľ iba v emulátore; slovenčina v telefóne neoverená |
| iPhone, iOS 18 a novší | skúšobná verzia 0.7, iba zdrojový kód; vyskúšané na iPhone 17 Pro po slovensky |

**iPhone:** [ako nastaviť skratku pre Claude a spúšťať ju slovom Mayday](SKRATKA_IPHONE.md).

## Čo je nové v iPhone verzii

- **0.7:** kúpený kľúč sa raz overí na marvtechnologies.sk a potom platí v tomto telefóne.
- **0.6:** návod na skratku pre Claude priamo v appke, tlačidlo Otvoriť Skratky.
- **0.5:** keď je zvolený ChatGPT, po slove „koniec“ sa text skopíruje a otvorí sa ChatGPT, naživo zatiaľ nevyskúšané. Jeho akcie v Skratkách, ktoré sme skúsili, odpoveď nevracajú. Odpoveď nahlas funguje iba s Claude.
- **0.4:** odpoveď sa ukáže na obrazovke a prečíta nahlas, bez potvrdenia tlačidlom OK.
- **0.3:** „koniec“ uprostred vety už diktát neodošle. Ticho ho ukončí až po 6 sekundách. Žlté tlačidlo má spustiť skratku Mayday, naživo zatiaľ nevyskúšané.
- **0.2:** demo na 30 dní, licenčný kľúč a prepis reči iba v telefóne.

## Súkromie

Na Macu a vo Windows sa zvuk neukladá ani neposiela, prepis beží v počítači. Na Androide a iPhone prepisuje iba samotný telefón. Ak to nevie, diktovanie sa nezapne. Hotový text ide agentovi, ktorého si zvolíš. Hlasové vzory ani nahrávky v tomto repozitári nie sú.

## Doplnok do Claude Code

`plugin-claude/` je skúšobný doplnok 0.1. V okne KAI Mayday ukáže, že je práca hotová alebo že Claude čaká. V Claude Code zatiaľ nebol spustený, vyskúšaný je iba skript s umelými správami. Spustenie na skúšku:

```bash
KAI_MAYDAY_DIR=/cesta/k/mayday claude --plugin-dir ./plugin-claude
```

## Licencia

**Demo na 30 dní zadarmo, potom 10 € za jedno zariadenie a rok.** Predaj zatiaľ nie je spustený. Podmienky sú v súbore [LICENSE.md](LICENSE.md).

## Skúška a zostavenie

Potrebuje `swiftc`, Python a balík `openai-whisper`. Zdrojáky patria do podpriečinka `mayday`. Podrobný postup je v [návode](NAVOD.md).

```bash
./postav.sh
```

---
© 2026–2027 Marv Technologies s. r. o., všetky práva vyhradené, [licencia](LICENSE.md). Cudzie súčasti: [zoznam](TRETIE_STRANY.md).
