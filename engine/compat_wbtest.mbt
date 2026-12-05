///|
test "input widening is safe and response widening breaks consumers" {
  let old = typed("integer")
  let next = typed("number")
  assert_eq(compare(old, next).length(), 0)
  assert_eq(compare(old, next, response=true)[0].code, "type_narrowed")
}

///|
test "new required fields and removed closed properties break inputs" {
  let old = @json.parse(
    "{\"type\":\"object\",\"properties\":{\"id\":{\"type\":\"integer\"}},\"additionalProperties\":false}",
  )
  let next = @json.parse(
    "{\"type\":\"object\",\"properties\":{\"name\":{\"type\":\"string\"}},\"required\":[\"name\"],\"additionalProperties\":false}",
  )
  let changes = compare(old, next)
  assert_true(
    changes.any(fn(c) { c.code == "required_added" && c.path == "/name" }),
  )
  assert_true(changes.any(fn(c) { c.code == "forbidden" && c.path == "/id" }))
}

///|
test "changed unions are explicitly inconclusive" {
  let old = @json.parse(
    "{\"anyOf\":[{\"type\":\"null\"},{\"type\":\"string\"}]}",
  )
  assert_eq(compare(old, typed("string"))[0].severity, "review")
}

///|
test "finite source enum can be proven safe against a broader type" {
  let old = @json.parse("{\"enum\":[1,2]}")
  assert_eq(compare(old, typed("number")).length(), 0)
  assert_eq(
    compare(old, Json::object({ "const": Json::number(1) })).length(),
    1,
  )
}

///|
test "additional properties are compared in both directions" {
  let open = @json.parse("{\"type\":\"object\"}")
  let closed = @json.parse(
    "{\"type\":\"object\",\"additionalProperties\":false}",
  )
  assert_true(!compare(open, closed).is_empty())
  assert_eq(compare(closed, open).length(), 0)
}
