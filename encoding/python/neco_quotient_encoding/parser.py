import re

from .value import (
    JsonArray,
    JsonBool,
    JsonNull,
    JsonNumber,
    JsonObject,
    JsonString,
    JsonValue,
)

MAX_DEPTH = 128

_WHITESPACE = " \t\n\r"
_HEX_DIGITS = frozenset("0123456789abcdefABCDEF")
_NUMBER = re.compile(r"-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?")
_PLAIN = re.compile(r'[^"\\\x00-\x1f]*')
_SIMPLE_ESCAPES = {
    '"': '"',
    "\\": "\\",
    "/": "/",
    "b": "\b",
    "f": "\f",
    "n": "\n",
    "r": "\r",
    "t": "\t",
}


class ParseError(Exception):
    pass


def parse(data: bytes) -> JsonValue:
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError as error:
        raise ParseError(f"invalid UTF-8 at byte {error.start}") from error
    parser = _Parser(text)
    value = parser.value()
    parser.skip_whitespace()
    if parser.position < len(text):
        raise ParseError(f"trailing content at {parser.position}")
    return value


class _Parser:
    def __init__(self, text: str) -> None:
        self.text = text
        self.position = 0
        self.depth = 0

    def skip_whitespace(self) -> None:
        text = self.text
        position = self.position
        while position < len(text) and text[position] in _WHITESPACE:
            position += 1
        self.position = position

    def peek(self) -> str:
        if self.position < len(self.text):
            return self.text[self.position]
        return ""

    def fail(self, message: str) -> ParseError:
        return ParseError(f"{message} at {self.position}")

    def expect(self, expected: str) -> None:
        if self.peek() != expected:
            raise self.fail(f"expected {expected!r}")
        self.position += 1

    def literal(self, word: str) -> None:
        if not self.text.startswith(word, self.position):
            raise self.fail(f"invalid literal, expected {word!r}")
        self.position += len(word)

    def value(self) -> JsonValue:
        self.skip_whitespace()
        head = self.peek()
        if head == "n":
            self.literal("null")
            return JsonNull()
        if head == "t":
            self.literal("true")
            return JsonBool(True)
        if head == "f":
            self.literal("false")
            return JsonBool(False)
        if head == '"':
            return JsonString(self.string())
        if head == "[":
            return self.array()
        if head == "{":
            return self.object()
        if head == "-" or "0" <= head <= "9":
            return self.number()
        if head == "":
            raise self.fail("unexpected end")
        raise self.fail(f"unexpected character {head!r}")

    def number(self) -> JsonValue:
        matched = _NUMBER.match(self.text, self.position)
        if matched is None:
            raise self.fail("invalid number")
        self.position = matched.end()
        return JsonNumber(matched.group())

    def hex4(self) -> int:
        digits = self.text[self.position : self.position + 4]
        if len(digits) != 4 or not all(digit in _HEX_DIGITS for digit in digits):
            raise self.fail("invalid unicode escape")
        self.position += 4
        return int(digits, 16)

    def escape(self) -> str:
        head = self.peek()
        if head == "":
            raise self.fail("unexpected end")
        self.position += 1
        simple = _SIMPLE_ESCAPES.get(head)
        if simple is not None:
            return simple
        if head != "u":
            raise self.fail("invalid escape")
        high = self.hex4()
        if 0xD800 <= high <= 0xDBFF:
            if not self.text.startswith("\\u", self.position):
                raise self.fail("unpaired surrogate escape")
            self.position += 2
            low = self.hex4()
            if not 0xDC00 <= low <= 0xDFFF:
                raise self.fail("unpaired surrogate escape")
            return chr((high - 0xD800) * 0x400 + (low - 0xDC00) + 0x10000)
        if 0xDC00 <= high <= 0xDFFF:
            raise self.fail("unpaired surrogate escape")
        return chr(high)

    def string(self) -> str:
        self.expect('"')
        parts: list[str] = []
        while True:
            matched = _PLAIN.match(self.text, self.position)
            if matched is not None:
                parts.append(matched.group())
                self.position = matched.end()
            head = self.peek()
            if head == '"':
                self.position += 1
                return "".join(parts)
            if head == "\\":
                self.position += 1
                parts.append(self.escape())
            elif head == "":
                raise self.fail("unexpected end")
            else:
                raise self.fail("control character in string")

    def enter(self) -> None:
        self.depth += 1
        if self.depth > MAX_DEPTH:
            raise self.fail("nesting too deep")

    def array(self) -> JsonValue:
        self.expect("[")
        self.enter()
        self.skip_whitespace()
        items: list[JsonValue] = []
        if self.peek() == "]":
            self.position += 1
            self.depth -= 1
            return JsonArray(())
        while True:
            items.append(self.value())
            self.skip_whitespace()
            head = self.peek()
            if head == ",":
                self.position += 1
            elif head == "]":
                self.position += 1
                self.depth -= 1
                return JsonArray(tuple(items))
            elif head == "":
                raise self.fail("unexpected end")
            else:
                raise self.fail(f"unexpected character {head!r}")

    def object(self) -> JsonValue:
        self.expect("{")
        self.enter()
        self.skip_whitespace()
        fields: list[tuple[str, JsonValue]] = []
        if self.peek() == "}":
            self.position += 1
            self.depth -= 1
            return JsonObject(())
        while True:
            self.skip_whitespace()
            head = self.peek()
            if head == "":
                raise self.fail("unexpected end")
            if head != '"':
                raise self.fail(f"unexpected character {head!r}")
            key = self.string()
            self.skip_whitespace()
            self.expect(":")
            fields.append((key, self.value()))
            self.skip_whitespace()
            head = self.peek()
            if head == ",":
                self.position += 1
            elif head == "}":
                self.position += 1
                self.depth -= 1
                return JsonObject(tuple(fields))
            elif head == "":
                raise self.fail("unexpected end")
            else:
                raise self.fail(f"unexpected character {head!r}")
