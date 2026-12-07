local T = require "octo_open.tests.harness"
local json = require "octo_open.json"

T.test("decodes the shape herdr prints", function()
  local value = json.decode [[{"id":"cli:pane:list","result":{"panes":[
    {"pane_id":"w4:p1","tab_id":"w4:t1","workspace_id":"w4","focused":false,"revision":45,
     "scroll":{"offset_from_bottom":0}}]}}]]
  local pane = value.result.panes[1]
  T.eq(pane.pane_id, "w4:p1")
  T.eq(pane.focused, false)
  T.eq(pane.revision, 45)
  T.eq(pane.scroll.offset_from_bottom, 0)
end)

T.test("decodes string escapes, unicode and surrogate pairs", function()
  T.eq(json.decode [["a\"b\\c\/d\n\t"]], 'a"b\\c/d\n\t')
  T.eq(json.decode [["café · →"]], "café · →")
  T.eq(json.decode [["🚀"]], "🚀")
end)

T.test("decodes numbers, literals and empty containers", function()
  T.eq(json.decode "-12.5e1", -125.0)
  T.eq(json.decode "true", true)
  T.eq(json.decode "[]", {})
  T.eq(json.decode "{}", {})
  T.eq(json.decode "[1, 2 , 3]", { 1, 2, 3 })
end)

T.test("drops null members, as nil", function()
  T.eq(json.decode [[{"a":null,"b":1}]], { b = 1 })
end)

T.test("errors on malformed input, so herdr's pcall yields nil", function()
  T.eq(pcall(json.decode, "{"), false)
  T.eq(pcall(json.decode, "[1,]"), false)
  T.eq(pcall(json.decode, '{"a":1} trailing'), false)
  T.eq(pcall(json.decode, nil), false)
end)

T.report()
