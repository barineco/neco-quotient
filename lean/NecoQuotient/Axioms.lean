import NecoQuotient.Observation
import NecoQuotient.Congruence
import NecoQuotient.Bisimulation
import NecoQuotient.Judgment
import NecoQuotient.Blocks
import NecoQuotient.Application
import NecoQuotient.Refinement
import NecoQuotient.Certificate
import NecoQuotient.Guards
import NecoQuotient.BisimRule
import NecoQuotient.Resolver
import NecoQuotient.RuleTable
import NecoQuotient.Retention
import NecoQuotient.Transform

namespace NecoQuotient

/-- info: 'NecoQuotient.ObsEquiv.refl' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.ObsEquiv.refl
/-- info: 'NecoQuotient.ObsEquiv.symm' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.ObsEquiv.symm
/-- info: 'NecoQuotient.ObsEquiv.trans' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.ObsEquiv.trans
/-- info: 'NecoQuotient.ObsEquiv.mono' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.ObsEquiv.mono
/-- info: 'NecoQuotient.ObsEquiv.distinct_preserved' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.ObsEquiv.distinct_preserved
/-- info: 'NecoQuotient.q_eq_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.q_eq_iff
/-- info: 'NecoQuotient.coarsen_q' depends on axioms: [Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.coarsen_q
/-- info: 'NecoQuotient.respects_pullback' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.respects_pullback
/-- info: 'NecoQuotient.commute' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.commute
/-- info: 'NecoQuotient.Congruent.comp' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Congruent.comp
/-- info: 'NecoQuotient.Congruent.pullback_sub' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.Congruent.pullback_sub
/-- info: 'NecoQuotient.commute_congruent' depends on axioms: [Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.commute_congruent
/-- info: 'NecoQuotient.Bisimilar.refl' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Bisimilar.refl
/-- info: 'NecoQuotient.Bisimilar.symm' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Bisimilar.symm
/-- info: 'NecoQuotient.Bisimilar.trans' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Bisimilar.trans
/-- info: 'NecoQuotient.Bisim.run_eq' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Bisim.run_eq
/-- info: 'NecoQuotient.Bisimilar.run_eq' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Bisimilar.run_eq
/-- info: 'NecoQuotient.lt_iff' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.lt_iff
/-- info: 'NecoQuotient.lt_of_lt_of_le' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.lt_of_lt_of_le
/-- info: 'NecoQuotient.lt_of_le_of_lt' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.lt_of_le_of_lt
/-- info: 'NecoQuotient.judge_mono' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.judge_mono
/-- info: 'NecoQuotient.judge_undetermined_iff' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.judge_undetermined_iff
/-- info: 'NecoQuotient.judge_zero_iff' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.judge_zero_iff
/-- info: 'NecoQuotient.judgeObs_mono' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.judgeObs_mono
/-- info: 'NecoQuotient.classBlock_consistent' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.classBlock_consistent
/-- info: 'NecoQuotient.classBlocks_cover' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.classBlocks_cover
/-- info: 'NecoQuotient.refine_is_refinement' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.refine_is_refinement

/-- info: 'NecoQuotient.commute_map' depends on axioms: [Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.commute_map
/-- info: 'NecoQuotient.pullback_congruentMap' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.pullback_congruentMap
/-- info: 'NecoQuotient.judgeObs_refines' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.judgeObs_refines
/-- info: 'NecoQuotient.RefinesObs.refl' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.RefinesObs.refl
/-- info: 'NecoQuotient.RefinesObs.trans' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.RefinesObs.trans
/-- info: 'NecoQuotient.ObservationFamilyRefines.of_subset' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.ObservationFamilyRefines.of_subset
/-- info: 'NecoQuotient.ObservationFamilyRefines.trans' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.ObservationFamilyRefines.trans
/-- info: 'NecoQuotient.observationFamilyRefines_equiv_mono' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.observationFamilyRefines_equiv_mono
/-- info: 'NecoQuotient.observationFamilyRefines_distinct_preserved' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.observationFamilyRefines_distinct_preserved
/-- info: 'NecoQuotient.observationFamilyRefines_determined_preserved' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.observationFamilyRefines_determined_preserved
/-- info: 'NecoQuotient.Bisimilar.obsEquiv' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.Bisimilar.obsEquiv
/-- info: 'NecoQuotient.RegionQuotient.block_equiv' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.RegionQuotient.block_equiv
/-- info: 'NecoQuotient.RegionQuotient.block_subset_classBlock' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.RegionQuotient.block_subset_classBlock

/-- info: 'NecoQuotient.Bisim₂.run_eq' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Bisim₂.run_eq
/-- info: 'NecoQuotient.Bisim₂_self_iff' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.Bisim₂_self_iff
/-- info: 'NecoQuotient.KeyBisimRule.bisim' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.KeyBisimRule.bisim
/-- info: 'NecoQuotient.KeyBisimRule.run_eq' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.KeyBisimRule.run_eq
/-- info: 'NecoQuotient.KeyBisimRule.bisimilar' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.KeyBisimRule.bisimilar
/-- info: 'NecoQuotient.KeyBisimRule.run_eq_of_checked' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.KeyBisimRule.run_eq_of_checked
/-- info: 'NecoQuotient.KeyBisimRule.bisimilar_of_checked' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.KeyBisimRule.bisimilar_of_checked



/-- info: 'NecoQuotient.admit_sound' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admit_sound
/-- info: 'NecoQuotient.admit_ok_iff' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admit_ok_iff
/-- info: 'NecoQuotient.admit_complete' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admit_complete
/-- info: 'NecoQuotient.admit_provenance' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admit_provenance
/-- info: 'NecoQuotient.admitSelected_ok_iff' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitSelected_ok_iff
/-- info: 'NecoQuotient.admitSelected_error_iff' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitSelected_error_iff
/-- info: 'NecoQuotient.admitSelected_error_sound' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.admitSelected_error_sound
/-- info: 'NecoQuotient.admitSelected_error_complete' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.admitSelected_error_complete
/-- info: 'NecoQuotient.admitSelected_unchecked_decode' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitSelected_unchecked_decode
/-- info: 'NecoQuotient.admitSelected_unchecked_source' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitSelected_unchecked_source
/-- info: 'NecoQuotient.statusAt_matched_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.statusAt_matched_iff
/-- info: 'NecoQuotient.statusAt_mismatched_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.statusAt_mismatched_iff
/-- info: 'NecoQuotient.statusAt_coordinate_independent' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.statusAt_coordinate_independent
/-- info: 'NecoQuotient.statusAt_observations_independent' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.statusAt_observations_independent
/-- info: 'NecoQuotient.statusAt_residual_independent' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.statusAt_residual_independent
/-- info: 'NecoQuotient.checksOf_provenance' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.checksOf_provenance
/-- info: 'NecoQuotient.DigestChecks.check_certificateOnly' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.DigestChecks.check_certificateOnly
/-- info: 'NecoQuotient.DigestChecks.check_recomputedOnly' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.DigestChecks.check_recomputedOnly
/-- info: 'NecoQuotient.DigestChecks.check_matched' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.DigestChecks.check_matched
/-- info: 'NecoQuotient.DigestChecks.check_different' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.DigestChecks.check_different
/-- info: 'NecoQuotient.DigestChecks.check_none' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.DigestChecks.check_none
/-- info: 'NecoQuotient.DigestChecks.allMatched_iff' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.DigestChecks.allMatched_iff
/-- info: 'NecoQuotient.admitResolved_decode_first' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitResolved_decode_first
/-- info: 'NecoQuotient.admitResolved_resolution' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitResolved_resolution
/-- info: 'NecoQuotient.admitResolved_stale' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.admitResolved_stale
/-- info: 'NecoQuotient.admitResolved_source_eq' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitResolved_source_eq
/-- info: 'NecoQuotient.admitWithRules_eq' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitWithRules_eq
/-- info: 'NecoQuotient.admitWithRules_ok_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.admitWithRules_ok_iff
/-- info: 'NecoQuotient.admitWithRules_unregistered' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.admitWithRules_unregistered
/-- info: 'NecoQuotient.StatefulRule.summary_eq_of_checked' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.StatefulRule.summary_eq_of_checked

/-- info: 'NecoQuotient.judgeErasure_dematerialize_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.judgeErasure_dematerialize_iff
/-- info: 'NecoQuotient.judgeErasure_reason_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.judgeErasure_reason_iff
/-- info: 'NecoQuotient.judgeErasure_rejected_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.judgeErasure_rejected_iff
/-- info: 'NecoQuotient.judgeErasure_irrecoverable_scope' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.judgeErasure_irrecoverable_scope
/-- info: 'NecoQuotient.judgeErasureBy_ofLiveSet' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.judgeErasureBy_ofLiveSet
/-- info: 'NecoQuotient.judgeErasureBy_dematerialize_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.judgeErasureBy_dematerialize_iff

/-- info: 'NecoQuotient.apply_value_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.apply_value_iff
/-- info: 'NecoQuotient.apply_residual_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.apply_residual_iff
/-- info: 'NecoQuotient.apply_congr' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.apply_congr
/-- info: 'NecoQuotient.apply_congr_obsEquiv' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.apply_congr_obsEquiv
/-- info: 'NecoQuotient.blocks_region_classBlock' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.blocks_region_classBlock
/-- info: 'NecoQuotient.keyedBlocksOf_ok_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.keyedBlocksOf_ok_iff

/-- info: 'NecoQuotient.PreservesOn.refl' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.PreservesOn.refl
/-- info: 'NecoQuotient.PreservesOn.symm' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.PreservesOn.symm
/-- info: 'NecoQuotient.PreservesOn.trans' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.PreservesOn.trans
/-- info: 'NecoQuotient.comp_id_left' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.comp_id_left
/-- info: 'NecoQuotient.comp_id_right' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.comp_id_right
/-- info: 'NecoQuotient.comp_assoc_preserves' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.comp_assoc_preserves
/-- info: 'NecoQuotient.andThen_assoc_preserves' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.andThen_assoc_preserves
/-- info: 'NecoQuotient.dispatch_andThen_value_preserves' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.dispatch_andThen_value_preserves
/-- info: 'NecoQuotient.dispatch_select_preserves' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.dispatch_select_preserves
/-- info: 'NecoQuotient.commute_independent_preserves' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.commute_independent_preserves
/-- info: 'NecoQuotient.comp_left_preserves' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.comp_left_preserves
/-- info: 'NecoQuotient.comp_right_preserves' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.comp_right_preserves
/-- info: 'NecoQuotient.andThen_residual_short_circuit' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.andThen_residual_short_circuit
/-- info: 'NecoQuotient.preservesOn_iff_obsEquiv' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.preservesOn_iff_obsEquiv
/-- info: 'NecoQuotient.preservesOn_nontrivial_quotient' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.preservesOn_nontrivial_quotient
/-- info: 'NecoQuotient.transform_final_observation' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.transform_final_observation
/-- info: 'NecoQuotient.transform_pullback_equiv' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.transform_pullback_equiv
/-- info: 'NecoQuotient.dispatch_residual_iff' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms NecoQuotient.dispatch_residual_iff
/-- info: 'NecoQuotient.transform_undetermined_iff' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.transform_undetermined_iff
/-- info: 'NecoQuotient.transform_refines_determined' does not depend on any axioms -/
#guard_msgs in #print axioms NecoQuotient.transform_refines_determined
/-- info: 'NecoQuotient.branch_prune_unsound_without_domain' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.branch_prune_unsound_without_domain
/-- info: 'NecoQuotient.determined_to_undetermined_not_preserves' depends on axioms: [propext] -/
#guard_msgs in #print axioms NecoQuotient.determined_to_undetermined_not_preserves

section TransformTypeChecks

universe u v

example {X Y : Type u} {V : Type v} :
    ∀ (W : X → Prop) (D : ObservationFamily Y V) (t : FnTerm X Y), PreservesOn W D t t :=
  PreservesOn.refl

example {X Y : Type u} {V : Type v} {W : X → Prop} {D : ObservationFamily Y V} {t t' : FnTerm X Y} :
    PreservesOn W D t t' → PreservesOn W D t' t :=
  PreservesOn.symm

example {X Y : Type u} {V : Type v} {W : X → Prop} {D : ObservationFamily Y V} {t1 t2 t3 : FnTerm X Y} :
    PreservesOn W D t1 t2 → PreservesOn W D t2 t3 → PreservesOn W D t1 t3 :=
  PreservesOn.trans

example {X Y : Type u} {V : Type v} :
    ∀ (W : X → Prop) (D : ObservationFamily Y V) (t : FnTerm X Y), PreservesOn W D (.comp .id t) t :=
  comp_id_left

example {X Y : Type u} {V : Type v} :
    ∀ (W : X → Prop) (D : ObservationFamily Y V) (t : FnTerm X Y), PreservesOn W D (.comp t .id) t :=
  comp_id_right

example {X Y Z U : Type u} {V : Type v} :
    ∀ (W : X → Prop) (D : ObservationFamily U V) (f : FnTerm X Y) (g : FnTerm Y Z) (h : FnTerm Z U),
      PreservesOn W D (.comp (.comp f g) h) (.comp f (.comp g h)) :=
  comp_assoc_preserves

example {X Y Z U R : Type u} {V : Type v} :
    ∀ (W : X → Prop) (D : ObservationFamily (Applied R U) V)
      (f : FnTerm X (Applied R Y)) (g : FnTerm Y (Applied R Z)) (h : FnTerm Z (Applied R U)),
      PreservesOn W D (.andThen (.andThen f g) h) (.andThen f (.andThen g h)) :=
  andThen_assoc_preserves

example {X Y Z K I : Type u} {V : Type v} [DecidableEq K] :
    ∀ (W : X → Prop) (D : ObservationFamily (Applied K Z) V) (key : X → K)
      (table : KeyedBlocks K I) (branch : I → FnTerm X Y) (g : FnTerm Y Z),
      PreservesOn W D
        (.andThen (.dispatch key table branch) (.liftValue g))
        (.dispatch key table (fun i => .comp (branch i) g)) :=
  dispatch_andThen_value_preserves

example {X Y K I : Type u} {V : Type v} [DecidableEq K] :
    ∀ (W : X → Prop) (D : ObservationFamily (Applied K Y) V) (key : X → K)
      (table : KeyedBlocks K I) (branch : I → FnTerm X Y) (i : I),
      (∀ x, W x → table.apply (key x) = .value i) →
      PreservesOn W D (.dispatch key table branch) (.liftValue (branch i)) :=
  dispatch_select_preserves

example {X₁ X₂ Y₁ Y₂ : Type u} {V : Type v} :
    ∀ (W : X₁ × X₂ → Prop) (D : ObservationFamily (Y₁ × Y₂) V)
      (f : FnTerm X₁ Y₁) (g : FnTerm X₂ Y₂),
      PreservesOn W D (.comp (.mapFst f) (.mapSnd g)) (.comp (.mapSnd g) (.mapFst f)) :=
  commute_independent_preserves

example {X Y Z : Type u} {V : Type v} {W : X → Prop} {D : ObservationFamily Z V}
    {f f' : FnTerm X Y} (g : FnTerm Y Z) :
    PreservesOn W (pullback g.eval D) f f' → PreservesOn W D (.comp f g) (.comp f' g) :=
  comp_left_preserves g

example {X Y Z : Type u} {V : Type v} {W : X → Prop} {W' : Y → Prop} {D : ObservationFamily Z V}
    (f : FnTerm X Y) {g g' : FnTerm Y Z} :
    (∀ x, W x → W' (f.eval x)) → PreservesOn W' D g g' → PreservesOn W D (.comp f g) (.comp f g') :=
  comp_right_preserves f

example {X Y Z R : Type u} :
    ∀ (f : FnTerm X (Applied R Y)) (g : FnTerm Y (Applied R Z)) (x : X) (r : R),
      f.eval x = .residual r → (FnTerm.andThen f g).eval x = .residual r :=
  andThen_residual_short_circuit

example {X Y : Type u} {V : Type v} :
    ∀ (W : X → Prop) (D : ObservationFamily Y V) (t t' : FnTerm X Y),
      PreservesOn W D t t' ↔ ∀ x, W x → ObsEquiv D (t.eval x) (t'.eval x) :=
  preservesOn_iff_obsEquiv

example :
    ∃ (D : ObservationFamily Bool Unit) (t t' : FnTerm Unit Bool),
      PreservesOn (fun _ => True) D t t' ∧ ∃ x, t.eval x ≠ t'.eval x :=
  preservesOn_nontrivial_quotient

example {X Y : Type u} {V : Type v} {W : X → Prop} {D : ObservationFamily Y V} {t t' : FnTerm X Y} :
    PreservesOn W D t t' → ∀ x, W x → q D (t.eval x) = lift t'.eval D (q (pullback t'.eval D) x) :=
  transform_final_observation

example {X Y : Type u} {V : Type v} {W : X → Prop} {D : ObservationFamily Y V} {t t' : FnTerm X Y} :
    PreservesOn W D t t' → ∀ {x y : X}, W x → W y →
      (ObsEquiv (pullback t.eval D) x y ↔ ObsEquiv (pullback t'.eval D) x y) :=
  transform_pullback_equiv

example {X Y K I : Type u} [DecidableEq K] :
    ∀ (key : X → K) (table : KeyedBlocks K I) (branch : I → FnTerm X Y) (x : X),
      (FnTerm.dispatch key table branch).eval x = .residual (key x) ↔
        ∀ b, b ∈ table.blocks key → ¬ b.region x :=
  dispatch_residual_iff

example {X Y : Type u} {W : X → Prop} {D : ObservationFamily Y Judgment} {t t' : FnTerm X Y} :
    PreservesOn W D t t' → ∀ {x : X}, W x → ∀ {o : Y → Judgment}, o ∈ D →
      (o (t.eval x) = .undetermined ↔ o (t'.eval x) = .undetermined) :=
  transform_undetermined_iff

example {X Y : Type u} {W : X → Prop} {D D' : ObservationFamily Y Judgment} {t t' : FnTerm X Y} :
    ObservationFamilyRefines D D' → PreservesOn W D t t' → ∀ {x : X}, W x →
      ∀ {o : Y → Judgment}, o ∈ D → o (t'.eval x) ≠ .undetermined →
      ∃ o', o' ∈ D' ∧ o' (t.eval x) = o (t'.eval x) :=
  transform_refines_determined

example :
    ∃ (table : KeyedBlocks Bool Bool) (branch : Bool → FnTerm Bool Nat)
      (D : ObservationFamily (Applied Bool Nat) (Applied Bool Nat)),
      ¬ Preserves D (.dispatch id table branch) (.liftValue (branch true)) :=
  branch_prune_unsound_without_domain

example :
    ∀ (s : Sign), ¬ Preserves (D := [id])
      (.external (fun (_ : Unit) => Judgment.determined s))
      (.external (fun (_ : Unit) => Judgment.undetermined)) :=
  determined_to_undetermined_not_preserves

end TransformTypeChecks

end NecoQuotient
