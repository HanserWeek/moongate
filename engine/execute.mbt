///|
fn error_result(code : String, message : String) -> Json {
  Json::object({
    "ok": Json::boolean(false),
    "error": Json::object({
      "code": Json::string(code),
      "message": Json::string(message),
    }),
  })
}

///|
fn need(request : Json, key : String) -> Bool {
  match request {
    Object(data) => data.contains(key)
    _ => false
  }
}

///|
/// String-in/string-out boundary for browsers, Node and other hosts.
/// No network, filesystem, clock, or JavaScript callbacks are used in the engine.
pub fn execute(request_text : String) -> String {
  if request_text.length() > 1048576 {
    return error_result("input_limit", "Request exceeds 1 Mi UTF-16 code units").stringify()
  }
  let request = @json.parse(
    request_text,
    max_nesting_depth=96,
    reject_duplicate_keys=true,
  ) catch {
    err => return error_result("invalid_json", err.to_string()).stringify()
  }
  dispatch(request).stringify()
}

///|
fn dispatch(request : Json) -> Json {
  if !(request is Object(_)) {
    return error_result("invalid_request", "Request must be an object")
  }
  match str(get(request, "op")) {
    "infer" =>
      match get(request, "samples") {
        Array(samples) => {
          if samples.is_empty() || samples.length() > 1000 {
            return error_result(
              "invalid_request", "samples must contain 1 to 1000 observations",
            )
          }
          let schema = infer(samples)
          Json::object({
            "ok": Json::boolean(true),
            "schema": schema,
            "sample_count": Json::number(samples.length().to_double()),
          })
        }
        _ =>
          error_result(
            "invalid_request", "samples must be an array of observations",
          )
      }
    "validate" => {
      if !need(request, "schema") || !need(request, "value") {
        return error_result("invalid_request", "schema and value are required")
      }
      let schema = get(request, "schema")
      let lint = schema_issues(schema)
      if !lint.is_empty() {
        return Json::object({
          "ok": Json::boolean(false),
          "error": Json::object({
            "code": Json::string("invalid_schema"),
            "message": Json::string("Schema is malformed or unsupported"),
          }),
          "issues": @json.to_json(lint),
        })
      }
      let issues = validate(schema, get(request, "value"))
      Json::object({
        "ok": Json::boolean(true),
        "valid": Json::boolean(issues.is_empty()),
        "issues": @json.to_json(issues),
        "limit_reached": Json::boolean(issues.length() >= 200),
      })
    }
    "compare" => {
      if !need(request, "old") || !need(request, "next") {
        return error_result(
          "invalid_request", "old and next schemas are required",
        )
      }
      let mode = field(request, "mode").unwrap_or(Json::string("input"))
      if mode != Json::string("input") && mode != Json::string("response") {
        return error_result("invalid_request", "mode must be input or response")
      }
      let old = get(request, "old")
      let next = get(request, "next")
      let lint_old = schema_issues(old)
      let lint_next = schema_issues(next)
      if !lint_old.is_empty() || !lint_next.is_empty() {
        return Json::object({
          "ok": Json::boolean(false),
          "error": Json::object({
            "code": Json::string("invalid_schema"),
            "message": Json::string(
              "Both contracts must use the supported subset",
            ),
          }),
          "old_issues": @json.to_json(lint_old),
          "next_issues": @json.to_json(lint_next),
        })
      }
      let changes = compare(
        old,
        next,
        response=mode == Json::string("response"),
      )
      let evidence = witnesses(
        old,
        next,
        response=mode == Json::string("response"),
      )
      let broken = !evidence.is_empty() ||
        changes.any(fn(c) { c.severity == "breaking" })
      let review = changes.any(fn(c) { c.severity == "review" })
      let verdict = if broken {
        "breaking"
      } else if review {
        "review"
      } else {
        "compatible"
      }
      Json::object({
        "ok": Json::boolean(true),
        "mode": mode,
        "verdict": Json::string(verdict),
        "compatible": if broken {
          Json::boolean(false)
        } else if review {
          Json::null()
        } else {
          Json::boolean(true)
        },
        "changes": @json.to_json(changes),
        "witnesses": @json.to_json(evidence),
        "limit_reached": Json::boolean(changes.length() >= 200),
      })
    }
    "redact" => {
      if !need(request, "value") {
        return error_result("invalid_request", "value is required")
      }
      let names = match field(request, "keys") {
        None => default_sensitive_keys()
        Some(Array(a)) => {
          if a.any(fn(v) { !(v is String(_)) }) {
            return error_result("invalid_request", "keys must contain strings")
          }
          a.map(str)
        }
        _ => return error_result("invalid_request", "keys must be an array")
      }
      let result = redact(get(request, "value"), names)
      Json::object({
        "ok": Json::boolean(true),
        "value": result.value,
        "paths": json_strings(result.paths),
        "redacted_count": Json::number(result.paths.length().to_double()),
      })
    }
    _ =>
      error_result(
        "invalid_request", "op must be infer, validate, compare or redact",
      )
  }
}
