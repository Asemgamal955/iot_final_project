#include <ESP32Servo.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <time.h>
#include <Preferences.h>
#include "google_root_ca.h"
#if __has_include("config.h")
#include "config.h"
#else
#include "config.example.h"
#endif

// The cloud task works on a snapshot, so network timeouts cannot block the
// sensor/actuator loop. The shared state is protected between ESP32 cores.
struct GarageSnapshot {
  bool slots[3];
  bool gas;
  bool gateOpen;
  bool gateManualHold;
  char gateRequestId[41];
  int gateRequestResult;
  bool distanceValid;
  float distance;
  bool lightsOn;
  bool motion;
  bool temperatureValid;
  float temperatureC;
  bool temperatureHigh;
};
portMUX_TYPE snapshotMux = portMUX_INITIALIZER_UNLOCKED;
GarageSnapshot sharedSnapshot = {};
bool sharedSnapshotReady = false;
bool sharedGasActive = false;
uint32_t sharedGasEvent = 0;
unsigned long sharedGasEventAt = 0;
bool sharedManualLight = false;
int sharedGateRequest = 0; // 1 = open and hold, 2 = close and return to auto
int64_t sharedGateRequestExpiresAt = 0;
char sharedGateRequestId[41] = {};
float sharedTriggerDistance = 12.0;
float sharedTemperatureThreshold = 35.0;
bool sharedScheduleLight = false;
bool sharedScheduleEnabled = false;
int sharedScheduleStart = 0;
int sharedScheduleEnd = 0;
void cloudTask(void *parameter);

// --- Pin Definitions ---
const int SERVO_PIN     = 27;
const int TRIG_PIN      = 14;
const int ECHO_PIN      = 13;
const int PIR_PIN       = 35;
const int TEMPERATURE_PIN = 34; // LM35 analog output (ADC1)
const int GAS_D0_PIN    = 4;  // MH-MQ Digital Out (D0) on D4
const int BUZZER_PIN    = 18; // Active Buzzer (+) on D18
const int RED_LED_PIN   = 15; // Red Status LED (Garage FULL) on D15
const int GREEN_LED_PIN = 2;  // Green Status LED (Space AVAILABLE) on D2

// Change to HIGH if your MH-MQ D0 LED turns ON when gas is detected
const int GAS_TRIGGER_STATE = LOW;

// 5 Ceiling LEDs (First #1 on D26 -> Last #5 on D19)
const int LED_PINS[5] = {26, 23, 22, 21, 19};

// 3 IR Parking Spot Sensors (D32, D33, D25)
const int IR_PINS[3]  = {32, 33, 25};

// --- Thresholds & Timing Settings ---
const int GATE_CLOSED_ANGLE = 90;
const int GATE_OPEN_ANGLE   = 0;

const unsigned long GATE_HOLD_MS    = 3000;
const unsigned long LIGHT_HOLD_MS   = 4000;
const unsigned long LED_STEP_MS     = 150;
const unsigned long BUZZER_ALERT_MS = 3000; // 3 seconds buzzer duration

Servo gateServo;
Preferences manualGateStore;
bool manualGateStorageReady = false;
bool manualGateHold = false;
char lastGateRequestId[41] = {};
int lastGateRequestResult = 0; // 1 opened, 2 closed, 3 blocked, 4 storage error

// --- Non-Blocking Timers ---
unsigned long lastUltrasonicCheck = 0;
const unsigned long ULTRASONIC_INTERVAL = 150;

unsigned long lastIrCheck = 0;
const unsigned long IR_INTERVAL = 200;

unsigned long lastGasCheck = 0;
const unsigned long GAS_INTERVAL = 200;
unsigned long lastTemperatureCheck = 0;
const unsigned long TEMPERATURE_INTERVAL = 1000;

unsigned long lastStatusPrint = 0;
const unsigned long PRINT_INTERVAL = 700;

unsigned long lastCarDetectedTime = 0;
unsigned long lastMotionTime = 0;
unsigned long lastLedStepTime = 0;
unsigned long gasBuzzerStarted = 0;

bool isGateOpen = false;
bool targetLightsOn = false;
int litCount = 0;
bool slotOccupied[3] = {false, false, false};
bool gasDetected = false;
bool hasBeepedForAlert = false;
bool temperatureValid = false;
bool temperatureHigh = false;
float temperatureC = 0.0;

float readDistanceCm() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);

  long duration = pulseIn(ECHO_PIN, HIGH, 25000);
  if (duration == 0) {
    return 999.0;
  }
  return (duration * 0.0343) / 2.0;
}

// Updates Red (FULL) and Green (AVAILABLE) LEDs based on the 3 slots
void updateOccupancyStatusLeds() {
  bool isGarageFull = (slotOccupied[0] && slotOccupied[1] && slotOccupied[2]);
  digitalWrite(RED_LED_PIN, isGarageFull ? HIGH : LOW);
  digitalWrite(GREEN_LED_PIN, isGarageFull ? LOW : HIGH);
}

void setup() {
  Serial.begin(115200);

  // Configure 5 Ceiling LEDs
  for (int i = 0; i < 5; i++) {
    pinMode(LED_PINS[i], OUTPUT);
    digitalWrite(LED_PINS[i], LOW);
  }

  // Configure Red & Green Garage Status LEDs
  pinMode(RED_LED_PIN, OUTPUT);
  pinMode(GREEN_LED_PIN, OUTPUT);
  digitalWrite(RED_LED_PIN, LOW);
  digitalWrite(GREEN_LED_PIN, HIGH); // Starts Green (all 3 spots empty)

  // Configure 3 IR Sensors
  for (int i = 0; i < 3; i++) {
    pinMode(IR_PINS[i], INPUT);
  }

  pinMode(PIR_PIN, INPUT);
  pinMode(TEMPERATURE_PIN, INPUT);
  analogReadResolution(12);
  analogSetPinAttenuation(TEMPERATURE_PIN, ADC_2_5db);
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  pinMode(GAS_D0_PIN, INPUT);
  pinMode(BUZZER_PIN, OUTPUT);
  digitalWrite(BUZZER_PIN, LOW);

  ESP32PWM::allocateTimer(0);
  gateServo.setPeriodHertz(50);
  gateServo.attach(SERVO_PIN, 500, 2400);
  manualGateStorageReady = manualGateStore.begin("gate-mode", false);
  manualGateHold = manualGateStorageReady && manualGateStore.getBool("hold", false);
  isGateOpen = manualGateHold;
  gateServo.write(manualGateHold ? GATE_OPEN_ANGLE : GATE_CLOSED_ANGLE);

  // Short boot buzzer test (verifies D18 wiring immediately)
  digitalWrite(BUZZER_PIN, HIGH);
  delay(150);
  digitalWrite(BUZZER_PIN, LOW);

  Serial.println("=== Complete Smart Garage System (With Red/Green Status LEDs) Ready ===");
  xTaskCreatePinnedToCore(cloudTask, "firebase", 12288, nullptr, 1, nullptr, 0);
}

void loop() {
  unsigned long currentMillis = millis();

  // Evaluate the last saved daily schedule locally, including while offline.
  // A valid clock is required; after a power loss it must first sync via NTP.
  static unsigned long lastScheduleCheck = 0;
  if (currentMillis - lastScheduleCheck >= 1000) {
    lastScheduleCheck = currentMillis;
    time_t now = time(nullptr);
    struct tm localTime;
    bool scheduled = false;
    portENTER_CRITICAL(&snapshotMux);
    bool enabled = sharedScheduleEnabled;
    int start = sharedScheduleStart;
    int end = sharedScheduleEnd;
    portEXIT_CRITICAL(&snapshotMux);
    if (enabled && now >= 1700000000 && localtime_r(&now, &localTime)) {
      int minute = localTime.tm_hour * 60 + localTime.tm_min;
      scheduled = start < end ? (minute >= start && minute < end)
                              : (minute >= start || minute < end);
    }
    portENTER_CRITICAL(&snapshotMux);
    sharedScheduleLight = scheduled;
    portEXIT_CRITICAL(&snapshotMux);
  }

  // 1. Check PIR Motion Sensor -> Sequential Lighting (Last to First)
  int motionState = digitalRead(PIR_PIN);
  portENTER_CRITICAL(&snapshotMux);
  bool manualLight = sharedManualLight;
  bool scheduledLight = sharedScheduleLight;
  portEXIT_CRITICAL(&snapshotMux);
  if (motionState == HIGH || manualLight || scheduledLight) {
    lastMotionTime = currentMillis;
    if (!targetLightsOn) {
      targetLightsOn = true;
      Serial.println(">> [PIR] Motion Detected -> Lighting Ceiling LEDs (Last to First)");
    }
  }

  if (targetLightsOn && !manualLight && !scheduledLight && (currentMillis - lastMotionTime >= LIGHT_HOLD_MS)) {
    targetLightsOn = false;
    Serial.println(">> [PIR] Area Still -> Turning Ceiling LEDs OFF");
  }

  if (currentMillis - lastLedStepTime >= LED_STEP_MS) {
    lastLedStepTime = currentMillis;
    if (targetLightsOn && litCount < 5) {
      digitalWrite(LED_PINS[4 - litCount], HIGH);
      litCount++;
    } else if (!targetLightsOn && litCount > 0) {
      litCount--;
      digitalWrite(LED_PINS[4 - litCount], LOW);
    }
  }

  // 2. Check 3 IR Parking Sensors -> Update Slot State & Red/Green LEDs
  if (currentMillis - lastIrCheck >= IR_INTERVAL) {
    lastIrCheck = currentMillis;
    for (int i = 0; i < 3; i++) {
      bool detected = (digitalRead(IR_PINS[i]) == LOW);
      if (detected != slotOccupied[i]) {
        slotOccupied[i] = detected;
        Serial.print(">> [PARKING] Slot ");
        Serial.print(i + 1);
        Serial.println(detected ? " OCCUPIED" : " EMPTY");
      }
    }
    updateOccupancyStatusLeds();
  }

  // 3. Check MH-MQ Gas Sensor on D0 -> Single 3-Second Buzzer Beep
  if (currentMillis - lastGasCheck >= GAS_INTERVAL) {
    lastGasCheck = currentMillis;
    bool alertNow = (digitalRead(GAS_D0_PIN) == GAS_TRIGGER_STATE);

    if (alertNow && !gasDetected) {
      Serial.println(">> [ALERT] GAS DETECTED! Beeping for 3 seconds");
      portENTER_CRITICAL(&snapshotMux);
      ++sharedGasEvent;
      sharedGasEventAt = currentMillis;
      portEXIT_CRITICAL(&snapshotMux);
    } else if (!alertNow && gasDetected) {
      Serial.println(">> [SAFE] Air Clear. Alarm Reset");
    }
    gasDetected = alertNow;
    portENTER_CRITICAL(&snapshotMux);
    sharedGasActive = alertNow;
    portEXIT_CRITICAL(&snapshotMux);
  }

  if (currentMillis - lastTemperatureCheck >= TEMPERATURE_INTERVAL) {
    lastTemperatureCheck = currentMillis;
    int32_t millivolts = 0;
    for (int i = 0; i < 8; ++i) millivolts += analogReadMilliVolts(TEMPERATURE_PIN);
    millivolts /= 8;
    // LM35 outputs approximately 10 mV per degree Celsius.
    temperatureValid = millivolts >= 0 && millivolts <= 1500;
    if (temperatureValid) temperatureC = millivolts / 10.0f;
  }
  portENTER_CRITICAL(&snapshotMux);
  float thresholdC = sharedTemperatureThreshold;
  portEXIT_CRITICAL(&snapshotMux);
  temperatureHigh = temperatureValid && temperatureC > thresholdC;

  if (gasDetected && !hasBeepedForAlert) {
    gasBuzzerStarted = currentMillis;
    hasBeepedForAlert = true;
  }
  if (!gasDetected) {
    hasBeepedForAlert = false;
  }
  bool gasBuzzerOn = gasDetected && hasBeepedForAlert &&
      (currentMillis - gasBuzzerStarted < BUZZER_ALERT_MS);
  // The two alarms share a buzzer; neither condition may silence the other.
  digitalWrite(BUZZER_PIN, (gasBuzzerOn || temperatureHigh) ? HIGH : LOW);

  // 4. Check Ultrasonic Sensor -> Gate Servo
  static float lastDistance = 999.0;
  portENTER_CRITICAL(&snapshotMux);
  int remoteRequest = sharedGateRequest;
  int64_t requestExpiresAt = sharedGateRequestExpiresAt;
  char requestId[41];
  memcpy(requestId, sharedGateRequestId, sizeof(requestId));
  sharedGateRequest = 0;
  portEXIT_CRITICAL(&snapshotMux);
  if (remoteRequest != 0 && int64_t(time(nullptr)) * 1000 < requestExpiresAt) {
    memcpy(lastGateRequestId, requestId, sizeof(lastGateRequestId));
    if (!manualGateStorageReady) {
      lastGateRequestResult = 4;
    } else if (remoteRequest == 1) {
      if (manualGateStore.putBool("hold", true) == 0) {
        lastGateRequestResult = 4;
      } else {
        manualGateHold = true;
        gateServo.write(GATE_OPEN_ANGLE);
        isGateOpen = true;
        lastGateRequestResult = 1;
        Serial.println(">> [GATE] Manual open; holding until close request");
      }
    } else {
      portENTER_CRITICAL(&snapshotMux);
      float closeThreshold = sharedTriggerDistance;
      portEXIT_CRITICAL(&snapshotMux);
      bool fresh = lastUltrasonicCheck != 0 && currentMillis - lastUltrasonicCheck <= 500;
      bool clear = fresh && lastDistance != 999.0 && lastDistance > closeThreshold;
      if (!clear) {
        lastGateRequestResult = 3;
        Serial.println(">> [GATE] Close rejected: approach sensor blocked or unavailable");
      } else if (manualGateStore.putBool("hold", false) == 0) {
        lastGateRequestResult = 4;
      } else {
        manualGateHold = false;
        gateServo.write(GATE_CLOSED_ANGLE);
        isGateOpen = false;
        lastGateRequestResult = 2;
        Serial.println(">> [GATE] Manual close; automatic mode resumed");
      }
    }
  }
  if (currentMillis - lastUltrasonicCheck >= ULTRASONIC_INTERVAL) {
    lastUltrasonicCheck = currentMillis;
    lastDistance = readDistanceCm();
    portENTER_CRITICAL(&snapshotMux);
    float activeTriggerDistance = sharedTriggerDistance;
    portEXIT_CRITICAL(&snapshotMux);

    if (lastDistance > 0 && lastDistance <= activeTriggerDistance) {
      lastCarDetectedTime = currentMillis;
      if (!isGateOpen) {
        gateServo.write(GATE_OPEN_ANGLE);
        isGateOpen = true;
        Serial.println(">> [GATE] Car Detected -> Opening Gate UPWARD");
      }
    }
  }

  // A timeout from the ultrasonic sensor is not evidence that the path is
  // clear. Hold the gate open until valid readings return.
  if (isGateOpen && !manualGateHold && lastDistance != 999.0 && (currentMillis - lastCarDetectedTime >= GATE_HOLD_MS)) {
    gateServo.write(GATE_CLOSED_ANGLE);
    isGateOpen = false;
    Serial.println(">> [GATE] Clear -> Closing Gate");
  }

  portENTER_CRITICAL(&snapshotMux);
  for (int i = 0; i < 3; ++i) sharedSnapshot.slots[i] = slotOccupied[i];
  sharedSnapshot.gas = gasDetected;
  sharedSnapshot.gateOpen = isGateOpen;
  sharedSnapshot.gateManualHold = manualGateHold;
  memcpy(sharedSnapshot.gateRequestId, lastGateRequestId, sizeof(lastGateRequestId));
  sharedSnapshot.gateRequestResult = lastGateRequestResult;
  sharedSnapshot.distanceValid = lastDistance != 999.0;
  sharedSnapshot.distance = lastDistance;
  sharedSnapshot.lightsOn = litCount > 0;
  sharedSnapshot.motion = motionState == HIGH;
  sharedSnapshot.temperatureValid = temperatureValid;
  sharedSnapshot.temperatureC = temperatureC;
  sharedSnapshot.temperatureHigh = temperatureHigh;
  sharedSnapshotReady = lastIrCheck != 0 && lastGasCheck != 0 && lastUltrasonicCheck != 0 && lastTemperatureCheck != 0;
  portEXIT_CRITICAL(&snapshotMux);

  // 5. Periodic Live Summary Print
  if (currentMillis - lastStatusPrint >= PRINT_INTERVAL) {
    lastStatusPrint = currentMillis;
    bool isFull = (slotOccupied[0] && slotOccupied[1] && slotOccupied[2]);
    Serial.print("Dist: ");
    Serial.print(lastDistance, 1);
    Serial.print("cm | Gate: ");
    Serial.print(isGateOpen ? "OPEN" : "CLOSED");
    Serial.print(" | Gas: ");
    Serial.print(gasDetected ? "DANGER" : "CLEAN");
    Serial.print(" | Temperature: ");
    if (temperatureValid) { Serial.print(temperatureC, 1); Serial.print(" C"); }
    else Serial.print("unavailable");
    Serial.print(" | Slots: [");
    Serial.print(slotOccupied[0] ? "1" : "0");
    Serial.print(",");
    Serial.print(slotOccupied[1] ? "1" : "0");
    Serial.print(",");
    Serial.print(slotOccupied[2] ? "1" : "0");
    Serial.print("] (");
    Serial.print(isFull ? "FULL-RED" : "OPEN-GREEN");
    Serial.print(") | Ceiling LEDs: ");
    Serial.print(litCount);
    Serial.println("/5");
  }
}

#include "cloud.h"
