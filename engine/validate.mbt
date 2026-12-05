///|
/// An actionable finding with RFC 6901 pointers into data and schema.
#derive(Eq, ToJson)
pub(all) struct Issue {
  path : String
  schema_path : String
  code : String
  message : String
}

///|
fn add_issue(
  issues : Array[Issue],
  path : String,
  sp : String,
  code : String,
  message : String,
) -> Unit {
  if issues.length() < 200 {
    issues.push({ path, schema_path: sp, code, message, })
  }
}

///|
fn matches_type(value : Json, expected : String) -> Bool {
  let actual = kind(value)
  actual == expected || (expected == "number" && actual == "integer")
}

///|
/// Validate against MoonGate's documented JSON Schema subset.
/// Call schema_issues before invoking walk for user-supplied schemas.
pub fn validate(schema : Json, value : Json) -> Array[Issue] {
  let issues = schema_issues(schema)
  if !issues.is_empty() {
    return issues
  }
  walk(schema, value, "", "", issues, 0)
  issues
}

///|
fn walk(
  schema : Json,
  value : Json,
  path : String,
  sp : String,
  issues : Array[Issue],
  depth : Int32,
) -> Unit {
  if issues.length() >= 200 {
    return
  }
  if depth > 64 {
    add_issue(
      issues, path, sp, "depth_limit", "Maximum validation depth (64) exceeded",
    )
    return
  }
  match schema {
    True => return
    False => {
      add_issue(issues, path, sp, "false_schema", "This value is forbidden")
      return
    }
    _ => ()
  }
  if field(schema, "type") is Some(t) {
    let valid = match t {
      String(name) => matches_type(value, name)
      Array(types) => types.any(fn(t) { matches_type(value, str(t)) })
      _ => false
    }
    if !valid {
      add_issue(
        issues,
        path,
        pointer(sp, "type"),
        "type",
        "Expected " + t.stringify() + "; received " + kind(value),
      )
      return
    }
  }
  if field(schema, "const") is Some(expected) {
    if value != expected {
      add_issue(
        issues,
        path,
        pointer(sp, "const"),
        "const",
        "Value differs from required constant",
      )
    }
  }
  if field(schema, "enum") is Some(options) {
    if !arr(options).contains(value) {
      add_issue(
        issues,
        path,
        pointer(sp, "enum"),
        "enum",
        "Value is outside the allowed set",
      )
    }
  }
  if field(schema, "anyOf") is Some(options) {
    let accepted = arr(options).any(fn(option) {
      let trial : Array[Issue] = []
      walk(option, value, path, sp, trial, depth + 1)
      trial.is_empty()
    })
    if !accepted {
      add_issue(
        issues,
        path,
        pointer(sp, "anyOf"),
        "anyOf",
        "No alternative accepts this value",
      )
    }
  }
  match value {
    Object(data) => {
      let props = obj(get(schema, "properties"))
      for key in strings(get(schema, "required")) {
        if !data.contains(key) {
          add_issue(
            issues,
            pointer(path, key),
            pointer(sp, "required"),
            "required",
            "Missing required field: " + key,
          )
        }
      }
      for key in keys(data) {
        match props.get(key) {
          Some(child) =>
            walk(
              child,
              data[key],
              pointer(path, key),
              pointer(pointer(sp, "properties"), key),
              issues,
              depth + 1,
            )
          None =>
            match field(schema, "additionalProperties") {
              Some(False) =>
                add_issue(
                  issues,
                  pointer(path, key),
                  pointer(sp, "additionalProperties"),
                  "additionalProperties",
                  "Unexpected field: " + key,
                )
              Some(extra) =>
                walk(
                  extra,
                  data[key],
                  pointer(path, key),
                  pointer(sp, "additionalProperties"),
                  issues,
                  depth + 1,
                )
              None => ()
            }
        }
      }
    }
    Array(items) => {
      bound(
        schema,
        "minItems",
        items.length().to_double(),
        true,
        path,
        sp,
        issues,
      )
      bound(
        schema,
        "maxItems",
        items.length().to_double(),
        false,
        path,
        sp,
        issues,
      )
      if field(schema, "items") is Some(item_schema) {
        for i, item in items {
          walk(
            item_schema,
            item,
            pointer(path, i.to_string()),
            pointer(sp, "items"),
            issues,
            depth + 1,
          )
        }
      }
    }
    String(s) => {
      // Count Unicode scalar values rather than UTF-16 code units.
      let length = s.iter().count().to_double()
      bound(schema, "minLength", length, true, path, sp, issues)
      bound(schema, "maxLength", length, false, path, sp, issues)
    }
    Number(n, ..) => {
      bound(schema, "minimum", n, true, path, sp, issues)
      bound(schema, "maximum", n, false, path, sp, issues)
    }
    _ => ()
  }
}

///|
fn bound(
  schema : Json,
  key : String,
  actual : Double,
  lower : Bool,
  path : String,
  sp : String,
  issues : Array[Issue],
) -> Unit {
  if number(get(schema, key)) is Some(limit) {
    if (lower && actual < limit) || (!lower && actual > limit) {
      add_issue(
        issues,
        path,
        pointer(sp, key),
        key,
        "Constraint " + key + "=" + limit.to_string() + " failed",
      )
    }
  }
}
