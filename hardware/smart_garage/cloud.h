// Firebase communications run on a separate FreeRTOS task. The local control
// loop continues to work when Wi-Fi, authentication or Firebase is unavailable.
static String firebaseToken;
static unsigned long authenticatedAt = 0;
static portMUX_TYPE tokenMux = portMUX_INITIALIZER_UNLOCKED;
static char sharedFirebaseToken[2048] = {};
static bool fastTaskRunning = false;
static Preferences gateRequestStore;
static Preferences scheduleStore;
static Preferences temperatureStore;
static bool databaseRequest(const String &path, const char *method,
                            const String &body, String &response);
static bool databaseRequestWithToken(const String &token, const String &path,
                                     const char *method, const String &body, String &response);
static void fastCloudTask(void *parameter);

static void checkGateRequest(const String &token) {
  String response;
  if (!databaseRequestWithToken(token, "/devices/gate_module/commands/manualRequest", "GET", "", response)) return;
  JsonDocument request;
  if (deserializeJson(request, response)) return;
  const char *id = request["id"] | "";
  const char *action = request["action"] | "";
  int64_t expiresAt = request["expiresAt"] | int64_t(0);
  int64_t nowMs = int64_t(time(nullptr)) * 1000;
  if (strlen(id) == 0 || strlen(id) > 40 || expiresAt <= nowMs || expiresAt > nowMs + 15000) return;
  int command = strcmp(action, "OPEN") == 0 ? 1 : strcmp(action, "CLOSE") == 0 ? 2 : 0;
  if (command == 0) return;
  if (gateRequestStore.getString("lastId", "") == id) return;
  portENTER_CRITICAL(&snapshotMux);
  bool requestPending = sharedGateRequest != 0;
  portEXIT_CRITICAL(&snapshotMux);
  if (requestPending) return;
  // Record before acting so a reconnect or restart cannot replay the request.
  if (gateRequestStore.putString("lastId", id) == 0) return;
  portENTER_CRITICAL(&snapshotMux);
  sharedGateRequest = command;
  sharedGateRequestExpiresAt = expiresAt;
  strlcpy(sharedGateRequestId, id, sizeof(sharedGateRequestId));
  portEXIT_CRITICAL(&snapshotMux);
}

static bool httpsRequest(const String &url, const char *method,
                         const String &payload, String &response) {
  WiFiClientSecure client;
  client.setCACert(GOOGLE_ROOT_CA);
  HTTPClient http;
  http.setConnectTimeout(4000);
  http.setTimeout(4000);
  if (!http.begin(client, url)) return false;
  http.addHeader("Content-Type", "application/json");
  int status = 0;
  if (strcmp(method, "POST") == 0) status = http.POST(payload);
  else if (strcmp(method, "PUT") == 0) status = http.PUT(payload);
  else status = http.GET();
  if (status > 0) response = http.getString();
  http.end();
  return status >= 200 && status < 300;
}

static bool firebaseSignIn() {
  JsonDocument request;
  request["email"] = FIREBASE_DEVICE_EMAIL;
  request["password"] = FIREBASE_DEVICE_PASSWORD;
  request["returnSecureToken"] = true;
  String body, response;
  serializeJson(request, body);
  if (!httpsRequest(String("https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=") + FIREBASE_API_KEY,
                    "POST", body, response)) return false;
  JsonDocument result;
  if (deserializeJson(result, response) || !result["idToken"].is<const char *>()) return false;
  firebaseToken = result["idToken"].as<String>();
  authenticatedAt = millis();
  return firebaseToken.length() > 0;
}

static bool databaseRequest(const String &path, const char *method,
                            const String &body, String &response) {
  return databaseRequestWithToken(firebaseToken, path, method, body, response);
}

static bool databaseRequestWithToken(const String &token, const String &path,
                                     const char *method, const String &body, String &response) {
  return httpsRequest(String(FIREBASE_DATABASE_URL) + path + ".json?auth=" + token,
                      method, body, response);
}

static bool putDocument(const String &path, JsonDocument &doc) {
  String body, ignored;
  serializeJson(doc, body);
  return databaseRequest(path, "PUT", body, ignored);
}

static void setServerTimestamp(JsonDocument &doc) {
  doc["lastSeen"][".sv"] = "timestamp";
}

static bool publishSnapshot(const GarageSnapshot &snapshot) {
  bool ok = true;
  JsonDocument slots;
  for (int i = 0; i < 3; ++i) slots[String("slot") + String(i + 1)] = snapshot.slots[i];
  ok &= putDocument("/devices/slots_module/sensors", slots);
  JsonDocument gate;
  gate["distanceValid"] = snapshot.distanceValid;
  if (snapshot.distanceValid) gate["distance"] = snapshot.distance;
  ok &= putDocument("/devices/gate_module/sensors", gate);
  // The fast task publishes the gas alert; retain a fallback if it cannot start.
  if (!fastTaskRunning) {
    JsonDocument safety;
    safety["fireAlert"] = snapshot.gas;
    ok &= putDocument("/devices/safety_module/sensors", safety);
  }
  const char *modules[] = {"slots_module", "gate_module", "safety_module", "lighting_module"};
  for (int i = 0; i < 4; ++i) {
    JsonDocument status;
    setServerTimestamp(status);
    if (i == 1) {
      status["position"] = snapshot.gateOpen ? "open" : "closed";
      status["manualHold"] = snapshot.gateManualHold;
      if (snapshot.gateRequestResult != 0) {
        status["lastCommandId"] = snapshot.gateRequestId;
        const char *results[] = {"none", "opened", "closed", "blocked", "storage_error"};
        status["lastCommandResult"] = results[snapshot.gateRequestResult];
      }
    }
    if (i == 3) {
      status["lightOn"] = snapshot.lightsOn;
      status["motion"] = snapshot.motion;
    }
    ok &= putDocument(String("/devices/") + modules[i] + "/status", status);
  }
  JsonDocument temperatureStatus;
  setServerTimestamp(temperatureStatus);
  temperatureStatus["valid"] = snapshot.temperatureValid;
  temperatureStatus["high"] = snapshot.temperatureHigh;
  if (snapshot.temperatureValid) temperatureStatus["temperatureC"] = snapshot.temperatureC;
  ok &= putDocument("/devices/temperature_module/status", temperatureStatus);
  return ok;
}

// A short detection is retained until Firebase has accepted it. Keep the alert
// visible briefly so the foreground app can observe it, even if the sensor has
// already cleared. Very old, cleared events are not replayed after an outage.
static void fastCloudTask(void *parameter) {
  (void)parameter;
  uint32_t deliveredEvent = 0;
  unsigned long lastAlertSent = 0;
  unsigned long lastTimingLog = 0;
  bool alertWasSent = false;
  for (;;) {
    unsigned long cycleStarted = millis();
    char tokenBuffer[sizeof(sharedFirebaseToken)];
    portENTER_CRITICAL(&tokenMux);
    memcpy(tokenBuffer, sharedFirebaseToken, sizeof(tokenBuffer));
    portEXIT_CRITICAL(&tokenMux);
    if (WiFi.status() == WL_CONNECTED && tokenBuffer[0] != '\0') {
      const String token(tokenBuffer);
      bool active;
      bool ready;
      uint32_t event;
      unsigned long eventAt;
      portENTER_CRITICAL(&snapshotMux);
      active = sharedGasActive;
      ready = sharedSnapshotReady;
      event = sharedGasEvent;
      eventAt = sharedGasEventAt;
      portEXIT_CRITICAL(&snapshotMux);
      if (!ready) {
        vTaskDelay(pdMS_TO_TICKS(1000));
        continue;
      }
      if (!active && event != deliveredEvent && millis() - eventAt > 60000UL) {
        deliveredEvent = event;
      }
      bool newEvent = event != deliveredEvent;
      bool held = alertWasSent && millis() - lastAlertSent < 5000UL;
      bool alert = active || newEvent || held;
      JsonDocument gas;
      gas["fireAlert"] = alert;
      String body, response;
      serializeJson(gas, body);
      if (databaseRequestWithToken(token, "/devices/safety_module/sensors", "PUT", body, response)) {
        if (active || newEvent) {
          deliveredEvent = event;
          lastAlertSent = millis();
          alertWasSent = true;
        }
      } else {
        Serial.println("Gas alert upload failed; retrying.");
      }
      checkGateRequest(token);
    }
    // Target a one-second cycle; slow HTTPS requests can take longer.
    unsigned long elapsed = millis() - cycleStarted;
    if (millis() - lastTimingLog >= 15000UL) {
      Serial.printf("[Firebase] Gas/gate cycle: %lu ms\n", elapsed);
      lastTimingLog = millis();
    }
    vTaskDelay(pdMS_TO_TICKS(elapsed < 1000UL ? 1000UL - elapsed : 10UL));
  }
}

// A fixed 120-slot ring prevents unbounded database growth. Each sample has a
// Firebase server timestamp; a missing distance means the sensor timed out.
static bool publishHistory(const GarageSnapshot &snapshot) {
  JsonDocument sample;
  sample["time"][".sv"] = "timestamp";
  sample["slot1"] = snapshot.slots[0];
  sample["slot2"] = snapshot.slots[1];
  sample["slot3"] = snapshot.slots[2];
  sample["motion"] = snapshot.motion;
  sample["gas"] = snapshot.gas;
  sample["lightOn"] = snapshot.lightsOn;
  sample["gateOpen"] = snapshot.gateOpen;
  if (snapshot.temperatureValid) sample["temperatureC"] = snapshot.temperatureC;
  if (snapshot.distanceValid) sample["distance"] = snapshot.distance;
  return putDocument(String("/history/samples/") + String((time(nullptr) / 60) % 120), sample);
}

static void updateSchedule() {
  String response;
  if (!databaseRequest("/schedules/lights", "GET", "", response)) return;
  JsonDocument schedule;
  if (deserializeJson(schedule, response)) return;
  // Absence means no schedule; preserve the last valid settings on read errors.
  if (schedule.isNull()) {
    portENTER_CRITICAL(&snapshotMux);
    bool wasEnabled = sharedScheduleEnabled;
    sharedScheduleEnabled = false;
    portEXIT_CRITICAL(&snapshotMux);
    if (wasEnabled) scheduleStore.putBool("enabled", false);
    return;
  }
  if (!schedule["enabled"].is<bool>() || !schedule["startMinute"].is<int>() ||
      !schedule["endMinute"].is<int>()) return;
  bool enabled = schedule["enabled"];
  int start = schedule["startMinute"];
  int end = schedule["endMinute"];
  if (start < 0 || start > 1439 || end < 0 || end > 1439 || start == end) return;
  portENTER_CRITICAL(&snapshotMux);
  bool changed = sharedScheduleEnabled != enabled || sharedScheduleStart != start || sharedScheduleEnd != end;
  sharedScheduleEnabled = enabled;
  sharedScheduleStart = start;
  sharedScheduleEnd = end;
  portEXIT_CRITICAL(&snapshotMux);
  if (changed) {
    scheduleStore.putInt("start", start);
    scheduleStore.putInt("end", end);
    scheduleStore.putBool("enabled", enabled);
  }
}

void cloudTask(void *parameter) {
  (void)parameter;
  if (strlen(WIFI_SSID) == 0 || strlen(FIREBASE_DEVICE_EMAIL) == 0 ||
      strlen(FIREBASE_DEVICE_PASSWORD) == 0 || strlen(FIREBASE_API_KEY) == 0) {
    Serial.println("Cloud disabled: fill in config.h. Local controls remain active.");
    vTaskDelete(nullptr);
    return;
  }
  WiFi.mode(WIFI_STA);
  if (!gateRequestStore.begin("garage-gate", false)) {
    Serial.println("Gate request storage unavailable; remote gate opening disabled.");
  }
  if (scheduleStore.begin("garage-schedule", false)) {
    int start = scheduleStore.getInt("start", 0);
    int end = scheduleStore.getInt("end", 0);
    bool enabled = scheduleStore.getBool("enabled", false);
    portENTER_CRITICAL(&snapshotMux);
    sharedScheduleEnabled = enabled && start >= 0 && start < 1440 && end >= 0 && end < 1440 && start != end;
    sharedScheduleStart = start;
    sharedScheduleEnd = end;
    portEXIT_CRITICAL(&snapshotMux);
  }
  bool temperatureStoreReady = temperatureStore.begin("garage-temp", false);
  if (temperatureStoreReady) {
    float storedThreshold = temperatureStore.getFloat("threshold", 35.0f);
    if (storedThreshold >= 30.0f && storedThreshold <= 100.0f) {
      portENTER_CRITICAL(&snapshotMux);
      sharedTemperatureThreshold = storedThreshold;
      portEXIT_CRITICAL(&snapshotMux);
    }
  }
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  fastTaskRunning = xTaskCreatePinnedToCore(fastCloudTask, "firebase-fast", 10240,
                                           nullptr, 1, nullptr, 0) == pdPASS;
  if (!fastTaskRunning) Serial.println("Fast cloud task unavailable; using slower updates.");
  // Africa/Cairo: DST starts on the last Friday in April and ends on the last
  // Friday in October. Update this if the project uses another time zone.
  configTzTime("EET-2EEST,M4.5.5/0,M10.5.5/0", "pool.ntp.org", "time.google.com");
  unsigned long lastHistory = millis() - 60000UL;
  unsigned long lastSchedule = millis() - 30000UL;
  for (;;) {
    unsigned long cycleStarted = millis();
    if (WiFi.status() != WL_CONNECTED || time(nullptr) < 1700000000) {
      portENTER_CRITICAL(&snapshotMux);
      sharedManualLight = false;
      portEXIT_CRITICAL(&snapshotMux);
      vTaskDelay(pdMS_TO_TICKS(2000));
      continue;
    }
    // ID tokens expire; signing in again before expiry avoids stale tokens.
    if (firebaseToken.isEmpty() || millis() - authenticatedAt >= 45UL * 60UL * 1000UL) {
      if (!firebaseSignIn()) {
        firebaseToken = "";
        portENTER_CRITICAL(&tokenMux);
        sharedFirebaseToken[0] = '\0';
        portEXIT_CRITICAL(&tokenMux);
        Serial.println("Firebase sign-in failed; retrying.");
        vTaskDelay(pdMS_TO_TICKS(10000));
        continue;
      }
      portENTER_CRITICAL(&tokenMux);
      if (firebaseToken.length() < sizeof(sharedFirebaseToken)) {
        strlcpy(sharedFirebaseToken, firebaseToken.c_str(), sizeof(sharedFirebaseToken));
      } else {
        sharedFirebaseToken[0] = '\0';
      }
      portEXIT_CRITICAL(&tokenMux);
    }
    GarageSnapshot snapshot;
    portENTER_CRITICAL(&snapshotMux);
    snapshot = sharedSnapshot;
    bool snapshotReady = sharedSnapshotReady;
    portEXIT_CRITICAL(&snapshotMux);
    if (!snapshotReady) {
      vTaskDelay(pdMS_TO_TICKS(1000));
      continue;
    }
    if (!fastTaskRunning) checkGateRequest(firebaseToken);
    if (millis() - lastSchedule >= 30000UL) {
      updateSchedule();
      lastSchedule = millis();
    }
    if (!publishSnapshot(snapshot)) {
      Serial.println("Firebase update failed; retrying authentication.");
      firebaseToken = "";
      portENTER_CRITICAL(&tokenMux);
      sharedFirebaseToken[0] = '\0';
      portEXIT_CRITICAL(&tokenMux);
      portENTER_CRITICAL(&snapshotMux);
      sharedManualLight = false;
      portEXIT_CRITICAL(&snapshotMux);
    } else {
      String response;
      if (databaseRequest("/devices/gate_module/settings/detectDistance", "GET", "", response)) {
        JsonDocument setting;
        if (!deserializeJson(setting, response) && setting.is<float>()) {
          float distance = setting.as<float>();
          if (distance >= 3.0 && distance <= 100.0) {
            portENTER_CRITICAL(&snapshotMux);
            sharedTriggerDistance = distance;
            portEXIT_CRITICAL(&snapshotMux);
          }
        }
      }
      response = "";
      if (databaseRequest("/devices/temperature_module/settings/thresholdC", "GET", "", response)) {
        JsonDocument setting;
        if (!deserializeJson(setting, response) && setting.is<float>()) {
          float threshold = setting.as<float>();
          if (threshold >= 30.0f && threshold <= 100.0f) {
            portENTER_CRITICAL(&snapshotMux);
            bool changed = sharedTemperatureThreshold != threshold;
            sharedTemperatureThreshold = threshold;
            portEXIT_CRITICAL(&snapshotMux);
            if (changed && temperatureStoreReady && temperatureStore.putFloat("threshold", threshold) == 0) {
              Serial.println("Could not save temperature threshold for offline use.");
            }
          }
        }
      }
      response = "";
      if (databaseRequest("/devices/lighting_module/commands/light", "GET", "", response)) {
        bool requested = response == "true";
        portENTER_CRITICAL(&snapshotMux);
        sharedManualLight = requested;
        portEXIT_CRITICAL(&snapshotMux);
      }
      if (millis() - lastHistory >= 60000UL) {
        if (!publishHistory(snapshot)) Serial.println("History update failed.");
        lastHistory = millis();
      }
    }
    unsigned long elapsed = millis() - cycleStarted;
    vTaskDelay(pdMS_TO_TICKS(elapsed < 1000UL ? 1000UL - elapsed : 10UL));
  }
}
