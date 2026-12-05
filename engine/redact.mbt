///|
/// Redaction is explicit field-name matching, not automatic PII detection.
#derive(ToJson)
pub(all) struct Redaction {
  value : Json
  paths : Array[String]
}

///|
pub fn default_sensitive_keys() -> Array[String] {
  [
    "password", "passwd", "secret", "token", "access_token", "refresh_token", "authorization",
    "api_key", "apikey", "email", "phone",
  ]
}

///|
/// Replace the entire value of case-insensitively matched object keys. Paths
/// are audited, values are never included in the audit. The input is not mutated.
pub fn redact(value : Json, sensitive_keys : Array[String]) -> Redaction {
  let names = sensitive_keys.map(fn(name) { name.to_lower() })
  let paths : Array[String] = []
  let cleaned = redact_walk(value, names, "", paths)
  { value: cleaned, paths, }
}

///|
fn redact_walk(
  value : Json,
  names : Array[String],
  path : String,
  paths : Array[String],
) -> Json {
  match value {
    Object(data) => {
      let result : Map[String, Json] = Map([])
      for key in keys(data) {
        let at = pointer(path, key)
        if names.contains(key.to_lower()) {
          result[key] = Json::string("[REDACTED]")
          paths.push(at)
        } else {
          result[key] = redact_walk(data[key], names, at, paths)
        }
      }
      Json::object(result)
    }
    Array(items) =>
      Json::array(
        items.mapi(fn(i, item) {
          redact_walk(item, names, pointer(path, i.to_string()), paths)
        }),
      )
    _ => value
  }
}
