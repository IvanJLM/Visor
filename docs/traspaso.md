# Traspaso

**Última sesión: 15/12/2026 (Fable, en la nube, sin Xcode). Visor 1.4.0 (compilación 6):
«Print…» (⌘P) con la hoja de impresión de macOS. Fusionada en `main` (IvanJLM/Visor#14) con la CI
en verde e instalada en el Mac de Iván (`/Applications/Visor.app` dice 1.4.0). No queda ningún
pull request abierto. Queda una cosa sin ver: la hoja de impresión en un Mac de verdad.**

**De dónde salió**: Iván pidió que Visor tuviera la opción de imprimir que ya tiene PiDF
(`printDocument` en su `DocumentWindowController.swift`: ⌘P y la hoja de macOS).

**Lo que cambió**:

- **File > Print… (⌘P)**, entre «Close» y «Show in Finder». ⇧⌘P sigue siendo «Open in Preview».
- **`App/Sources/ImagePrinter.swift`**, nuevo. `ImagePrinter.operation(for:orientation:title:)`
  monta el trabajo de impresión y `PrintedImageView` es la hoja de papel: una sola página, del
  tamaño del papel que diga la hoja en cada momento, con la imagen ajustada a la zona que la
  impresora alcanza (`imageablePageBounds`) y centrada. Una imagen pequeña se amplía. El papel
  empieza apaisado si la imagen es ancha y vertical si es alta; el tamaño y la orientación se
  cambian en la hoja y la imagen se recoloca (`knowsPageRange`, `rectForPage`).
- **Se imprime lo que se ve**: la orientación EXIF y, encima, los giros y volteos de la vista
  (`info.storedOrientation.then(orientation)` en `ImageWindowController.printOperation()`). Una
  animación imprime el fotograma que está mostrando.
- **`ImageDecoder.storedImage(for:)`**: los píxeles del fichero tal como están guardados, con su
  propio perfil de color, sin copia de Visor. ImageIO los descodifica cada vez que se dibujan.
- **`validateMenuItem`**: con una hoja abierta devuelve `false` para todas las órdenes de la
  ventana. Las flechas a secas y ⌘⌫ son atajos de menú: sin esto, al escribir en los campos de la
  hoja se cambiaba de imagen o se mandaba el fichero a la papelera.
- Versión 1.4.0 (compilación 6) con `bump-version.sh`; `CHANGELOG.md`, `README.md` y `CLAUDE.md`
  al día.

**Decisiones**:

- **La hoja no ofrece escala.** La primera versión mostraba el campo y repartía la imagen
  dividiendo por `scalingFactor`; la prueba del 50 % falló en la CI (la imagen no salió a la mitad
  y centrada) y el registro, con `-quiet`, no dice en qué. Sin un Mac para ver qué hace AppKit con
  la escala, se quitó el campo y el trabajo fija la escala en 1. La imagen siempre llena el papel.
- **Ningún mapa de bits mientras la hoja está abierta.** Nada se descodifica hasta que se pide
  imprimir y la regla de dos mapas de bits por ventana sigue intacta. El precio: cada vez que la
  hoja redibuja la vista previa, el fichero se descodifica otra vez en el hilo principal. Con
  imágenes muy grandes puede notarse un tirón.

**Probado**: solo en la CI (macOS 26, Xcode 26.6), que pasa en el pull request y en `main`:
las pruebas unitarias y la compilación Release sin avisos. `Tests/PrintTests.swift` imprime a un
PDF sin mostrar la hoja y mira la página: apaisada o vertical según la imagen, la imagen llega a
los lados del papel, giro a derecha e izquierda, volteo, orientación EXIF desde un fichero abierto
en una ventana, y las órdenes de menú apagadas bajo una hoja.

**Sin probar**: la hoja de impresión en un Mac. Cómo sale sobre la barra de título escondida, la
vista previa, el tirón con imágenes grandes y una impresora de verdad.

## Lo siguiente

- **Iván**: abrir una imagen en la 1.4.0, pulsar ⌘P y mirar lo de «Sin probar». Lo que falle es
  la primera pieza del próximo hilo.
- **La escala en la hoja**, si se echa de menos: hay que hacerla en local, con Xcode delante, para
  ver primero qué hace AppKit con `scalingFactor` cuando la vista pagina por su cuenta.
- No hay nada más pendiente ni ninguna pregunta de Iván sin contestar.

## Para trabajar desde la nube

- No hay Xcode ni XcodeGen: nada se compila ni se prueba en la sesión. La primera compilación es
  la CI del pull request, y su registro solo da el nombre de la prueba que falla, no la aserción.
- `bump-version.sh` es de zsh y usa el `sed` de macOS (`sed -i ''`). En Linux se pudo ejecutar
  instalando zsh y poniendo delante en el `PATH` un `sed` que quita ese argumento vacío.
- La sesión no puede borrar ramas en GitHub (el proxy lo rechaza con un 403): las borra Iván.
- Las normas generales de Iván están en `~/.claude/CLAUDE.md` de su Mac y no llegan a una sesión
  en la nube. Lo que dependa de ellas se hace en local o con las normas pegadas al empezar.
