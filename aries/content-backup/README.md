# Conținutul site-ului (copie din staging)

Export al conținutului din baza de date WordPress de pe aries-staging.imagient.ro, făcut prin REST API, 14 decembrie 2026.

- `pages/` – conținutul fiecărei pagini (blocuri Gutenberg), un fișier per pagină, `<id>-<slug>.html`
- `pages.json` – titlu, slug, status, template, titlu și descriere SEO pentru fiecare pagină
- `navigation.json` – meniul
- `media.json` – lista fișierelor din Media Library (URL, alt text, dimensiuni)
- `settings.json` – setările de bază ale site-ului

Codul (tema `aries`, pluginurile `imagient-blocks` și `imagient-deploy`) e în `aries/wordpress/`, iar imaginile sunt în `aries/img/`.

Repo-ul e public, așa că aici **nu** există: utilizatori, parole, emailul de admin, dump de bază de date sau fonturile licențiate (Area Normal). Pentru mutarea completă a site-ului pe serverul clientului folosiți un pachet Duplicator / All-in-One WP Migration.

Pentru a restaura o pagină: în editor, Code editor, lipiți conținutul fișierului din `pages/`.
