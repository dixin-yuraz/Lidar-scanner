# 3D Scanner (LiDAR) voor iPhone

Eerste versie van een eigen 3D-scanner-app voor iPhones met LiDAR (zoals de iPhone 12 Pro Max).

**Wat hij doet**
- Scant je omgeving of een object met de LiDAR-sensor (ARKit scene reconstruction). Je ziet het mesh live over het camerabeeld.
- Pauze, doorgaan en opnieuw beginnen.
- Exporteren naar **OBJ, PLY, STL of USDZ** en delen via het deelmenu (AirDrop, Bestanden, mail…).
- Elke export blijft ook bewaard in de app-map, zichtbaar in de Bestanden-app onder *Op mijn iPhone › 3D Scanner*.

**Bouwen**
Er is geen Mac nodig: GitHub Actions bouwt bij elke push naar `main` een onondertekende `LidarScanner.ipa`
(zie `.github/workflows/build.yml`). Het Xcode-project wordt in de cloud gemaakt met XcodeGen uit `project.yml`.
De .ipa staat daarna bij **Releases › latest** en als artifact bij de workflow-run.

**Installeren zonder Mac**
Met [Sideloadly](https://sideloadly.io) op een Windows-pc en een gratis Apple ID. Een app die zo is geïnstalleerd
werkt 7 dagen; daarna opnieuw installeren met Sideloadly.

**Tips voor een goede scan**
- Beweeg langzaam en houd 0,5 tot 3 meter afstand.
- Loop rond het object en bekijk het ook van boven.
- Goed licht helpt de tracking.

**Volgende stappen (ideeën)**
- Object Capture (foto's → nauwkeurig getextureerd model)
- Kleuren/texturen op het mesh
- 3D-voorbeeld in de app en een lijst met eerdere scans
