# Convoca

App Flutter para organizar eventos con grupos: creas un grupo, invitas con un
código, los administradores publican eventos y anuncios, y los miembros
confirman asistencia (Voy / Tal vez / No voy) con conteos en tiempo real.

**Stack:** Flutter · Riverpod 3 · go_router · Firebase Auth · Cloud Firestore.
Solo usa funciones gratuitas de Firebase (plan Spark): **sin Cloud Functions,
sin FCM, sin Storage**.

---

## Configuración

Requisitos: Flutter 3.44+ (Dart 3.12), un emulador o dispositivo Android, y
la Firebase CLI si vas a desplegar las reglas.

1. **Dependencias**
   ```bash
   flutter pub get
   ```
2. **Firebase** (proyecto `finalproject-46466`, ya configurado con
   `flutterfire configure`; `lib/firebase_options.dart` y
   `android/app/google-services.json` ya están en el repo). En la consola de
   Firebase:
   - *Authentication → Sign-in method* → habilita **Correo electrónico/contraseña**.
   - *Firestore Database* → crea la base de datos (modo producción).
3. **Desplegar las reglas de seguridad**
   ```bash
   firebase login
   firebase deploy --only firestore:rules --project finalproject-46466
   ```
   No hacen falta índices compuestos: las consultas usan un solo filtro y el
   orden se hace en el cliente.
4. **Ejecutar**
   ```bash
   flutter run
   ```

### Verificación

```bash
flutter analyze          # 0 errores, 0 advertencias
flutter test             # pruebas unitarias de validadores

# Pruebas de las reglas en el emulador local (requiere Java y Node):
cd rules_test && npm install && npm test   # 19 casos
```

Las pruebas de reglas usan el proyecto ficticio `demo-convoca` en el emulador,
así que nunca tocan la base de datos real.

---

## Estructura

```
lib/
  main.dart                 Inicializa Firebase + ProviderScope
  app.dart                  MaterialApp.router, tema Material 3, locale es
  router.dart               go_router con redirect según la sesión
  core/                     validadores, mensajes de error, formato de fechas, widgets comunes
  models/                   AppUser, Group, GroupEvent, Rsvp, Announcement
  data/                     repositorios de Firestore/Auth + providers de Riverpod
  features/
    auth/                   login_screen, splash_screen
    groups/                 groups_screen, group_forms (crear / unirse)
    events/                 group_events_screen, event_detail_screen, event_form_screen
    profile/                profile_screen
firestore.rules             reglas de seguridad
rules_test/                 pruebas de las reglas (emulador)
```

## Modelo de datos (Firestore, NoSQL)

```
users/{uid}
  name, email, createdAt, updatedAt

groups/{groupId}
  name, description, inviteCode, createdBy, createdAt
  members:   { <uid>: "admin" | "member", ... }   ← roles
  memberIds: [ <uid>, ... ]                       ← mismas llaves, para consultar "mis grupos"

inviteCodes/{code}                                ← código de 6 caracteres → grupo
  groupId

events/{eventId}
  groupId, title, description, location, startsAt, createdBy, createdAt, updatedAt

events/{eventId}/rsvps/{uid}                      ← un documento por usuario
  status: "yes" | "no" | "maybe", name, updatedAt

events/{eventId}/announcements/{announcementId}
  text, authorId, authorName, createdAt
```

Decisiones de diseño:
- **`members` + `memberIds`:** el mapa guarda los roles; la lista existe porque
  Firestore solo puede consultar "grupos donde estoy" con `array-contains`. Las
  reglas exigen que ambos cambien juntos.
- **`inviteCodes/{code}`:** quien no es miembro no puede leer el grupo, así que
  el código se resuelve en una colección aparte que permite `get` pero no `list`
  (no se pueden enumerar los códigos).
- **RSVP con id = uid:** cada usuario tiene un único documento, así que
  responder otra vez sobrescribe y los conteos no se duplican.
- **Conteos en el cliente:** se escucha la subcolección `rsvps` con
  `snapshots()` y se cuenta en el dispositivo. Así no hacen falta Cloud
  Functions (que requieren plan de pago).
- **Nombres desnormalizados** en RSVP y anuncios para no hacer lecturas extra.
  Si cambias tu nombre, las respuestas ya enviadas conservan el anterior hasta
  que vuelvas a responder.

---

## Cómo se cumple cada punto

| Requisito | Dónde / cómo |
|---|---|
| **Flutter + Riverpod** | `ProviderScope` en `main.dart`. Repositorios expuestos con `Provider`; datos en vivo con `StreamProvider` / `StreamProvider.autoDispose.family` (`data/*.dart`). Las pantallas son `ConsumerWidget` / `ConsumerStatefulWidget`. |
| **go_router** | `router.dart`: rutas anidadas `/groups/:groupId/events/:eventId[/edit]`, `events/new`, `/profile`. `redirect` + `refreshListenable` conectados a `authStateProvider` protegen las rutas. |
| **firebase_auth / cloud_firestore** | `data/auth_repository.dart`, `user_repository.dart`, `group_repository.dart`, `event_repository.dart`. |
| **Sin Cloud Functions, FCM ni funciones de pago** | Solo Auth (email) + Firestore. Conteos e invitaciones resueltos en el cliente y protegidos con reglas. |
| **UI en español, Material 3** | `useMaterial3: true`, `ColorScheme.fromSeed`, tema claro y oscuro. `flutter_localizations` con `locale: es` (los selectores de fecha y hora salen en español). Todos los textos y errores están en español. |
| **1. Login / Registro** | `features/auth/login_screen.dart`: alternador Iniciar sesión / Registrarse, validación (correo, contraseña ≥ 6, confirmación, nombre) en `core/validators.dart`, mensajes de `FirebaseAuthException` traducidos en `core/errors.dart`, recuperación de contraseña. **Sesión persistente:** Firebase Auth guarda la sesión en el dispositivo; `authStateChanges()` la restaura al abrir la app y el router salta directo a *Mis grupos* (con splash mientras carga). |
| **2. Mis grupos** | `features/groups/groups_screen.dart`: lista en vivo (`memberIds array-contains uid`). **Crear grupo** (batch atómico grupo + código único). **Unirse por código** (`inviteCodes/{code}` → actualización que agrega solo al propio usuario como `member`). Copiar código, rol visible. |
| **3. Eventos del grupo (tiempo real)** | `features/events/group_events_screen.dart` + `EventRepository.watchGroupEvents()` usa `.where('groupId', ==).snapshots()`. Secciones Próximos / Pasados; cualquier cambio aparece al instante. |
| **4. Detalle de evento** | `features/events/event_detail_screen.dart`: RSVP con `SegmentedButton` (Voy / Tal vez / No voy, se puede deseleccionar), **conteos en vivo** desde el stream de `rsvps`, lista de quién respondió. **Anuncios** en vivo, ordenados por fecha; los admins los publican y eliminan. |
| **5. Crear evento (solo admins)** | `features/events/event_form_screen.dart` (también sirve para editar). Botón y pantalla solo para admins en la UI y **garantizado por las reglas** (`members[uid] == 'admin'`). Validación de título, longitudes y fecha futura. |
| **6. Perfil** | `features/profile/profile_screen.dart`: editar nombre (`users/{uid}` + `displayName`), cerrar sesión con confirmación. |
| **Modelo NoSQL** | `users`, `groups` (mapa `members` con roles), `events`, `events/{id}/rsvps`, `events/{id}/announcements` (ver arriba). |
| **firestore.rules: solo miembros leen** | `groups`: `read` si `uid in memberIds`. `events`, `rsvps`, `announcements`: `read` si `isMemberOf(groupId)` (consulta el grupo con `get()`). |
| **firestore.rules: solo admins crean/editan eventos** | `events`: `create`/`update` si `isAdminOf(groupId)`, más validación de campos; `groupId`, `createdBy` y `createdAt` no se pueden cambiar. Los anuncios también son solo para admins. |
| **Otras protecciones** | Nadie puede ascenderse a admin ni agregar a otros; cada usuario escribe solo su RSVP y su perfil; los códigos no se pueden listar; todo lo demás se deniega por defecto. Verificado con 19 pruebas en `rules_test/`. |
| **Commits por paso** | `git log`: auth → groups → events list → detail + RSVP → create event → profile → rules tests → README. |
| **`flutter analyze` sin errores** | `No issues found!` |

---

## Limitaciones conocidas

- No se pueden borrar eventos ni grupos, ni salir de un grupo (no se pedía, y
  borrar subcolecciones desde el cliente sin Cloud Functions deja documentos
  huérfanos).
- Cualquiera que conozca el `groupId` interno puede unirse como `member`. Ese
  id solo se obtiene con el código de invitación, y los códigos no se pueden
  listar.
- Solo está configurado para Android (y opciones de iOS). Web y escritorio no
  están configurados en `firebase_options.dart`.
