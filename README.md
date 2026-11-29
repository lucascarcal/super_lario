# Super Lario 🍄

Videojuego 3D multiplataforma estilo Super Mario construido con **Flutter** y **flutter_scene** (Flutter GPU + Impeller / WebGL2).

## Requisitos

- Flutter **3.47+** (probado en Flutter **3.50.1** / Dart **3.14.0**)
- Impeller habilitado (por defecto en iOS, macOS, Windows, Linux y Android Vulkan API 29+)
- **Web** soportado mediante el backend WebGL2 integrado de `flutter_scene`

## Primeros pasos (en tu terminal local)

Como el repo se inicializó desde cero, genera los runners nativos y descarga las dependencias ejecutando en `C:\Users\lucas\Developer\super_lario`:

```powershell
flutter create . --project-name super_lario --org com.lucascarcal
flutter pub get
dart run flutter_scene:init
```

> `flutter create .` conservará `pubspec.yaml`, `lib/` y `test/` sin sobrescribirlos y añadirá las carpetas `android/`, `ios/`, `macos/`, `windows/`, `linux/` y `web/`.

## Habilitar Flutter GPU por plataforma

Para desarrollo rápido puedes lanzar la app con el flag CLI:

```powershell
flutter run --enable-flutter-gpu
```

Para habilitarlo de forma permanente en builds de producción:

- **Windows** (`windows/runner/main.cpp`):
  ```cpp
  flutter::DartProject project(L"data");
  project.set_enable_flutter_gpu(true);
  ```
- **Android** (`android/app/src/main/AndroidManifest.xml`, dentro de `<application>`):
  ```xml
  <meta-data
      android:name="io.flutter.embedding.android.EnableFlutterGPU"
      android:value="true" />
  ```
- **iOS / macOS** (`ios/Runner/Info.plist` y `macos/Runner/Info.plist`, dentro del `<dict>` raíz):
  ```xml
  <key>FLTEnableFlutterGPU</key>
  <true/>
  ```
- **Linux** (`linux/runner/my_application.cc`):
  ```c
  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_enable_flutter_gpu(project, TRUE);
  ```
- **Web**: No requiere configuración adicional (usa WebGL2 automáticamente).

## Controles

- **Teclado (Desktop / Web)**: `A` / `D` o `←` / `→` (y `W` / `S` o `↑` / `↓` para mover en 3D lateral-profundo), `Espacio` para saltar, `Shift` para correr, `R` para reiniciar.
- **Táctil (Móvil / Tablet)**: Cruceta virtual y botón **JUMP** en pantalla.

## Estructura del proyecto

- `lib/main.dart` — Punto de entrada y pantalla principal del juego.
- `lib/game/lario_world.dart` — Simulación 3D pura en Dart: física, gravedad, colisiones AABB, bloques `?`, monedas, enemigos *Shroomba* y meta con bandera.
- `lib/game/lario_scene_builder.dart` — Construcción y sincronización del grafo 3D de `flutter_scene` (`Node`, `Mesh`, `PhysicallyBasedMaterial`, `DirectionalLight`, `PerspectiveCamera`).
- `lib/ui/game_hud.dart` — HUD retro estilo Super Mario y controles táctiles multiplataforma.
- `test/lario_world_test.dart` — Tests unitarios de física, colisiones, bloques y reglas del nivel.
