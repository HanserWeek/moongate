///|
/// A concrete counterexample is evidence, unlike a conservative static finding.
/// Every returned sample is checked against both contracts before publication.
#derive(ToJson)
pub(all) struct Witness {
  value : Json
  rejected_by : Array[Issue]
}

///|
pub fn witnesses(
  old : Json,
  next : Json,
  response~ : Bool = false,
) -> Array[Witness] {
  let source = if response { next } else { old }
  let target = if response { old } else { next }
  let result : Array[Witness] = []
  if !schema_issues(source).is_empty() || !schema_issues(target).is_empty() {
    return result
  }
  let seen : Array[Json] = []
  for value in candidate_values(source, 0) {
    if result.length() >= 5 {
      break
    }
    if seen.contains(value) {
      continue
    }
    seen.push(value)
    if validate(source, value).is_empty() {
      let rejected_by = validate(target, value)
      if !rejected_by.is_empty() {
        result.push({ value, rejected_by, })
      }
    }
  }
  result
}

///|
fn first_valid(schema : Json, values : Array[Json]) -> Json? {
  for value in values {
    if validate(schema, value).is_empty() {
      return Some(value)
    }
  }
  None
}

///|
fn candidate_values(schema : Json, depth : Int32) -> Array[Json] {
  if depth > 8 || schema == Json::boolean(false) {
    return []
  }
  if field(schema, "const") is Some(v) {
    return [v]
  }
  if field(schema, "enum") is Some(values) {
    let candidates : Array[Json] = []
    for v in arr(values) {
      if candidates.length() < 32 {
        candidates.push(v)
      }
    }
    return candidates
  }
  let result : Array[Json] = [
    Json::null(),
    Json::boolean(true),
    Json::boolean(false),
  ]
  for n in [0.0, 1.0, -1.0, 2.0, 10.0, 100.0, 0.5] {
    result.push(Json::number(n))
  }
  for key in ["minimum", "maximum"] {
    if number(get(schema, key)) is Some(n) {
      for delta in [0.0, -1.0, 1.0] {
        result.push(Json::number(n + delta))
      }
      result.push(Json::number(n.ceil()))
      result.push(Json::number(n.floor()))
    }
  }
  for s in ["", "x", "moon"] {
    result.push(Json::string(s))
  }
  if number(get(schema, "minLength")) is Some(n) {
    if n >= 0 && n <= 64 {
      let mut s = ""
      for i = 0; i < n.to_int(); i = i + 1 {
        s = s + "x"
      }
      result.push(Json::string(s))
    }
  }
  if field(schema, "anyOf") is Some(options) {
    for option in arr(options) {
      for value in candidate_values(option, depth + 1) {
        if result.length() < 128 {
          result.push(value)
        }
      }
    }
  }
  if permits(schema, "object") {
    let props = obj(get(schema, "properties"))
    let names = keys(props)
    let required = strings(get(schema, "required"))
    let base : Map[String, Json] = Map([])
    let full : Map[String, Json] = Map([])
    for name in names {
      if first_valid(props[name], candidate_values(props[name], depth + 1))
        is Some(value) {
        full[name] = value
        if required.contains(name) {
          base[name] = value
        }
      }
    }
    let extras = field(schema, "additionalProperties").unwrap_or(
      Json::boolean(true),
    )
    for name in required {
      if !base.contains(name) && !props.contains(name) {
        if first_valid(extras, candidate_values(extras, depth + 1))
          is Some(value) {
          base[name] = value
          full[name] = value
        }
      }
    }
    result.push(Json::object(base))
    result.push(Json::object(full))
    for name in names {
      if result.length() >= 128 {
        break
      }
      for candidate in candidate_values(props[name], depth + 1) {
        if result.length() >= 128 {
          break
        }
        let variant : Map[String, Json] = Map([])
        for k in keys(full) {
          variant[k] = full[k]
        }
        variant[name] = candidate
        result.push(Json::object(variant))
      }
    }
    let with_extra : Map[String, Json] = Map([])
    for k in keys(base) {
      with_extra[k] = base[k]
    }
    let mut extra_name = "extra"
    while props.contains(extra_name) || base.contains(extra_name) {
      extra_name = extra_name + "_"
    }
    with_extra[extra_name] = Json::number(0)
    result.push(Json::object(with_extra))
  }
  if permits(schema, "array") {
    result.push(Json::array([]))
    let item_schema = field(schema, "items").unwrap_or(Json::boolean(true))
    let items = candidate_values(item_schema, depth + 1)
    let length = match number(get(schema, "minItems")) {
      Some(n) => if n >= 1 && n <= 8 { n.to_int() } else { 1 }
      None => 1
    }
    for item in items {
      if result.length() >= 128 {
        break
      }
      let values : Array[Json] = []
      for i = 0; i < length; i = i + 1 {
        values.push(item)
      }
      result.push(Json::array(values))
    }
  }
  result
}
