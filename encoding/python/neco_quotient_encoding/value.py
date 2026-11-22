from dataclasses import dataclass


@dataclass(frozen=True)
class JsonNull:
    pass


@dataclass(frozen=True)
class JsonBool:
    value: bool


@dataclass(frozen=True)
class JsonNumber:
    notation: str


@dataclass(frozen=True)
class JsonString:
    value: str


@dataclass(frozen=True)
class JsonArray:
    items: tuple["JsonValue", ...]


@dataclass(frozen=True)
class JsonObject:
    fields: tuple[tuple[str, "JsonValue"], ...]


type JsonValue = JsonNull | JsonBool | JsonNumber | JsonString | JsonArray | JsonObject
