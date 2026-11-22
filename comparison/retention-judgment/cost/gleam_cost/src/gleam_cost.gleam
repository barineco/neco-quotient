import gleam/int
import gleam/io
import gleam/list
import gleam/option.{Some}
import gleam/set
import neco_quotient_retention.{
  Dematerialize, ErasureRequest, LiveMembership, Source, judge_erasure_by,
}

@external(erlang, "gleam_cost_ffi", "reductions")
fn reductions() -> Int

@external(erlang, "gleam_cost_ffi", "settle")
fn settle() -> Nil

@external(erlang, "gleam_cost_ffi", "arguments")
fn arguments() -> List(String)

pub fn main() {
  case arguments() {
    [count_text, calls_text] ->
      case int.parse(count_text), int.parse(calls_text) {
        Ok(count), Ok(calls) -> {
          let spent = total_reductions(count, calls)
          io.println(
            "{\"count\":"
            <> int.to_string(count)
            <> ",\"reductions\":"
            <> int.to_string(spent)
            <> "}",
          )
        }
        _, _ -> io.println("invalid count")
      }
    _ -> io.println("usage: gleam_cost <count> <calls>")
  }
}

fn indices(from: Int, to: Int, accumulator: List(Int)) -> List(Int) {
  case to < from {
    True -> accumulator
    False -> indices(from, to - 1, [to, ..accumulator])
  }
}

fn members(prefix: String, count: Int) {
  indices(0, count - 1, [])
  |> list.map(fn(index) { prefix <> int.to_string(index) })
  |> set.from_list
}

fn warm_request() {
  ErasureRequest(
    target: "warm",
    target_basis: Some("warm"),
    removed_observations: [],
    preserved_observations: [],
  )
}

fn total_reductions(count: Int, calls: Int) -> Int {
  let active_bases = members("a", count)
  let branch_roots = members("r", count)
  let future_uses = members("f", count)
  let outstanding_effects = members("e", count)
  let outstanding_signals = members("s", count)
  let membership =
    LiveMembership(
      active_basis: fn(basis) { set.contains(active_bases, basis) },
      branch_root: fn(target) { set.contains(branch_roots, target) },
      future_use: fn(target) { set.contains(future_uses, target) },
      outstanding_effect: fn(target) {
        set.contains(outstanding_effects, target)
      },
      outstanding_signal: fn(target) {
        set.contains(outstanding_signals, target)
      },
    )
  let requests =
    list.map(indices(0, calls - 1, []), fn(step) {
      ErasureRequest(
        target: "t" <> int.to_string(step),
        target_basis: Some("b" <> int.to_string(step)),
        removed_observations: [],
        preserved_observations: [],
      )
    })
  let recoverability = Some(Source("source"))
  let warm = judge_erasure_by(warm_request(), membership, recoverability)
  let assert Dematerialize(_) = warm
  settle()
  let before = reductions()
  let dematerialized =
    list.fold(requests, 0, fn(found, request) {
      case judge_erasure_by(request, membership, recoverability) {
        Dematerialize(_) -> found + 1
        _ -> found
      }
    })
  let after = reductions()
  let assert True = dematerialized == calls
  after - before
}
