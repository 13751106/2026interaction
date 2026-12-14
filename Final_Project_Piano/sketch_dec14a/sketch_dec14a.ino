
const int buzzerPin = 6;

const int ledPins[7] = {
  7, 8, 9, 10, 11, 12, 13
};

const int frequencies[12] = {
  523, 554, 587, 622,
  659, 698, 740, 784,
  831, 880, 932, 988
};

const int whiteNotes[7] = {
  0, 2, 4, 5, 7, 9, 11
};

char lastChar = '0';

void setup() {
  pinMode(buzzerPin, OUTPUT);

  for (int i = 0; i < 7; i++) {
    pinMode(ledPins[i], OUTPUT);
    digitalWrite(ledPins[i], LOW);
  }

  Serial.begin(9600);
  noTone(buzzerPin);

  // 開機音階測試
  for (int i = 0; i < 7; i++) {
    tone(buzzerPin, frequencies[whiteNotes[i]], 100);
    digitalWrite(ledPins[i], HIGH);
    delay(130);
    digitalWrite(ledPins[i], LOW);
  }

  noTone(buzzerPin);
}

void loop() {
  while (Serial.available() > 0) {
    char c = Serial.read();

    if (c == '\r' || c == '\n') {
      continue;
    }

    if (c == lastChar) {
      continue;
    }

    lastChar = c;

    for (int i = 0; i < 7; i++) {
      digitalWrite(ledPins[i], LOW);
    }

    int note = -1;

    if (c >= '1' && c <= '9') {
      note = c - '1';
    } else if (c == 'A') {
      note = 9;
    } else if (c == 'B') {
      note = 10;
    } else if (c == 'C') {
      note = 11;
    }

    if (note >= 0 && note < 12) {
      tone(buzzerPin, frequencies[note]);

      for (int i = 0; i < 7; i++) {
        if (note == whiteNotes[i]) {
          digitalWrite(ledPins[i], HIGH);
          break;
        }
      }
    } else {
      noTone(buzzerPin);
    }
  }
}
