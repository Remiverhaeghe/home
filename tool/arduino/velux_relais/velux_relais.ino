// Boîtier Wi-Fi à optocoupleurs pour télécommandes Velux (ou tout bouton à contact sec).
// Il répond comme un Shelly 1 d'ancienne génération, donc Home le pilote avec le réglage
// « Shelly 1 ou 2.5 (ancien) » : GET /relay/<sortie>?turn=on&timer=<secondes>
// Une sortie = un optocoupleur monté en parallèle d'une touche de la télécommande.

#if defined(ARDUINO_ARCH_ESP32)
#include <WiFi.h>
#else
#include <WiFiS3.h>  // Arduino UNO R4 WiFi
#endif

#include "secrets.h"  // WIFI_SSID et WIFI_PASSWORD, voir secrets.example.h

// Broche de chaque sortie, dans l'ordre : la sortie 0 est la première de la liste.
// Arduino Nano ESP32 : les numéros sont ceux des repères D2, D3, D4 gravés sur la carte (sortie
// 3,3 V, adaptée à la LED d'un optocoupleur avec 330 Ω). Exemple : 3 touches (monter, arrêt, descendre) d'une télécommande.
const uint8_t PINS[] = {2, 3, 4};
const uint8_t OUTPUTS = sizeof(PINS) / sizeof(PINS[0]);

const unsigned long PULSE_MAX_MS = 10000;  // comme Home : 10 s au plus
const unsigned long PULSE_DEFAULT_MS = 1000;

WiFiServer server(80);
unsigned long offAt[OUTPUTS];
bool active[OUTPUTS];

void setOutput(uint8_t pOutput, bool pOn) {
  digitalWrite(PINS[pOutput], pOn ? HIGH : LOW);
  active[pOutput] = pOn;
}

// Extrait la valeur d'un paramètre de la ligne de requête, ou -1 s'il est absent.
long queryNumber(const String& pLine, const char* pName) {
  int vAt = pLine.indexOf(String(pName) + "=");
  if (vAt < 0) {
    return -1;
  }
  return pLine.substring(vAt + strlen(pName) + 1).toInt();
}

void reply(WiFiClient& pClient, int pCode, const char* pBody) {
  pClient.print("HTTP/1.1 ");
  pClient.print(pCode);
  pClient.print(pCode == 200 ? " OK" : " Bad Request");
  pClient.print("\r\nContent-Type: application/json\r\nConnection: close\r\n\r\n");
  pClient.print(pBody);
}

void handle(WiFiClient& pClient) {
  String vLine = pClient.readStringUntil('\n');
  // Tout le reste de l'en-tête est ignoré
  while (pClient.available()) {
    pClient.read();
  }

  // Forme attendue : GET /relay/<sortie>?turn=on&timer=<s>
  if (!vLine.startsWith("GET /relay/")) {
    reply(pClient, 400, "{\"error\":\"chemin inconnu\"}");
    return;
  }
  int vOutput = vLine.substring(11).toInt();
  if (vOutput < 0 || vOutput >= OUTPUTS) {
    reply(pClient, 400, "{\"error\":\"sortie inconnue\"}");
    return;
  }
  if (vLine.indexOf("turn=on") < 0) {
    // Seule l'impulsion existe : une sortie ne reste jamais collée
    reply(pClient, 400, "{\"error\":\"turn=on attendu\"}");
    return;
  }
  long vSeconds = queryNumber(vLine, "timer");
  unsigned long vMs = vSeconds > 0 ? (unsigned long)vSeconds * 1000UL : PULSE_DEFAULT_MS;
  if (vMs > PULSE_MAX_MS) {
    vMs = PULSE_MAX_MS;
  }

  setOutput(vOutput, true);
  offAt[vOutput] = millis() + vMs;
  reply(pClient, 200, "{\"ison\":true}");
}

void setup() {
  for (uint8_t vOutput = 0; vOutput < OUTPUTS; vOutput++) {
    pinMode(PINS[vOutput], OUTPUT);
    setOutput(vOutput, false);
  }
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
  }
  server.begin();
}

void loop() {
  // Les sorties retombent toutes seules, même si le Wi-Fi tombe en route
  unsigned long vNow = millis();
  for (uint8_t vOutput = 0; vOutput < OUTPUTS; vOutput++) {
    if (active[vOutput] && (long)(vNow - offAt[vOutput]) >= 0) {
      setOutput(vOutput, false);
    }
  }

  if (WiFi.status() != WL_CONNECTED) {
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
    delay(2000);
    return;
  }

  WiFiClient vClient = server.available();
  if (vClient) {
    vClient.setTimeout(500);
    handle(vClient);
    vClient.stop();
  }
}
