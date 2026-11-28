# GoldForge: analiza Casei de Licitații pentru WoW: Forever

Addon pentru **WoW: Forever (client 1.60.x, Interface 16001)**. Scanează toată Casa de Licitații,
citește rețetele profesiilor tale, calculează costul de producție și profitul, estimează cât de repede
se vinde fiecare item și face un **top al profesiilor** și al nivelurilor la care faci cel mai mult aur.

## Instalare
1. Copiază folderul `GoldForge` în `World of Warcraft\_forever_\Interface\AddOns\`
   (folderul jocului pentru Forever; dacă nu există `AddOns`, creează-l).
2. Pornește jocul. Dacă addon-ul apare ca „out of date”, bifează **Load out of date AddOns** în lista de addon-uri.

## Cum îl folosești
1. **Rețete:** pe fiecare caracter, deschide fereastra fiecărei profesii o dată. Rețetele se salvează automat.
2. **Scan:** la Casa de Licitații apasă butonul **GoldForge: Scan** (sau scrie `/gf scan`).
   Serverul permite un scan complet la 15 minute.
3. **Viteza de vânzare:** scanează de mai multe ori pe zi (de exemplu la 30–60 de minute cât joci).
   O licitație care dispare înainte să-i expire timpul e numărată ca vândută.
4. **Vendori:** deschide vendorii de materiale (Trade Supplies). Le salvez prețurile, ca să nu calculez
   materialele de vendor la prețul de pe AH.
5. Deschide fereastra cu `/gf` sau cu butonul de lângă minimap.

## Tab-uri
| Tab | Ce arată |
|---|---|
| **Rețete** | cost, preț de vânzare, profit, marjă, vânzări/zi, aur/zi, nivelul itemului. Treci cu mouse-ul pentru detalii. |
| **Top profesii** | clasamentul profesiilor după aur/zi (suma celor mai bune 5 rețete/materiale) |
| **Nivel** | intervalul de nivel la care fiecare profesie aduce cel mai mult aur |
| **Colectare** | Herbalism / Mining / Skinning / materiale de Enchanting: preț, viteză, aur/zi, skill și zonă |
| **Piață** | căutare în toate itemele: min, piață, medie 7 zile, trend, cantitate, vânzări/zi |
| **Export** | text pe care îl copiezi (Ctrl+A, Ctrl+C) și mi-l trimiți pentru analiză, sau îl deschizi în Excel (`;`) |
| **Setări / Ajutor** | cota ta din piață, tooltip, minimap, stare |

## Formule
- **Prețul pieței** = media celor mai ieftine 25% bucăți de pe AH.
- **Cost material** = minimul dintre prețul de la vendor (dacă îl știu) și prețul pieței.
- **Profit** = preț × cantitate × 0.95 (comisionul AH) − cost.
- **Vânzări/zi** = bucăți dispărute între scanări înainte de expirare, raportat la orele observate.
- **Aur/zi** = profit × vânzări/zi × cota ta din piață (implicit 25%, o poți schimba în Setări).

## Limitări
- Văd doar rețetele profesiilor pe care le-ai deschis pe caracterele tale. Pentru o profesie pe care
  n-o ai, exportă datele de piață și discutăm pe baza lor.
- Anulările de licitații pot umfla puțin viteza de vânzare.
- API-ul clientului Forever l-am luat din documentația altor addon-uri, nu l-am putut rula în joc.
  Dacă apare o eroare, scrie `/gf status` și trimite-mi textul.

Comenzi: `/gf`, `/gf scan`, `/gf status`, `/gf minimap`, `/gf reset`.
