import check.{type Outcome}
import encoding_comparison
import gleam/int
import gleam/io
import gleam/list
import invalid_checks
import permutation_checks
import preservation_checks
import roundtrip_checks
import vector_checks

pub fn main() {
  let suites = [
    #("roundtrip", roundtrip_checks.tests()),
    #("permutation", permutation_checks.tests()),
    #("preservation", preservation_checks.tests()),
    #("invalid", invalid_checks.tests()),
    #("vector", vector_checks.tests()),
  ]
  let property_failures =
    list.flat_map(suites, fn(suite) { run_suite(suite.0, suite.1) })
  let comparison_failures = case encoding_comparison.run() {
    Ok(Nil) -> {
      io.println("ok comparison")
      []
    }
    Error(message) -> {
      io.println("FAIL comparison: " <> message)
      ["comparison"]
    }
  }
  let failures = list.append(property_failures, comparison_failures)
  case failures {
    [] -> io.println("all checks passed")
    _ -> {
      io.println("failed checks: " <> int.to_string(list.length(failures)))
      list.each(failures, fn(name) { io.println("  failed: " <> name) })
      panic as "checks failed"
    }
  }
}

fn run_suite(
  suite: String,
  tests: List(#(String, fn() -> Outcome)),
) -> List(String) {
  list.filter_map(tests, fn(entry) {
    case entry.1() {
      Ok(Nil) -> {
        io.println("ok " <> suite <> "/" <> entry.0)
        Error(Nil)
      }
      Error(message) -> {
        io.println("FAIL " <> suite <> "/" <> entry.0 <> ": " <> message)
        Ok(suite <> "/" <> entry.0)
      }
    }
  })
}
