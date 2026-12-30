local a = 1
local b, c = 2
local d, e, f = 3, 4, 5, 6, 7
print(a, b, c, d, e, f)
local fns = {}
for i, v in ipairs({10, 20, 30}) do
  fns[#fns + 1] = function() return i, v end
end
print(fns[1]())
print(fns[2]())
print(fns[3]())
local function three() return 1, 2, 3 end
local x, y = three()
print(x, y)
local p, q, r2, s2 = three()
print(p, q, r2, s2)
print(7 // 2, 2 ^ 10, -5, not false, #"abcd")
local counter2 = 0
local inc = function() counter2 = counter2 + 1 return counter2 end
print(inc(), inc(), inc())
local t = {}
t[1] = "one"
print(t[1], t.missing)
