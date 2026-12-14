
import processing.serial.*;
import java.util.ArrayList;

PFont uiFont;

Serial arduino;

String portName = "COM3";
int baudRate = 9600;

boolean connected = false;
String audioStatus = "Arduino 尚未連線";

String[] noteNames = {
  "Do","Do#","Re","Re#","Mi","Fa",
  "Fa#","Sol","Sol#","La","La#","Ti"
};

String[] pitchNames = {
  "C5","C#5","D5","D#5","E5","F5",
  "F#5","G5","G#5","A5","A#5","B5"
};

int[] frequencies = {
  523,554,587,622,659,698,
  740,784,831,880,932,988
};

char[] whiteKeys = {'A','S','D','F','G','H','J'};
char[] blackKeys = {'W','E','T','Y','U'};

int[] whiteNotes = {0,2,4,5,7,9,11};
int[] blackNotes = {1,3,6,8,10};

color[] noteColors = {
  color(239,68,68),color(249,115,22),
  color(234,179,8),color(34,197,94),
  color(20,184,166),color(59,130,246),
  color(168,85,247),color(236,72,153),
  color(14,165,233),color(99,102,241),
  color(217,70,239),color(190,190,190)
};

int activeKey = -1;
int activeStart = 0;

boolean recording = false;
boolean replaying = false;
boolean isAutoPlaying = false;
boolean gameMode = false;
boolean gameOver = false;
boolean gamePaused = false;
boolean mousePianoDown = false;
boolean testingSound = false;

int testEndTime = 0;

ArrayList<RecordedNote> recordings =
  new ArrayList<RecordedNote>();

ArrayList<PlayedNote> history =
  new ArrayList<PlayedNote>();

int recordStart = 0;
int replayStart = 0;
int replayIndex = 0;
int replayActiveEnd = 0;

String[] songTitles = {
  "小星星",
  "歡樂頌",
  "瑪莉有隻小綿羊",
  "生日快樂",
  "兩隻老虎"
};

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

int difficulty = 1;
String[] difficultyNames = {"簡單","普通","困難"};
int[] difficultyTimes = {12,8,5};
int[] difficultyLives = {5,3,2};

String gameMessage = "準備開始挑戰！";
int messageTime = 0;

void setup() {
  size(1000,760);
  smooth();

  uiFont = createFont("Microsoft JhengHei",16,true);
  textFont(uiFont);
  textAlign(CENTER,CENTER);

  connectArduino();
}

void draw() {
  background(22,26,34);

  updateAutoPlay();
  updateReplay();
  updateGame();
  updateSoundTest();

  drawTopBar();
  drawStaff();
  drawStatus();
  drawGameArea();
  drawPiano();
  drawBottomInfo();
}

// =====================================
// Arduino 序列埠連線
// =====================================

void connectArduino() {
  try {
    println("目前可用的序列埠：");
    println(Serial.list());

    arduino = new Serial(this,portName,baudRate);

    delay(2000);

    arduino.clear();

    connected = true;
    audioStatus = "Arduino 已連線："+portName;

    println(audioStatus);

    sendArduinoStop();

  } catch(Exception e) {
    connected = false;
    audioStatus = "Arduino 連線失敗："+e.getMessage();

    println(audioStatus);
    e.printStackTrace();
  }
}

// =====================================
// Arduino 音符指令
// =====================================

void sendArduinoNote(int note) {
  if(!connected || arduino==null) return;

  if(note<0 || note>=12) {
    sendArduinoStop();
    return;
  }

  char command;

  if(note<=8) {
    command=(char)('1'+note);
  } else {
    command=(char)('A'+note-9);
  }

  arduino.write(command);
}

void sendArduinoStop() {
  if(connected && arduino!=null) {
    arduino.write('0');
  }
}

// =====================================
// Arduino 測試音
// =====================================

void testSound() {
  if(!connected) {
    audioStatus = "Arduino 尚未連線";
    return;
  }

  stopAllModes();

  sendArduinoNote(9);

  testingSound = true;
  testEndTime = millis()+1200;

  audioStatus = "正在測試 Arduino 蜂鳴器";
}

void updateSoundTest() {
  if(testingSound && millis()>=testEndTime) {
    sendArduinoStop();
    testingSound = false;
    audioStatus = "Arduino 音效已連線";
  }
}

void changeVolume(float amount) {
  // 保留原本音量控制畫面。
  // 一般蜂鳴器的 tone() 不支援直接調整音量。
}

// =====================================
// 上方操作區
// =====================================

void drawTopBar() {
  fill(36,42,54);
  noStroke();
  rect(15,10,970,65,10);

  fill(52,211,153);
  ellipse(35,42,10,10);

  fill(255);
  textAlign(LEFT,CENTER);
  textSize(17);
  text("進階互動鋼琴",52,42);

  drawButton(245,25,95,35,"開始錄音",
    recording?color(220,40,50):color(50,170,110));

  drawButton(350,25,75,35,"停止",color(90,100,120));
  drawButton(435,25,95,35,"重播錄音",color(59,130,246));
  drawButton(540,25,95,35,"切換歌曲",color(139,92,246));

  drawButton(645,25,100,35,
    isAutoPlaying?"停止歌曲":"播放歌曲",
    isAutoPlaying?color(220,60,60):color(16,185,129));

  drawButton(755,25,95,35,"音樂闖關",color(245,158,11));

  fill(220);
  textAlign(LEFT,CENTER);
  textSize(12);
  text("目前歌曲："+songTitles[currentSong],25,103);

  text("音量："+int(0.75*100)+"%",440,103);

  drawButton(510,85,75,32,"音量 -",color(75,85,105));
  drawButton(595,85,75,32,"音量 +",color(75,85,105));
  drawButton(680,85,100,32,"測試音效",color(14,165,233));

  drawButton(790,85,85,32,
    gamePaused?"繼續遊戲":"暫停遊戲",
    color(139,92,246));

  drawButton(885,85,95,32,"重新開始",color(34,197,94));
}

void drawButton(
  float x,float y,float w,float h,
  String label,color c
) {
  fill(c);
  noStroke();
  rect(x,y,w,h,7);

  fill(255);
  textAlign(CENTER,CENTER);
  textSize(12);
  text(label,x+w/2,y+h/2);
}

// =====================================
// 五線譜
// =====================================

void drawStaff() {
  fill(248,246,240);
  stroke(70);
  strokeWeight(2);
  rect(20,135,960,205,10);

  float topY=175;
  float spacing=25;

  stroke(90);
  strokeWeight(1.5);

  for(int i=0;i<5;i++) {
    line(65,topY+i*spacing,950,topY+i*spacing);
  }

  fill(40);
  textSize(42);
  text("𝄞",85,225);

  fill(60);
  textSize(13);
  text("即時演奏五線譜",860,153);

  int now=millis();

  for(int i=0;i<history.size();i++) {
    PlayedNote p=history.get(i);

    float age=(now-p.time)/1000.0;
    float x=900-age*130;

    if(x<110||x>940) continue;

    int note=p.note;
    float y=290-note*9;

    fill(noteColors[note]);
    noStroke();
    ellipse(x,y,18,13);

    stroke(noteColors[note]);
    strokeWeight(2);

    if(note>=6) {
      line(x+8,y,x+8,y-35);
    } else {
      line(x-8,y,x-8,y+35);
    }

    fill(50);
    noStroke();
    textSize(10);
    text(pitchNames[note],x,y+18);
  }

  if(activeKey!=-1) {
    fill(noteColors[activeKey]);
    textSize(15);
    text("目前演奏："+noteNames[activeKey],500,320);
  }
}

// =====================================
// 狀態列
// =====================================

void drawStatus() {
  fill(36,42,54);
  noStroke();
  rect(20,350,960,60,9);

  fill(52,211,153);
  textAlign(LEFT,CENTER);
  textSize(13);

  String status="自由演奏模式";

  if(recording) status="正在錄音";
  if(replaying) status="正在重播錄音";
  if(isAutoPlaying) status="正在播放："+songTitles[currentSong];
  if(gameMode) status="音樂闖關模式";
  if(gamePaused) status="遊戲暫停";

  text(status,40,370);

  fill(255);
  textAlign(CENTER,CENTER);
  text("分數："+score,590,370);
  text("連擊："+combo,710,370);
  text("最高連擊："+maxCombo,840,370);

  fill(connected?color(52,211,153):color(255,100,100));
  textSize(11);
  text(audioStatus,500,393);
}

// =====================================
// 遊戲畫面
// =====================================

void drawGameArea() {
  fill(36,42,54);
  noStroke();
  rect(20,425,960,95,10);

  if(!gameMode && !gameOver) {
    fill(180);
    textSize(14);
    text("選擇音樂闖關開始遊戲，也可以自由彈奏鋼琴。",500,472);
    return;
  }

  if(gameOver) {
    fill(255,100,100);
    textSize(23);
    text("遊戲結束！",500,450);

    fill(255);
    textSize(17);
    text("最終分數："+score+"　最高連擊："+maxCombo,500,485);

    fill(52,211,153);
    textSize(13);
    text("請按右上方「重新開始」再次挑戰！",500,507);
    return;
  }

  if(gamePaused) {
    fill(255,215,80);
    textSize(24);
    text("遊戲暫停中",500,470);
    return;
  }

  fill(255,215,80);
  textSize(14);
  text(
    "第 "+level+" 關　目標音符："+noteNames[gameNotes[gameStep]],
    200,445
  );

  fill(255);
  text("難度："+difficultyNames[difficulty],440,445);
  text("進度："+gameStep+"/"+gameLength,590,445);

  fill(255,100,100);
  text("生命："+lives,730,445);

  int remaining=max(0,(gameDeadline-millis())/1000);
  fill(52,211,153);
  text("時間："+remaining+" 秒",870,445);

  float x=500;
  float y=480+sin(millis()*0.006)*7;

  fill(noteColors[gameNotes[gameStep]]);
  noStroke();
  ellipse(x,y,45,45);

  fill(255);
  textSize(14);
  text(noteNames[gameNotes[gameStep]],x,y);

  if(millis()-messageTime<1400) {
    fill(255,215,80);
    textSize(17);
    text(gameMessage,500,510);
  }
}

// =====================================
// 遊戲系統
// =====================================

void startGame() {
  stopAllModes();

  gameMode=true;
  gameOver=false;
  gamePaused=false;

  score=0;
  combo=0;
  maxCombo=0;
  level=1;

  lives=difficultyLives[difficulty];
  gameLength=8;
  gameStep=0;

  generateGameNotes();

  gameDeadline=millis()+difficultyTimes[difficulty]*1000;

  showGameMessage("遊戲開始！準備挑戰！");
}

void restartGame() {
  startGame();
}

void generateGameNotes() {
  for(int i=0;i<gameLength;i++) {
    gameNotes[i]=(int)random(0,12);
  }
}

void showGameMessage(String message) {
  gameMessage=message;
  messageTime=millis();
}

void checkGameAnswer(int note) {
  if(!gameMode || gameOver || gamePaused) return;

  if(note==gameNotes[gameStep]) {

    combo++;
    maxCombo=max(maxCombo,combo);

    score+=10+min(combo,10)*2;

    gameStep++;

    showGameMessage("答對了！連擊 "+combo+" 次！");

    if(gameStep>=gameLength) {
      score+=50;

      level++;
      gameLength=min(8+level*2,20);
      gameStep=0;

      generateGameNotes();

      showGameMessage("恭喜過關！進入第 "+level+" 關！");
    }

    gameDeadline=millis()+difficultyTimes[difficulty]*1000;

  } else {
    combo=0;
    lives--;

    showGameMessage("答錯了！失去一條生命！");

    if(lives<=0) {
      endGame();
    } else {
      gameDeadline=millis()+difficultyTimes[difficulty]*1000;
    }
  }
}

void endGame() {
  gameMode=false;
  gameOver=true;
  gamePaused=false;

  stopNote();

  println("遊戲結束！");
  println("最終分數："+score);
  println("最高連擊："+maxCombo);
}

void updateGame() {
  if(!gameMode || gamePaused) return;

  if(millis()>=gameDeadline) {
    lives--;
    combo=0;

    showGameMessage("時間到！請加快速度！");

    if(lives<=0) {
      endGame();
      return;
    }

    gameDeadline=millis()+difficultyTimes[difficulty]*1000;
  }
}

void togglePause() {
  if(!gameMode) return;

  if(!gamePaused) {
    pausedRemaining=max(0,gameDeadline-millis());
    gamePaused=true;
    stopNote();
  } else {
    gamePaused=false;
    gameDeadline=millis()+pausedRemaining;
  }
}

void changeDifficulty() {
  if(gameMode) return;

  difficulty=(difficulty+1)%3;
  lives=difficultyLives[difficulty];

  showGameMessage("目前難度："+difficultyNames[difficulty]);
}

// =====================================
// 鋼琴鍵盤
// =====================================

void drawPiano() {
  float x0=30;
  float y0=535;
  float whiteW=134;
  float whiteH=180;
  float blackW=70;
  float blackH=110;

  for(int i=0;i<7;i++) {
    int note=whiteNotes[i];
    float x=x0+i*whiteW;

    boolean pressed=(activeKey==note);

    stroke(30);
    strokeWeight(2);
    fill(pressed?noteColors[note]:color(245));

    rect(x,y0,whiteW-2,whiteH,0,0,8,8);

    fill(pressed?255:30);
    textSize(18);
    text(noteNames[note],x+whiteW/2,y0+95);

    fill(pressed?255:90);
    textSize(12);
    text(pitchNames[note],x+whiteW/2,y0+120);

    fill(pressed?255:40);
    textSize(15);
    text("按鍵 "+whiteKeys[i],x+whiteW/2,y0+150);
  }

  int[] blackPositions={0,1,3,4,5};

  for(int i=0;i<5;i++) {
    int note=blackNotes[i];

    float x=x0+(blackPositions[i]+1)*whiteW-blackW/2;
    boolean pressed=(activeKey==note);

    stroke(10);
    strokeWeight(2);
    fill(pressed?noteColors[note]:color(32,35,43));

    rect(x,y0,blackW,blackH,0,0,7,7);

    fill(255);
    textSize(13);
    text(pitchNames[note],x+blackW/2,y0+45);

    textSize(14);
    text(blackKeys[i],x+blackW/2,y0+78);
  }
}

// =====================================
// 底部說明
// =====================================

void drawBottomInfo() {
  fill(220);
  textSize(13);

  text("白鍵：A  S  D  F  G  H  J",280,738);
  text("黑鍵：W  E  T  Y  U",700,738);
}

// =====================================
// 音符控制：改由 Arduino 發聲
// =====================================

void triggerNote(int index) {
  if(index<0 || index>=12) return;
  if(activeKey==index) return;

  stopNote();

  activeKey=index;
  activeStart=millis();

  sendArduinoNote(index);

  history.add(new PlayedNote(index,millis()));

  while(history.size()>100) {
    history.remove(0);
  }
}

void stopNote() {
  if(activeKey!=-1) {
    int duration=millis()-activeStart;

    if(recording && duration>0) {
      recordings.add(
        new RecordedNote(
          activeKey,
          activeStart-recordStart,
          duration
        )
      );
    }
  }

  activeKey=-1;

  sendArduinoStop();
}

// =====================================
// 錄音
// =====================================

void startRecording() {
  stopAllModes();

  recordings.clear();

  recording=true;
  recordStart=millis();

  println("開始錄音！");
}

void stopRecording() {
  stopNote();
  recording=false;

  println("錄音完成，共 "+recordings.size()+" 個音符。");
}

// =====================================
// 重播錄音
// =====================================

void startReplay() {
  if(recordings.size()==0) {
    println("沒有錄音資料，請先錄音！");
    return;
  }

  stopAllModes();

  replaying=true;
  replayIndex=0;
  replayStart=millis();
  replayActiveEnd=0;

  println("開始重播！");
}

void updateReplay() {
  if(!replaying) return;

  int elapsed=millis()-replayStart;

  if(activeKey!=-1 && elapsed>=replayActiveEnd) {
    stopNote();
  }

  if(replayIndex<recordings.size()) {
    RecordedNote n=recordings.get(replayIndex);

    if(elapsed>=n.start) {
      triggerNote(n.note);
      replayActiveEnd=n.start+n.duration;
      replayIndex++;
    }
  } else if(activeKey==-1) {
    replaying=false;
    println("重播完成！");
  }
}

// =====================================
// 歌曲播放
// =====================================

void switchSong() {
  stopAllModes();

  currentSong=(currentSong+1)%songTitles.length;

  println("目前歌曲："+songTitles[currentSong]);
}

void startAutoPlay() {
  stopAllModes();

  isAutoPlaying=true;
  autoStep=0;
  nextNoteTime=millis();

  println("開始播放："+songTitles[currentSong]);
}

void updateAutoPlay() {
  if(!isAutoPlaying) return;

  if(millis()>=nextNoteTime) {

    if(autoStep>=songs[currentSong].length) {
      isAutoPlaying=false;
      stopNote();

      println("歌曲播放完成！");
      return;
    }

    int note=songs[currentSong][autoStep];

    stopNote();

    if(note!=-1) {
      triggerNote(note);
    }

    int duration=350;

    if(note==-1) duration=180;

    nextNoteTime=millis()+duration;
    autoStep++;
  }
}

// =====================================
// 停止所有模式
// =====================================

void stopAllModes() {
  stopNote();

  recording=false;
  replaying=false;
  isAutoPlaying=false;
  gameMode=false;
  gamePaused=false;
  testingSound=false;

  sendArduinoStop();
}

// =====================================
// 英文鍵盤對應
// =====================================

int mapKeyToNote(char k) {
  char c=Character.toUpperCase(k);

  for(int i=0;i<7;i++) {
    if(c==whiteKeys[i]) return whiteNotes[i];
  }

  for(int i=0;i<5;i++) {
    if(c==blackKeys[i]) return blackNotes[i];
  }

  return -1;
}

void keyPressed() {
  if(key==' ') {
    if(isAutoPlaying) {
      stopAllModes();
    } else {
      startAutoPlay();
    }
    return;
  }

  if(key=='1') {
    changeDifficulty();
    return;
  }

  if(key=='2') {
    restartGame();
    return;
  }

  if(key=='3') {
    togglePause();
    return;
  }

  int note=mapKeyToNote(key);

  if(note!=-1) {
    if(isAutoPlaying || replaying) {
      stopAllModes();
    }

    if(gameMode) {
      checkGameAnswer(note);
    }

    triggerNote(note);
  }
}

void keyReleased() {
  int note=mapKeyToNote(key);

  if(note!=-1 && activeKey==note) {
    stopNote();
  }
}

// =====================================
// 滑鼠操作
// =====================================

void mousePressed() {

  if(mouseY>=25 && mouseY<=60) {

    if(mouseX>=245 && mouseX<=340) {
      startRecording();
      return;
    }

    if(mouseX>=350 && mouseX<=425) {
      if(recording) {
        stopRecording();
      } else {
        stopAllModes();
      }
      return;
    }

    if(mouseX>=435 && mouseX<=530) {
      startReplay();
      return;
    }

    if(mouseX>=540 && mouseX<=635) {
      switchSong();
      return;
    }

    if(mouseX>=645 && mouseX<=745) {
      if(isAutoPlaying) {
        stopAllModes();
      } else {
        startAutoPlay();
      }
      return;
    }

    if(mouseX>=755 && mouseX<=850) {
      startGame();
      return;
    }
  }

  if(mouseY>=85 && mouseY<=117) {

    if(mouseX>=510 && mouseX<=585) {
      changeVolume(-0.1);
      return;
    }

    if(mouseX>=595 && mouseX<=670) {
      changeVolume(0.1);
      return;
    }

    if(mouseX>=680 && mouseX<=780) {
      testSound();
      return;
    }

    if(mouseX>=790 && mouseX<=875) {
      togglePause();
      return;
    }

    if(mouseX>=885 && mouseX<=980) {
      restartGame();
      return;
    }
  }

  int note=getMouseNote(mouseX,mouseY);

  if(note!=-1) {

    if(isAutoPlaying || replaying) {
      stopAllModes();
    }

    if(gameMode) {
      checkGameAnswer(note);
    }

    triggerNote(note);
    mousePianoDown=true;
  }
}

int getMouseNote(float mx,float my) {
  float x0=30;
  float y0=535;
  float whiteW=134;
  float whiteH=180;
  float blackW=70;
  float blackH=110;

  if(my<y0 || my>y0+whiteH) return -1;

  int[] blackPositions={0,1,3,4,5};

  if(my<=y0+blackH) {
    for(int i=0;i<5;i++) {
      float x=x0+(blackPositions[i]+1)*whiteW-blackW/2;

      if(mx>=x && mx<=x+blackW) {
        return blackNotes[i];
      }
    }
  }

  if(mx>=x0 && mx<x0+7*whiteW) {
    int index=(int)((mx-x0)/whiteW);
    return whiteNotes[index];
  }

  return -1;
}

void mouseReleased() {
  if(mousePianoDown) {
    stopNote();
    mousePianoDown=false;
  }
}

// =====================================
// 關閉程式
// =====================================

public void exit() {
  sendArduinoStop();

  if(arduino!=null) {
    arduino.stop();
  }

  super.exit();
}

// =====================================
// 資料類別
// =====================================

class RecordedNote {
  int note;
  int start;
  int duration;

  RecordedNote(int n,int s,int d) {
    note=n;
    start=s;
    duration=d;
  }
}

class PlayedNote {
  int note;
  int time;

  PlayedNote(int n,int t) {
    note=n;
    time=t;
  }
}
