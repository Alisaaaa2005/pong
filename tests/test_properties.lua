--[[
  test_properties.lua — property-based тестирование (тестирование свойств).

  Идея: вместо того чтобы придумывать отдельные ситуации руками,
  мы генерируем сотни случайных партий: случайные нажатия кнопок
  и случайные промежутки времени между кадрами.
  После КАЖДОГО кадра проверяем «свойства» — правила, которые
  должны выполняться всегда, что бы ни делал игрок:

    1. мяч никогда не вылетает за верхнюю и нижнюю стенки;
    2. ракетки всегда внутри поля;
    3. счёт никогда не уменьшается и растёт не больше чем на 1 за кадр;
    4. скорость мяча никогда не превышает максимальную;
    5. игра заканчивается тогда и только тогда, когда кто-то набрал 5 очков;
    6. программа не закрывается сама, пока игрок не нажал ESC.

  Если свойство нарушится, тест напечатает seed — номер случайной партии,
  по которому ошибку можно точно повторить.
]]
local T    = require("testlib")
local Pong = dofile("game/game.lua")

local RUNS   = 200    -- сколько случайных партий
local FRAMES = 3000   -- сколько кадров в каждой партии

-- Генератор случайного ввода игрока
local function random_input()
  local input = {
    up    = math.random() < 0.4,
    down  = math.random() < 0.4,
    start = math.random() < 0.02,
  }
  -- иногда игрок управляет мышью: указатель может быть даже за краем окна
  if math.random() < 0.3 then
    input.pointer_y = math.random(-100, Pong.H + 100)
  end
  return input
end

-- Генератор случайного времени кадра (иногда 0, иногда очень большое)
local function random_dt()
  local r = math.random()
  if r < 0.05 then return 0 end
  if r < 0.10 then return 0.2 end      -- «подвисание» — больше лимита
  return math.random() * 0.04
end

-- Сыграть одну случайную партию и после каждого кадра вызвать check_fn
local function play_random_game(check_fn)
  local s = Pong.new()
  for frame = 1, FRAMES do
    local before = { left = s.score.left, right = s.score.right, mode = s.mode }
    local finished = Pong.update(s, random_dt(), random_input())
    check_fn(s, before, frame, finished)
  end
end

print("\nProperty-based тесты:")

T.property("мяч всегда между верхней и нижней стенкой", RUNS, function()
  play_random_game(function(s, _, frame)
    T.check(s.ball.y >= 0 and s.ball.y <= Pong.H - Pong.BALL,
      "кадр " .. frame .. ": мяч y = " .. s.ball.y)
  end)
end)

T.property("ракетки всегда внутри поля", RUNS, function()
  play_random_game(function(s, _, frame)
    for _, p in ipairs({ s.left, s.right }) do
      T.check(p.y >= 0 and p.y <= Pong.H - Pong.PADDLE_H,
        "кадр " .. frame .. ": ракетка y = " .. p.y)
    end
  end)
end)

T.property("счёт не уменьшается и растёт максимум на 1 за кадр", RUNS, function()
  play_random_game(function(s, before, frame)
    if before.mode == "play" then
      local dl = s.score.left - before.left
      local dr = s.score.right - before.right
      T.check(dl >= 0 and dr >= 0, "кадр " .. frame .. ": счёт уменьшился")
      T.check(dl + dr <= 1, "кадр " .. frame .. ": за кадр больше одного гола")
    end
  end)
end)

T.property("скорость мяча не больше максимальной", RUNS, function()
  play_random_game(function(s, _, frame)
    local v = math.sqrt(s.ball.vx ^ 2 + s.ball.vy ^ 2)
    T.check(v <= Pong.BALL_MAX_SPEED + 1e-6, "кадр " .. frame .. ": скорость " .. v)
  end)
end)

T.property("игра окончена <=> у кого-то 5 очков", RUNS, function()
  play_random_game(function(s, _, frame)
    local someone_won = s.score.left >= Pong.WIN_SCORE or s.score.right >= Pong.WIN_SCORE
    T.check((s.mode == "over") == someone_won,
      "кадр " .. frame .. ": mode = " .. s.mode .. ", счёт " .. s.score.left .. ":" .. s.score.right)
  end)
end)

T.property("без ESC игра сама не закрывается", RUNS, function()
  play_random_game(function(_, _, frame, finished)
    T.check(not finished, "кадр " .. frame .. ": игра попросила выход")
  end)
end)
