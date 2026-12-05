///|
/// Infer a conservative structural contract from independent JSON observations.
/// An absent field becomes optional. Json::null() is a value, never an absent field.
pub fn infer(samples : Array[Json]) -> Json {
  if samples.is_empty() {
    return Json::object({})
  }
  let groups : Map[String, Array[Json]] = Map([])
  for sample in samples {
    let name = kind(sample)
    match groups.get(name) {
      Some(group) => group.push(sample)
      None => groups[name] = [sample]
    }
  }
  // Integers are a subset of numbers: do not emit redundant alternatives.
  if groups.contains("number") {
    if groups.get("integer") is Some(ints) {
      for value in ints {
        groups["number"].push(value)
      }
      groups.remove("integer") |> ignore
    }
  }
  let names = groups.keys().to_array()
  names.sort()
  let variants : Array[Json] = []
  for name in names {
    let values = groups[name]
    let schema = match name {
      "object" => {
        let observations : Map[String, Array[Json]] = Map([])
        for value in values {
          let m = obj(value)
          for key in keys(m) {
            match observations.get(key) {
              Some(found) => found.push(m[key])
              None => observations[key] = [m[key]]
            }
          }
        }
        let properties : Map[String, Json] = Map([])
        let required : Array[String] = []
        let property_names = observations.keys().to_array()
        property_names.sort()
        for key in property_names {
          let seen = observations[key]
          properties[key] = infer(seen)
          if seen.length() == values.length() {
            required.push(key)
          }
        }
        Json::object({
          "type": Json::string("object"),
          "properties": Json::object(properties),
          "required": json_strings(required),
          "additionalProperties": Json::boolean(false),
        })
      }
      "array" => {
        let items : Array[Json] = []
        for value in values {
          for item in arr(value) {
            items.push(item)
          }
        }
        Json::object({ "type": Json::string("array"), "items": infer(items) })
      }
      _ => typed(name)
    }
    variants.push(schema)
  }
  if variants.length() == 1 {
    variants[0]
  } else {
    Json::object({ "anyOf": Json::array(variants) })
  }
}
