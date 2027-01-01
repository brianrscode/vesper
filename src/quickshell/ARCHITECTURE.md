# Arquitectura de Vesper

Vertical slice: cada carpeta es un **slice** (como una app de Django) que contiene todo
lo necesario para una característica: sus datos (servicio), su UI y sus puertas de entrada
externas (IPC / atajos). Mismo criterio que Django: el proyecto ensambla, las apps no se
conocen entre sí.

## Reglas

1. **Un slice funcional solo importa `core/` y `components/`.** Nunca otro slice.
2. **Solo `shell/`, `bar/`, `center/` y `lockscreen/` importan slices**, porque componen la interfaz
   (píldora, barra, panel central y lock screen; en `lockscreen/` solo lo hacen `LockStatus.qml` y `LockPowerMenu.qml`),
   y `shell.qml` instancia los controllers. Son el equivalente a `INSTALLED_APPS` / `urls.py`.
3. **`core/` nunca importa un slice.** Solo contiene lo que usan todos: `Theme`, `Mode`,
   `Compositor`, `I18n`.

`center/` es una excepción de composición: puede importar vistas y servicios de otros slices,
pero no asume su lógica ni duplica sus acciones. Los slices de funcionalidad siguen aislados.

Corolario: si algo lo usan dos o más slices, sube a `core/` (o a `components/` si es un
widget genérico). Si lo usa uno solo, vive dentro de ese slice, aunque sea un servicio.

## Piezas de un slice

| Archivo | Rol | Ejemplo |
|---|---|---|
| `XService.qml` | Datos y acciones (singleton). No conoce la UI ni `Mode`. | `audio/AudioService.qml` |
| `XStatus.qml` | Lo que muestra en la barra. | `audio/AudioStatus.qml` |
| `XView.qml` | Contenido de la píldora. **Declara su propio `implicitWidth/Height`.** | `audio/VolumeView.qml` |
| `XController.qml` | Puertas de entrada externas: `IpcHandler`, `GlobalShortcut`. Llama al servicio y a `Mode`. | `audio/AudioController.qml` |
| `qmldir` | Lista lo que el slice expone y marca los singletons. | |

Los tamaños viven en cada `XView`; nunca hay una tabla de tamaños en `shell/` o `core/`.
Un `IpcHandler` nunca va en un servicio: un singleton no existe hasta que alguien lo
menciona, y el controller se instancia en `shell.qml`, así que siempre está vivo.

## Imports

- Siempre por carpeta: `import "../core"` (sin alias). Para otro slice (solo en `shell/`,
  `bar/` y `center/`): `import "../audio" as AudioSlice`.
- Nada de qmldir en la raíz ni de `import ".."`.
- Un singleton nuevo = `pragma Singleton` en el archivo **y** `singleton Nombre 1.0 Archivo.qml`
  en el `qmldir` de su carpeta.

## Modos (la isla)

`core/Mode.qml` solo guarda *qué modo está activo y en qué pantalla*; no conoce ningún modo
concreto. Los modos existentes viven en **`shell/ModeRegistry.qml`**, el único lugar con la
lista: vista, forma (`pill`/`card`/`bare`), posición, foco, si es modal y si se cierra solo.
`Shell.qml` solo lee ese registro; no tiene un `if` por modo.

- Los slices piden un modo por nombre: `Mode.show("volume")`, `Mode.toggle("launcher")`.
- `modal: true` = un clic fuera del panel lo cierra (la ventana cubre la pantalla, transparente,
  y solo captura clics en ese caso). `autoClose` = ms para cerrarse solo (indicadores).
- Un nombre que no está en el registro se ignora y `Mode` avisa con `console.warn`.
- Indicadores (volumen, brillo): los slices llaman a `Mode.showIndicator(name)`. Si la pantalla
  con foco tiene una ventana en pantalla completa (`core/Fullscreen.qml`), `Mode` emite
  `floatingIndicatorRequested` y el slice `osd/` muestra un popup flotante abajo al centro, en
  la capa Overlay; la barra no cambia. Si no, se comporta como `Mode.show(name)`. `osd/` no
  importa otros slices: `shell.qml` le pasa las vistas (`FullscreenOsd.views`). Si una vista
  expone `expandable` (la de brillo abre el panel `displays` con un clic), el OSD la pone en
  `false`: la isla queda tapada por la aplicación en pantalla completa.

## Colores

Las vistas (`XView`) toman sus colores de `Theme`; `shell/` no les inyecta colores. Para
cambiar el aspecto de una vista, se edita esa vista o `Theme`.

## Añadir un slice nuevo

1. Crear la carpeta con su `XService`, `XStatus`/`XView`, `XController` y `qmldir`.
2. Instanciar su controller en `shell.qml`.
3. Mostrar su `XStatus` en `bar/BarContent.qml`.
4. Si tiene vista en la isla: una entrada en `shell/ModeRegistry.qml`.

## Pendiente conocido

- Notificaciones: siguen con su propia paleta (`notifications/config.js`) en vez de `Theme`.
