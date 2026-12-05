///|
/// Compatibility is language inclusion: every value accepted by source must
/// remain accepted by target. Input mode uses old -> new; response mode reverses.
#derive(Eq, ToJson)
pub(all) struct Change {
  path : String
  severity : String
  code : String
  message : String
}

///|
fn change(
  out : Array[Change],
  path : String,
  severity : String,
  code : String,
  message : String,
) -> Unit {
  if out.length() < 200 {
    out.push({ path, severity, code, message, })
  }
}

///|
fn type_names(schema : Json) -> Array[String] {
  match get(schema, "type") {
    String(s) => [s]
    Array(a) => a.map(str)
    _ => ["null", "boolean", "integer", "number", "string", "object", "array"]
  }
}

///|
fn permits(schema : Json, name : String) -> Bool {
  let types = type_names(schema)
  types.contains(name) || (name == "integer" && types.contains("number"))
}

///|
fn universal(schema : Json) -> Bool {
  schema == Json::boolean(true) || schema == Json::object({})
}

///|
/// Conservative analysis for the supported structural subset. A review finding
/// means inclusion has not been established, never that the change is safe.
pub fn compare(
  old : Json,
  next : Json,
  response~ : Bool = false,
) -> Array[Change] {
  let out : Array[Change] = []
  if !schema_issues(old).is_empty() || !schema_issues(next).is_empty() {
    change(
      out, "", "review", "invalid_schema", "Both schemas must pass schema_issues before comparison",
    )
    return out
  }
  if response {
    subset(next, old, "", out, 0)
  } else {
    subset(old, next, "", out, 0)
  }
  out
}

///|
fn subset(
  source : Json,
  target : Json,
  path : String,
  out : Array[Change],
  depth : Int32,
) -> Unit {
  if source == target || universal(target) || source == Json::boolean(false) {
    return
  }
  if out.length() >= 200 {
    return
  }
  if depth > 64 {
    change(out, path, "review", "depth_limit", "Comparison depth exceeded")
    return
  }
  if target == Json::boolean(false) {
    change(
      out, path, "breaking", "forbidden", "Previously allowed values are now forbidden",
    )
    return
  }
  if field(source, "anyOf") is Some(_) || field(target, "anyOf") is Some(_) {
    change(
      out, path, "review", "union_changed", "Union changed; prove inclusion with representative fixtures",
    )
    return
  }
  // Finite source domains can be checked exactly using the validator.
  if field(source, "const") is Some(value) {
    if validate(source, value).is_empty() && !validate(target, value).is_empty() {
      change(
        out, path, "breaking", "const_rejected", "The previous constant is rejected by the new contract",
      )
    }
    return
  }
  if field(source, "enum") is Some(options) {
    for value in arr(options) {
      if validate(source, value).is_empty() &&
        !validate(target, value).is_empty() {
        change(
          out, path, "breaking", "enum_rejected", "A previously allowed enum value is rejected",
        )
      }
    }
    return
  }
  if field(target, "enum") is Some(_) || field(target, "const") is Some(_) {
    change(
      out, path, "breaking", "value_set_narrowed", "Allowed values were restricted to a finite set",
    )
  }
  for name in type_names(source) {
    if !permits(target, name) {
      change(
        out,
        path,
        "breaking",
        "type_narrowed",
        "Previously accepted type is no longer accepted: " + name,
      )
    }
  }
  if permits(source, "object") && permits(target, "object") {
    let a = obj(get(source, "properties"))
    let b = obj(get(target, "properties"))
    let required_a = strings(get(source, "required"))
    for name in strings(get(target, "required")) {
      if !required_a.contains(name) {
        change(
          out,
          pointer(path, name),
          "breaking",
          "required_added",
          "A previously optional field is now required",
        )
      }
    }
    let extras_a = field(source, "additionalProperties").unwrap_or(
      Json::boolean(true),
    )
    let extras_b = field(target, "additionalProperties").unwrap_or(
      Json::boolean(true),
    )
    let names : Map[String, Json] = Map([])
    for name in keys(a) {
      names[name] = Json::null()
    }
    for name in keys(b) {
      names[name] = Json::null()
    }
    for name in keys(names) {
      subset(
        a.get(name).unwrap_or(extras_a),
        b.get(name).unwrap_or(extras_b),
        pointer(path, name),
        out,
        depth + 1,
      )
    }
    // Covers arbitrary keys outside the finite properties dictionaries.
    subset(extras_a, extras_b, pointer(path, "*"), out, depth + 1)
  }
  if permits(source, "array") && permits(target, "array") {
    subset(
      field(source, "items").unwrap_or(Json::boolean(true)),
      field(target, "items").unwrap_or(Json::boolean(true)),
      pointer(path, "*"),
      out,
      depth + 1,
    )
    compare_bound(source, target, "minItems", true, path, out)
    compare_bound(source, target, "maxItems", false, path, out)
  }
  if permits(source, "string") && permits(target, "string") {
    compare_bound(source, target, "minLength", true, path, out)
    compare_bound(source, target, "maxLength", false, path, out)
  }
  if (permits(source, "number") || permits(source, "integer")) &&
    (permits(target, "number") || permits(target, "integer")) {
    compare_bound(source, target, "minimum", true, path, out)
    compare_bound(source, target, "maximum", false, path, out)
  }
}

///|
fn compare_bound(
  source : Json,
  target : Json,
  key : String,
  lower : Bool,
  path : String,
  out : Array[Change],
) -> Unit {
  if number(get(target, key)) is Some(next) {
    let narrowed = match number(get(source, key)) {
      Some(old) => if lower { next > old } else { next < old }
      None => true
    }
    if narrowed {
      change(
        out,
        path,
        "breaking",
        "bound_tightened",
        "Constraint was tightened: " + key,
      )
    }
  }
}
