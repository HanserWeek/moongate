///|
/// Refuse unsupported or malformed schemas instead of silently passing data.
pub fn schema_issues(schema : Json) -> Array[Issue] {
  let result : Array[Issue] = []
  lint_schema(schema, "", result, 0)
  result
}

///|
fn lint_schema(
  schema : Json,
  sp : String,
  issues : Array[Issue],
  depth : Int32,
) -> Unit {
  if depth > 64 {
    add_issue(
      issues, "", sp, "invalid_schema", "Schema exceeds depth limit (64)",
    )
    return
  }
  match schema {
    True | False => return
    Object(_) => ()
    _ => {
      add_issue(
        issues, "", sp, "invalid_schema", "Schema must be an object or boolean",
      )
      return
    }
  }
  let annotations = [
    "$schema", "$id", "title", "description", "default", "examples", "$comment",
    "deprecated", "readOnly", "writeOnly",
  ]
  let keywords = [
    "type", "properties", "required", "additionalProperties", "items", "minItems",
    "maxItems", "minLength", "maxLength", "minimum", "maximum", "enum", "const",
    "anyOf",
  ]
  for key in keys(obj(schema)) {
    let value = get(schema, key)
    let at = pointer(sp, key)
    if annotations.contains(key) {
      continue
    }
    if !keywords.contains(key) {
      add_issue(
        issues,
        "",
        at,
        "unsupported_keyword",
        "Unsupported schema keyword: " + key,
      )
      continue
    }
    match key {
      "type" => {
        let names = match value {
          String(s) => [s]
          Array(_) => strings(value)
          _ => []
        }
        let allowed = [
          "null", "boolean", "object", "array", "number", "integer", "string",
        ]
        let mut valid = !names.is_empty() &&
          names.all(fn(name) { allowed.contains(name) })
        if value is Array(a) {
          for item in a {
            if !(item is String(_)) {
              valid = false
            }
          }
          for i = 0; i < names.length(); i = i + 1 {
            for j = i + 1; j < names.length(); j = j + 1 {
              if names[i] == names[j] {
                valid = false
              }
            }
          }
        }
        if !valid {
          add_issue(
            issues, "", at, "invalid_schema", "type must contain unique, recognized type names",
          )
        }
      }
      "properties" =>
        match value {
          Object(props) =>
            for name in keys(props) {
              lint_schema(props[name], pointer(at, name), issues, depth + 1)
            }
          _ =>
            add_issue(
              issues, "", at, "invalid_schema", "properties must be an object",
            )
        }
      "required" =>
        match value {
          Array(a) => {
            let seen : Map[String, Bool] = Map([])
            for v in a {
              match v {
                String(s) => {
                  if seen.contains(s) {
                    add_issue(
                      issues, "", at, "invalid_schema", "required contains a duplicate name",
                    )
                  }
                  seen[s] = true
                }
                _ =>
                  add_issue(
                    issues, "", at, "invalid_schema", "required must contain strings",
                  )
              }
            }
          }
          _ =>
            add_issue(
              issues, "", at, "invalid_schema", "required must be an array",
            )
        }
      "items" | "additionalProperties" =>
        lint_schema(value, at, issues, depth + 1)
      "anyOf" =>
        match value {
          Array(options) => {
            if options.is_empty() {
              add_issue(
                issues, "", at, "invalid_schema", "anyOf must not be empty",
              )
            }
            for i, option in options {
              lint_schema(option, pointer(at, i.to_string()), issues, depth + 1)
            }
          }
          _ =>
            add_issue(
              issues, "", at, "invalid_schema", "anyOf must be an array",
            )
        }
      "enum" =>
        match value {
          Array(options) => {
            if options.is_empty() {
              add_issue(
                issues, "", at, "invalid_schema", "enum must not be empty",
              )
            }
            for i = 0; i < options.length(); i = i + 1 {
              for j = i + 1; j < options.length(); j = j + 1 {
                if options[i] == options[j] {
                  add_issue(
                    issues, "", at, "invalid_schema", "enum values must be unique",
                  )
                }
              }
            }
          }
          _ =>
            add_issue(issues, "", at, "invalid_schema", "enum must be an array")
        }
      "minimum" | "maximum" =>
        if number(value) is None {
          add_issue(
            issues, "", at, "invalid_schema", "Numeric bound must be a number",
          )
        }
      "minLength" | "maxLength" | "minItems" | "maxItems" => {
        let valid = match number(value) {
          Some(n) => n >= 0 && n == n.floor()
          None => false
        }
        if !valid {
          add_issue(
            issues, "", at, "invalid_schema", "Length bound must be a non-negative integer",
          )
        }
      }
      _ => ()
    }
  }
}
