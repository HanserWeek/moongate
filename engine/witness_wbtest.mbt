///|
test "witnesses are verified against both contracts" {
  let old = @json.parse(
    "{\"type\":\"object\",\"properties\":{\"role\":{\"enum\":[\"reader\",\"editor\"]}},\"required\":[\"role\"],\"additionalProperties\":false}",
  )
  let next = @json.parse(
    "{\"type\":\"object\",\"properties\":{\"role\":{\"enum\":[\"reader\"]}},\"required\":[\"role\"],\"additionalProperties\":false}",
  )
  let evidence = witnesses(old, next)
  assert_true(!evidence.is_empty())
  for sample in evidence {
    assert_eq(validate(old, sample.value).length(), 0)
    assert_true(!validate(next, sample.value).is_empty())
  }
}

///|
test "response witness direction is reversed" {
  let old = typed("integer")
  let next = typed("number")
  assert_eq(witnesses(old, next).length(), 0)
  assert_true(!witnesses(old, next, response=true).is_empty())
}

///|
test "absence of a witness is never a compatibility proof" {
  let old = @json.parse("{\"type\":\"string\",\"minLength\":1000}")
  let next = @json.parse("{\"type\":\"string\",\"minLength\":2000}")
  assert_eq(witnesses(old, next).length(), 0)
  assert_true(!compare(old, next).is_empty())
}
