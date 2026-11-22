pub type JsonValue {
  JsonNull
  JsonBool(Bool)
  JsonString(String)
  JsonNumber(notation: String)
  JsonArray(List(JsonValue))
  JsonObject(List(#(String, JsonValue)))
}
