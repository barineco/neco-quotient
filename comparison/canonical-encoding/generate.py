import itertools
import json
from pathlib import Path


def NULL():
    return {"t": "null"}


def TRUE():
    return {"t": "true"}


def FALSE():
    return {"t": "false"}


def S(text):
    return {"t": "string", "v": text}


def N(notation):
    return {"t": "number", "v": notation}


def A(items):
    return {"t": "array", "v": list(items)}


def O(pairs):
    return {"t": "object", "v": [[key, value] for key, value in pairs]}


def hexed(data):
    return data.hex()


# ---- tree walkers -------------------------------------------------------


def key_bytes(key):
    return key.encode("utf-8")


def has_number(tree):
    kind = tree["t"]
    if kind == "number":
        return True
    if kind == "array":
        return any(has_number(child) for child in tree["v"])
    if kind == "object":
        return any(has_number(child) for _, child in tree["v"])
    return False


def has_duplicate_key(tree):
    kind = tree["t"]
    if kind == "array":
        return any(has_duplicate_key(child) for child in tree["v"])
    if kind == "object":
        keys = [key for key, _ in tree["v"]]
        if len(set(keys)) != len(keys):
            return True
        return any(has_duplicate_key(child) for _, child in tree["v"])
    return False


def sorted_tree(tree):
    kind = tree["t"]
    if kind == "array":
        return A(sorted_tree(child) for child in tree["v"])
    if kind == "object":
        ordered = sorted(tree["v"], key=lambda pair: key_bytes(pair[0]))
        return O((key, sorted_tree(child)) for key, child in ordered)
    return tree


def write_string(text):
    out = bytearray(b'"')
    for character in text:
        code = ord(character)
        if character == '"':
            out += b'\\"'
        elif character == "\\":
            out += b"\\\\"
        elif character == "\b":
            out += b"\\b"
        elif character == "\f":
            out += b"\\f"
        elif character == "\n":
            out += b"\\n"
        elif character == "\r":
            out += b"\\r"
        elif character == "\t":
            out += b"\\t"
        elif code < 0x20:
            out += ("\\u%04x" % code).encode("ascii")
        else:
            out += character.encode("utf-8")
    out += b'"'
    return bytes(out)


def emit(tree):
    # Writes the tree in the given order, without sorting or checking.
    kind = tree["t"]
    if kind == "null":
        return b"null"
    if kind == "true":
        return b"true"
    if kind == "false":
        return b"false"
    if kind == "number":
        return tree["v"].encode("ascii")
    if kind == "string":
        return write_string(tree["v"])
    if kind == "array":
        return b"[" + b",".join(emit(child) for child in tree["v"]) + b"]"
    members = [write_string(key) + b":" + emit(child) for key, child in tree["v"]]
    return b"{" + b",".join(members) + b"}"


def canon(tree):
    assert not has_number(tree) and not has_duplicate_key(tree)
    return emit(sorted_tree(tree))


def edit_first(tree, edit):
    replaced = edit(tree)
    if replaced is not None:
        return replaced
    kind = tree["t"]
    if kind == "array":
        for index, child in enumerate(tree["v"]):
            inner = edit_first(child, edit)
            if inner is not None:
                items = list(tree["v"])
                items[index] = inner
                return A(items)
    if kind == "object":
        for index, (key, child) in enumerate(tree["v"]):
            inner = edit_first(child, edit)
            if inner is not None:
                pairs = list(tree["v"])
                pairs[index] = [key, inner]
                return O(pairs)
    return None


# ---- canonical_bytes inputs ----------------------------------------------


KEYS_UNICODE = ["a", "b", "～", "\U00010000"]
KEYS_EMPTY = ["", "a", "aa", "b"]
SPECIAL_CHARS = [
    0x80,
    0x7FF,
    0x800,
    0x2028,
    0xD7FF,
    0xE000,
    0xFFFF,
    0x10000,
    0x10FFFF,
]
NUMBER_NOTATIONS = ["0", "1", "-1", "1.5", "1e3"]


def canonical_bytes_inputs():
    cases = []

    def add(name, tree):
        cases.append((name, tree))

    for code in range(0x80):
        add("canonical_bytes/char/U+%04X" % code, S(chr(code)))
    for code in SPECIAL_CHARS:
        add("canonical_bytes/char/U+%04X" % code, S(chr(code)))
    for index, order in enumerate(itertools.permutations(KEYS_UNICODE)):
        add(
            "canonical_bytes/key_order_unicode/%02d" % index,
            O((key, S("v")) for key in order),
        )
    for index, order in enumerate(itertools.permutations(KEYS_EMPTY)):
        add(
            "canonical_bytes/key_order_empty/%02d" % index,
            O((key, S("v")) for key in order),
        )
    for index, order in enumerate(itertools.permutations(["a", "b", "c"])):
        inner = O((key, S(key)) for key in order)
        add(
            "canonical_bytes/nested3/%d" % index,
            O([("outer", A([inner])), ("z", NULL())]),
        )
    add("canonical_bytes/empty_array", A([]))
    add("canonical_bytes/empty_object", O([]))
    add("canonical_bytes/null", NULL())
    add("canonical_bytes/true", TRUE())
    add("canonical_bytes/false", FALSE())
    add("canonical_bytes/duplicate_key/top", O([("a", S("1")), ("a", S("2"))]))
    add(
        "canonical_bytes/duplicate_key/nested",
        O([("x", A([O([("k", S("1")), ("k", S("2"))])]))]),
    )
    for notation in NUMBER_NOTATIONS:
        add("canonical_bytes/number/top/%s" % notation, N(notation))
        add("canonical_bytes/number/array/%s" % notation, A([S("a"), N(notation)]))
        add("canonical_bytes/number/object/%s" % notation, O([("n", N(notation))]))
        add(
            "canonical_bytes/number/nested3/%s" % notation,
            O([("o", A([O([("n", N(notation))])]))]),
        )
    return cases


# ---- decode_canonical inputs ---------------------------------------------


def scan_strings(data):
    spans = []
    index = 0
    length = len(data)
    while index < length:
        if data[index] == 0x22:
            start = index
            index += 1
            while index < length and data[index] != 0x22:
                if data[index] == 0x5C:
                    index += 6 if data[index + 1] == 0x75 else 2
                else:
                    index += 1
            spans.append((start, index))
        index += 1
    return spans


def mutate_prefix_space(data, tree):
    return b" " + data


def mutate_suffix_space(data, tree):
    return data + b" "


def mutate_space_after_separator(data, tree):
    inside = set()
    for start, end in scan_strings(data):
        inside.update(range(start, end + 1))
    for index, byte in enumerate(data):
        if index not in inside and byte in (0x3A, 0x2C):
            return data[: index + 1] + b" " + data[index + 1 :]
    return None


def mutate_swap_fields(data, tree):
    def edit(node):
        if node["t"] == "object" and len(node["v"]) >= 2:
            pairs = list(node["v"])
            pairs[0], pairs[1] = pairs[1], pairs[0]
            return O(pairs)
        return None

    swapped = edit_first(sorted_tree(tree), edit)
    return None if swapped is None else emit(swapped)


def mutate_escape_letter(data, tree):
    for start, end in scan_strings(data):
        index = start + 1
        while index < end:
            byte = data[index]
            if byte == 0x5C:
                index += 6 if data[index + 1] == 0x75 else 2
                continue
            if chr(byte).isascii() and chr(byte).isalpha():
                return data[:index] + ("\\u%04x" % byte).encode("ascii") + data[index + 1 :]
            index += 1
    return None


def mutate_escape_slash(data, tree):
    for start, end in scan_strings(data):
        for index in range(start + 1, end):
            if data[index] == 0x2F:
                return data[:index] + b"\\/" + data[index + 1 :]
    return None


def mutate_upper_hex(data, tree):
    for start, end in scan_strings(data):
        index = start + 1
        while index < end:
            if data[index] == 0x5C:
                if data[index + 1] == 0x75:
                    digits = data[index + 2 : index + 6]
                    if any(chr(byte) in "abcdef" for byte in digits):
                        return data[: index + 2] + digits.upper() + data[index + 6 :]
                    index += 6
                else:
                    index += 2
                continue
            index += 1
    return None


def mutate_duplicate_field(data, tree):
    def edit(node):
        if node["t"] == "object" and len(node["v"]) >= 1:
            pairs = list(node["v"])
            pairs.insert(1, pairs[0])
            return O(pairs)
        return None

    duplicated = edit_first(sorted_tree(tree), edit)
    return None if duplicated is None else emit(duplicated)


def mutate_string_to_number(data, tree):
    def edit(node):
        return N("1") if node["t"] == "string" else None

    replaced = edit_first(sorted_tree(tree), edit)
    return None if replaced is None else emit(replaced)


def mutate_truncate(data, tree):
    return data[:-1]


def mutate_append_x(data, tree):
    return data + b"x"


def mutate_append_braces(data, tree):
    return data + b"{}"


def mutate_bom(data, tree):
    return b"\xef\xbb\xbf" + data


MUTATIONS = [
    ("prefix_space", mutate_prefix_space),
    ("suffix_space", mutate_suffix_space),
    ("space_after_separator", mutate_space_after_separator),
    ("swap_fields", mutate_swap_fields),
    ("escape_letter", mutate_escape_letter),
    ("escape_slash", mutate_escape_slash),
    ("upper_hex", mutate_upper_hex),
    ("duplicate_field", mutate_duplicate_field),
    ("string_to_number", mutate_string_to_number),
    ("truncate", mutate_truncate),
    ("append_x", mutate_append_x),
    ("append_braces", mutate_append_braces),
    ("bom", mutate_bom),
]

FIXED_INVALID = [
    ("empty", b""),
    ("invalid_utf8", b'"\xff"'),
    ("lone_high_surrogate", b'"\\ud800"'),
    ("lone_low_surrogate", b'"\\udc00"'),
    ("paired_surrogate", b'"\\ud83d\\ude00"'),
    ("raw_control", b'"\x01"'),
    ("nul", b"nul"),
    ("True", b"True"),
    ("trailing_comma_array", b"[1,]"),
    ("trailing_comma_object", b'{"a":1,}'),
    ("leading_zero", b"01"),
    ("trailing_dot", b"1."),
    ("minus_only", b"-"),
    ("plus_one", b"+1"),
    ("nan", b"NaN"),
]

DEPTH_LIMIT = 128

for _depth in (DEPTH_LIMIT + 1,):
    FIXED_INVALID.append(("array_depth_%d" % _depth, b"[" * _depth + b"]" * _depth))
    FIXED_INVALID.append(
        ("object_depth_%d" % _depth, b'{"a":' * (_depth - 1) + b"{}" + b"}" * (_depth - 1))
    )
    FIXED_INVALID.append(
        (
            "mixed_depth_%d" % _depth,
            b'[{"a":' * (_depth // 2)
            + (b"[]" if _depth % 2 else b"null")
            + b"}]" * (_depth // 2),
        )
    )


def decode_cases(base_inputs):
    cases = []
    for name, tree in base_inputs:
        if has_number(tree) or has_duplicate_key(tree):
            continue
        base = name[len("canonical_bytes/") :]
        data = canon(tree)
        cases.append(("decode_canonical/roundtrip/" + base, data))
        for label, mutate in MUTATIONS:
            mutated = mutate(data, tree)
            if mutated is None or mutated == data:
                continue
            cases.append(("decode_canonical/%s/%s" % (label, base), mutated))
    for label, data in FIXED_INVALID:
        cases.append(("decode_canonical/fixed/" + label, data))
    return cases


# ---- normalize_residuals inputs ------------------------------------------


def residual_elements():
    return [
        ("a", S("a")),
        ("b", S("b")),
        ("kv", O([("k", S("v"))])),
        ("ba", O([("b", S("1")), ("a", S("2"))])),
        ("null", NULL()),
    ]


def normalize_cases():
    cases = []
    for combo in itertools.permutations(residual_elements(), 3):
        name = "normalize_residuals/perm/" + "-".join(label for label, _ in combo)
        cases.append((name, [tree for _, tree in combo]))
    a = S("a")
    b = S("b")
    ba = O([("b", S("1")), ("a", S("2"))])
    ab = O([("a", S("2")), ("b", S("1"))])
    cases.append(("normalize_residuals/duplicate/a-a", [a, a]))
    cases.append(("normalize_residuals/duplicate/a-b-a", [a, b, a]))
    cases.append(("normalize_residuals/duplicate/ba-ba", [ba, ba]))
    cases.append(("normalize_residuals/duplicate/ba-ab", [ba, ab]))
    cases.append(("normalize_residuals/empty", []))
    cases.append(("normalize_residuals/number/top", [N("1")]))
    cases.append(("normalize_residuals/number/nested", [a, O([("n", N("1"))])]))
    cases.append(
        (
            "normalize_residuals/duplicate_key",
            [O([("k", S("1")), ("k", S("2"))])],
        )
    )
    return cases


# ---- sha256_hex inputs ---------------------------------------------------


SHA_LENGTHS = [0, 1, 55, 56, 63, 64, 65, 119, 120, 1000]


def sha_cases():
    return [
        ("sha256_hex/length/%d" % length, bytes(i % 251 for i in range(length)))
        for length in SHA_LENGTHS
    ]


# ---- certificate inputs --------------------------------------------------


def digest_entry(fill, scope_kind, scope_name):
    return O([("digest", S(fill * 64)), ("scope", O([(scope_kind, S(scope_name))]))])


def valid_pairs():
    residuals = sorted(
        [S("a"), O([("k", S("v"))])], key=lambda tree: canon(tree)
    )
    return [
        ("rule_revision", S("r1")),
        ("source", O([("identity", S("s1")), ("revision", S("v1"))])),
        ("coordinate", O([("x", S("1")), ("y", S("2"))])),
        (
            "digests",
            O(
                [
                    ("p1", digest_entry("a", "within_runtime", "rust")),
                    ("p2", digest_entry("b", "cross_language", "scheme-1")),
                ]
            ),
        ),
        ("residuals", A(residuals)),
        ("observations", O([("o", S("1"))])),
        ("evidence", O([("e", S("1"))])),
    ]


def replaced(pairs, name, value):
    return [(key, value if key == name else old) for key, old in pairs]


def removed(pairs, name):
    return [(key, value) for key, value in pairs if key != name]


def value_of(pairs, name):
    return dict(pairs)[name]


def from_value_cases():
    base = valid_pairs()
    cases = []

    def add(name, pairs):
        cases.append(("certificate_from_value/" + name, O(pairs)))

    add("valid", base)
    for key, _ in base:
        add("missing/" + key, removed(base, key))
    add("unknown/extra", base + [("extra", S("x"))])
    shapes = {
        "rule_revision": A([S("r1")]),
        "source": S("x"),
        "coordinate": S("x"),
        "digests": S("x"),
        "residuals": O([("k", S("v"))]),
        "observations": S("x"),
        "evidence": S("x"),
    }
    for key, _ in base:
        add("shape/" + key, replaced(base, key, shapes[key]))

    source = value_of(base, "source")["v"]
    add(
        "source/missing_identity",
        replaced(base, "source", O([p for p in source if p[0] != "identity"])),
    )
    add(
        "source/missing_revision",
        replaced(base, "source", O([p for p in source if p[0] != "revision"])),
    )
    add(
        "source/unknown",
        replaced(base, "source", O(list(source) + [["extra", S("x")]])),
    )

    entry = digest_entry("a", "within_runtime", "rust")
    entry_pairs = entry["v"]
    other = ("p2", digest_entry("b", "cross_language", "scheme-1"))

    def with_digests(pairs):
        return replaced(base, "digests", O(pairs))

    add(
        "digests/entry_missing_scope",
        with_digests([("p1", O([entry_pairs[0]])), other]),
    )
    add(
        "digests/entry_unknown_projection",
        with_digests([("p1", O(list(entry_pairs) + [["projection", S("x")]])), other]),
    )
    add(
        "digests/scope_two_kinds",
        with_digests(
            [
                (
                    "p1",
                    O(
                        [
                            ("digest", S("a" * 64)),
                            (
                                "scope",
                                O(
                                    [
                                        ("within_runtime", S("rust")),
                                        ("cross_language", S("scheme-1")),
                                    ]
                                ),
                            ),
                        ]
                    ),
                ),
                other,
            ]
        ),
    )
    add(
        "digests/scope_empty",
        with_digests(
            [("p1", O([("digest", S("a" * 64)), ("scope", O([]))])), other]
        ),
    )
    add("digests/array", replaced(base, "digests", A([])))
    add(
        "digests/duplicate_name",
        with_digests(
            [
                ("p1", digest_entry("a", "within_runtime", "rust")),
                ("p1", digest_entry("b", "cross_language", "scheme-1")),
            ]
        ),
    )

    residuals = value_of(base, "residuals")["v"]
    add("residuals/reversed", replaced(base, "residuals", A(reversed(residuals))))
    add(
        "residuals/duplicate",
        replaced(base, "residuals", A([residuals[0], residuals[0]])),
    )

    add("number/coordinate", replaced(base, "coordinate", N("1")))
    add("number/observations", replaced(base, "observations", N("1")))
    add("number/evidence", replaced(base, "evidence", N("1")))
    add("number/residuals_element", replaced(base, "residuals", A([N("1")])))

    add(
        "order/coordinate_keys_reversed",
        replaced(base, "coordinate", O([("y", S("2")), ("x", S("1"))])),
    )
    add("order/top_fields_reversed", list(reversed(base)))
    add("duplicate/top_field", base + [("evidence", O([("e", S("2"))]))])
    return cases


def to_value_input(
    digests=None,
    residuals=None,
    coordinate=None,
):
    if digests is None:
        digests = [
            ["p1", {"digest": "a" * 64, "scope": ["within_runtime", "rust"]}],
            ["p2", {"digest": "b" * 64, "scope": ["cross_language", "scheme-1"]}],
        ]
    if residuals is None:
        residuals = sorted(
            [S("a"), O([("k", S("v"))])], key=lambda tree: canon(tree)
        )
    if coordinate is None:
        coordinate = O([("x", S("1")), ("y", S("2"))])
    return {
        "rule_revision": "r1",
        "source": {"identity": "s1", "revision": "v1"},
        "coordinate": coordinate,
        "digests": digests,
        "residuals": residuals,
        "observations": O([("o", S("1"))]),
        "evidence": O([("e", S("1"))]),
    }


def to_value_cases():
    cases = []
    base = to_value_input()
    cases.append(("certificate_to_value/valid", base))
    cases.append(
        (
            "certificate_to_value/digests_reversed",
            to_value_input(digests=list(reversed(base["digests"]))),
        )
    )
    cases.append(
        (
            "certificate_to_value/residuals_reversed",
            to_value_input(residuals=list(reversed(base["residuals"]))),
        )
    )
    cases.append(
        (
            "certificate_to_value/residuals_duplicate",
            to_value_input(residuals=[base["residuals"][0], base["residuals"][0]]),
        )
    )
    cases.append(
        (
            "certificate_to_value/number_in_coordinate",
            to_value_input(coordinate=N("1")),
        )
    )
    cases.append(
        (
            "certificate_to_value/scope_within_runtime",
            to_value_input(
                digests=[["p1", {"digest": "a" * 64, "scope": ["within_runtime", "s"]}]]
            ),
        )
    )
    cases.append(
        (
            "certificate_to_value/scope_cross_language",
            to_value_input(
                digests=[["p1", {"digest": "a" * 64, "scope": ["cross_language", "s"]}]]
            ),
        )
    )
    return cases


# ---- assembly ------------------------------------------------------------


def cases():
    result = []
    inputs = canonical_bytes_inputs()
    for name, tree in inputs:
        result.append({"name": name, "op": "canonical_bytes", "input": tree})
    for name, data in decode_cases(inputs):
        result.append(
            {"name": name, "op": "decode_canonical", "input": {"bytes": hexed(data)}}
        )
    for name, residuals in normalize_cases():
        result.append(
            {
                "name": name,
                "op": "normalize_residuals",
                "input": {"residuals": residuals},
            }
        )
    for name, data in sha_cases():
        result.append(
            {"name": name, "op": "sha256_hex", "input": {"bytes": hexed(data)}}
        )
    for name, tree in from_value_cases():
        result.append({"name": name, "op": "certificate_from_value", "input": tree})
    for name, value in to_value_cases():
        result.append({"name": name, "op": "certificate_to_value", "input": value})
    names = [case["name"] for case in result]
    assert len(set(names)) == len(names)
    return result


def compact_json(value):
    return json.dumps(value, ensure_ascii=True, separators=(",", ":"))


def main():
    path = Path(__file__).resolve().parent / "cases.json"
    path.write_text(compact_json(cases()) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
