# Aqua Captain: Tidal Strike

Gioco di **pallanuoto arcade** sviluppato in **Godot 4.8** in stile gioco di calcio giapponese (*Captain Tsubasa* / *Inazuma Eleven*), con **asset reali CC0** di [Kenney.nl](https://kenney.nl).

## Regole implementate
- **4 quarti** da 45s con **cambio campo** dopo il 2° quarto e **Golden Goal** in caso di pareggio
- **Sprint iniziale (Swim-Off)** a inizio quarto
- **Shot Clock 30s** per ogni possesso
- **Arbitri a bordo vasca** con fischio, bandierina e cartellini giallo/rosso
- **Falli semplici e punizioni** con interruzione reale del gioco
- **Tiro libero diretto** consentito solo su fallo **fuori dai 5 metri**
- **Fallo laterale** (rimessa laterale sulle boe superiori/inferiori)
- **Espulsioni 20s** con pozzetto laterale, superiorità numerica (`4v3`) e **tabellone dedicato** (3ª espulsione = espulsione definitiva)
- **Rigore dai 5 metri** (1 vs 1 col portiere)
- **Fuorigioco ai 2 metri (`2M!`)**
- **Rimessa del portiere** e **Calcio d'angolo**

## Comandi
- **Frecce direzionali:** Nuota e mira
- **S:** Passa (con la palla) / Cambia giocatore (in difesa)
- **D:** Tira (tieni e rilascia con la palla) / Difendi - Contrasto (senza palla)
- **A:** Cross (lancio alto a parabola)
- **Q:** Fallo Grave (in difesa → espulsione 20s / rigore 5m)
- **Spazio / E:** Tiro Speciale (*TIDAL CANNON!!*) con Spirito ≥ 50%
- **Shift:** Scatto / Bracciata turbo
- **P:** Pausa • **M:** Audio on/off • **ESC:** Menu

## Avvio locale (Windows)
Fai doppio clic su `GIOCA.bat` oppure apri `project.godot` in **Godot 4.8**.

## Pubblicazione su Vercel (Web HTML5)
Vercel pubblica build web statiche (`index.html`, `.wasm`, `.pck`, `.js`), quindi prima di vedere il gioco online devi esportarlo da Godot in **`build/web/`**:
1. In Godot 4.8: **Progetto → Esporta → Aggiungi → Web**.
2. Imposta il percorso di output su `build/web/index.html` (consigliato: **Thread Support OFF / Single-threaded**).
3. Copia `vercel.json` anche dentro `build/web/` se imposti `build/web` come Root Directory su Vercel (oppure lascia `vercel.json` nella root del repo e imposta **Output Directory:** `build/web`).
4. Su Vercel:
   - **Framework Preset:** `Other`
   - **Root Directory:** `./`
   - **Build Command:** *(vuoto)*
   - **Output Directory:** `build/web`
   - **Install Command:** *(vuoto)*

## Licenza Asset
Tutti gli sprite, particelle, emote e suoni sono rilasciati sotto licenza **CC0 1.0 Universal (Kenney.nl)**.
