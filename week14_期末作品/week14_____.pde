// ==========================================
// 100% 保證出聲版：Java 原生音訊引擎 + 7 音階互動鋼琴 + 即時五線譜
// 完全繞過 processing.sound 驅動問題，直接透過 Windows 預設喇叭發聲
// ==========================================

import javax.sound.sampled.*;

PFont uiFont;

// --- Java 原生音訊引擎參數 ---
final int SAMPLE_RATE = 44100;
SourceDataLine audioLine;
volatile float currentFreq = 0.0;
volatile float targetAmp = 0.0;
volatile float currentAmp = 0.0;
boolean audioRunning = true;

// 音階基本資料 (C5 ~ B5)
String[] noteNames = {"Do", "Re", "Mi", "Fa", "Sol", "La", "Ti"};
String[] pitchTags = {"C5", "D5", "E5", "F5", "G5", "A5", "B5"};
int[] frequencies  = {523, 587, 659, 698, 784, 880, 988};
char[] homeKeys    = {'A', 'S', 'D', 'F', 'G', 'H', 'J'};
color[] noteColors = {
  color(239, 68, 68),   // Do - 紅
  color(249, 115, 22),  // Re - 橙
  color(234, 179, 8),   // Mi - 黃
  color(34, 197, 94),   // Fa - 綠
  color(20, 184, 166),  // Sol - 青
  color(59, 130, 246),  // La - 藍
  color(168, 85, 247)   // Ti - 紫
};

int activeKey = -1;

// --- 內建樂曲庫 ---
String[] songTitles = {"1. 小星星", "2. 歡樂頌", "3. 瑪莉有隻小綿羊"};
int currentSongIndex = 0;
boolean isAutoPlaying = false;
int autoStep = 0;
int nextNoteTime = 0;

int[] song0Notes = {0, 0, 4, 4, 5, 5, 4, -1, 3, 3, 2, 2, 1, 1, 0, -1};
int[] song0Durs  = {350, 350, 350, 350, 350, 350, 650, 150, 350, 350, 350, 350, 350, 350, 650, 200};

int[] song1Notes = {2, 2, 3, 4, 4, 3, 2, 1, 0, 0, 1, 2, 2, 1, 1, -1};
int[] song1Durs  = {320, 320, 320, 320, 320, 320, 320, 320, 320, 320, 320, 320, 480, 180, 600, 200};

int[] song2Notes = {2, 1, 0, 1, 2, 2, 2, -1, 1, 1, 1, -1, 2, 4, 4, -1};
int[] song2Durs  = {320, 320, 320, 320, 320, 320, 580, 120, 320, 320, 580, 120, 320, 320, 580, 200};

void setup() {
  size(1000, 530);
  textAlign(CENTER, CENTER);

  uiFont = createFont("Microsoft JhengHei", 16, true);
  textFont(uiFont);

  // 啟動獨立的 Java 原生即時音訊執行緒
  startNativeAudioEngine();
}

// --- Java 原生即時音訊執行緒 ---
void startNativeAudioEngine() {
  Thread audioThread = new Thread(new Runnable() {
    public void run() {
      try {
        AudioFormat format = new AudioFormat(SAMPLE_RATE, 16, 1, true, false);
        DataLine.Info info = new DataLine.Info(SourceDataLine.class, format);
        audioLine = (SourceDataLine) AudioSystem.getLine(info);
        // 使用極小緩衝區 (2048 bytes ≈ 23ms) 達成零延遲即時按鍵反應
        audioLine.open(format, 2048);
        audioLine.start();

        byte[] buffer = new byte[512];
        double phase = 0.0;

        while (audioRunning) {
          for (int i = 0; i < buffer.length; i += 2) {
            // 平滑音量包絡，避免爆音並模擬鋼琴餘韻
            if (targetAmp > currentAmp) {
              currentAmp += (targetAmp - currentAmp) * 0.02;
            } else {
              currentAmp += (targetAmp - currentAmp) * 0.002;
            }

            // 合成溫暖鋼琴波形（基頻正弦波 + 二倍泛音 + 三倍泛音）
            double wave = Math.sin(phase) * 0.72
                        + Math.sin(phase * 2.0) * 0.20
                        + Math.sin(phase * 3.0) * 0.08;

            short sample = (short) (wave * currentAmp * 28000);
            buffer[i]     = (byte) (sample & 0xFF);
            buffer[i + 1] = (byte) ((sample >> 8) & 0xFF);

            phase += (2.0 * Math.PI * currentFreq) / SAMPLE_RATE;
            if (phase >= 2.0 * Math.PI) {
              phase -= 2.0 * Math.PI;
            }
          }
          audioLine.write(buffer, 0, buffer.length);
        }
        audioLine.drain();
        audioLine.close();
      } catch (Exception e) {
        println("音訊啟動失敗：" + e.getMessage());
      }
    }
  });
  audioThread.setDaemon(true);
  audioThread.start();
}

void draw() {
  background(22, 26, 34);

  updateAutoPlay();

  drawTopBar();
  drawStaffArea();
  drawPianoKeys();
}

// --- 頂部控制列 ---
void drawTopBar() {
  fill(36, 42, 54);
  noStroke();
  rect(20, 16, 440, 42, 8);
  fill(52, 211, 153);
  ellipse(38, 37, 10, 10);

  fill(215, 225, 240);
  textAlign(LEFT, CENTER);
  textSize(14);
  text("操作方式：滑鼠點擊或按鍵盤 1~7 / A~J 彈奏", 52, 37);

  fill(52, 60, 76);
  rect(475, 16, 270, 42, 8);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(15);
  text("切換曲目：" + songTitles[currentSongIndex] + " ▼", 610, 37);

  fill(isAutoPlaying ? color(239, 68, 68) : color(16, 185, 129));
  rect(760, 16, 220, 42, 8);
  fill(255);
  textSize(16);
  text(isAutoPlaying ? "■ 停止播放 (Stop)" : "▶ 開始播放 (Play)", 870, 37);
}

// --- 即時五線譜繪製區 ---
void drawStaffArea() {
  float boxX = 20;
  float boxY = 74;
  float boxW = width - 40;
  float boxH = 175;

  fill(248, 246, 240);
  stroke(60, 68, 82);
  strokeWeight(2);
  rect(boxX, boxY, boxW, boxH, 10);

  textAlign(RIGHT, CENTER);
  textSize(13);
  if (isAutoPlaying) {
    fill(16, 150, 105);
    text("● 正在自動播放：" + songTitles[currentSongIndex] + "（按空白鍵可停止）", boxX + boxW - 22, boxY + 20);
  } else {
    fill(90, 95, 105);
    text("提示：按空白鍵可快速開始 / 停止播放示範曲", boxX + boxW - 22, boxY + 20);
  }

  float lineSpacing = 17;
  float topLineY = boxY + 52;
  float bottomLineY = topLineY + 4 * lineSpacing;

  stroke(80, 85, 95);
  strokeWeight(1.5);
  for (int i = 0; i < 5; i++) {
    float y = topLineY + i * lineSpacing;
    line(boxX + 28, y, boxX + boxW - 28, y);
  }

  drawTrebleClef(boxX + 62, bottomLineY - lineSpacing);

  fill(45, 50, 60);
  textAlign(CENTER, CENTER);
  textSize(20);
  text("4", boxX + 105, topLineY + lineSpacing);
  text("4", boxX + 105, topLineY + lineSpacing * 3);

  float staffStartX = boxX + 145;
  float staffPlayableW = boxW - 175;
  float noteSlotW = staffPlayableW / 7.0;
  float halfStep = lineSpacing / 2.0;

  for (int i = 0; i < 7; i++) {
    float noteX = staffStartX + i * noteSlotW + noteSlotW / 2;
    float noteY = (bottomLineY + lineSpacing) - i * halfStep;
    boolean isCurrent = (i == activeKey);

    if (i == 0) {
      stroke(isCurrent ? noteColors[i] : color(135));
      strokeWeight(2);
      line(noteX - 20, noteY, noteX + 20, noteY);
    }

    if (isCurrent) {
      noStroke();
      fill(noteColors[i], 65);
      ellipse(noteX, noteY, 38, 30);

      pushMatrix();
      translate(noteX, noteY);
      rotate(-0.25);
      fill(noteColors[i]);
      ellipse(0, 0, 20, 15);
      popMatrix();

      stroke(noteColors[i]);
      strokeWeight(2.5);
      if (i >= 6) {
        line(noteX - 9, noteY, noteX - 9, noteY + 40);
      } else {
        line(noteX + 9, noteY, noteX + 9, noteY - 40);
      }

      fill(noteColors[i]);
      textSize(14);
      text("正在演奏：" + noteNames[i] + " (" + pitchTags[i] + ")", noteX, boxY + 20);
    } else {
      noFill();
      stroke(185, 182, 175);
      strokeWeight(1.3);
      ellipse(noteX, noteY, 16, 12);

      fill(165, 162, 155);
      textSize(11);
      text(noteNames[i], noteX, bottomLineY + 28);
    }
  }
}

void drawTrebleClef(float x, float gLineY) {
  pushMatrix();
  translate(x, gLineY);
  noFill();
  stroke(35, 40, 50);
  strokeWeight(2.6);

  beginShape();
  for (float a = 0; a < TWO_PI * 1.45; a += 0.15) {
    float r = 2 + a * 1.7;
    vertex(cos(a) * r, sin(a) * r);
  }
  endShape();

  line(2, -40, -2, 36);
  arc(2, -28, 14, 24, PI, TWO_PI);
  arc(-7, 36, 10, 10, 0, PI);
  popMatrix();
}

// --- 鋼琴琴鍵 ---
void drawPianoKeys() {
  float margin = 20;
  float keyWidth = (width - margin * 2) / 7.0;
  float topY = 266;
  float keyHeight = height - topY - 18;

  for (int i = 0; i < 7; i++) {
    float x = margin + i * keyWidth;
    boolean isPressed = (i == activeKey);

    stroke(22, 26, 34);
    strokeWeight(3);
    fill(isPressed ? noteColors[i] : color(245, 247, 250));
    rect(x, isPressed ? topY + 6 : topY, keyWidth, isPressed ? keyHeight - 6 : keyHeight, 0, 0, 10, 10);

    fill(isPressed ? 255 : 30);
    textAlign(CENTER, CENTER);
    textSize(26);
    text(noteNames[i], x + keyWidth / 2, topY + keyHeight - 95);

    fill(isPressed ? 245 : 110);
    textSize(13);
    text(frequencies[i] + " Hz", x + keyWidth / 2, topY + keyHeight - 65);

    fill(isPressed ? color(255, 255, 255, 65) : color(225, 230, 238));
    noStroke();
    rect(x + keyWidth / 2 - 42, topY + keyHeight - 44, 84, 26, 6);

    fill(isPressed ? 255 : 55);
    textSize(13);
    text("按鍵 " + (i + 1) + " / " + homeKeys[i], x + keyWidth / 2, topY + keyHeight - 31);
  }
}

// --- 觸發與停止發聲 ---
void triggerNote(int keyIndex) {
  if (keyIndex < 0 || keyIndex >= 7 || activeKey == keyIndex) return;

  activeKey = keyIndex;
  currentFreq = frequencies[keyIndex];
  targetAmp = 0.85;
}

void stopNote() {
  activeKey = -1;
  targetAmp = 0.0;
}

// --- 多曲自動播放排程 ---
void updateAutoPlay() {
  if (!isAutoPlaying) return;

  int[] notes = getCurrentSongNotes();
  int[] durs  = getCurrentSongDurs();

  if (millis() >= nextNoteTime) {
    if (autoStep >= notes.length) {
      isAutoPlaying = false;
      stopNote();
      return;
    }

    int note = notes[autoStep];
    int dur  = durs[autoStep];

    stopNote();
    if (note != -1) {
      triggerNote(note);
    }

    nextNoteTime = millis() + dur;
    autoStep++;
  }
}

int[] getCurrentSongNotes() {
  if (currentSongIndex == 1) return song1Notes;
  if (currentSongIndex == 2) return song2Notes;
  return song0Notes;
}

int[] getCurrentSongDurs() {
  if (currentSongIndex == 1) return song1Durs;
  if (currentSongIndex == 2) return song2Durs;
  return song0Durs;
}

// --- 滑鼠與鍵盤控制 ---
void mousePressed() {
  if (mouseX >= 475 && mouseX <= 745 && mouseY >= 16 && mouseY <= 58) {
    isAutoPlaying = false;
    stopNote();
    currentSongIndex = (currentSongIndex + 1) % songTitles.length;
    return;
  }

  if (mouseX >= 760 && mouseX <= 980 && mouseY >= 16 && mouseY <= 58) {
    isAutoPlaying = !isAutoPlaying;
    if (isAutoPlaying) {
      autoStep = 0;
      nextNoteTime = millis();
    } else {
      stopNote();
    }
    return;
  }

  if (isAutoPlaying) isAutoPlaying = false;
  handlePianoMouse(mouseX, mouseY);
}

void mouseDragged() {
  if (!isAutoPlaying) {
    handlePianoMouse(mouseX, mouseY);
  }
}

void handlePianoMouse(float mx, float my) {
  if (my >= 266 && my <= height - 18 && mx >= 20 && mx <= width - 20) {
    int keyIndex = constrain(int((mx - 20) / ((width - 40) / 7.0)), 0, 6);
    triggerNote(keyIndex);
  } else {
    stopNote();
  }
}

void mouseReleased() {
  if (!isAutoPlaying) {
    stopNote();
  }
}

int mapKeyToNote(char k) {
  if (k >= '1' && k <= '7') return k - '1';
  char upper = Character.toUpperCase(k);
  for (int i = 0; i < 7; i++) {
    if (upper == homeKeys[i]) return i;
  }
  return -1;
}

void keyPressed() {
  if (key == ' ') {
    isAutoPlaying = !isAutoPlaying;
    if (isAutoPlaying) {
      autoStep = 0;
      nextNoteTime = millis();
    } else {
      stopNote();
    }
    return;
  }

  int idx = mapKeyToNote(key);
  if (idx != -1) {
    if (isAutoPlaying) isAutoPlaying = false;
    triggerNote(idx);
  }
}

void keyReleased() {
  int idx = mapKeyToNote(key);
  if (idx != -1 && idx == activeKey && !isAutoPlaying) {
    stopNote();
  }
}
