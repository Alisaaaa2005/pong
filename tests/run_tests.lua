--[[
  run_tests.lua — запуск всех тестов.
  Запускать из корня проекта:   make test
  или любым Lua 5.4:            lua tests/run_tests.lua
]]
package.path = "tests/?.lua;" .. package.path

local T = require("testlib")

-- Показываем разрядность платформы (size_t: 64 бита на x86-64, 32 бита на x86/WebAssembly)
print("Разрядность платформы: " .. (#string.pack("T", 0) * 8) .. " бит")
print("")

dofile("tests/test_unit.lua")
dofile("tests/test_properties.lua")

if not T.summary() then os.exit(1) end
