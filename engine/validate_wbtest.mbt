///|
test "nested errors give escaped pointers and schema locations" {
  let schema = @json.parse(
    "{\"type\":\"object\",\"properties\":{\"a/b\":{\"type\":\"integer\"}},\"required\":[\"a/b\"],\"additionalProperties\":false}",
  )
  let issues = validate(schema, @json.parse("{\"a/b\":\"bad\",\"extra\":1}"))
  assert_eq(issues.length(), 2)
  assert_eq(issues[0].path, "/a~1b")
  assert_eq(issues[0].schema_path, "/properties/a~1b/type")
}

///|
test "unicode scalar limits and numeric bounds are inclusive" {
  let s = @json.parse("{\"type\":\"string\",\"minLength\":2,\"maxLength\":2}")
  assert_eq(validate(s, Json::string("月🚀")).length(), 0)
  assert_eq(validate(s, Json::string("🚀")).length(), 1)
  let n = @json.parse("{\"type\":\"number\",\"minimum\":0,\"maximum\":10}")
  assert_eq(validate(n, Json::number(0)).length(), 0)
  assert_eq(validate(n, Json::number(10)).length(), 0)
  assert_eq(validate(n, Json::number(-1))[0].code, "minimum")
}

///|
test "anyOf, enum, const, boolean schemas and homogeneous arrays" {
  let s = @json.parse(
    "{\"anyOf\":[{\"type\":\"null\"},{\"type\":\"array\",\"items\":{\"enum\":[1,2]},\"minItems\":1}]}",
  )
  assert_eq(validate(s, Json::null()).length(), 0)
  assert_eq(validate(s, @json.parse("[1,2]")).length(), 0)
  assert_eq(validate(s, @json.parse("[3]"))[0].code, "anyOf")
  assert_eq(validate(Json::boolean(false), Json::null()).length(), 1)
  assert_eq(
    validate(
      Json::object({ "const": Json::boolean(true) }),
      Json::boolean(false),
    ).length(),
    1,
  )
}

///|
test "inferred schemas accept their own observations" {
  let values = [
    @json.parse("{\"x\":[1,null]}"),
    @json.parse("{\"x\":[],\"y\":true}"),
  ]
  let schema = infer(values)
  for value in values {
    assert_eq(validate(schema, value).length(), 0)
  }
}
