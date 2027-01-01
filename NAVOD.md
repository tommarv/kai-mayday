# KAI Mayday, návod

Verzia 1.11.0 pre Mac, 0.4 pre Windows. In English: [MANUAL_EN.md](MANUAL_EN.md)

## 1. Čo potrebuješ

| | Mac | Windows |
|---|---|---|
| Počítač | čip Apple (M1 a novší) | 64-bitový procesor |
| Systém | macOS 26 alebo novší | Windows 10 alebo 11 |
| Pamäť | odporúčam 16 GB | odporúčam 16 GB |
| Voľné miesto | asi 5 GB | 12 GB |
| Grafická karta | netreba | NVIDIA prepis zrýchli, nie je nutná |
| Mikrofón | vstavaný stačí, slúchadlá s mikrofónom sú lepšie | rovnako |
| Internet | iba pri inštalácii | iba pri inštalácii |

Skúšané je to iba na MacBooku Pro M5 Pro s 24 GB. Na skutočnom Windows to ešte nebežalo. Pamäť 16 GB je odhad.

Na iPhone, iPad, Android a Linux aplikácia zatiaľ nie je.

## 2. Inštalácia

### Mac
**Balík:** rozbaľ `KAI_Mayday_Mac_1.11.0.zip`, otvor `Instaluj.command` a postupuj podľa `CITAJ.txt`. Na inom Macu ešte nebol skúšaný.

**Zo zdrojových súborov:** najprv nainštaluj Python 3.11.

1. Nástroje Applu:
```bash
xcode-select --install
```
2. Prostredie na prepis:
```bash
python3.11 -m venv ~/whisper-env/venv
```
```bash
~/whisper-env/venv/bin/pip install openai-whisper==20250625
```
3. V priečinku `mayday`:
```bash
./postav.sh
```
4. Otvor **KAI Mayday** a povoľ mikrofón a prístup k priečinku. Pri prvom spustení sa stiahne model prepisu (1,5 GB).

Na rozoznanie hlasu musí byť v `modely/ecapa` model ECAPA (83 MB). Bez neho, a aj kým tvoj hlas nepozná, treba každý diktát potvrdiť tlačidlom Poslať.

### Windows
1. ZIP celý rozbaľ (pravý klik, Extrahovať všetko).
2. Dvakrát klikni na `Instaluj.cmd`. Ak Windows varuje, balík ešte nie je podpísaný.
3. Počkaj, kým sa stiahne Python, knižnice a model. Aplikácia sa potom spustí sama.
4. Ak nepočuje: Nastavenia, Súkromie a zabezpečenie, Mikrofón, povoľ aplikácie na ploche.

Odstránenie: `Odinstaluj.cmd`. Zmaže aj naučený hlas a uložené diktáty.

### Android
Otvor súbor APK v telefóne a povoľ inštaláciu z tohto zdroja. Hore zvoľ pomocníka, ťukni na **Mayday**, hovor a povedz „koniec“. Tlačidlo Mayday sa dá pridať na plochu ako widget. Widget sám nepočúva. Skúšané iba v emulátore.

## 3. Prvé spustenie
1. Rozprávaj asi pol minúty čokoľvek normálnym hlasom v tichu. Aplikácia sa naučí tvoj hlas.
2. Nechaj zapnutú **Prísnu kontrolu hlasu**.

Hlas sa dá naučiť znova tlačidlom **Naučiť môj hlas**. Na Macu si vypýta odtlačok prsta.

## 4. Používanie

### Diktát
1. Povedz **Mayday** a počkaj na odpoveď alebo tón.
2. Povedz, čo chceš.
3. Povedz **koniec**. Text sa odošle.

Na Windows najprv klikni do poľa v Claude alebo ChatGPT. V aplikácii sa text vloží sám, v prehliadači ho skontroluj a klikni **Vložiť**.

### Rozhovor (iba Mac)
Klikni **Rozhovor** alebo povedz „Mayday, rozhovor“. Hovor normálne, po krátkom tichu sa veta odošle sama. Skončíš vetou „koniec rozhovoru“. Po dvoch minútach ticha skončí sám.

Odpovede zatiaľ potrebujú pripojeného agenta. Inému človeku bez neho funguje iba diktát.

### Čo môžeš povedať

| Po slovensky | Po anglicky | Čo sa stane |
|---|---|---|
| Mayday | Mayday | začne diktát |
| koniec | over and out | odošle diktát |
| Mayday, rozhovor | Mayday, conversation | začne rozhovor |
| koniec rozhovoru | end conversation | skončí rozhovor |
| na celú obrazovku | full screen | zväčší ukážku |
| ďalšia ukážka | next sample | ďalšia ukážka |
| predošlá ukážka | previous sample | predošlá ukážka |
| zavri | close | zavrie ukážku |
| prečítaj to | read it | prečíta otvorený súbor |
| stop | stop | zastaví čítanie súboru |
| zavri súbor | close file | zavrie otvorený súbor |
| zavri všetky súbory | close all files | zavrie všetky súbory |

Okrem prvých dvoch riadkov to platí iba na Macu. Povely pre ukážky fungujú iba počas rozhovoru. Posledné štyri platia, iba keď je otvorený súbor. Anglické povely prešli skúškou so syntetickým hlasom, živý človek ich ešte neskúsil.

### Čítanie súborov (iba Mac)
Klikni **Otvoriť súbor** alebo na ukážku s textom. Otvorí sa txt, md, pdf, csv aj kód. Dá sa zväčšiť písmo, hľadať, kopírovať a prečítať nahlas. Ak niečo označíš, prečíta sa iba to. Zavrieš tlačidlom alebo klávesom Esc. Súbor sa nikdy nemení.

Po každej časti čítania je krátka prestávka, v nej mikrofón počuje „stop“. Spoľahlivejšie je tlačidlo **Zastaviť**. Slovenčinu číta KAI Voice Emotion, ostatné jazyky hlas systému.

### Tlačidlá
- **Poslať:** aplikácia si nie je istá, že hovoríš ty, alebo sa odoslanie nepodarilo. Text ostáva v okne, kým ho nepošleš alebo nezahodíš. Neposlaný text sa ponúkne aj po novom spustení, najviac deň.
- **Prerušiť:** agent hneď stíchne (Mac, Cmd a bodka).
- **Zahodiť:** diktát sa neodošle.
- **Vypnúť:** mikrofón sa vypne. Rovnako zavretím okna.

### Nastavenia
- **Pomocník** (Mac): Claude alebo ChatGPT. Pri ChatGPT sa text skopíruje a otvorí sa aplikácia, stlač ⌘V. Rozhovor vie iba Claude.
- **Spánok (Mac):** po 15 minútach bez reči sa uvoľní asi 2,5 GB pamäte. Mikrofón počúva ďalej a prvá veta sa nestratí, odpoveď „Áno?“ však môže prísť o pár sekúnd neskôr. Počet minút zmeníš v `nastavenia.json` položkou `spanok_min`, 0 spánok vypne.
- **Jazyk okna:** slovenčina alebo angličtina.
- **Jazyk reči:** zvlášť od okna. Okrem slovenčiny a angličtiny sú povely zatiaľ po anglicky a diktát končí „over and out“. Nemčinu sme skúsili iba syntetickým hlasom, ostatné nie.
- **Slovo na začiatok a koniec:** dá sa prepísať. Vyber slovo, ktoré inak nehovoríš.
- **Iba s oslovením** (Mac): rozhovor berie iba vety s menom Klaudia, Kai alebo Mayday a krátko po odpovedi aj bez neho. Vhodné, keď je v miestnosti viac ľudí.
- **Skočiť do reči hlasom** (Mac): iba so slúchadlami. S reproduktorom je to nespoľahlivé.
- **Mazať texty:** Mac po 7, 30 alebo 90 dňoch, Windows po 30. Iba nové texty, natrvalo.

## 5. Keď niečo nejde

| Čo vidíš | Čo spraviť |
|---|---|
| Nereaguje na Mayday | Pozri, či svieti „Čakám na slovo Mayday“ a či sa hýbe ukazovateľ mikrofónu. |
| „cudzí alebo neistý hlas“ | Hovor bližšie a pokojne. Ak sa to opakuje, nauč hlas znova. |
| Zapisuje cudzie vety | Zapni Prísnu kontrolu a Iba s oslovením. |
| „Odpoveď neprišla do minúty“ | Agent nebeží alebo pracuje. Text je uložený. |
| „Prepis sa zastavil“ | Vypni a zapni. Podrobnosti sú v `chyby.log`. |

## 6. Súkromie
Zvuk sa neukladá a neopúšťa počítač. Ukladajú sa texty a čísla opisujúce tvoj hlas. Keď text vložíš alebo pošleš do Claude či ChatGPT, dostane ho táto služba.

**Kontrola hlasu nie je zámok.** Nahrávka alebo veľmi podobný hlas môže prejsť. Platby, mazanie a zverejnenie preto hlasom nepotvrdzuj.
