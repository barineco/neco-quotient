package neco.quotient.encoding;

import java.util.Objects;

public sealed interface DigestScope permits DigestScope.WithinRuntime, DigestScope.CrossLanguage {

    record WithinRuntime(String name) implements DigestScope {
        public WithinRuntime {
            Objects.requireNonNull(name, "name");
        }
    }

    record CrossLanguage(String name) implements DigestScope {
        public CrossLanguage {
            Objects.requireNonNull(name, "name");
        }
    }
}
