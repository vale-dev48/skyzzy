<img src="assets/logo.png" width="96" alt="Logo Skyzzy">

# Skyzzy

**Provalo online:** https://vale-dev48.github.io/skyzzy/ (computer, tablet e telefono)

Programma di disegno in stile Paint, con interfaccia ispirata a Googlebook OS.
C++20 e Qt 6.12 (Qt Quick), compilatore MinGW.

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Test -Deploy
```

La versione web è in `docs/` (HTML e JavaScript, senza dipendenze): test con
`node --test tests/web_engine.test.mjs`, prova locale con `python -m http.server -d docs`.

L'app autonoma finisce in `dist\skyzzy.exe`. Il logo si rigenera con `python tools\make_logo.py`.
