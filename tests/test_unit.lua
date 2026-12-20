--[[
  test_unit.lua — модульные тесты: каждая проверка — одна конкретная ситуация.
]]
local T    = require("testlib")
local Pong = dofile("game/game.lua")

local test, check = T.test, T.check
local NO_KEYS = {}

-- Новая партия, в которой пауза перед подачей уже прошла
local function playing()
  local s = Pong.new()
  Pong.update(s, 0.016, { start = true })
  s.serve_timer = 0
  return s
end

print("Модульные тесты:")

test("новая игра начинается с меню и счёта 0:0", function()
  local s = Pong.new()
  check(s.mode == "menu")
  check(s.score.left == 0 and s.score.right == 0)
end)

test("в меню без пробела ничего не происходит", function()
  local s = Pong.new()
  local x = s.ball.x
  for _ = 1, 100 do Pong.update(s, 0.016, NO_KEYS) end
  check(s.mode == "menu")
  check(s.ball.x == x)
end)

test("пробел начинает игру", function()
  local s = Pong.new()
  Pong.update(s, 0.016, { start = true })
  check(s.mode == "play")
end)

test("ракетка игрока едет вверх по кнопке W", function()
  local s = playing()
  local y = s.left.y
  Pong.update(s, 0.016, { up = true })
  check(s.left.y < y)
end)

test("ракетка не выезжает за верхний край", function()
  local s = playing()
  for _ = 1, 500 do Pong.update(s, 0.016, { up = true }) end
  check(s.left.y == 0, "y = " .. s.left.y)
end)

test("ракетка не выезжает за нижний край", function()
  local s = playing()
  for _ = 1, 500 do Pong.update(s, 0.016, { down = true }) end
  check(s.left.y == Pong.H - Pong.PADDLE_H, "y = " .. s.left.y)
end)

test("мяч отскакивает от верхней стенки", function()
  local s = playing()
  s.ball.x, s.ball.y = 300, 2
  s.ball.vx, s.ball.vy = 0, -300
  Pong.update(s, 0.016, NO_KEYS)
  check(s.ball.vy > 0)
  check(s.ball.y >= 0)
end)

test("мяч отскакивает от ракетки игрока", function()
  local s = playing()
  s.left.y = 200
  s.ball.x = Pong.LEFT_X + Pong.PADDLE_W + 1
  s.ball.y = 230
  s.ball.vx, s.ball.vy = -300, 0
  Pong.update(s, 0.016, NO_KEYS)
  check(s.ball.vx > 0, "мяч должен лететь вправо")
end)

test("после удара мяч ускоряется, но не больше максимума", function()
  local s = playing()
  s.left.y = 200
  s.ball.x = Pong.LEFT_X + Pong.PADDLE_W + 1
  s.ball.y = 230
  s.ball.vx, s.ball.vy = -Pong.BALL_MAX_SPEED, 0
  Pong.update(s, 0.016, NO_KEYS)
  local speed = math.sqrt(s.ball.vx ^ 2 + s.ball.vy ^ 2)
  check(speed <= Pong.BALL_MAX_SPEED + 1e-6, "скорость " .. speed)
end)

test("если игрок пропустил мяч — очко компьютеру, мяч в центре", function()
  local s = playing()
  s.left.y = 0
  s.ball.x, s.ball.y = 5, 400
  s.ball.vx, s.ball.vy = -400, 0
  for _ = 1, 10 do Pong.update(s, 0.016, NO_KEYS) end
  check(s.score.right == 1, "счёт компьютера " .. s.score.right)
  check(s.ball.x == (Pong.W - Pong.BALL) / 2)
end)

test("во время паузы перед подачей мяч стоит на месте", function()
  local s = playing()
  s.serve_timer = 0.5
  local x, y = s.ball.x, s.ball.y
  Pong.update(s, 0.016, NO_KEYS)
  check(s.ball.x == x and s.ball.y == y)
end)

test("при 5 очках игра заканчивается и есть победитель", function()
  local s = playing()
  s.score.left = Pong.WIN_SCORE - 1
  s.right.y = 0
  s.ball.x, s.ball.y = Pong.W - 5, 400
  s.ball.vx, s.ball.vy = 400, 0
  for _ = 1, 10 do Pong.update(s, 0.016, NO_KEYS) end
  check(s.mode == "over")
  check(s.winner == "left")
end)

test("после конца игры пробел начинает новую партию с 0:0", function()
  local s = playing()
  s.mode, s.winner, s.score.left = "over", "left", 5
  Pong.update(s, 0.016, { start = true })
  check(s.mode == "play")
  check(s.score.left == 0 and s.score.right == 0)
end)

test("мышь/палец: ракетка едет к указателю", function()
  local s = playing()
  s.left.y = 0
  for _ = 1, 200 do Pong.update(s, 0.016, { pointer_y = 300 }) end
  local center = s.left.y + Pong.PADDLE_H / 2
  check(math.abs(center - 300) < 1, "центр ракетки " .. center)
end)

test("ESC: «До свидания!» 1,5 секунды, потом выход", function()
  local s = playing()
  check(Pong.update(s, 0.016, { quit = true }) == false, "сразу выходить нельзя")
  check(s.mode == "bye")
  local finished, time = false, 0
  while not finished and time < 5 do
    finished = Pong.update(s, 0.05, {})
    time = time + 0.05
  end
  check(finished, "игра должна попросить выход")
  check(math.abs(time - Pong.BYE_TIME) < 0.06, "прошло " .. time .. " с")
end)
