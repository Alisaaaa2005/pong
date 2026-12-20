--[[
  game.lua — правила игры Pong (вся логика игры).

  Этот файл не знает, на каком компьютере он запущен.
  Ядро на C (src/main.c) вызывает три функции:
      game_init()               — один раз при запуске
      game_update(dt, input)    — каждый кадр: пересчитать игру
                                  (dt — прошедшие секунды; вернуть true = выйти)
      game_draw()               — каждый кадр: нарисовать
  input = { up, down, start, quit, pointer_y }:
      up / down  — зажаты W/S или стрелки,
      start      — нажат ПРОБЕЛ/ENTER, щелчок мыши или касание,
      quit       — нажат ESC,
      pointer_y  — где мышь или палец по вертикали (nil, если не двигали).
  Для рисования ядро даёт нам:
      clear(r, g, b)
      draw_rect(x, y, w, h, r, g, b)
      draw_text(text, x, y, size, r, g, b)   -- шрифт 8x16, можно по-русски

  Игрок управляет левой ракеткой (клавиатурой, мышью или пальцем),
  правой — компьютер. Кто первым наберёт 5 очков — победил.
]]

local Pong = {}

---------------------------------------------------------------------------
-- Настройки игры
---------------------------------------------------------------------------
Pong.W, Pong.H        = 640, 480   -- размер поля
Pong.PADDLE_W         = 12         -- ширина ракетки
Pong.PADDLE_H         = 80         -- высота ракетки
Pong.PADDLE_SPEED     = 360        -- скорость ракетки игрока (точек в секунду)
Pong.AI_SPEED         = 250        -- скорость ракетки компьютера (медленнее — можно выиграть)
Pong.BALL             = 12         -- размер мяча
Pong.BALL_SPEED       = 300        -- начальная скорость мяча
Pong.BALL_MAX_SPEED   = 700        -- максимальная скорость мяча
Pong.SPEED_UP         = 1.07       -- после каждого удара мяч ускоряется на 7%
Pong.WIN_SCORE        = 5          -- до скольких очков играем
Pong.SERVE_DELAY      = 0.8        -- пауза перед подачей (секунды)
Pong.BYE_TIME         = 1.5        -- сколько показывать «До свидания!» (секунды)
Pong.LEFT_X           = 30                            -- где стоит левая ракетка
Pong.RIGHT_X          = Pong.W - 30 - Pong.PADDLE_W   -- где стоит правая ракетка

local W, H   = Pong.W, Pong.H
local PW, PH = Pong.PADDLE_W, Pong.PADDLE_H
local BALL   = Pong.BALL

---------------------------------------------------------------------------
-- Вспомогательные функции
---------------------------------------------------------------------------
local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function ball_speed(b)
  return math.sqrt(b.vx * b.vx + b.vy * b.vy)
end

-- Поставить мяч в центр и подать его в сторону dir (1 — вправо, -1 — влево)
local function serve(s, dir)
  local b = s.ball
  b.x = (W - BALL) / 2
  b.y = (H - BALL) / 2
  local angle = (math.random() * 2 - 1) * math.pi / 6   -- случайный угол до 30°
  b.vx = dir * Pong.BALL_SPEED * math.cos(angle)
  b.vy = Pong.BALL_SPEED * math.sin(angle)
  s.serve_timer = Pong.SERVE_DELAY
end

---------------------------------------------------------------------------
-- Состояние игры: всё, что нужно знать об игре в данный момент
---------------------------------------------------------------------------
function Pong.new()
  local s = {
    mode        = "menu",               -- "menu" | "play" | "over" | "bye"
    left        = { y = (H - PH) / 2 }, -- ракетка игрока
    right       = { y = (H - PH) / 2 }, -- ракетка компьютера
    ball        = { x = 0, y = 0, vx = 0, vy = 0 },
    score       = { left = 0, right = 0 },
    winner      = nil,                  -- "left" или "right"
    serve_timer = 0,
    bye_timer   = 0,                    -- обратный отсчёт до выхода
  }
  serve(s, 1)
  return s
end

-- Начать новую партию
function Pong.start(s)
  s.mode = "play"
  s.score.left, s.score.right = 0, 0
  s.winner = nil
  s.left.y  = (H - PH) / 2
  s.right.y = (H - PH) / 2
  serve(s, math.random() < 0.5 and -1 or 1)
end

---------------------------------------------------------------------------
-- Движение
---------------------------------------------------------------------------
local function move_paddle(p, dir, speed, dt)
  p.y = clamp(p.y + dir * speed * dt, 0, H - PH)
end

-- Ракетка едет к мыши/пальцу, но не быстрее своей обычной скорости
local function follow_pointer(p, target_y, speed, dt)
  local diff = target_y - (p.y + PH / 2)
  local step = clamp(diff, -speed * dt, speed * dt)
  p.y = clamp(p.y + step, 0, H - PH)
end

-- «Искусственный интеллект»: ракетка компьютера едет за мячом
local function ai_direction(s)
  local target
  if s.ball.vx > 0 then
    target = s.ball.y + BALL / 2   -- мяч летит к компьютеру — следим за ним
  else
    target = H / 2                 -- мяч улетает — возвращаемся в центр
  end
  local center = s.right.y + PH / 2
  if target < center - 10 then return -1 end
  if target > center + 10 then return 1 end
  return 0
end

-- Пересекается ли мяч с ракеткой, стоящей в точке (px, py)
local function hits_paddle(b, px, py)
  return b.x < px + PW and b.x + BALL > px and b.y < py + PH and b.y + BALL > py
end

-- Отскок от ракетки: чем дальше от центра ракетки попал мяч, тем круче угол
local function bounce_from_paddle(b, paddle_y, dir)
  local offset = ((b.y + BALL / 2) - (paddle_y + PH / 2)) / (PH / 2)  -- от -1 до 1
  offset = clamp(offset, -1, 1)
  local speed = math.min(ball_speed(b) * Pong.SPEED_UP, Pong.BALL_MAX_SPEED)
  local angle = offset * math.pi / 3                                  -- до 60°
  b.vx = dir * speed * math.cos(angle)
  b.vy = speed * math.sin(angle)
end

-- Двигаем мяч маленькими шагами, чтобы он не «пролетал сквозь» ракетку.
-- Возвращает "left" или "right", если кто-то забил гол.
local function move_ball(s, dt)
  local b = s.ball
  local steps = math.max(1, math.ceil(ball_speed(b) * dt / 4))
  local h = dt / steps
  for _ = 1, steps do
    b.x = b.x + b.vx * h
    b.y = b.y + b.vy * h

    -- верхняя и нижняя стенки
    if b.y < 0 then
      b.y, b.vy = 0, math.abs(b.vy)
    elseif b.y > H - BALL then
      b.y, b.vy = H - BALL, -math.abs(b.vy)
    end

    -- ракетки
    if b.vx < 0 and hits_paddle(b, Pong.LEFT_X, s.left.y) then
      b.x = Pong.LEFT_X + PW
      bounce_from_paddle(b, s.left.y, 1)
    elseif b.vx > 0 and hits_paddle(b, Pong.RIGHT_X, s.right.y) then
      b.x = Pong.RIGHT_X - BALL
      bounce_from_paddle(b, s.right.y, -1)
    end

    -- голы
    if b.x + BALL < 0 then return "right" end
    if b.x > W then return "left" end
  end
  return nil
end

---------------------------------------------------------------------------
-- Главная функция логики: пересчитать игру на dt секунд вперёд.
-- Возвращает true, когда игру пора закрыть (после «До свидания!»).
---------------------------------------------------------------------------
function Pong.update(s, dt, input)
  input = input or {}
  dt = clamp(dt or 0, 0, 0.05)

  -- Прощание: показываем надпись 1,5 секунды, потом просим ядро выйти
  if s.mode == "bye" then
    s.bye_timer = s.bye_timer - dt
    return s.bye_timer <= 0
  end
  if input.quit then
    s.mode = "bye"
    s.bye_timer = Pong.BYE_TIME
    return false
  end

  -- В меню и после конца игры ждём нажатия ПРОБЕЛА (или щелчка / касания)
  if s.mode ~= "play" then
    if input.start then Pong.start(s) end
    return false
  end

  -- Ракетка игрока: за мышью/пальцем или клавишами
  if input.pointer_y then
    follow_pointer(s.left, input.pointer_y, Pong.PADDLE_SPEED, dt)
  else
    local dir = 0
    if input.up   then dir = dir - 1 end
    if input.down then dir = dir + 1 end
    move_paddle(s.left, dir, Pong.PADDLE_SPEED, dt)
  end

  -- Ракетка компьютера
  move_paddle(s.right, ai_direction(s), Pong.AI_SPEED, dt)

  -- Пауза перед подачей
  if s.serve_timer > 0 then
    s.serve_timer = math.max(0, s.serve_timer - dt)
    return false
  end

  -- Мяч
  local scorer = move_ball(s, dt)
  if scorer then
    s.score[scorer] = s.score[scorer] + 1
    -- подаём в сторону того, кто пропустил
    serve(s, scorer == "left" and 1 or -1)
    if s.score[scorer] >= Pong.WIN_SCORE then
      s.mode = "over"
      s.winner = scorer
    end
  end
  return false
end

---------------------------------------------------------------------------
-- Рисование (вызывает функции ядра clear / draw_rect / draw_text)
---------------------------------------------------------------------------
-- Шрифт 8x16: каждая буква шириной 8*size точек.
-- utf8.len считает буквы, а не байты (русская буква в UTF-8 — 2 байта).
local function text_width(text, size)
  return utf8.len(text) * 8 * size
end

local function text_center(text, y, size, r, g, b)
  draw_text(text, (W - text_width(text, size)) / 2, y, size, r, g, b)
end

function Pong.draw(s)
  clear(12, 12, 28)

  if s.mode == "bye" then
    text_center("До свидания!", 200, 4, 255, 220, 90)
    return
  end

  -- пунктир по центру (только во время игры, чтобы не мешал надписям)
  if s.mode == "play" then
    for y = 0, H, 30 do
      draw_rect(W / 2 - 2, y + 6, 4, 18, 60, 60, 90)
    end
  end

  -- счёт
  local ls, rs = tostring(s.score.left), tostring(s.score.right)
  draw_text(ls, W / 2 - 50 - text_width(ls, 5), 20, 5, 230, 230, 230)
  draw_text(rs, W / 2 + 50, 20, 5, 230, 230, 230)

  -- ракетки и мяч
  draw_rect(Pong.LEFT_X,  s.left.y,  PW, PH, 80, 200, 255)
  draw_rect(Pong.RIGHT_X, s.right.y, PW, PH, 255, 110, 110)
  if s.mode == "play" then
    draw_rect(s.ball.x, s.ball.y, BALL, BALL, 255, 255, 255)
  end

  -- надписи
  if s.mode == "menu" then
    text_center("PONG", 110, 8, 255, 255, 255)
    text_center("W/S, стрелки или мышь - ракетка", 270, 2, 180, 180, 200)
    text_center("Игра до " .. Pong.WIN_SCORE .. " очков", 305, 2, 180, 180, 200)
    text_center("Нажмите ПРОБЕЛ", 360, 3, 255, 220, 90)
    text_center("ESC - выход", 430, 2, 120, 120, 150)
  elseif s.mode == "over" then
    if s.winner == "left" then
      text_center("ВЫ ПОБЕДИЛИ!", 160, 5, 90, 255, 140)
    else
      text_center("ПОБЕДИЛ КОМПЬЮТЕР", 180, 3, 255, 110, 110)
    end
    text_center("Нажмите ПРОБЕЛ", 320, 3, 255, 220, 90)
  end
end

---------------------------------------------------------------------------
-- Функции, которые вызывает ядро на C
---------------------------------------------------------------------------
local state

function game_init()
  state = Pong.new()
end

function game_update(dt, input)
  return Pong.update(state, dt, input)   -- true = пора выходить
end

function game_draw()
  Pong.draw(state)
end

return Pong
