package neco.quotient.encoding;

import java.util.Objects;

public record SourceRefWire(String identity, String revision) {

    public SourceRefWire {
        Objects.requireNonNull(identity, "identity");
        Objects.requireNonNull(revision, "revision");
    }
}
