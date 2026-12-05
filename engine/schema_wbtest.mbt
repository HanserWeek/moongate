///|
test "unknown keywords and refs cannot silently succeed" {
  let s = @json.parse("{\"type\":\"string\",\"pattern\":\"^x\",\"$ref\":\"x\"}")
  let issues = validate(s, Json::string("anything"))
  assert_eq(issues.length(), 2)
  assert_eq(issues[0].code, "unsupported_keyword")
}

///|
test "malformed keyword values fail before validation" {
  let invalid = [
    "{\"type\":[\"string\",1]}", "{\"type\":[\"null\",\"null\"]}", "{\"required\":[\"x\",\"x\"]}",
    "{\"enum\":[1,1]}", "{\"minLength\":-1}", "{\"anyOf\":[]}", "{\"properties\":{\"x\":0}}",
  ]
  for source in invalid {
    assert_true(!schema_issues(@json.parse(source)).is_empty())
  }
}

///|
test "type arrays implement nullable fields" {
  let s = @json.parse("{\"type\":[\"string\",\"null\"]}")
  assert_eq(validate(s, Json::null()).length(), 0)
  assert_eq(validate(s, Json::boolean(true)).length(), 1)
}
