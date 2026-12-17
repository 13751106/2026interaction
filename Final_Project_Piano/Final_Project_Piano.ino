// =====================================================
// 大學期末專題：Arduino 序列埠智慧電子琴（Maker UNO 韌體端 v2.1）
// 硬體配置：
//   內建蜂鳴器：Pin 8 (Maker UNO 固定腳位)
//   7 顆白鍵 LED：Pin 2, 3, 4, 5, 6, 7, 9 (避開 Pin 8)
// 通訊協定：<CMD,VAL1,VAL2>
//   <N,note,octave>  播放音符 (note: 0~11, octave: 3~6)
//   <S>              停止發聲與熄滅 LED
//   <T>              硬體自我檢測 (音階 + LED 跑馬燈)
//   <P>              心跳檢測 (回傳 <ACK,P>)
// =====================================================

const int BUZZER_PIN = 8; // Maker UNO 內建蜂鳴器
const int LED_PINS[7] = {2, 3, 4, 5, 6, 7, 9}; // 7 顆白鍵對應 LED

// C5 基準頻率 (Hz)
const float BASE_FREQ_C5[12] = {
  523.25, 554.37, 587.33, 622.25,
  659.25, 698.46, 739.99, 783.99,
  830.61, 880.00, 932.33, 987.77
};

// 12 半音對應的 LED 索引 (黑鍵採用相鄰雙燈合亮表示)
const int NOTE_TO_LED[12][2] = {
  {0, -1}, // C  (Do)
  {0,  1}, // C# (Do#) -> 亮 Do + Re
  {1, -1}, // D  (Re)
  {1,  2}, // D# (Re#) -> 亮 Re + Mi
  {2, -1}, // E  (Mi)
  {3, -1}, // F  (Fa)
  {3,  4}, // F# (Fa#) -> 亮 Fa + Sol
  {4, -1}, // G  (Sol)
  {4,  5}, // G# (Sol#) -> 亮 Sol + La
  {5, -1}, // A  (La)
  {5,  6}, // A# (La#) -> 亮 La + Ti
  {6, -1}  // B  (Ti)
};

// 序列埠封包解析緩衝區
const byte BUFFER_SIZE = 32;
char rxBuffer[BUFFER_SIZE];
byte rxIndex = 0;
boolean receivingPacket = false;

// Watchdog 防卡音計時器
unsigned long lastNoteTime = 0;
const unsigned long NOTE_TIMEOUT_MS = 3000;
boolean isPlaying = false;

void setup() {
  pinMode(BUZZER_PIN, OUTPUT);
  for (int i = 0; i < 7; i++) {
    pinMode(LED_PINS[i], OUTPUT);
    digitalWrite(LED_PINS[i], LOW);
  }

  Serial.begin(115200);
  noTone(BUZZER_PIN);

  runSelfTest();
  Serial.println("<READY,2.1>");
}

void loop() {
  // 1. 讀取並解析序列埠封包
  while (Serial.available() > 0) {
    char c = Serial.read();

    if (c == '<') {
      rxIndex = 0;
      receivingPacket = true;
    } else if (c == '>' && receivingPacket) {
      rxBuffer[rxIndex] = '\0';
      receivingPacket = false;
      parsePacket(rxBuffer);
    } else if (receivingPacket) {
      if (rxIndex < BUFFER_SIZE - 1) {
        rxBuffer[rxIndex++] = c;
      } else {
        receivingPacket = false;
        Serial.println("<ERR,OVERFLOW>");
      }
    }
  }

  // 2. 防卡音超時保護 (Watchdog)
  if (isPlaying && (millis() - lastNoteTime > NOTE_TIMEOUT_MS)) {
    stopAllOutputs();
    Serial.println("<WARN,TIMEOUT>");
  }
}

void parsePacket(char* packet) {
  if (strlen(packet) == 0) return;

  char cmd = packet[0];

  switch (cmd) {
    case 'N': {
      int note = -1;
      int octave = 5;
      char* ptr = strtok(packet, ",");
      ptr = strtok(NULL, ",");
      if (ptr != NULL) note = atoi(ptr);
      ptr = strtok(NULL, ",");
      if (ptr != NULL) octave = atoi(ptr);

      if (note >= 0 && note < 12 && octave >= 3 && octave <= 6) {
        playNote(note, octave);
        Serial.print("<ACK,N,");
        Serial.print(note);
        Serial.print(",");
        Serial.print(octave);
        Serial.println(">");
      } else {
        Serial.println("<ERR,RANGE>");
      }
      break;
    }

    case 'S':
      stopAllOutputs();
      Serial.println("<ACK,S>");
      break;

    case 'T':
      stopAllOutputs();
      runSelfTest();
      Serial.println("<ACK,T>");
      break;

    case 'P':
      Serial.println("<ACK,P>");
      break;

    default:
      Serial.println("<ERR,UNKNOWN>");
      break;
  }
}

void playNote(int note, int octave) {
  clearLeds();
  float multiplier = pow(2.0, octave - 5);
  int freq = (int)(BASE_FREQ_C5[note] * multiplier + 0.5);
  tone(BUZZER_PIN, freq);

  int led1 = NOTE_TO_LED[note][0];
  int led2 = NOTE_TO_LED[note][1];
  if (led1 >= 0 && led1 < 7) digitalWrite(LED_PINS[led1], HIGH);
  if (led2 >= 0 && led2 < 7) digitalWrite(LED_PINS[led2], HIGH);

  isPlaying = true;
  lastNoteTime = millis();
}

void stopAllOutputs() {
  noTone(BUZZER_PIN);
  clearLeds();
  isPlaying = false;
}

void clearLeds() {
  for (int i = 0; i < 7; i++) {
    digitalWrite(LED_PINS[i], LOW);
  }
}

void runSelfTest() {
  int whiteIdx[] = {0, 2, 4, 5, 7, 9, 11};
  for (int i = 0; i < 7; i++) {
    tone(BUZZER_PIN, (int)BASE_FREQ_C5[whiteIdx[i]], 90);
    digitalWrite(LED_PINS[i], HIGH);
    delay(120);
    digitalWrite(LED_PINS[i], LOW);
  }
  noTone(BUZZER_PIN);
}
