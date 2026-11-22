package neco.quotient.encoding;

import java.util.List;

public sealed interface JsonValue
        permits JsonValue.Null, JsonValue.Bool, JsonValue.Text, JsonValue.Number, JsonValue.Arr, JsonValue.Obj {

    record Null() implements JsonValue {
    }

    record Bool(boolean value) implements JsonValue {
    }

    record Text(String value) implements JsonValue {
        public Text {
            java.util.Objects.requireNonNull(value, "value");
        }
    }

    record Number(String notation) implements JsonValue {
        public Number {
            java.util.Objects.requireNonNull(notation, "notation");
        }
    }

    record Arr(List<JsonValue> items) implements JsonValue {
        public Arr {
            items = List.copyOf(items);
        }
    }

    record Obj(List<Field> fields) implements JsonValue {
        public Obj {
            fields = List.copyOf(fields);
        }
    }

    record Field(String key, JsonValue value) {
        public Field {
            java.util.Objects.requireNonNull(key, "key");
            java.util.Objects.requireNonNull(value, "value");
        }
    }
}
