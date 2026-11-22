import java.util.ArrayList;
import java.util.List;
import java.util.function.Supplier;
import neco.quotient.encoding.Encoding;
import neco.quotient.encoding.EncodingFailure;
import neco.quotient.encoding.JsonValue;
import neco.quotient.encoding.Result;
import quotientcost.Counter;

public final class JavaCost {
    private JavaCost() {
    }

    private static int scattered(int index, int count) {
        return (int) ((index * 7919L) % count);
    }

    private static String pad(int index) {
        return String.format("%06d", index);
    }

    public static void main(String[] args) {
        String operation = args[0];
        int count = Integer.parseInt(args[1]);
        int calls = Integer.parseInt(args[2]);
        List<JsonValue> items = new ArrayList<>();
        List<JsonValue.Field> fields = new ArrayList<>();
        List<JsonValue> residuals = new ArrayList<>();
        for (int index = 0; index < count; index++) {
            items.add(new JsonValue.Text("v" + pad(index)));
            fields.add(new JsonValue.Field("k" + pad(scattered(index, count)), new JsonValue.Null()));
            residuals.add(new JsonValue.Text("v" + pad(scattered(index, count))));
        }
        JsonValue array = new JsonValue.Arr(items);
        JsonValue object = new JsonValue.Obj(fields);
        byte[] arrayBytes = accepted(Encoding.canonicalBytes(array));
        byte[] objectBytes = accepted(Encoding.canonicalBytes(object));
        Supplier<Result<?, EncodingFailure>> call = switch (operation) {
            case "canonical_bytes_array" -> () -> Encoding.canonicalBytes(array);
            case "canonical_bytes_object" -> () -> Encoding.canonicalBytes(object);
            case "decode_canonical_array" -> () -> Encoding.decodeCanonical(arrayBytes);
            case "decode_canonical_object" -> () -> Encoding.decodeCanonical(objectBytes);
            case "normalize_residuals" -> () -> Encoding.normalizeResiduals(residuals);
            default -> throw new IllegalArgumentException("unknown operation " + operation);
        };
        List<Result<?, EncodingFailure>> results = new ArrayList<>();
        long before = Counter.instructions;
        for (int step = 0; step < calls; step++) {
            results.add(call.get());
        }
        long spent = Counter.instructions - before;
        for (Result<?, EncodingFailure> result : results) {
            if (!(result instanceof Result.Accepted<?, EncodingFailure>)) {
                throw new IllegalStateException(operation + " returned a failure");
            }
        }
        System.out.println("{\"operation\":\"" + operation + "\",\"count\":" + count + ",\"instructions\":" + spent + "}");
    }

    private static byte[] accepted(Result<byte[], EncodingFailure> result) {
        if (result instanceof Result.Accepted<byte[], EncodingFailure> accepted) {
            return accepted.value();
        }
        throw new IllegalStateException("canonicalBytes returned a failure");
    }
}
