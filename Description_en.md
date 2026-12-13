/teamwork Build a cross-platform mobile application for Android and iOS using Flutter named "FiberPatrol" (Tuần tra cáp quang) for telecommunications technicians inspecting fiber-optic cable routes. All user-facing UI text, alerts, and labels must be in Vietnamese.

### 1. Technical Architecture & Stack (Offline-First)
- **Framework:** Flutter (latest stable) using Clean Architecture and Riverpod for state management.
- **Local Device Database:** SQLite (via `drift` or `sqflite`) acting as the single source of truth so the app functions reliably in cellular dead zones.
- **Flexible Data Synchronization Layer (`ISyncRepository`):**
  1. **`SupabaseStagingSyncAdapter` (Default - Staging Cloud):** Use Supabase (Auth, PostgreSQL, Storage) as a temporary staging buffer. Include a session completion status (`completed`) and document the JSON payload contract + Database Webhook flow so our internal Web Management Server can automatically ingest completed patrol data + photos and invoke an API cleanup routine to purge temporary records and files from Supabase immediately after successful ingestion.
  2. **`DirectServerSyncAdapter` (Ready-to-Switch Direct Server Adapter):** Provide a complete, pre-built adapter implementation targeting an internal Server REST API (configurable via Base URL and Auth Token) so we can switch from the staging cloud to direct server submission anytime without modifying business logic.
- **Maps & Background GPS:** `geolocator` combined with Foreground Service / Background Location (`flutter_background_geolocation` or `workmanager` + platform location stream) for continuous coordinate recording when the screen is locked or the app runs in the background; `flutter_map` (OpenStreetMap) or `google_maps_flutter` for map and route rendering.

### 2. Core Functional Requirements

#### A. Technician Authentication & Identity
- Authenticate via **Email and Password** (using Supabase Auth), persisting the session token locally so technicians can open and operate the app in zero-signal areas.
- Automatically attach technician identity metadata (Email, User ID, Technician Name) to every patrol session and final report.

#### B. Pre-loading Reference Cable Routes (Optional)
- Allow technicians to optionally select and import a reference cable route file from device storage onto the map prior to starting a patrol, supporting all 3 formats:
  1. **`.kml`:** Parse `<LineString>` elements to draw the cable path polyline and `<Placemark>` elements to render waypoint markers (poles, splice closures, stations).
  2. **`.geojson`:** Parse `LineString`, `MultiLineString`, and `Point` geometries.
  3. **`.csv` (Ordered Coordinate List):** Parse ordered waypoint rows (auto-detecting common headers such as `lat`/`latitude`, `lng`/`lon`/`longitude`, and optional `name`/`stt`/`note`), automatically connecting points into a route polyline on the map along with waypoint markers.
- Cache imported reference routes locally so they remain visible offline.

#### C. Background GPS Tracking & Dead-Zone Buffering
- Support Start, Pause, Resume, and End actions for a patrol session (input/select route code or patrol title and initial notes).
- Record raw GPS coordinates (`latitude`, `longitude`, `altitude`, `accuracy`, `speed`, `timestamp`) at configurable intervals (default: every 10 seconds or 15 meters) even when backgrounded or when the device screen is locked.
- **Cellular Dead-Zone Handling:** When network connectivity drops, silently persist all raw GPS waypoints into the local SQLite queue with `sync_status = pending`. Monitor connectivity (`connectivity_plus`) and automatically batch-sync queued coordinates to the cloud as soon as cellular/Wi-Fi signal returns.

#### D. Field Photo Capture with Watermark & Flexible Sync
- Capture photos directly inside the app during an active patrol (with an optional short note per photo if needed).
- Automatically process every captured photo to burn a clean **watermark overlay** directly onto the JPEG corner containing **only GPS coordinates (Latitude, Longitude) and Date/Time timestamp** (do NOT burn route names or incident labels onto the image; also write GPS/time metadata into EXIF).
- Support two configurable photo sync modes with an easy toggle in the UI:
  1. **Automatic Sync:** Upload watermarked photos to the cloud automatically whenever online.
  2. **Manual Sync:** Hold photos in a local queue with a pending-count badge and let the technician tap **"Đồng bộ ảnh ngay"** (Sync Photos Now) with a progress indicator.
- **Device Storage Management:** Once photos and reports have successfully synced to the Cloud/Server, the app must **NOT automatically delete original photos from the phone**—only mark them as "Đã đồng bộ" (Synced) and provide an interface for the user to manually select and delete local photos when desired.

#### E. End-of-Patrol Summary & Server Report Submission
- When tapping End Patrol, display a comprehensive summary screen showing total distance, elapsed duration, full route polyline on the map, all captured photos, and a **General Patrol Notes** input field.
- Upon tapping **"Gửi báo cáo tuần tra"** (Submit Patrol Report), package the complete patrol dataset (technician identity, full ordered sequence of recorded GPS coordinates, photo list with timestamps/coordinates, and overall notes) and push the finalized report to the Cloud/Server to complete handover to the web management system.

### 3. Teamwork Execution Instructions (`/teamwork`)
Divide responsibilities cleanly across specialized agents (Architecture & Data/Sync Adapters, Background GPS & Offline Queue Service, KML/GeoJSON/CSV Route Parser & Map, Camera & Watermark Pipeline, Vietnamese UI & Reporting).
**First, present: (1) Project folder structure, (2) SQLite database schema, (3) JSON payload contract & Supabase-to-Internal-Server Webhook/Cleanup flow, and (4) Step-by-step implementation plan for my approval before writing any code.**

