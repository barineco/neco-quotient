package neco.quotient.encoding;

import java.util.ArrayList;
import java.util.List;

final class JsonParser {

    static final class ParseException extends RuntimeException {
        private static final long serialVersionUID = 1L;

        ParseException(String message) {
            super(message, null, false, false);
        }
    }

    private final String text;
    private int position;
    private int depth;

    private static final int MAX_DEPTH = 128;

    private void enter() {
        depth++;
        if (depth > MAX_DEPTH) {
            throw error("nesting too deep");
        }
    }

    private JsonParser(String text) {
        this.text = text;
    }

    static JsonValue parse(String text) {
        JsonParser parser = new JsonParser(text);
        JsonValue value = parser.value();
        parser.skipWhitespace();
        if (parser.position != text.length()) {
            throw parser.error("trailing characters");
        }
        return value;
    }

    private JsonValue value() {
        skipWhitespace();
        if (position >= text.length()) {
            throw error("unexpected end of input");
        }
        char c = text.charAt(position);
        if (c == '{') {
            enter();
            JsonValue value = object();
            depth--;
            return value;
        }
        if (c == '[') {
            enter();
            JsonValue value = array();
            depth--;
            return value;
        }
        if (c == '"') {
            return new JsonValue.Text(string());
        }
        if (c == '-' || (c >= '0' && c <= '9')) {
            return number();
        }
        if (text.startsWith("true", position)) {
            position += 4;
            return new JsonValue.Bool(true);
        }
        if (text.startsWith("false", position)) {
            position += 5;
            return new JsonValue.Bool(false);
        }
        if (text.startsWith("null", position)) {
            position += 4;
            return new JsonValue.Null();
        }
        throw error("unexpected character");
    }

    private JsonValue object() {
        List<JsonValue.Field> fields = new ArrayList<>();
        position++;
        skipWhitespace();
        if (peek() == '}') {
            position++;
            return new JsonValue.Obj(fields);
        }
        while (true) {
            skipWhitespace();
            if (peek() != '"') {
                throw error("object key expected");
            }
            String key = string();
            skipWhitespace();
            expect(':');
            fields.add(new JsonValue.Field(key, value()));
            skipWhitespace();
            char c = next();
            if (c == '}') {
                return new JsonValue.Obj(fields);
            }
            if (c != ',') {
                throw error("',' or '}' expected");
            }
        }
    }

    private JsonValue array() {
        List<JsonValue> items = new ArrayList<>();
        position++;
        skipWhitespace();
        if (peek() == ']') {
            position++;
            return new JsonValue.Arr(items);
        }
        while (true) {
            items.add(value());
            skipWhitespace();
            char c = next();
            if (c == ']') {
                return new JsonValue.Arr(items);
            }
            if (c != ',') {
                throw error("',' or ']' expected");
            }
        }
    }

    private JsonValue number() {
        int start = position;
        if (peekOrNul() == '-') {
            position++;
        }
        if (peekOrNul() == '0') {
            position++;
        } else if (peekOrNul() >= '1' && peekOrNul() <= '9') {
            digits();
        } else {
            throw error("digit expected");
        }
        if (peekOrNul() == '.') {
            position++;
            if (!isDigit(peekOrNul())) {
                throw error("digit expected after '.'");
            }
            digits();
        }
        if (peekOrNul() == 'e' || peekOrNul() == 'E') {
            position++;
            if (peekOrNul() == '+' || peekOrNul() == '-') {
                position++;
            }
            if (!isDigit(peekOrNul())) {
                throw error("digit expected in exponent");
            }
            digits();
        }
        return new JsonValue.Number(text.substring(start, position));
    }

    private void digits() {
        while (isDigit(peekOrNul())) {
            position++;
        }
    }

    private static boolean isDigit(char c) {
        return c >= '0' && c <= '9';
    }

    private String string() {
        expect('"');
        StringBuilder out = new StringBuilder();
        while (true) {
            char c = next();
            if (c == '"') {
                return out.toString();
            }
            if (c < 0x20) {
                throw error("control character in string");
            }
            if (c != '\\') {
                out.append(c);
                continue;
            }
            char escape = next();
            switch (escape) {
                case '"' -> out.append('"');
                case '\\' -> out.append('\\');
                case '/' -> out.append('/');
                case 'b' -> out.append('\b');
                case 'f' -> out.append('\f');
                case 'n' -> out.append('\n');
                case 'r' -> out.append('\r');
                case 't' -> out.append('\t');
                case 'u' -> unicodeEscape(out);
                default -> throw error("invalid escape");
            }
        }
    }

    private void unicodeEscape(StringBuilder out) {
        int unit = hex4();
        if (unit >= 0xDC00 && unit <= 0xDFFF) {
            throw error("unpaired low surrogate escape");
        }
        if (unit >= 0xD800 && unit <= 0xDBFF) {
            if (!text.startsWith("\\u", position)) {
                throw error("unpaired high surrogate escape");
            }
            position += 2;
            int low = hex4();
            if (low < 0xDC00 || low > 0xDFFF) {
                throw error("unpaired high surrogate escape");
            }
            out.append((char) unit).append((char) low);
            return;
        }
        out.append((char) unit);
    }

    private int hex4() {
        if (position + 4 > text.length()) {
            throw error("truncated unicode escape");
        }
        int value = 0;
        for (int i = 0; i < 4; i++) {
            char c = text.charAt(position + i);
            int digit;
            if (c >= '0' && c <= '9') {
                digit = c - '0';
            } else if (c >= 'a' && c <= 'f') {
                digit = c - 'a' + 10;
            } else if (c >= 'A' && c <= 'F') {
                digit = c - 'A' + 10;
            } else {
                throw error("invalid unicode escape");
            }
            value = value * 16 + digit;
        }
        position += 4;
        return value;
    }

    private void skipWhitespace() {
        while (position < text.length()) {
            char c = text.charAt(position);
            if (c != ' ' && c != '\t' && c != '\n' && c != '\r') {
                return;
            }
            position++;
        }
    }

    private char peekOrNul() {
        return position < text.length() ? text.charAt(position) : '\0';
    }

    private char peek() {
        if (position >= text.length()) {
            throw error("unexpected end of input");
        }
        return text.charAt(position);
    }

    private char next() {
        char c = peek();
        position++;
        return c;
    }

    private void expect(char expected) {
        if (next() != expected) {
            throw error("'" + expected + "' expected");
        }
    }

    private ParseException error(String message) {
        return new ParseException("json at " + position + ": " + message);
    }
}
