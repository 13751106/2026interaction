// week15_3_typing_game_restartFruit_random_x_vx_vy
void setup() {
  size(600, 500);
}
float fruitX = 100, fruitY = 400, vx = 6, vy = -25;
void draw() {
  background(0);
  fill(#FC1414);
  fruitX += vx; // 位置, 受速度影響
  fruitY += vy;
  vy += 0.98; // 速度受(加速度)影響
  ellipse(fruitX, fruitY, 60, 60); // 會飛的水果
  if (fruitY > 500+30) restartFruit(); // 水果調出去會重生
}
void restartFruit(){ // 重生水果
  fruitX = random(100, 500); // 亂數決定位置
  fruitY = 500+30; // 地平線以下往上
  vx = random(3, 6); // 決定 X 方向的速度
  if (fruitX > 300) vx = -vx; // 如果偏右, 改向左飛
  vy = random(-24, -30); // Y 方向的速度, 也用亂數
}
