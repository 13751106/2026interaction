import processing.serial.*;
import java.util.ArrayList;
import java.io.File;
import java.io.FileWriter;
import java.io.BufferedWriter;
import java.io.PrintWriter;

// =====================================================
// 大學期末專題：智慧互動鋼琴系統 (上位機 GUI v2.1)
// =====================================================

PFont uiFont;
Serial arduino;

String defaultPort = "COM3";
int baudRate = 115200;
boolean connected = false;
String serialStatus = "Arduino 初始化中...";
String lastAck = "無";
int lastReconnectAttempt = 0;

String[] noteNames = {"Do","Do#","Re","Re#","Mi","Fa","Fa#","Sol","Sol#","La","La#","Ti"};
String[] pitchBase = {"C","C#","D","D#","E","F","F#","G","G#","A","A#","B"};
char[] whiteKeys = {'A','S','D','F','G','H','J'};
char[] blackKeys = {'W','E','T','Y','U'};
int[] whiteNotes = {0,2,4,5,7,9,11};
int[] blackNotes = {1,3,6,8,10};

color[] noteColors = {
  color(239,68,68), color(249,115,22), color(234,179,8), color(34,197,94),
  color(20,184,166), color(59,130,246), color(168,85,247), color(236,72,153),
  color(14,165,233), color(99,102,241), color(217,70,239), color(190,190,190)
};

int currentOctave = 5;
int activeKey = -1;
int activeOctave = 5;
int activeStart = 0;

boolean recording = false;
boolean replaying = false;
boolean isAutoPlaying = false;
boolean gameMode = false;
boolean gameOver = false;
boolean gamePaused = false;
boolean mousePianoDown = false;

ArrayList<RecordedNote> recordings = new ArrayList<RecordedNote>();
ArrayList<PlayedNote> history = new ArrayList<PlayedNote>();

int recordStart = 0;
int replayStart = 0;
int replayIndex = 0;
int replayActiveEnd = 0;

String[] songTitles = {"小星星", "歡樂頌", "瑪莉有隻小綿羊", "生日快樂", "兩隻老虎"};
int[][] songs = {
  {0,0,7,7,9,9,7,-1,5,5,4,4,2,2,0,-1},
  {4,4,5,7,7,5,4,2,0,0,2,4,4,2,2,-1},
  {4,2,0,2,4,4,4,-1,2,2,2,-1,4,7,7,-1},
  {7,7,9,7,0,11,-1,7,7,9,7,2,0,-1},
  {0,2,4,0,0,2,4,0,4,5,7,-1,4,5,7,-1}
};
int currentSong = 0;
int autoStep = 0;
int nextNoteTime = 0;

int score = 0;
int combo = 0;
int maxCombo = 0;
int lives = 3;
int level = 1;
int gameStep = 0;
int gameLength = 8;
int[] gameNotes = new int[20];
int gameDeadline = 0;
int pausedRemaining = 0;
int targetShownTime = 0;

int totalAttempts = 0;
int correctAttempts = 0;
int totalReactionMs = 0;
int[] mistakeCount = new int[12];

int difficulty = 1;
String[] difficultyNames = {"簡單", "普通", "困難"};
int[] difficultyTimes = {12, 8, 5};
int[] difficultyLives = {5, 3, 2};
String gameMessage = "準備開始挑戰！";
int messageTime = 0;

void setup() {
  size(1040, 800);
  smooth();
  uiFont = createFont("Microsoft JhengHei", 16, true);
  textFont(uiFont);
  textAlign(CENTER, CENTER);
  connectArduino();
}

void draw() {
  background(20, 24, 32);

  if (!connected && millis() - lastReconnectAttempt > 5000) {
    lastReconnectAttempt = millis();
    connectArduino();
  }

  readSerialFeedback();
  updateAutoPlay();
  updateReplay();
  updateGame();

  drawTopBar();
  drawStaff();
  drawStatus();
  drawGameArea();
  drawPiano();
  drawBottomInfo();
}

void connectArduino() {
  String[] ports = Serial.list();
  if (ports.length == 0) {
    connected = false;
    serialStatus = "未偵測到任何序列埠裝置";
    return;
  }

  String targetPort = defaultPort;
  boolean foundDefault = false;
  for (String p : ports) {
    if (p.equals(defaultPort)) foundDefault = true;
  }
  if (!foundDefault) targetPort = ports[0];

  try {
    if (arduino != null) arduino.stop();
    arduino = new Serial(this, targetPort, baudRate);
    connected = true;
    serialStatus = "已連線：" + targetPort + " @ " + baudRate + " bps";
    sendPacket("<S>");
  } catch (Exception e) {
    connected = false;
    serialStatus = "連線失敗 (" + targetPort + ") - 每5秒重試";
  }
}

void sendPacket(String packet) {
  if (!connected || arduino == null) return;
  try {
    arduino.write(packet);
  } catch (Exception e) {
    connected = false;
    serialStatus = "序列埠中斷，等待重連...";
  }
}

void readSerialFeedback() {
  if (!connected || arduino == null) return;
  while (arduino.available() > 0) {
    String line = arduino.readStringUntil('\n');
    if (line != null) {
      lastAck = trim(line);
    }
  }
}

void sendArduinoNote(int note, int octave) {
  if (note < 0 || note >= 12) {
    sendPacket("<S>");
    return;
  }
  sendPacket("<N," + note + "," + octave + ">");
}

void sendArduinoStop() {
  sendPacket("<S>");
}

void drawTopBar() {
  fill(34, 40, 52);
  noStroke();
  rect(20, 12, 1000, 62, 10);

  fill(connected ? color(52, 211, 153) : color(248, 113, 113));
  ellipse(42, 43, 12, 12);

  fill(255);
  textAlign(LEFT, CENTER);
  textSize(18);
  text("智慧互動鋼琴 v2.1", 60, 43);

  drawButton(250, 25, 88, 36, recording ? "停止錄音" : "開始錄音", recording ? color(220,38,38) : color(16,185,129));
  drawButton(346, 25, 88, 36, "重播錄音", color(59,130,246));
  drawButton(442, 25, 82, 36, "匯出CSV", color(14,165,233));
  drawButton(532, 25, 82, 36, "匯入CSV", color(99,102,241));
  drawButton(622, 25, 88, 36, "切換歌曲", color(139,92,246));
  drawButton(718, 25, 92, 36, isAutoPlaying ? "停止歌曲" : "播放歌曲", isAutoPlaying ? color(220,38,38) : color(16,185,129));
  drawButton(818, 25, 92, 36, "音樂闖關", color(245,158,11));
  drawButton(918, 25, 88, 36, "硬體檢測", color(71,85,105));

  fill(210);
  textAlign(LEFT, CENTER);
  textSize(13);
  text("目前歌曲：" + songTitles[currentSong] + "   |   目前音域：C" + currentOctave + " ~ B" + currentOctave, 25, 102);

  drawButton(495, 86, 75, 32, "八度 -", color(71,85,105));
  drawButton(578, 86, 75, 32, "八度 +", color(71,85,105));
  drawButton(661, 86, 85, 32, "切換難度", color(217,119,6));
  drawButton(754, 86, 85, 32, gamePaused ? "繼續遊戲" : "暫停遊戲", color(139,92,246));
  drawButton(847, 86, 85, 32, "重新開始", color(34,197,94));
  drawButton(940, 86, 80, 32, "停止全部", color(100,116,139));
}

void drawButton(float x, float y, float w, float h, String label, color c) {
  boolean hover = (mouseX >= x && mouseX <= x + w && mouseY >= y && mouseY <= y + h);
  fill(hover ? lerpColor(c, color(255), 0.15) : c);
  noStroke();
  rect(x, y, w, h, 7);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(12);
  text(label, x + w / 2, y + h / 2);
}

void drawStaff() {
  fill(248, 246, 240);
  stroke(70);
  strokeWeight(2);
  rect(20, 132, 1000, 200, 10);

  float topY = 172;
  float spacing = 24;
  stroke(90);
  strokeWeight(1.5);
  for (int i = 0; i < 5; i++) {
    line(65, topY + i * spacing, 990, topY + i * spacing);
  }

  fill(40);
  textSize(42);
  text("𝄞", 85, 220);

  fill(70);
  textSize(13);
  textAlign(RIGHT, CENTER);
  text("即時滾動五線譜 (C" + currentOctave + ")", 980, 150);

  int now = millis();
  for (int i = 0; i < history.size(); i++) {
    PlayedNote p = history.get(i);
    float age = (now - p.time) / 1000.0;
    float x = 940 - age * 140;
    if (x < 110 || x > 980) continue;

    float y = 285 - p.note * 8.5;
    fill(noteColors[p.note]);
    noStroke();
    ellipse(x, y, 18, 13);
    stroke(noteColors[p.note]);
    strokeWeight(2);
    if (p.note >= 6) line(x + 8, y, x + 8, y - 32);
    else line(x - 8, y, x - 8, y + 32);

    fill(40);
    noStroke();
    textAlign(CENTER, CENTER);
    textSize(10);
    text(pitchBase[p.note] + p.octave, x, y + 18);
  }

  if (activeKey != -1) {
    fill(noteColors[activeKey]);
    textAlign(CENTER, CENTER);
    textSize(15);
    text("目前演奏：" + noteNames[activeKey] + " (" + pitchBase[activeKey] + activeOctave + ")", 520, 315);
  }
}

void drawStatus() {
  fill(34, 40, 52);
  noStroke();
  rect(20, 345, 1000, 62, 9);

  String status = "自由演奏模式";
  if (recording) status = "● 正在錄音 (" + recordings.size() + " 音符)";
  if (replaying) status = "▶ 正在重播錄音";
  if (isAutoPlaying) status = "♫ 正在播放：" + songTitles[currentSong];
  if (gameMode) status = "★ 音樂闖關模式";
  if (gamePaused) status = "❚❚ 遊戲暫停中";

  fill(52, 211, 153);
  textAlign(LEFT, CENTER);
  textSize(14);
  text(status, 38, 366);

  float acc = totalAttempts > 0 ? (correctAttempts * 100.0 / totalAttempts) : 0;
  int avgMs = correctAttempts > 0 ? (totalReactionMs / correctAttempts) : 0;

  fill(255);
  textAlign(CENTER, CENTER);
  textSize(13);
  text("分數：" + score + "   |   連擊：" + combo + " (最高 " + maxCombo + ")   |   準確率：" + nf(acc, 0, 1) + "%   |   平均反應：" + avgMs + " ms", 640, 366);

  fill(connected ? color(148, 163, 184) : color(248, 113, 113));
  textAlign(LEFT, CENTER);
  textSize(11);
  text(serialStatus + "   |   Arduino 回應：" + lastAck, 38, 392);
}

void drawGameArea() {
  fill(34, 40, 52);
  noStroke();
  rect(20, 420, 1000, 100, 10);

  if (!gameMode && !gameOver) {
    fill(180);
    textAlign(CENTER, CENTER);
    textSize(14);
    text("點擊「音樂闖關」開始聽音／視譜挑戰，或直接使用鍵盤自由演奏。", 520, 470);
    return;
  }

  if (gameOver) {
    fill(248, 113, 113);
    textAlign(CENTER, CENTER);
    textSize(22);
    text("遊戲結束！已自動記錄成績至 game_stats.csv", 520, 450);

    fill(255);
    textSize(16);
    float acc = totalAttempts > 0 ? (correctAttempts * 100.0 / totalAttempts) : 0;
    text("最終分數：" + score + "   |   最高連擊：" + maxCombo + "   |   準確率：" + nf(acc, 0, 1) + "%", 520, 488);
    return;
  }

  if (gamePaused) {
    fill(255, 215, 80);
    textAlign(CENTER, CENTER);
    textSize(22);
    text("遊戲暫停中", 520, 470);
    return;
  }

  fill(255, 215, 80);
  textAlign(CENTER, CENTER);
  textSize(14);
  text("第 " + level + " 關   目標：" + noteNames[gameNotes[gameStep]] + "   |   難度：" + difficultyNames[difficulty] +
       "   |   進度：" + gameStep + "/" + gameLength + "   |   生命：" + lives +
       "   |   剩餘：" + max(0, (gameDeadline - millis()) / 1000) + " 秒", 520, 444);

  float y = 482 + sin(millis() * 0.006) * 6;
  fill(noteColors[gameNotes[gameStep]]);
  noStroke();
  ellipse(520, y, 44, 44);
  fill(255);
  textSize(14);
  text(noteNames[gameNotes[gameStep]], 520, y);

  if (millis() - messageTime < 1400) {
    fill(255, 215, 80);
    textSize(15);
    text(gameMessage, 520, 508);
  }
}

void drawPiano() {
  float x0 = 30;
  float y0 = 535;
  float whiteW = 140;
  float whiteH = 185;
  float blackW = 72;
  float blackH = 112;

  for (int i = 0; i < 7; i++) {
    int note = whiteNotes[i];
    float x = x0 + i * whiteW;
    boolean pressed = (activeKey == note);

    stroke(25);
    strokeWeight(2);
    fill(pressed ? noteColors[note] : color(245));
    rect(x, y0, whiteW - 2, whiteH, 0, 0, 8, 8);

    fill(pressed ? 255 : 30);
    textAlign(CENTER, CENTER);
    textSize(18);
    text(noteNames[note], x + whiteW / 2, y0 + 100);
    fill(pressed ? 255 : 90);
    textSize(12);
    text(pitchBase[note] + currentOctave, x + whiteW / 2, y0 + 126);
    fill(pressed ? 255 : 40);
    textSize(15);
    text(whiteKeys[i], x + whiteW / 2, y0 + 156);
  }

  int[] blackPositions = {0, 1, 3, 4, 5};
  for (int i = 0; i < 5; i++) {
    int note = blackNotes[i];
    float x = x0 + (blackPositions[i] + 1) * whiteW - blackW / 2;
    boolean pressed = (activeKey == note);

    stroke(10);
    strokeWeight(2);
    fill(pressed ? noteColors[note] : color(32, 35, 43));
    rect(x, y0, blackW, blackH, 0, 0, 7, 7);

    fill(255);
    textSize(12);
    text(pitchBase[note] + currentOctave, x + blackW / 2, y0 + 48);
    textSize(14);
    text(blackKeys[i], x + blackW / 2, y0 + 80);
  }
}

void drawBottomInfo() {
  fill(200);
  textAlign(CENTER, CENTER);
  textSize(13);
  text("白鍵：A S D F G H J   |   黑鍵：W E T Y U   |   升降八度：Z / X   |   播放/停止歌曲：空白鍵", 520, 758);
}

void triggerNote(int index) {
  if (index < 0 || index >= 12 || activeKey == index) return;
  stopNote();
  activeKey = index;
  activeOctave = currentOctave;
  activeStart = millis();

  sendArduinoNote(index, currentOctave);
  history.add(new PlayedNote(index, currentOctave, millis()));
  while (history.size() > 100) history.remove(0);
}

void stopNote() {
  if (activeKey != -1) {
    int duration = millis() - activeStart;
    if (recording && duration > 0) {
      recordings.add(new RecordedNote(activeKey, activeOctave, activeStart - recordStart, duration));
    }
  }
  activeKey = -1;
  sendArduinoStop();
}

void saveRecordingCSV() {
  if (recordings.size() == 0) {
    serialStatus = "目前沒有錄音可匯出";
    return;
  }
  PrintWriter out = createWriter("recording.csv");
  out.println("note,octave,start_ms,duration_ms");
  for (RecordedNote n : recordings) {
    out.println(n.note + "," + n.octave + "," + n.start + "," + n.duration);
  }
  out.flush();
  out.close();
  serialStatus = "已匯出 recording.csv (" + recordings.size() + " 筆)";
}

void loadRecordingCSV() {
  String[] lines = loadStrings("recording.csv");
  if (lines == null || lines.length <= 1) {
    serialStatus = "找不到 recording.csv 或檔案為空";
    return;
  }
  recordings.clear();
  for (int i = 1; i < lines.length; i++) {
    String[] cols = split(lines[i], ',');
    if (cols.length == 4) {
      recordings.add(new RecordedNote(int(cols[0]), int(cols[1]), int(cols[2]), int(cols[3])));
    }
  }
  serialStatus = "已匯入 recording.csv (" + recordings.size() + " 筆)";
}

void saveGameStatsCSV() {
  try {
    File f = new File(sketchPath("game_stats.csv"));
    boolean exists = f.exists();
    PrintWriter out = new PrintWriter(new BufferedWriter(new FileWriter(f, true)));
    if (!exists) out.println("difficulty,level,score,max_combo,accuracy_pct,avg_reaction_ms");
    float acc = totalAttempts > 0 ? (correctAttempts * 100.0 / totalAttempts) : 0;
    int avgMs = correctAttempts > 0 ? (totalReactionMs / correctAttempts) : 0;
    out.println(difficultyNames[difficulty] + "," + level + "," + score + "," + maxCombo + "," + nf(acc, 0, 1) + "," + avgMs);
    out.flush();
    out.close();
  } catch (Exception e) {
    println("儲存成績失敗：" + e.getMessage());
  }
}

void startGame() {
  stopAllModes();
  gameMode = true;
  gameOver = false;
  gamePaused = false;
  score = 0; combo = 0; maxCombo = 0; level = 1;
  totalAttempts = 0; correctAttempts = 0; totalReactionMs = 0;
  for (int i = 0; i < 12; i++) mistakeCount[i] = 0;

  lives = difficultyLives[difficulty];
  gameLength = 8;
  gameStep = 0;
  generateGameNotes();
  gameDeadline = millis() + difficultyTimes[difficulty] * 1000;
  targetShownTime = millis();
  showGameMessage("遊戲開始！");
}

void generateGameNotes() {
  for (int i = 0; i < gameLength; i++) gameNotes[i] = (int)random(0, 12);
}

void showGameMessage(String msg) {
  gameMessage = msg;
  messageTime = millis();
}

void checkGameAnswer(int note) {
  if (!gameMode || gameOver || gamePaused) return;
  totalAttempts++;

  if (note == gameNotes[gameStep]) {
    correctAttempts++;
    totalReactionMs += (millis() - targetShownTime);
    combo++;
    maxCombo = max(maxCombo, combo);
    score += 10 + min(combo, 10) * 2;
    gameStep++;
    showGameMessage("答對了！連擊 " + combo + " 次");

    if (gameStep >= gameLength) {
      score += 50;
      level++;
      gameLength = min(8 + level * 2, 20);
      gameStep = 0;
      generateGameNotes();
      showGameMessage("過關！進入第 " + level + " 關");
    }
    gameDeadline = millis() + difficultyTimes[difficulty] * 1000;
    targetShownTime = millis();
  } else {
    mistakeCount[gameNotes[gameStep]]++;
    combo = 0;
    lives--;
    showGameMessage("答錯了！失去一條生命");
    if (lives <= 0) endGame();
    else {
      gameDeadline = millis() + difficultyTimes[difficulty] * 1000;
      targetShownTime = millis();
    }
  }
}

void endGame() {
  gameMode = false;
  gameOver = true;
  gamePaused = false;
  stopNote();
  saveGameStatsCSV();
}

void updateGame() {
  if (!gameMode || gamePaused) return;
  if (millis() >= gameDeadline) {
    totalAttempts++;
    lives--;
    combo = 0;
    showGameMessage("時間到！");
    if (lives <= 0) endGame();
    else {
      gameDeadline = millis() + difficultyTimes[difficulty] * 1000;
      targetShownTime = millis();
    }
  }
}

void startRecording() {
  stopAllModes();
  recordings.clear();
  recording = true;
  recordStart = millis();
}

void stopRecording() {
  stopNote();
  recording = false;
}

void startReplay() {
  if (recordings.size() == 0) return;
  stopAllModes();
  replaying = true;
  replayIndex = 0;
  replayStart = millis();
  replayActiveEnd = 0;
}

void updateReplay() {
  if (!replaying) return;
  int elapsed = millis() - replayStart;
  if (activeKey != -1 && elapsed >= replayActiveEnd) stopNote();
  if (replayIndex < recordings.size()) {
    RecordedNote n = recordings.get(replayIndex);
    if (elapsed >= n.start) {
      currentOctave = n.octave;
      triggerNote(n.note);
      replayActiveEnd = n.start + n.duration;
      replayIndex++;
    }
  } else if (activeKey == -1) {
    replaying = false;
  }
}

void startAutoPlay() {
  stopAllModes();
  isAutoPlaying = true;
  autoStep = 0;
  nextNoteTime = millis();
}

void updateAutoPlay() {
  if (!isAutoPlaying || millis() < nextNoteTime) return;
  if (autoStep >= songs[currentSong].length) {
    isAutoPlaying = false;
    stopNote();
    return;
  }
  int note = songs[currentSong][autoStep];
  stopNote();
  if (note != -1) triggerNote(note);
  nextNoteTime = millis() + (note == -1 ? 180 : 350);
  autoStep++;
}

void stopAllModes() {
  stopNote();
  recording = false;
  replaying = false;
  isAutoPlaying = false;
  gameMode = false;
  gamePaused = false;
  sendArduinoStop();
}

int mapKeyToNote(char k) {
  char c = Character.toUpperCase(k);
  for (int i = 0; i < 7; i++) if (c == whiteKeys[i]) return whiteNotes[i];
  for (int i = 0; i < 5; i++) if (c == blackKeys[i]) return blackNotes[i];
  return -1;
}

void keyPressed() {
  if (key == ' ') {
    if (isAutoPlaying) stopAllModes();
    else startAutoPlay();
    return;
  }
  if (key == 'z' || key == 'Z') { currentOctave = max(3, currentOctave - 1); return; }
  if (key == 'x' || key == 'X') { currentOctave = min(6, currentOctave + 1); return; }

  int note = mapKeyToNote(key);
  if (note != -1) {
    if (isAutoPlaying || replaying) stopAllModes();
    if (gameMode) checkGameAnswer(note);
    triggerNote(note);
  }
}

void keyReleased() {
  int note = mapKeyToNote(key);
  if (note != -1 && activeKey == note) stopNote();
}

void mousePressed() {
  if (mouseY >= 25 && mouseY <= 61) {
    if (mouseX >= 250 && mouseX <= 338) { if (recording) stopRecording(); else startRecording(); return; }
    if (mouseX >= 346 && mouseX <= 434) { startReplay(); return; }
    if (mouseX >= 442 && mouseX <= 524) { saveRecordingCSV(); return; }
    if (mouseX >= 532 && mouseX <= 614) { loadRecordingCSV(); return; }
    if (mouseX >= 622 && mouseX <= 710) { stopAllModes(); currentSong = (currentSong + 1) % songTitles.length; return; }
    if (mouseX >= 718 && mouseX <= 810) { if (isAutoPlaying) stopAllModes(); else startAutoPlay(); return; }
    if (mouseX >= 818 && mouseX <= 910) { startGame(); return; }
    if (mouseX >= 918 && mouseX <= 1006) { sendPacket("<T>"); return; }
  }
  if (mouseY >= 86 && mouseY <= 118) {
    if (mouseX >= 495 && mouseX <= 570) { currentOctave = max(3, currentOctave - 1); return; }
    if (mouseX >= 578 && mouseX <= 653) { currentOctave = min(6, currentOctave + 1); return; }
    if (mouseX >= 661 && mouseX <= 746) { if (!gameMode) { difficulty = (difficulty + 1) % 3; lives = difficultyLives[difficulty]; } return; }
    if (mouseX >= 754 && mouseX <= 839) {
      if (gameMode) {
        if (!gamePaused) { pausedRemaining = max(0, gameDeadline - millis()); gamePaused = true; stopNote(); }
        else { gamePaused = false; gameDeadline = millis() + pausedRemaining; }
      }
      return;
    }
    if (mouseX >= 847 && mouseX <= 932) { startGame(); return; }
    if (mouseX >= 940 && mouseX <= 1020) { stopAllModes(); return; }
  }

  int note = getMouseNote(mouseX, mouseY);
  if (note != -1) {
    if (isAutoPlaying || replaying) stopAllModes();
    if (gameMode) checkGameAnswer(note);
    triggerNote(note);
    mousePianoDown = true;
  }
}

int getMouseNote(float mx, float my) {
  float x0 = 30, y0 = 535, whiteW = 140, whiteH = 185, blackW = 72, blackH = 112;
  if (my < y0 || my > y0 + whiteH) return -1;
  int[] blackPositions = {0, 1, 3, 4, 5};
  if (my <= y0 + blackH) {
    for (int i = 0; i < 5; i++) {
      float x = x0 + (blackPositions[i] + 1) * whiteW - blackW / 2;
      if (mx >= x && mx <= x + blackW) return blackNotes[i];
    }
  }
  if (mx >= x0 && mx < x0 + 7 * whiteW) return whiteNotes[(int)((mx - x0) / whiteW)];
  return -1;
}

void mouseReleased() {
  if (mousePianoDown) {
    stopNote();
    mousePianoDown = false;
  }
}

public void exit() {
  sendArduinoStop();
  if (arduino != null) arduino.stop();
  super.exit();
}

class RecordedNote {
  int note, octave, start, duration;
  RecordedNote(int n, int o, int s, int d) { note = n; octave = o; start = s; duration = d; }
}

class PlayedNote {
  int note, octave, time;
  PlayedNote(int n, int o, int t) { note = n; octave = o; time = t; }
}
