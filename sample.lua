local name = "World"
local secret = 'it\'s "fine"\nline2'
local function make_counter(start)
  local count = start
  return function(step)
    count = count + step * 2
    return count
  end
end
local counter = make_counter(10)
local t = {value = 42, label = "t"}
t.value = t.value + 1
local s = string.format("%s %s %d", name, secret, t.value)
for i = 1, 3 do print("i=" .. i) end
local total = 0
for k, v in pairs({a = 1, b = 2}) do total = total + v end
local r = 0
repeat r = r + 1 until r >= 3
while total > 10 do total = total - 3 end
if counter(5) == 20 and #s > 0 then print(s) else print("bad") end
print("counter", counter(1))
print("total", total, "r", r)
local function fact(n) if n <= 1 then return 1 end return n * fact(n - 1) end
print("fact", fact(5))
local function multi() return 7, 8, 9 end
local a, b, c = multi()
print("multi", a, b, c)
local function withvar(first, ...)
  local x, y = ...
  return first, x, y
end
print("vararg", withvar("A", "B", "C"))
local obj = {x = 5}
function obj:add(n) return self.x + n end
print("method", obj:add(3))
local orv = false or "dflt"
local andv = 1 and 2
print("logic", orv, andv)
local fns = {}
for i = 1, 3 do fns[i] = function() return i end end
print("closures", fns[1](), fns[2](), fns[3]())
local function gen()
  local acc = 0
  for i = 1, 10 do
    if i ~= 4 then
      if i == 7 then break end
      acc = acc + i
    end
  end
  return acc
end
print("gen", gen())
local tbl = {10, 20, multi()}
print("expand", #tbl, tbl[3], tbl[4], tbl[5])
globalTest = 123
print("global", globalTest)
print("upper", string.upper("abc"), math.floor(3.7), table.concat({"x", "y"}, "-"))
local nested = {fn = function(x) return x * x end, arr = {1, 2, 3}}
print("nested", nested.fn(9), nested.arr[2] + nested.arr[3])
local str = "abcdef"
print("strlib", string.sub(str, 2, 4), #str, string.reverse("abc"))
