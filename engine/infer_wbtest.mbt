///|
test "inference keeps absent distinct from null and merges all array observations" {
  let a = @json.parse("{\"id\":1,\"name\":null,\"tags\":[1]}")
  let b = @json.parse("{\"id\":2.5,\"tags\":[\"x\"]}")
  let schema = infer([a, b])
  assert_eq(strings(get(schema, "required")), ["id", "tags"])
  assert_eq(str(get(get(get(schema, "properties"), "id"), "type")), "number")
  assert_eq(
    arr(get(get(get(get(schema, "properties"), "tags"), "items"), "anyOf")).length(),
    2,
  )
}

///|
test "empty observations produce unconstrained schema" {
  assert_eq(infer([]), Json::object({}))
  assert_eq(get(infer([Json::array([])]), "items"), Json::object({}))
}

///|
test "pointer escapes slash and tilde per RFC6901" {
  assert_eq(pointer("", "a~/b"), "/a~0~1b")
}

///|
test "input order does not affect inferred contract" {
  let a = @json.parse("{\"x\":true,\"b\":1}")
  let b = @json.parse("{\"x\":null}")
  assert_eq(infer([a, b]), infer([b, a]))
}
