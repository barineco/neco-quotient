use neco_quotient_retention::{
    judge_erasure_by, ErasureDecision, ErasureRequest, LiveFns, Recoverability,
};
use std::collections::HashSet;
use std::hint::black_box;

fn members(prefix: &str, n: u32) -> HashSet<String> {
    (0..n).map(|index| format!("{prefix}{index}")).collect()
}

#[no_mangle]
pub extern "C" fn run(n: u32, k: u32) -> u32 {
    let active_bases = members("a", n);
    let branch_roots = members("r", n);
    let future_uses = members("f", n);
    let outstanding_effects = members("e", n);
    let outstanding_signals = members("s", n);
    let membership = LiveFns {
        active_basis: |basis: &String| active_bases.contains(basis),
        branch_root: |target: &String| branch_roots.contains(target),
        future_use: |target: &String| future_uses.contains(target),
        outstanding_effect: |target: &String| outstanding_effects.contains(target),
        outstanding_signal: |target: &String| outstanding_signals.contains(target),
    };
    let mut dematerialized = 0u32;
    for step in 0..k {
        let request = ErasureRequest {
            target: format!("t{step}"),
            target_basis: Some(format!("b{step}")),
            removed_observations: Vec::<String>::new(),
            preserved_observations: Vec::<String>::new(),
        };
        let recoverability = Some(Recoverability::<String, String>::Source("source".to_string()));
        let decision = judge_erasure_by(black_box(request), black_box(&membership), recoverability);
        if let ErasureDecision::Dematerialize(_) = black_box(decision) {
            dematerialized += 1;
        }
    }
    if dematerialized == k {
        0
    } else {
        2
    }
}
