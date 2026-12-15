# Visor

Visor de imágenes mínimo y nativo para Mac con Apple Silicon, escrito desde cero en Swift y AppKit, sin código de terceros. Abre todo lo que macOS sabe descodificar (ImageIO), recorre la carpeta con las flechas en el orden de Finder, amplía, gira y voltea la vista, imprime, reproduce imágenes animadas y muestra HDR. Dibuja con Core Animation y se cierra al cerrar su última ventana. Lo que hace y lo que no hace está en `README.md`.

## Compilar, probar e instalar

Hacen falta Xcode 26 o posterior y XcodeGen (`brew install xcodegen`). El proyecto de Xcode no está en el repositorio: cada script lo genera con `xcodegen generate` a partir de `project.yml`. Hay un solo esquema, `Visor`, con los destinos `Visor` y `VisorTests`.

- `./scripts/test.sh`: genera el proyecto y lanza las pruebas unitarias sobre una compilación Debug (datos derivados en `build/Test`).
- `./scripts/install.sh`: compila en Release en `build/DD`, firma, cierra el Visor que esté abierto, sustituye `/Applications/Visor.app`, la registra con `lsregister` y la abre con `--make-default` para pedir a macOS que sea la app predeterminada de las imágenes. macOS pide confirmar cada cambio en su propio diálogo. Con `--no-default` se salta ese último paso.
- `./scripts/package.sh`: la misma compilación y firma, comprueba la firma y deja `dist/Visor-<versión>.zip` para llevarlo a otro Mac.
- `./scripts/benchmark.sh /carpeta/con/imágenes [vueltas]`: compila en `build/Bench` una copia aparte con la prueba de carga dentro (`-D VISOR_BENCH`) y la pasa por la carpeta anotando memoria y latencia. Esa copia nunca se instala.
- `swiftc -O scripts/generate-test-images.swift -o build/gen && build/gen build/images`: genera el juego de imágenes variadas para `benchmark.sh`.
- `./scripts/forget-builds.sh`: quita del menú «Abrir con» de Finder todas las copias de Visor salvo `/Applications/Visor.app`. Solo borra su registro en Launch Services; las copias siguen en disco.
- `./scripts/bump-version.sh major|minor|patch`: sube la versión en `project.yml` y abre una entrada con la fecha en `CHANGELOG.md`, que hay que rellenar.

Firma: `project.yml` deja la firma del proyecto en ad hoc (`CODE_SIGN_IDENTITY: "-"`) con Hardened Runtime. `install.sh` y `package.sh` vuelven a firmar la app con la identidad de la variable `VISOR_SIGN_IDENTITY` o, si no está definida, con la primera identidad de firma de código del llavero (`security find-identity -v -p codesigning`). Si no hay ninguna, se queda la firma ad hoc.

La CI (`.github/workflows/ci.yml`) corre en cada pull request y en cada push a `main`: `./scripts/test.sh` y una compilación Release que falla si aparece un solo aviso.

Los scripts que compilan cargan `scripts/private-temp.sh` (el mismo fichero en todos los proyectos Swift de Iván): los temporales del compilador, XcodeGen y Xcode van a una carpeta propia de la tanda, que se borra al salir, y las copias de `build/` no quedan en «Abrir con» de Finder. Por eso nunca se lanza `xcodegen` ni `xcodebuild` a mano: siempre el script. Un script nuevo que compile lo carga también, y si tiene su propio `trap … EXIT` llama desde él a `private_temp_clean`.

## Estructura

- `project.yml`: definición del proyecto para XcodeGen (destinos, esquema, versión, firma y ajustes de compilación).
- `App/Sources/ImageDecoder.swift` e `ImageLoader.swift`: leen la cabecera, descodifican al tamaño que se muestra y lo hacen fuera del hilo principal.
- `App/Sources/ImageCanvas.swift`: dibuja la imagen y atiende zoom, arrastre y gestos.
- `App/Sources/ImageWindowController.swift`: una ventana con una imagen y la navegación por la carpeta.
- `App/Sources/ImagePrinter.swift`: imprime la imagen con la hoja de impresión de macOS (⌘P), tal como se ve en pantalla y ajustada al papel.
- `App/Sources/FolderScanner.swift`: lista las imágenes de la carpeta en el orden de Finder.
- `App/Sources/WindowChrome.swift` y `WindowFrameMemory.swift`: esconden la barra de título y recuerdan el sitio y el tamaño de la última ventana.
- `App/Sources/DefaultViewer.swift`: pide a macOS ser la app predeterminada.
- `App/Sources/Benchmark.swift`: la prueba de carga, que solo se compila con `VISOR_BENCH`.
- `App/Resources/`: `Info.plist` y el icono.
- `Tests/`: pruebas XCTest. No hay imágenes en el repositorio: `TestSupport.swift` las crea en memoria.
- `scripts/`: los scripts de arriba.
- `CHANGELOG.md`: una entrada por versión.
- `docs/traspaso.md`: dónde se quedó la última sesión y qué viene.
- `build/`, `dist/` y `Visor.xcodeproj`: se generan y git los ignora.

## Convenciones de este proyecto

- Identificador de bundle: `com.ivanjlm.visor` (el de las pruebas, `com.ivanjlm.visor.tests`).
- La versión vive en `project.yml`: `MARKETING_VERSION` (1.4.0) y `CURRENT_PROJECT_VERSION` (6, sube de uno en uno). `Info.plist` las toma de ahí. Se cambian con `bump-version.sh`, nunca a mano. No hay etiquetas de git.
- La interfaz, los comentarios del código, el `README.md`, el `CHANGELOG.md` y los mensajes de commit están en inglés. El commit de una versión se titula «Visor 1.4.0: ...».
- En el historial cada cambio entra por una rama y un pull request fusionado con commit de fusión.
- Solo Apple Silicon (`arm64`), macOS 15 o posterior, Swift en modo 5. AppKit a mano, sin nib ni dependencias externas.
- Los tipos que abre están en `Info.plist`: `public.image` y una lista de formatos concretos (JPEG, HEIC, PNG, GIF, WebP, AVIF, TIFF, JPEG XL, RAW de cámara, PSD y más), todos como visor.
- Imprimir no descodifica nada hasta que se pide ni guarda un mapa de bits mientras la hoja está abierta: dibuja en el papel los píxeles del fichero, que ImageIO descodifica al dibujarlos. Con una hoja abierta, `validateMenuItem` desactiva las órdenes de la ventana para que las flechas y ⌘⌫ lleguen a los campos de la hoja.
- No modifica las imágenes: girar y voltear solo afectan a la vista. Lo único que toca en disco es «Move to Trash», que manda el fichero a la papelera.
- Regla de memoria del README y de `ImageLoader.swift`: una sola cola de descodificación para todas las ventanas y, como mucho, dos mapas de bits por ventana (el que se ve y el siguiente).
- No pide ningún permiso de macOS: no tiene sandbox, ni fichero de entitlements, ni descripciones de uso en `Info.plist`.
- No guarda datos propios. Sus preferencias están en el dominio `com.ivanjlm.visor`: `AskedToBecomeDefault` (ya ofreció ser la app predeterminada) y `LastWindowFrame` (sitio y tamaño de la última ventana). No tiene ventana de ajustes.
- Las pruebas se ejecutan dentro de la propia app: `AppDelegate` lo detecta por `XCTestConfigurationFilePath`. En las pruebas y en la copia de `benchmark.sh`, `WindowFrameMemory` no toca las preferencias reales, para no mover la ventana de la persona. La prueba que guarda un marco usa ajustes propios en un fichero dentro de su carpeta temporal, que borra al acabar: una suite de `UserDefaults` con un nombre a secas deja un `.plist` en `~/Library/Preferences` que nadie quita, así que en las pruebas la suite se nombra siempre con una ruta.

## Trampas

- Xcode registra en macOS cada app que compila, así que cada compilación aparecería como un Visor más en «Abrir con» de Finder. `install.sh`, `package.sh`, `test.sh` y `benchmark.sh` ya llaman a `forget-builds.sh`; tras compilar de cualquier otra forma (Xcode, una carpeta de pruebas) hay que ejecutarlo a mano (README y versión 1.3.1).
- La terminación automática está quitada desde la 1.2.0: con ella macOS podía cerrar Visor por su cuenta mientras su única ventana estaba minimizada o en otro espacio.
- Cambiar la app predeterminada exige siempre la confirmación de la persona en los diálogos de macOS: `--make-default` no sirve sin nadie delante. Visor pide primero el tipo genérico de imagen y solo después, uno a uno, los formatos comunes que sigan abriéndose en otra app (`DefaultViewer.swift`).
