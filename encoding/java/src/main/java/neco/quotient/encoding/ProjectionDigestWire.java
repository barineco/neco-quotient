package neco.quotient.encoding;

import java.util.Objects;

public record ProjectionDigestWire(String digest, DigestScope scope) {

    public ProjectionDigestWire {
        Objects.requireNonNull(digest, "digest");
        Objects.requireNonNull(scope, "scope");
    }
}
