# EnemyCDs: cast-uri și cooldown-uri inamice deasupra capului (Warmane / WotLK 3.3.5)

Deasupra nameplate-ului fiecărui inamic (jucători și mobi):
- **bară de cast**: ce vrajă castează acum, cu iconiță și timp rămas;
- **debuff-uri puse de tine sau de grup** (stun, Polymorph, Frost Nova, fear, DoT-uri), cu timpul rămas.
  Cele de control (stun/fear/polymorph) au chenar roșu și apar primele;
- **iconițe de cooldown**: abilitățile importante folosite (Ice Block, Blind, Kick, trinket PvP etc.)
  și cât mai durează până le poate folosi din nou. Cele care se termină primele sunt în stânga.

Știe de resetări: Cold Snap (mage), Preparation (rogue), Readiness (hunter).
În arenă, cooldown-urile se șterg la fiecare meci nou.

## Mobi
- **Cast-uri:** bara de cast apare și la mobi.
- **Cooldown-uri învățate:** addon-ul măsoară cât trece între două folosiri ale aceleiași vrăji și ține minte
  pentru tipul acela de mob, chiar și după ce ieși din joc. Până o învață, iconița arată „+5” (acum 5 secunde).
  Vrăjile folosite foarte des (sub 4 secunde, de ex. Frostbolt spam) nu sunt afișate.
- **Mobi cu același nume:** când ai un mob la target sau treci cu mouse-ul peste el, addon-ul îl recunoaște exact.
  Până atunci, informația apare pe toți mobii cu acel nume, dar estompată (= aproximativ).

## Instalare
Copiază folderul `EnemyCDs` în `World of Warcraft\Interface\AddOns\` (clientul Warmane 3.3.5a) și repornește jocul.
Nameplate-urile pentru inamici se pornesc automat (altfel tasta implicită e V).

Același afișaj apare și **deasupra cadrului țintei (target frame)**, deci îl vezi chiar dacă nameplate-urile sunt oprite.

## Dacă nu apare nimic
Scrie `/ecd debug`. Îți arată câte nameplate-uri vede addon-ul, câte evenimente de luptă a primit și ultima eroare.
Trimite-mi textul dacă ceva e zero sau apare o eroare.

## Comenzi
- `/ecd debug`: diagnostic
- `/ecd debuffs` / `/ecd target`: pornește/oprește debuff-urile / afișajul de la target
- `/ecd test`: exemplu pe nameplate-urile vizibile (stai lângă câțiva mobi)
- `/ecd clear`: șterge tot
- `/ecd size 28`: mărimea iconițelor
- `/ecd max 8`: câte cooldown-uri maxim pe un inamic
- `/ecd casts`: pornește/oprește bara de cast
- `/ecd mobs`: pornește/oprește mobii (implicit pornit)
- `/ecd learned`: câte cooldown-uri de mobi a învățat; `/ecd forget`: le uită

## Limitări
- În 3.3.5, nameplate-urile nu au ID de unitate, așa că le potrivesc după nume. La jucători e perfect;
  la mobi cu același nume e exact doar pentru target/mouseover, restul apar estompat.
- Cooldown-urile sunt valorile de bază din PvP. Talentele/glyph-urile inamicului le pot scurta puțin.
- Văd doar ce apare în combat log (cam 50 de metri în jurul tău).
