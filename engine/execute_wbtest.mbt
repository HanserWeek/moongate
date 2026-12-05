///|
test "boundary rejects malformed JSON, duplicate keys and missing inputs" {
  assert_eq(
    get(get(@json.parse(execute("{")), "error"), "code"),
    Json::string("invalid_json"),
  )
  assert_eq(
    get(
      get(@json.parse(execute("{\"op\":\"infer\",\"op\":\"redact\"}")), "error"),
      "code",
    ),
    Json::string("invalid_json"),
  )
  for
    source in [
      "null", "{}", "{\"op\":\"validate\",\"schema\":true}", "{\"op\":\"infer\",\"samples\":[]}",
    ] {
    assert_eq(get(@json.parse(execute(source)), "ok"), Json::boolean(false))
  }
}

///|
test "null is a supplied value and not confused with missing" {
  let report = @json.parse(
    execute(
      "{\"op\":\"validate\",\"schema\":{\"type\":\"null\"},\"value\":null}",
    ),
  )
  assert_eq(get(report, "valid"), Json::boolean(true))
}

///|
test "compare response mode and review tri-state survive serialization" {
  let report = @json.parse(
    execute(
      "{\"op\":\"compare\",\"old\":{\"anyOf\":[{\"type\":\"string\"}]},\"next\":{\"type\":\"string\"}}",
    ),
  )
  assert_eq(get(report, "compatible"), Json::null())
  assert_eq(get(report, "verdict"), Json::string("review"))
}
