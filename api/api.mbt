///|
/// Stable host ABI. All algorithms run in the imported MoonBit engine.
#export_name("execute")
pub fn execute(request : String) -> String {
  @engine.execute(request)
}
