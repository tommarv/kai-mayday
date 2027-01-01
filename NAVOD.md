# KAI Mayday, návod

Verzia 1.14.0 pre Mac, 0.7 pre Windows, 0.4 pre Android, 0.7 pre iPhone. In English: [MANUAL_EN.md](MANUAL_EN.md)

## 1. Čo potrebuješ

| | Mac | Windows |
|---|---|---|
| Počítač | čip Apple (M1 a novší) | 64-bitový procesor |
| Systém | macOS 26 alebo novší | Windows 10 alebo 11 |
| Pamäť | odporúčam 16 GB | odporúčam 16 GB |
| Voľné miesto | 8 GB | 12 GB |
| Grafická karta | netreba | NVIDIA prepis zrýchli, nie je nutná |
| Mikrofón | vstavaný stačí, slúchadlá s mikrofónom sú lepšie | rovnako |
| Internet | iba pri inštalácii | iba pri inštalácii |

Skúšané je to iba na MacBooku Pro M5 Pro s 24 GB. Na skutočnom Windows to ešte nebežalo. Pamäť 16 GB je odhad.

Android a iPhone majú skúšobnú verziu, pozri nižšie. Pre iPad a Linux aplikácia zatiaľ nie je.

## 2. Inštalácia

### Mac
**Balík:** rozbaľ `KAI_Mayday_Mac_1.14.0.zip`, otvor `Instaluj.command` a postupuj podľa `CITAJ.txt`. Na inom Macu ešte nebol skúšaný.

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

Reč prepisuje iba telefón, zvuk z neho neodíde. Preto na diktovanie treba **Android 13 alebo novší** a telefón, ktorý vie zvolený jazyk prepísať sám. Ak ho ponúka na stiahnutie, aplikácia sa opýta a telefón ho stiahne. Ak ho nevie, aplikácia to povie a nenahráva. Písať, kopírovať a posielať text sa dá aj tak, od Androidu 8.

Ktoré telefóny vedia prepísať slovenčinu, zatiaľ nevieme. Google ju vo svojich [zverejnených zoznamoch](https://developers.google.com/ml-kit/genai/speech-recognition/android) neuvádza (stav 1. 1. 2027).

### iPhone
V App Store zatiaľ nie je a súbor na stiahnutie pre iPhone ponúknuť nevieme. Kto má Mac, zostaví si ju zo zdrojového kódu. Treba iPhone s iOS 18 alebo novším, Xcode a účet Apple, stačí bezplatný. S ním appka platí 7 dní, potom ju treba nainštalovať znova.

1. Otvor v Xcode `iphone/KAI Mayday.xcodeproj`.
2. V oboch cieľoch (KAI Mayday aj MaydayWidget) zvoľ v **Signing & Capabilities** svoj tím. Ak Xcode hlási obsadený identifikátor, zmeň ho na vlastný. Identifikátor widgetu musí začínať identifikátorom aplikácie.
3. Pripoj iPhone káblom, zapni v ňom režim vývojára a v Xcode stlač **Run**.
4. V iPhone otvor **Nastavenia → Všeobecné → VPN a správa zariadenia** a povoľ svoj účet.

**Diktát:** ťukni na **Mayday**, hovor a povedz „koniec“. Reč prepisuje iba iPhone, zvuk z neho neodíde. Slovenčina funguje na iPhone 17 Pro, iné modely sme neskúšali. Widget spustí diktát ťuknutím, sám nepočúva.

**Otázka do Claude a odpoveď nahlas, bez kopírovania:** treba raz zložiť skratku **Mayday**. Postup je v appke pod **Ako nastaviť skratku pre Claude** a v [SKRATKA_IPHONE.md](SKRATKA_IPHONE.md).

Odpoveď sa ukáže v KAI Mayday a prečíta sa nahlas, aj so stíšeným zvonením. Vyskúšané na iPhone 17 Pro. Žlté tlačidlo v appke má po slove „koniec“ spustiť tú istú skratku. Dá sa to vypnúť prepínačom. Žlté tlačidlo naživo vyskúšané ešte nie je.

**ChatGPT:** odpoveď nahlas zatiaľ nefunguje. Jeho akcie v Skratkách, ktoré sme 1. 1. 2027 skúsili, iba otvoria aplikáciu a odpoveď nevrátia. Keď je v appke zvolený ChatGPT, po slove „koniec“ sa text skopíruje a otvorí sa ChatGPT. Tam podrž prst v políčku, vlož text a pošli ho.

**Slovo Mayday bez ťuknutia:** iPhone má na to **Nastavenia → Prístupnosť → Hlasové skratky**. So slovenčinou to ešte overené nemáme. KAI Mayday sa pri diktáte vždy otvorí na obrazovke.

## 3. Prvé spustenie
1. Rozprávaj asi pol minúty čokoľvek normálnym hlasom v tichu. Aplikácia sa naučí tvoj hlas.
2. Nechaj zapnutú **Prísnu kontrolu hlasu**.

Hlas sa dá naučiť znova tlačidlom **Naučiť môj hlas**. Na Macu si vypýta odtlačok prsta.

## 4. Používanie

### Diktát
1. Povedz **Mayday** a počkaj na odpoveď alebo tón.
2. Povedz, čo chceš.
3. Povedz **koniec**. Text sa odošle.

Bez slova Mayday začneš tlačidlom **Diktovať** alebo skratkou **⌃⌥M** (Control, Option, M) v ktorejkoľvek aplikácii (Mac). Druhé stlačenie text odošle. Aplikácia pritom musí byť zapnutá a hlas kontroluje rovnako.

Keď zabudneš povedať koniec, diktát sa po troch minútach ticha skončí sám. Text sa neodošle, čaká v okne.

Na Windows najprv klikni do poľa v Claude alebo ChatGPT. V aplikácii sa text vloží sám, v prehliadači ho skontroluj a klikni **Vložiť**.

### Rozhovor (iba Mac)
Klikni **Rozhovor** alebo povedz „Mayday, rozhovor“. Hovor normálne, po krátkom tichu sa veta odošle sama. Skončíš vetou „koniec rozhovoru“. Po dvoch minútach ticha skončí sám.

Odpovede zatiaľ potrebujú pripojeného agenta. Inému človeku bez neho funguje iba diktát.

### Čo môžeš povedať

| Po slovensky | Po anglicky | Čo sa stane |
|---|---|---|
| Mayday | Mayday | začne diktát |
| koniec | over and out | odošle diktát |
| nový riadok | new line | pokračuje na novom riadku |
| nový odsek | new paragraph | vynechá riadok |
| zmaž poslednú vetu | delete last sentence | zmaže poslednú vetu diktátu |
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

Nový riadok, nový odsek a mazanie platia iba počas diktátu. Povedz ich samostatne, s krátkou odmlkou pred aj po. Uprostred vety sú to obyčajné slová. Povely od rozhovoru nižšie sú iba na Macu. Povely pre ukážky fungujú iba počas rozhovoru. Posledné štyri platia, iba keď je otvorený súbor. Anglické povely prešli skúškou so syntetickým hlasom, živý človek ich ešte neskúsil.

### Čítanie súborov (iba Mac)
Klikni **Otvoriť súbor** alebo na ukážku s textom. Otvorí sa txt, md, pdf, csv aj kód. Dá sa zväčšiť písmo, hľadať, kopírovať a prečítať nahlas. Ak niečo označíš, prečíta sa iba to. Zavrieš tlačidlom alebo klávesom Esc. Súbor sa nikdy nemení.

Po každej časti čítania je krátka prestávka, v nej mikrofón počuje „stop“. Spoľahlivejšie je tlačidlo **Zastaviť**. Slovenčinu číta KAI Voice Emotion, ostatné jazyky hlas systému.

### Tlačidlá
- **Diktovať** (Mac): začne diktát bez slova Mayday.
- **Ikona v lište** (Mac): ukazuje, či aplikácia počúva. Dá sa z nej diktovať, skopírovať posledný diktát, zapnúť a vypnúť.
- **Poslať:** aplikácia si nie je istá, že hovoríš ty, alebo sa odoslanie nepodarilo. Na Macu sa dá text najprv opraviť. Ostáva v okne, kým ho nepošleš alebo nezahodíš. Neposlaný text sa ponúkne aj po novom spustení, najviac deň.
- **Prerušiť:** agent hneď stíchne (Mac, Cmd a bodka).
- **Zahodiť:** diktát sa neodošle.
- **Vypnúť:** mikrofón sa vypne. Rovnako zavretím okna.

### Nastavenia
- **Pomocník** (Mac): kam ide text. Aplikácia sa opýta pri prvom spustení. **Schránka** je predvolená: text sa skopíruje a vložíš ho cez ⌘V kamkoľvek. **ChatGPT** sa navyše otvorí. **Claude** potrebuje nastaveného agenta Claude Code, inak text ostane v priečinku a nikto ho neprečíta. Rozhovor vie iba Claude.
- **Slovník** (Mac): čo počítač píše zle a čo má napísať, napríklad `ja blko = Jablko`. Platí na celé slová, iné tvary slova pridaj zvlášť.
- **Pred odoslaním ukázať text na opravu** (Mac): diktát počká v okne, kým ho skontroluješ a klikneš **Poslať**. Predvolene vypnuté.
- **Spánok (Mac):** po 15 minútach bez reči sa uvoľní asi 2,5 GB pamäte. Mikrofón počúva ďalej a prvá veta sa nestratí, odpoveď „Áno?“ však môže prísť o pár sekúnd neskôr. Počet minút zmeníš v `nastavenia.json` položkou `spanok_min`, 0 spánok vypne.
- **Jazyk okna:** slovenčina alebo angličtina.
- **Jazyk reči:** zvlášť od okna. Okrem slovenčiny a angličtiny sú povely zatiaľ po anglicky a diktát končí „over and out“. Nemčinu sme skúsili iba syntetickým hlasom, ostatné nie.
- **Slovo na začiatok a koniec:** dá sa prepísať. Vyber slovo, ktoré inak nehovoríš.
- **Iba s oslovením** (Mac): rozhovor berie iba vety s menom Klaudia, Kai alebo Mayday a krátko po odpovedi aj bez neho. Vhodné, keď je v miestnosti viac ľudí.
- **Skočiť do reči hlasom** (Mac): iba so slúchadlami. S reproduktorom je to nespoľahlivé.
- **Mazať texty:** Mac po 7, 30 alebo 90 dňoch, Windows po 30. Iba nové texty, natrvalo.

## 5. Demo a licencia
**Demo** má 30 dní od prvého spustenia a vie všetko. Netreba účet ani kartu. Posledných 7 dní okno ukazuje, koľko ostáva.

**Licencia** stojí 10 € za jedno zariadenie a rok:
1. Otvor **Nastavenia → Licencia…** (Windows, Android a iPhone: tlačidlo alebo riadok v okne).
2. Klikni **Kúpiť licenciu**. Otvorí sa e-mail s kódom zariadenia, ktorý odošleš sám. Vedľa je odkaz na obchodné podmienky.
3. Po zaplatení dostaneš kľúč v tvare KAI-XXXXX-XXXXX-XXXXX-XXXXX. Vlož ho do poľa a klikni **Vložiť kľúč**.
4. Otvorí sa stránka marvtechnologies.sk. Klikni **Overiť kľúč**. Treba na to raz internet.
5. V telefóne ťukni na **Vrátiť sa do KAI Mayday**. V počítači klikni **Kopírovať licenciu** a vlož ju do toho istého poľa.

Kľúč sa pri prvom overení priradí k jednému zariadeniu a na inom ho stránka odmietne. Rok platí odo dňa overenia. Pri novom telefóne alebo počítači napíš na info@marvtechnologies.sk.

Dva týždne pred koncom sa ukáže pripomienka. Licencia sa sama nepredĺži. Keď omylom vložíš starší kľúč, ostane platiť ten dlhší.

Po skončení sa nedá začať nový diktát ani rozhovor. Rozpísaný diktát sa dokončí a ostatné funguje ďalej. Aplikácia sama nič neposiela. Na marvtechnologies.sk ide iba odtlačok kľúča a kód zariadenia, a to až keď na stránke klikneš Overiť kľúč. Potom licenciu kontroluje už iba zariadenie. Kým okno píše, že sa kľúče ešte nevydávajú, beží iba demo.

Začiatok dema a kľúč ostávajú v počítači aj po odinštalovaní. V telefóne s Androidom sa s aplikáciou vymažú, preto si kľúč odlož.

## 6. Keď niečo nejde

| Čo vidíš | Čo spraviť |
|---|---|
| Nereaguje na Mayday | Pozri, či svieti „Čakám na slovo Mayday“ a či sa hýbe ukazovateľ mikrofónu. |
| „cudzí alebo neistý hlas“ | Hovor bližšie a pokojne. Ak sa to opakuje, nauč hlas znova. |
| Zapisuje cudzie vety | Zapni Prísnu kontrolu a Iba s oslovením. |
| „Odpoveď neprišla do minúty“ | Agent nebeží alebo pracuje. Text je uložený. |
| „Mikrofón je stíšený“ | Zapni mikrofón na slúchadlách alebo v nastavení zvuku. |
| „Mikrofón neposiela zvuk“ | Aplikácia ho dve minúty skúša sama. Potom ho skontroluj a klikni Zapnúť. |
| „Prepis sa zastavil“ | Vypni a zapni. Podrobnosti sú v `chyby.log`, z minulého spustenia v `chyby_predosle.log`. |

## 7. Súkromie
Zvuk sa neukladá a neopúšťa počítač. Ukladajú sa texty a čísla opisujúce tvoj hlas. Keď text vložíš alebo pošleš do Claude či ChatGPT, dostane ho táto služba.

**Kontrola hlasu nie je zámok.** Nahrávka alebo veľmi podobný hlas môže prejsť. Platby, mazanie a zverejnenie preto hlasom nepotvrdzuj.
