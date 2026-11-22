package neco.quotient.encoding;

public final class EncodingTest {

    private EncodingTest() {
    }

    public static void main(String[] args) {
        Suite suite = new Suite();
        ComparisonTests.register(suite);
        RoundtripTests.register(suite);
        PermutationTests.register(suite);
        PreservationTests.register(suite);
        InvalidTests.register(suite);
        VectorTests.register(suite);
        SurrogateTests.register(suite);
        if (suite.run() != 0) {
            System.exit(1);
        }
        System.out.println("encoding tests passed");
    }
}
