--[[
  testlib.lua — маленькая самодельная библиотека для тестов.

  test(name, fn)                    — обычный (модульный) тест
  property(name, runs, fn)          — property-based тест: fn(seed) запускается
                                      runs раз со случайными данными
  check(cond, message)              — проверка внутри теста
  summary()                         — напечатать итог и вернуть код выхода
]]

local T = { passed = 0, failed = 0 }

function T.check(cond, message)
  if not cond then error(message or "проверка не прошла", 2) end
end

function T.test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    T.passed = T.passed + 1
    print("  [OK]   " .. name)
  else
    T.failed = T.failed + 1
    print("  [FAIL] " .. name .. "\n         " .. tostring(err))
  end
end

-- Property-based тест: проверяем свойство на множестве случайных партий.
-- Если свойство нарушилось, печатаем seed — по нему ошибку можно повторить.
function T.property(name, runs, fn)
  for i = 1, runs do
    local seed = 1000 + i
    math.randomseed(seed)
    local ok, err = pcall(fn, seed)
    if not ok then
      T.failed = T.failed + 1
      print("  [FAIL] " .. name .. " (seed = " .. seed .. ")\n         " .. tostring(err))
      return
    end
  end
  T.passed = T.passed + 1
  print("  [OK]   " .. name .. "  (" .. runs .. " случайных партий)")
end

function T.summary()
  print(string.format("\nИтого: прошло %d, упало %d", T.passed, T.failed))
  return T.failed == 0
end

return T
