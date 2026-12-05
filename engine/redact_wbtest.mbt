///|
test "redaction traverses arrays, ignores case and does not mutate input" {
  let input = @json.parse(
    "{\"users\":[{\"Email\":\"demo@example.test\",\"id\":1}],\"token\":{\"nested\":\"secret\"}}",
  )
  let original = input.stringify()
  let result = redact(input, default_sensitive_keys())
  assert_eq(result.paths, ["/token", "/users/0/Email"])
  assert_eq(input.stringify(), original)
  assert_eq(get(result.value, "token"), Json::string("[REDACTED]"))
  assert_true(!result.value.stringify().contains("example.test"))
}

///|
test "custom sensitive names and escaped audit paths" {
  let input = @json.parse("{\"a/b\":null,\"other\":\"keep\"}")
  let result = redact(input, ["a/b"])
  assert_eq(result.paths, ["/a~1b"])
  assert_eq(get(result.value, "other"), Json::string("keep"))
}
