// week15_2_typing_game_gravity_vy_098
void setup() {
  size(600, 500);
}
float fruitX = 100, fruitY = 400, vx = 6, vy = -25;
void draw() {
  background(0);
  fill(#FC1414);
  fruitX += vx;
  fruitY += vy;
  vy += 0.98;
  ellipse(fruitX, fruitY, 60, 60);
}
