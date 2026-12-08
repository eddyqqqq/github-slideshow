# EnemyCDs: cast-uri și cooldown-uri inamice deasupra capului (Warmane / WotLK 3.3.5)

Deasupra nameplate-ului fiecărui jucător inamic:
- **bară de cast**: ce vrajă castează acum, cu iconiță și timp rămas;
- **iconițe de cooldown**: abilitățile importante folosite (Ice Block, Blind, Kick, trinket PvP etc.)
  și cât mai durează până le poate folosi din nou. Cele care se termină primele sunt în stânga.

Știe de resetări: Cold Snap (mage), Preparation (rogue), Readiness (hunter).
În arenă, cooldown-urile se șterg la fiecare meci nou.

## Instalare
Copiază folderul `EnemyCDs` în `World of Warcraft\Interface\AddOns\` (clientul Warmane 3.3.5a) și repornește jocul.
Nameplate-urile pentru inamici se pornesc automat (altfel tasta implicită e V).

## Comenzi
- `/ecd test`: exemplu pe nameplate-urile vizibile (stai lângă câțiva mobi)
- `/ecd clear`: șterge tot
- `/ecd size 28`: mărimea iconițelor
- `/ecd max 8`: câte cooldown-uri maxim pe un inamic
- `/ecd casts`: pornește/oprește bara de cast
- `/ecd mobs`: include și mob-urile (implicit doar jucători)

## Limitări
- În 3.3.5, nameplate-urile nu au ID de unitate, așa că le potrivesc după nume. La jucători e perfect;
  la mob-uri cu același nume ar apărea pe toți (de asta sunt oprite implicit).
- Cooldown-urile sunt valorile de bază din PvP. Talentele/glyph-urile inamicului le pot scurta puțin.
- Văd doar ce apare în combat log (cam 50 de metri în jurul tău).
