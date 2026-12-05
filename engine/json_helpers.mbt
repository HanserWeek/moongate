///|
/// JSON utilities shared by the inference, validation and compatibility engines.
fn field(value : Json, key : String) -> Json? {
  match value {
    Object(obj) => obj.get(key)
    _ => None
  }
}

///|
fn obj(value : Json) -> Map[String, Json] {
  match value {
    Object(m) => m
    _ => {}
  }
}

///|
fn arr(value : Json) -> Array[Json] {
  match value {
    Array(a) => a
    _ => []
  }
}

///|
fn str(value : Json) -> String {
  match value {
    String(s) => s
    _ => ""
  }
}

///|
fn number(value : Json) -> Double? {
  match value {
    Number(n, ..) => Some(n)
    _ => None
  }
}

///|
fn get(value : Json, key : String) -> Json {
  field(value, key).unwrap_or(Json::null())
}

///|
fn keys(value : Map[String, Json]) -> Array[String] {
  let result = value.keys().to_array()
  result.sort()
  result
}

///|
fn strings(value : Json) -> Array[String] {
  arr(value).map(str)
}

///|
fn pointer(path : String, key : String) -> String {
  path + "/" + key.replace_all(old="~", new="~0").replace_all(old="/", new="~1")
}

///|
fn kind(value : Json) -> String {
  match value {
    Null => "null"
    True | False => "boolean"
    Number(n, ..) => if n.floor() == n { "integer" } else { "number" }
    String(_) => "string"
    Array(_) => "array"
    Object(_) => "object"
  }
}

///|
fn typed(name : String) -> Json {
  Json::object({ "type": Json::string(name) })
}

///|
fn json_strings(values : Array[String]) -> Json {
  Json::array(values.map(fn(s) { Json::string(s) }))
}
